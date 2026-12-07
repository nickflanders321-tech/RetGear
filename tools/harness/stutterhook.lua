-- Stutter hunting: STUTTER=1 lua5.1 tools/harness/run.lua --play ... (or --checks, or the drive)
-- Every call the fake client makes into the add-on (an event, a timer, an OnUpdate, a hook) is timed in VM instructions and
-- CPU time, and the add-on lines it spent them on are sampled. A call is one piece of a frame, so a call over STUTTER_K
-- thousand instructions (default 150, about 10 ms in the game) is a hitch waiting to happen. At exit it prints the worst, by label.
-- Not run unless STUTTER is set, so the checks and the drive are untouched.
return function(W)
  local THRESH = tonumber(os.getenv("STUTTER_K") or 150)
  local getinfo, clock = debug.getinfo, os.clock
  local cnt, where, depth = 0, {}, 0
  local allLines = {}
  local only, onlyLines, curLabel = os.getenv("STUTTER_LABEL"), {}, nil
  -- a frame is everything between two W.step calls (events fired and timers run in it): its sum is what the game would hitch on
  local frameSum, frameLabels, frameList = 0, {}, {}
  local origStep = W.step
  function W.step(...)
    local r = { origStep(...) }
    if frameSum > 0 then
      local top = {}
      for lb, v in pairs(frameLabels) do top[#top + 1] = { lb, v } end
      table.sort(top, function(a, b) return a[2] > b[2] end)
      frameList[#frameList + 1] = { k = frameSum, ph = W.stutterPhase or "", top = { top[1], top[2], top[3] } }
    end
    frameSum, frameLabels = 0, {}
    return unpack(r)
  end
  local function addon(src) return src and not src:find("harness", 1, true) and src:sub(1, 1) ~= "=" and not src:find("wow.lua", 1, true) end
  debug.sethook(function()
    cnt = cnt + 1
    if depth == 0 then return end
    local parts, first = {}, nil
    for lv = 2, 40 do
      local i = getinfo(lv, "Sl")
      if not i then break end
      if addon(i.short_src) then
        local nm = i.short_src:gsub("^.*/", "")
        if not first then first = nm .. ":" .. (i.currentline or 0); parts[1] = first
        elseif #parts < 4 then parts[#parts + 1] = nm .. ":" .. (i.linedefined or 0) end
      end
    end
    if first then local k = table.concat(parts, " < "); where[k] = (where[k] or 0) + 1; allLines[first] = (allLines[first] or 0) + 1; if only and curLabel and curLabel:find(only, 1, true) then local k2 = table.concat(parts, " < ", 1, math.min(#parts, 3)); onlyLines[k2] = (onlyLines[k2] or 0) + 1 end end
  end, "", 1000)
  local GARB = os.getenv("STUTTER_GARBAGE")
  local orig = W.call
  local clocked
  local worst, byLabel = {}, {}
  function W.call(label, fn, ...)
    if not clocked and W.G then clocked = true; W.G.__dbg = function(...) io.stderr:write(...) end; W.G.debugprofilestop = function() return os.clock() * 1000 end end
    if burstEvery > 0 and not burstSet and W.G and W.G.C_Timer and W.phase == "login" then burstSet = true; W.G.C_Timer.NewTicker(burstEvery, function() local ok, e = pcall(burst); if not ok then io.stderr:write("burst: " .. tostring(e) .. "\n") end end) end
    if depth > 0 or tostring(label):find("^the check") then return orig(label, fn, ...) end
    depth = 1; where = {}; curLabel = tostring(label)
    local c0, t0 = cnt, clock()
    local g0
    if GARB then if collectgarbage("count") > 200000 then collectgarbage("collect") end; collectgarbage("stop"); g0 = collectgarbage("count") end
    local r = { orig(label, fn, ...) }
    local gd = 0
    if GARB then gd = collectgarbage("count") - g0; collectgarbage("restart") end
    local d, ms = cnt - c0, (clock() - t0) * 1000
    depth = 0
    frameSum = frameSum + d
    local lb = (W.stutterPhase and ("[" .. W.stutterPhase .. "] ") or "") .. tostring(label):sub(1, 90)
    local b = byLabel[lb]; if not b then b = { n = 0, k = 0, max = 0 }; byLabel[lb] = b end
    frameLabels[lb] = (frameLabels[lb] or 0) + d
    b.g = (b.g or 0) + gd; if gd > (b.gmax or 0) then b.gmax = gd end
    b.n = b.n + 1; b.k = b.k + d; if d >= THRESH then b.over = (b.over or 0) + 1 end; if d > b.max then b.max = d; b.ms = ms; b.where = where end
    return unpack(r)
  end
  -- STUTTER_BURST=20: every 20 s of game time 120 items' data "arrives" in one frame (other add-ons asking for whole bags and lists:
  -- the bursts of GET_ITEM_INFO_RECEIVED in the Stutter Alert reports), the game having dropped it first
  burstEvery = tonumber(os.getenv("STUTTER_BURST") or 0)
  burstSet = nil
  function burst()
    local I = require("items")
    local Inv = package.loaded["inventory"]
    local ids, tries = {}, 0
    while #ids < 120 and tries < 4000 do
      tries = tries + 1
      local id = math.random(1000, 24000)
      local ok, it = pcall(I.get, id)
      if ok and it then ids[#ids + 1] = id end
    end
    for _, id in ipairs(ids) do if Inv and Inv.forget then Inv.forget(id) end end
    W.context = "burst"
    for _, id in ipairs(ids) do pcall(W.fire, "GET_ITEM_INFO_RECEIVED", id, true) end
    for i = 1, 40 do pcall(W.fire, "ITEM_DATA_LOAD_RESULT", ids[i], true) end
  end
  local done
  local function report()
    if done then return end; done = true
    local rows = {}
    for lb, b in pairs(byLabel) do if b.max >= THRESH then rows[#rows + 1] = { lb, b } end end
    table.sort(rows, function(a, b) return a[2].max > b[2].max end)
    io.stderr:write(string.format("\nSTUTTER: %d labels had a single call over %d k instructions\n", #rows, THRESH))
    for i, r in ipairs(rows) do
      if i > 30 then break end
      local b = r[2]
      io.stderr:write(string.format("  %6d k  %6.1f ms  (%d calls, %d over, %d k in all)  %s\n", b.max, b.ms or 0, b.n, b.over or 0, b.k, r[1]))
      local a = {}; for k, v in pairs(b.where or {}) do a[#a + 1] = { k, v } end
      table.sort(a, function(x, y) return x[2] > y[2] end)
      for j = 1, math.min(4, #a) do io.stderr:write(string.format("             %5d  %s\n", a[j][2], a[j][1])) end
    end
    -- also what costs the most in all, however small each call
    local tot = {}
    for lb, b in pairs(byLabel) do tot[#tot + 1] = { lb, b } end
    table.sort(tot, function(a, b) return a[2].k > b[2].k end)
    table.sort(frameList, function(a, b) return a.k > b.k end)
    io.stderr:write(string.format("STUTTER: %d frames in all; the worst frames (k instructions, about 110 per ms):\n", #frameList))
    for i = 1, math.min(25, #frameList) do
      local fr = frameList[i]
      io.stderr:write(string.format("  %7d k  [%s]\n", fr.k, fr.ph))
      for j = 1, 3 do if fr.top[j] then io.stderr:write(string.format("           %7d  %s\n", fr.top[j][2], fr.top[j][1])) end end
    end
    local over = { [500] = 0, [1100] = 0, [2200] = 0 }
    for _, fr in ipairs(frameList) do for t in pairs(over) do if fr.k >= t then over[t] = over[t] + 1 end end end
    io.stderr:write(string.format("STUTTER: frames over 5 ms: %d, over 10 ms: %d, over 20 ms: %d\n", over[500], over[1100], over[2200]))
    local byPh = {}
    for _, fr in ipairs(frameList) do
      if fr.k >= 500 then local p = (fr.ph:gsub("%d+", "N")); local r = byPh[p] or { 0, 0 }; byPh[p] = r; r[1] = r[1] + 1; if fr.k > r[2] then r[2] = fr.k end end
    end
    local pl = {}
    for p, r in pairs(byPh) do pl[#pl + 1] = { p, r[1], r[2] } end
    table.sort(pl, function(x, y) return x[2] > y[2] end)
    io.stderr:write("STUTTER: frames over 5 ms by phase (count, worst k):" .. string.char(10))
    for _, r in ipairs(pl) do io.stderr:write(string.format("  %4d  %7d k  %s", r[2], r[3], r[1]) .. string.char(10)) end
    local al = {}
    for k, v in pairs(allLines) do al[#al + 1] = { k, v } end
    table.sort(al, function(a, b) return a[2] > b[2] end)
    io.stderr:write("STUTTER: hottest lines in all (k instructions):\n")
    for i = 1, math.min(25, #al) do io.stderr:write(string.format("  %7d  %s\n", al[i][2], al[i][1])) end
    if only then
      local ol = {}
      for k, v in pairs(onlyLines) do ol[#ol + 1] = { k, v } end
      table.sort(ol, function(a, b) return a[2] > b[2] end)
      io.stderr:write("STUTTER: hottest lines of the calls matching " .. only .. ":" .. string.char(10))
      for i = 1, math.min(40, #ol) do io.stderr:write(string.format("  %7d  %s", ol[i][2], ol[i][1]) .. string.char(10)) end
    end
    if GARB then
      table.sort(tot, function(a, b) return (a[2].g or 0) > (b[2].g or 0) end)
      io.stderr:write("STUTTER: most garbage in all (KB):\n")
      for i = 1, math.min(25, #tot) do io.stderr:write(string.format("  %9.0f KB in %6d calls (%.2f KB a call, worst %.1f KB)  %s\n", tot[i][2].g or 0, tot[i][2].n, (tot[i][2].g or 0) / tot[i][2].n, tot[i][2].gmax or 0, tot[i][1])) end
    end
    io.stderr:write("STUTTER: most instructions in all:\n")
    for i = 1, math.min(12, #tot) do io.stderr:write(string.format("  %8d k in %6d calls  %s\n", tot[i][2].k, tot[i][2].n, tot[i][1])) end
  end
  local ex = os.exit
  os.exit = function(...) report(); return ex(...) end
  local sentinel = newproxy(true); getmetatable(sentinel).__gc = report; W._stutterSentinel = sentinel
end
