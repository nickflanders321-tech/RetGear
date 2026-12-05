-- Play log sharing (PlayShare.lua): three copies of the sharing code on a simulated hidden channel. Player A's log
-- reaches collector C through B, who met A and later C; C tells B what it has, so B stops carrying it; A, meeting C
-- later, sends only what C still lacks.
local RUN = "abcd1234"

-- a little network: copies, a clock, timers, a channel with whoever is "in" it, and whispers
local function network(newShare)
  local N = { t = 0, timers = {}, copies = {}, inChannel = {}, sent = {} }
  local seq = 0
  local function at(s, fn) seq = seq + 1; N.timers[#N.timers + 1] = { N.t + s, seq, fn } end
  function N.copy(name, collector, db)
    local env = {}
    function env.db() return db end
    function env.now() return math.floor(N.t) end
    function env.me() return name end
    function env.collector() return collector end
    function env.on() return true end
    function env.after(s, fn) at(s, fn) end
    function env.send(msg, channel, target)
      N.sent[#N.sent + 1] = { from = name, msg = msg, channel = channel, to = target }
      if channel == "CHANNEL" then
        if not N.inChannel[name] then return end
        for other in pairs(N.inChannel) do
          if other ~= name then at(0.1, function() N.copies[other].S.onMessage(msg, name, "CHANNEL") end) end
        end
      elseif channel == "WHISPER" and N.copies[target] then
        at(0.1, function() N.copies[target].S.onMessage(msg, name, "WHISPER") end)
      end
    end
    local c = { name = name, db = db, S = newShare(env) }
    N.copies[name] = c
    return c
  end
  function N.run(seconds)
    local stop = N.t + seconds
    while true do
      table.sort(N.timers, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
      local tm = N.timers[1]
      if not tm or tm[1] > stop then break end
      table.remove(N.timers, 1)
      N.t = tm[1]
      tm[3]()
    end
    N.t = stop
  end
  -- one visit: these copies join, say hello, broadcast, the collector acknowledges, they leave
  function N.visit(names)
    N.inChannel = {}
    for _, n in ipairs(names) do N.inChannel[n] = true; N.copies[n].S.heard = {} end
    for _, n in ipairs(names) do at(6, function() N.copies[n].S.hello("CHANNEL") end) end
    for _, n in ipairs(names) do at(20, function() N.copies[n].S.broadcast("CHANNEL") end) end
    for _, n in ipairs(names) do at(55, function() N.copies[n].S.collectorAcks("CHANNEL") end) end
    N.run(120)
    N.inChannel = {}
  end
  function N.chunkMessages(from) local k = 0 for _, m in ipairs(N.sent) do if m.from == from and m.msg:sub(1, 2) == "P|" then k = k + 1 end end return k end
  return N
end

local function events(n)
  local ev = {}
  for i = 1, n do ev[i] = string.format("A,%s,%s,%d,%d,137,%d,%d,R", RG_b36 and RG_b36(800 + i) or tostring(800 + i), "1c", 5 + math.floor(i / 10), i % 100, i % 100, (i * 7) % 100) end
  return ev
end

local function keys(t) local k = {} for c in pairs(t or {}) do k[#k + 1] = c end table.sort(k) return table.concat(k, ",") end

return {
  {
    name = "playshare-relay-to-collector",
    about = "a play log reaches the collector through another player, nothing is sent twice, and carriers drop what the collector has",
    race = "Orc", class = "MAGE", level = 10,
    run = function(T)
      local newShare = T.RG.__newShare
      T.ok(newShare ~= nil, "PlayShare.lua's sharing code is there")
      if not newShare then return end
      RG_b36 = T.RG.LearnB36
      local N = network(newShare)
      local A = N.copy("Plucky-Recks", false, { runs = { [RUN] = { v = "1.65.1", race = "Orc", class = "MAGE", fac = "H", lvl = 1, realm = "server 6796", day = 20420, ev = events(45) } } })
      local B = N.copy("Justafew-Beers", false, {})
      local C = N.copy("Owner-Main", true, {})

      T.eq(keys(A.S.ownChunks(A.db.runs[RUN])), "0,1,2", "45 events: the header and two full chunks are ready (the last 5 wait for a full chunk)")
      -- visit 1: A meets B
      N.visit({ "Plucky-Recks", "Justafew-Beers" })
      T.eq(keys(B.db.carry and B.db.carry[RUN]), "0,1,2", "B now carries A's header and both chunks")
      T.ok(not (B.db.carry or {})[RUN] or B.db.carry[RUN][0]:find("^H,1%.65%.1,Orc,MAGE,H,1,6796,20420"), "the header is as A's run says (" .. tostring(B.db.carry and B.db.carry[RUN] and B.db.carry[RUN][0]) .. ")")
      -- visit 2: B meets the collector
      N.visit({ "Justafew-Beers", "Owner-Main" })
      T.eq(keys(C.db.carry and C.db.carry[RUN]), "0,1,2", "the collector has all of A's run, from B")
      T.eq(#B.S.pending(), 0, "B has nothing left to pass on: the collector said it has it")
      B.S.trim()
      T.ok(not (B.db.carry or {})[RUN], "and B stops carrying it")
      -- visit 3: A meets the collector
      local before = N.chunkMessages("Plucky-Recks")
      N.visit({ "Plucky-Recks", "Owner-Main" })
      T.eq(N.chunkMessages("Plucky-Recks") - before, 0, "A asks the collector first and sends nothing it already has")
      -- A plays on: a third chunk is full
      for _, e in ipairs(events(20)) do table.insert(A.db.runs[RUN].ev, e) end
      before = N.chunkMessages("Plucky-Recks")
      N.visit({ "Plucky-Recks", "Owner-Main" })
      T.eq(keys(C.db.carry[RUN]), "0,1,2,3", "the new chunk reaches the collector")
      T.ok(N.chunkMessages("Plucky-Recks") - before <= 4, "and only it is sent (" .. (N.chunkMessages("Plucky-Recks") - before) .. " messages)")
      for _, m in ipairs(N.sent) do
        if #m.msg > 254 then T.ok(false, "a message over 254 bytes: " .. m.msg:sub(1, 40)) break end
      end
      -- bad messages are ignored
      local n0 = keys(C.db.carry)
      C.S.onMessage("P|ABC|1|1|1|x", "Bad-Sender", "CHANNEL")
      C.S.onMessage("P|zzzzzzzz|1|1|1|bad|pipe", "Bad-Sender", "CHANNEL")
      C.S.onMessage(string.rep("x", 300), "Bad-Sender", "CHANNEL")
      T.eq(keys(C.db.carry), n0, "malformed messages are ignored")
      RG_b36 = nil
    end,
  },
  {
    name = "playshare-off",
    about = "with the option off nothing is sent on a visit; with it on, the visit says hello on the hidden channel",
    race = "Orc", class = "MAGE", level = 10,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local sent = {}
      -- (the API table's members live in W.apis: writing there is the harness's world, not taint)
      local api = T.W.apis.C_ChatInfo
      local was, wasCh, wasList = api.SendAddonMessage, G.GetChannelName, G.GetChannelList
      -- (a visit asked for by hand starts at once: General is in, as it is a moment after logging in)
      G.GetChannelList = function() return 1, "General", false end
      api.SendAddonMessage = function(prefix, msg, kind, target)
        if prefix == "WPPL" then sent[#sent + 1] = kind .. " " .. msg end
        return true
      end
      G.GetChannelName = function(name) if name == "WaypathPL" then return 5, name end return 0, nil end
      RG.db.learnShare = false
      T.slash("/wp learn visit"); T.step(100)
      T.eq(#sent, 0, "option off: nothing is sent")
      RG.db.learnShare = nil
      T.slash("/wp learn visit"); T.step(100)
      T.ok(sent[1] and sent[1]:find("^CHANNEL H|p|"), "option on: the visit says hello on the hidden channel (" .. tostring(sent[1]) .. ")")
      T.slash("/wp learn share")
      api.SendAddonMessage, G.GetChannelName, G.GetChannelList = was, wasCh, wasList
    end,
  },
  {
    name = "playshare-waits-out-a-fight",
    about = "a visit that would begin in a fight waits for the fight to end instead of being given up for 15 minutes; a fight that goes on for half a minute does give it up",
    race = "Orc", class = "MAGE", level = 10,
    run = function(T)
      local G, W = T.W.G, T.W
      local sent = {}
      local api = T.W.apis.C_ChatInfo
      local was, wasCh, wasList, wasCombat = api.SendAddonMessage, G.GetChannelName, G.GetChannelList, W.combat
      -- (the server's clock stands still: a quarter of an hour that came round while this ran began a visit of its
      -- own, and the last count was 1 on one run in twenty)
      local wasClock = G.GetServerTime
      G.GetServerTime = function() return 1000000 end
      G.GetChannelList = function() return 1, "General", false end
      api.SendAddonMessage = function(prefix, msg, kind) if prefix == "WPPL" then sent[#sent + 1] = kind .. " " .. msg end return true end
      G.GetChannelName = function(name) if name == "WaypathPL" then return 5, name end return 0, nil end
      W.combat = true
      T.slash("/wp learn visit"); T.step(8)
      T.eq(#sent, 0, "in a fight: nothing is sent yet")
      W.combat = false
      T.step(20)
      T.ok(sent[1] and sent[1]:find("^CHANNEL H|p|"), "the fight over a few seconds later: the visit goes ahead (" .. tostring(sent[1]) .. ")")
      T.step(100)
      sent = {}
      W.combat = true
      T.slash("/wp learn visit"); T.step(40)
      W.combat = false
      T.step(60)
      T.eq(#sent, 0, "a fight that lasts over half a minute: this visit is given up, the others have left by then")
      api.SendAddonMessage, G.GetChannelName, G.GetChannelList, W.combat = was, wasCh, wasList, wasCombat
      G.GetServerTime = wasClock
    end,
  },
}
