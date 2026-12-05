-- Auction House gear sharing (GearShare.lua): copies of the sharing code on a simulated hidden channel. A player with
-- no list of Auction House gear asks for one; a copy whose own full scan read one answers with the pieces the asker can
-- wear around its level, twelve a slot; one copy answers, not two; a list a copy was given isn't passed on; an older
-- scan answers when there's no fresh one; a copy gives two lists a visit; a piece under the vendor's price is left out.

-- the game's items, for the copies: id -> { slot, item class, subclass, cloak, level to wear it, item level }
local ITEMS = {}
for i = 1, 15 do ITEMS[1000 + i] = { "Chest", 4, 3, false, 20, 20 + i } end   -- mail chests, item level 21..35
ITEMS[2001] = { "Chest", 4, 4, false, 22, 99 }     -- plate: not for a level 22 warrior
ITEMS[2002] = { "One-Hand", 2, 7, false, 21, 26 }  -- a sword
ITEMS[2003] = { "Ranged", 2, 19, false, 21, 26 }   -- a wand: not for a warrior
ITEMS[2004] = { "Legs", 4, 3, false, 40, 45 }      -- too high
ITEMS[2005] = { "Legs", 4, 3, false, 5, 10 }       -- far below
ITEMS[2006] = { "Off Hand", 4, 6, false, 20, 25 }  -- a shield
ITEMS[2007] = { "Back", 4, 1, true, 18, 23 }       -- a cloak (cloth: anybody wears it)
ITEMS[2008] = { "Legs", 4, 3, false, 20, 25 }      -- listed under what a vendor pays
-- (2009: an item the game hasn't loaded; 99999: one that can't be auctioned)
local VENDOR = { [2008] = 500 }
local WARRIOR = { level = 22, weapons = { 0, 1, 7 }, armor = { 1, 2, 3 }, shield = true }

local function scanList(at)
  local g = {}
  for id in pairs(ITEMS) do g[id] = { p = 1000 + id, n = 2, t = at } end
  g[2008].p = 100
  g[2009] = { p = 5000, n = 1, t = at }
  g[99999] = { p = 5000, n = 1, t = at }
  return g
end

-- a little network: copies, a clock, timers and a channel everybody is in
local function network(newGearShare)
  local N = { t = 1000000, timers = {}, copies = {}, sent = {} }
  local seq = 0
  local function at(s, fn) seq = seq + 1; N.timers[#N.timers + 1] = { N.t + s, seq, fn } end
  -- gear: id -> { p, n, t, s } (s: a piece another player shared); wearer: what the copy asks for (nil: it can't ask)
  function N.copy(name, gear, wearer, wait)
    local env, c = {}, { name = name, gear = gear or {}, changed = 0 }
    function env.on() return not c.off end
    function env.now() return math.floor(N.t) end
    function env.me() return name end
    function env.after(s, fn) at(s, fn) end
    function env.rand() return wait or 3 end
    function env.changed() c.changed = c.changed + 1 end
    function env.ok(id) return id ~= 99999 end
    function env.vendor(id) return VENDOR[id] end
    function env.wearer() return wearer end
    function env.newest() local m; for _, a in pairs(c.gear) do if not m or a.t > m then m = a.t end end return m end
    function env.gearAt() local m; for _, a in pairs(c.gear) do if not a.s and (not m or a.t > m) then m = a.t end end return m end
    function env.gear()
      local out = {}
      for id, a in pairs(c.gear) do if not a.s then out[#out + 1] = { id = id, p = a.p, n = a.n } end end
      return out
    end
    function env.info(id) local i = ITEMS[id]; if i then return i[1], i[2], i[3], i[4], i[5], i[6] end end
    function env.take(id, price, n, when)
      local cur = c.gear[id]
      if cur and cur.t >= when then return false end
      c.gear[id] = { p = price, n = n, t = when, s = 1 }
      return true
    end
    function env.send(msg)
      N.sent[#N.sent + 1] = { from = name, msg = msg }
      for other, o in pairs(N.copies) do
        if other ~= name then at(0.1, function() o.S.onMessage(msg, name) end) end
      end
    end
    c.S = newGearShare(env)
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
  function N.count(kind, from)
    local n = 0
    for _, m in ipairs(N.sent) do if m.msg:sub(1, 1) == kind and (not from or m.from == from) then n = n + 1 end end
    return n
  end
  return N
end

return {
  {
    name = "gearshare-ask-and-answer",
    about = "a player with no Auction House gear asks; one of the players whose full scan read a list answers with what the asker can wear around its level, twelve a slot, and the pieces arrive marked as shared",
    run = function(T)
      local N = network(T.RG.__newGearShare)
      local now = N.t
      local a = N.copy("Asker", {}, WARRIOR)
      local b = N.copy("Scanner", scanList(now - 600), nil, 3)
      local c = N.copy("Other", scanList(now - 900), nil, 6)
      -- a copy that was given its list: it has nothing of its own to give
      local given = {}
      for id, e in pairs(scanList(now - 300)) do e.s = 1; given[id] = e end
      local r = N.copy("Given", given, nil, 2)
      a.S.visit(); b.S.visit(); c.S.visit(); r.S.visit()
      N.run(60)
      T.eq(N.count("G"), 1, "the asker asks once, and the ones with a list don't")
      T.ok(N.sent[1].msg:match("^G|%w+|22|0%.1%.7|1%.2%.3|1$"), "with its level and what it can use (" .. N.sent[1].msg .. ")")
      T.ok(N.count("E", "Scanner") >= 1 and N.count("E") == N.count("E", "Scanner"), "one of the two who scanned answers, not both, and not the one who was given a list (" .. N.count("E") .. " messages)")
      local long = 0
      for _, m in ipairs(N.sent) do if #m.msg > 254 then long = long + 1 end end
      T.eq(long, 0, "no message is longer than the game allows")
      T.eq(b.S.gaveEntries, 16, "twelve chests, the sword, the shield, the cloak and the legs (" .. b.S.gaveEntries .. ")")
      local e = a.gear[1015]
      T.ok(e and e.p == 2015 and e.n == 2 and e.s == 1, "the best chest arrives with its price and how many, marked as shared")
      T.ok(e and math.abs(e.t - (now - 600)) <= 60, "as of the scan, not of now (" .. tostring(e and e.t - now) .. ")")
      T.ok(a.gear[1004] and not a.gear[1003], "twelve chests of fifteen: the highest item levels")
      T.ok(a.gear[2002] and a.gear[2006] and a.gear[2007], "the sword, the shield and the cloak too")
      T.ok(not a.gear[2001] and not a.gear[2003], "not the plate or the wand a warrior of 22 can't use")
      T.ok(not a.gear[2004] and not a.gear[2005], "nor what's far above or below its level")
      T.ok(not a.gear[2009] and not a.gear[99999], "nor an item the game hasn't loaded, or one that can't be auctioned")
      T.ok(not a.gear[2008], "a piece listed under what a vendor pays is left out")
      T.eq(a.S.got, 15, "fifteen pieces taken")
      T.eq(a.changed, 1, "and the gear lists are made again once, not for every message")
      -- the next visit: the list is fresh, nothing is asked
      N.run(900)
      a.S.visit(); N.run(60)
      T.eq(N.count("G"), 1, "with a list of the last hours nothing is asked")
      -- nine hours on the list is old and it asks again; a listing your own scan saw since the answer's scan stays
      for _, x in pairs(a.gear) do x.t = N.t - 9 * 3600 end
      a.gear[1015] = { p = 7, n = 1, t = N.t - 7 * 3600 }
      a.gear[1014].p = 1
      a.S.visit(); N.run(1)
      T.eq(N.count("G"), 2, "with a list nine hours old it asks again")
      a.S.onMessage("E|" .. a.S.token() .. "|480|1015:2015:2;1014:2014:2", "Scanner")
      T.eq(a.gear[1015].p, 7, "a listing your own scan saw since stays yours")
      T.ok(a.gear[1014].p == 2014 and math.abs(a.gear[1014].t - (N.t - 8 * 3600)) <= 60, "an older one is replaced")
      a.S.onMessage("E|" .. a.S.token() .. "|5|1013:1:2", "Other")
      T.ok(a.gear[1013].p ~= 1, "a second sender's list isn't mixed into the first's")
      a.S.onMessage("E|zzz|5|1012:1:2", "Scanner")
      T.ok(a.gear[1012].p ~= 1, "nor is an answer to somebody else's question taken")
    end,
  },
  {
    name = "gearshare-older-scan",
    about = "a scan of nine hours ago answers when there's no fresh one, with its age, and a fresh one answers first though the older copy is quicker; a scan of thirty hours ago says nothing; with the option off nothing is asked, given or taken",
    run = function(T)
      local N = network(T.RG.__newGearShare)
      local now = N.t
      local a = N.copy("Asker", {}, WARRIOR)
      N.copy("LastWeek", scanList(now - 30 * 3600), nil, 2)
      a.S.visit(); N.run(60)
      T.eq(N.count("E"), 0, "a scan of thirty hours ago isn't given")
      local b = N.copy("Yesterday", scanList(N.t - 9 * 3600), nil, 2)
      N.run(900)
      a.S.visit(); N.run(8)
      T.eq(N.count("E"), 0, "an older scan waits: a fresh one may answer")
      N.run(60)
      T.ok(a.gear[1015] and math.abs(a.gear[1015].t - (N.t - 68 - 9 * 3600 - 900)) <= 120, "nobody did: the scan of nine hours ago is given, and says how old it is")
      T.eq(b.S.gave, 1, "one list given")
      -- a fresh scan beats the older one, whoever is quicker
      local N2 = network(T.RG.__newGearShare)
      local a2 = N2.copy("Asker", {}, WARRIOR)
      local old = N2.copy("Yesterday", scanList(N2.t - 9 * 3600), nil, 2)
      local new = N2.copy("Today", scanList(N2.t - 600), nil, 9)
      a2.S.visit(); N2.run(60)
      T.eq(new.S.gave, 1, "the fresh scan answers")
      T.eq(old.S.gave, 0, "and the older one, though quicker, hears it and stays quiet")
      T.ok(a2.gear[1015] and N2.t - a2.gear[1015].t < 3600, "the asker has the fresh list")
      -- the option off
      local N3 = network(T.RG.__newGearShare)
      local a3 = N3.copy("Asker", {}, WARRIOR)
      local s3 = N3.copy("Scanner", scanList(N3.t - 600), nil, 3)
      a3.off = true
      a3.S.visit(); N3.run(60)
      T.eq(N3.count("G"), 0, "with the option off nothing is asked")
      a3.off, s3.off = nil, true
      a3.S.visit(); N3.run(60)
      T.eq(N3.count("E"), 0, "or given")
      a3.off = true
      a3.S.onMessage("E|" .. tostring(a3.S.token()) .. "|5|1015:2015:2", "Scanner")
      T.ok(a3.gear[1015] == nil, "or taken")
    end,
  },
  {
    name = "gearshare-two-lists-a-visit",
    about = "three players ask in one visit: a copy gives two lists and leaves the third for the next visit; the same sender's question isn't heard again within ten minutes",
    run = function(T)
      local N = network(T.RG.__newGearShare)
      local askers = {}
      for k = 1, 3 do askers[k] = N.copy("Asker" .. k, {}, WARRIOR) end
      local sc = N.copy("Scanner", scanList(N.t - 600), nil, 3)
      for k = 1, 3 do askers[k].S.visit() end
      N.run(70)
      T.eq(sc.S.heard, 3, "three questions heard")
      T.eq(sc.S.gave, 2, "two lists given in a visit (" .. sc.S.gave .. ")")
      local with = 0
      for k = 1, 3 do if askers[k].gear[1015] then with = with + 1 end end
      T.eq(with, 2, "two of the three have their list")
      -- the one left asks again five minutes on: too soon to be heard; on the next visit it's answered
      local left
      for k = 1, 3 do if not askers[k].gear[1015] then left = askers[k] end end
      N.run(230)
      left.S.visit(); N.run(60)
      T.eq(sc.S.heard, 3, "a sender's question five minutes after its last isn't heard")
      N.run(610)
      left.S.visit(); N.run(60)
      T.ok(left.gear[1015] ~= nil, "on the next visit the third has its list")
      T.eq(sc.S.gave, 3, "three lists in all")
    end,
  },
  {
    name = "gearshare-in-the-game",
    about = "the real client: a visit asks for gear when the character has no list, an answer to its question goes among the scan's listings marked as shared, a full scan of your own replaces it, and with the option off nothing is taken",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      local RG = T.RG
      local S = RG.GearSharing
      T.ok(S ~= nil, "the gear sharing is there")
      RG.db.ahGear = {}
      S.visit()
      local tok = S.token()
      T.ok(type(tok) == "string" and #tok == 3, "a visit with no list asks (its question's name: " .. tostring(tok) .. ")")
      T.W.fire("CHAT_MSG_ADDON", "WPAG", "E|" .. tok .. "|10|2962:1500:3", "CHANNEL", "Someone-Forever")
      local a = RG.db.ahGear["item:2962::::::"]
      T.ok(a and a.p == 1500 and a.n == 3 and a.s == 1 and a.l == "item:2962::::::", "an answer heard on the channel is kept as a listing, marked as shared")
      T.ok(a and math.abs(T.W.G.time() - a.t - 600) <= 60, "as of ten minutes ago")
      T.ok(RG.root.ahGear == RG.db.ahGear, "with the account's listings")
      -- a full scan of your own replaces what was shared
      RG.NoteAHGear({ ["item:2962::::::"] = { l = "item:2962::::::", p = 1400, n = 1 } }, true)
      a = RG.db.ahGear["item:2962::::::"]
      T.ok(a and a.p == 1400 and not a.s, "your own full scan's listing takes its place")
      -- the option off
      RG.db.ahGear = {}
      S.visit()
      RG.db.sharePrices = false
      T.W.fire("CHAT_MSG_ADDON", "WPAG", "E|" .. S.token() .. "|10|2962:1500:3", "CHANNEL", "Someone-Forever")
      T.ok(next(RG.db.ahGear) == nil, "with the option off nothing is taken")
      RG.db.sharePrices = nil
      RG.db.ahGear = {}
    end,
  },
}
