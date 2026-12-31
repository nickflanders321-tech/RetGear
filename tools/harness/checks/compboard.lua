-- Character leaderboards (CompletionBoard.lua, CharBoard.lua; the user's picks of 2026-12-05): copies of the board on a
-- simulated guild channel and hidden channel share their completion and pass on what they've heard; a tie goes to
-- whoever got there first; your other characters are on your boards, marked as yours; numbers that can't be right are
-- dropped; with sharing off nothing is sent. Then the two tabs in the game: the podium, the lines, the gap on Everyone,
-- the panel for you and for another player.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function open(T, tab) T.RG.ShowTab(tab); T.step(1) end
local function noError(T, what) T.ok(not page(T):find("This page hit an error", 1, true), what .. " draws without an error") end

local T0 = 1796500000   -- (December 2026: after the launch, as the board wants)

-- a little network: copies, a clock, timers; GUILD reaches the copies of the same guild, the rest reach everybody
local function network(newBoard)
  local N = { t = T0, timers = {}, copies = {}, sent = {} }
  local seq = 0
  local function at(s, fn) seq = seq + 1; N.timers[#N.timers + 1] = { N.t + s, seq, fn } end
  -- me: { c = class, l = level, p = permille }; guild: its name or nil
  function N.copy(name, me, guild)
    local c = { name = name, me = me, guild = guild, store = {}, sharing = true }
    local env = {}
    function env.db() return c.store end
    function env.now() return math.floor(N.t) end
    function env.me() return c.short or name end
    function env.id() return c.id end
    function env.guild() return c.guild end
    function env.sharing() return c.sharing end
    function env.mine() return c.me end
    function env.after(s, fn) at(s, fn) end
    function env.random(a) return a end
    function env.send(msg, channel)
      N.sent[#N.sent + 1] = { from = name, msg = msg, channel = channel }
      for other, o in pairs(N.copies) do
        local reach = channel == "GUILD" and (o.guild and o.guild == c.guild) or (channel ~= "GUILD" and not o.away)
        if other ~= name and reach then
          at(0.1, function() o.B.onMessage(msg, name, channel) end)
        end
      end
    end
    c.B, c.env = newBoard(env), env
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
local function names(list) local out = {} for _, e in ipairs(list) do out[#out + 1] = e.name end return table.concat(out, ",") end

return {
  {
    name = "compboard-share",
    about = "the guild hears each other at login, the hidden channel spreads numbers to everybody, a tie goes to whoever got there first, and what a copy has heard reaches players who never met",
    run = function(T)
      local N = network(T.RG.__newCompBoard)
      local a = N.copy("Arin-Ashby", { c = "MAGE", l = 60, p = 463 }, "Iron Lantern")
      local b = N.copy("Bela-Vane", { c = "PRIEST", l = 60, p = 740 }, "Iron Lantern")
      local c = N.copy("Cosk-Hale", { c = "WARRIOR", l = 55, p = 300 })
      a.B.noteMine(); b.B.noteMine(); c.B.noteMine()
      N.run(100)
      local d = N.copy("Dree-Marr", { c = "DRUID", l = 60, p = 463 }, "Other Guild")
      d.B.noteMine()
      -- b stays off the hidden channel (in a dungeon, say)
      b.away = true
      -- a logs in: it asks the guild and says its own; b answers
      a.env.send("Q|", "GUILD"); a.B.announce("GUILD")
      N.run(10)
      T.eq(N.count("B", "Bela-Vane"), 1, "b answered the question once")
      T.eq(names(a.B.list("guild")), "Bela-Vane,Arin-Ashby", "a's guild board: b, then a")
      T.eq(names(b.B.list("guild")), "Bela-Vane,Arin-Ashby", "b's guild board has a too")
      T.ok(not c.B.list("everyone")[2], "c, in no guild, has heard nobody yet")
      -- a visit to the hidden channel: everybody's number to everybody
      a.B.announce("CHANNEL"); c.B.announce("CHANNEL"); d.B.announce("CHANNEL")
      N.run(30)
      local ev = a.B.list("everyone")
      T.eq(names(ev), "Bela-Vane,Arin-Ashby,Dree-Marr,Cosk-Hale", "a's Everyone board, best first")
      T.ok(ev[2].me and ev[3].p == ev[2].p, "a and d at the same number: a got there first, so a is above")
      T.eq(names(a.B.list("guild")), "Bela-Vane,Arin-Ashby", "the guild board keeps to the guild")
      -- b never came to the channel; c learns of b from what a passes on
      T.ok(names(c.B.list("everyone")):find("Bela-Vane", 1, true), "c heard of b through a: " .. names(c.B.list("everyone")))
      local long = 0
      for _, m in ipairs(N.sent) do if #m.msg > 254 then long = long + 1 end end
      T.eq(long, 0, "no message is longer than the game allows")
      -- a new number: since moves
      local before = a.store.mine["arin-ashby"].s
      N.run(60); a.me.p = 470
      T.ok(a.B.noteMine(), "a new number is a change")
      T.ok(a.store.mine["arin-ashby"].s > before, "and it was reached now")
    end,
  },
  {
    name = "compboard-honest",
    about = "numbers that can't be right are dropped, nobody else says what yours are, your own messages coming back are ignored, and with sharing off nothing goes out",
    run = function(T)
      local N = network(T.RG.__newCompBoard)
      local a = N.copy("Arin-Ashby", { c = "MAGE", l = 60, p = 463 })
      a.B.noteMine()
      local B, t = a.B, T0 - 50
      local function heard(msg, from) return B.onMessage(msg, from, "CHANNEL") end
      T.ok(heard("B|2|8|60|790|" .. t, "Good-One"), "a warlock of 60 at 79% is taken")
      T.ok(not heard("B|2|7|50|1000|" .. t, "Too-Soon"), "100% below level 60 is dropped")
      T.ok(not heard("B|2|7|60|1001|" .. t, "Over-Full"), "more than 100% is dropped")
      T.ok(not heard("B|2|7|61|500|" .. t, "Too-High"), "a level over 60 is dropped")
      T.ok(not heard("B|2|0|60|500|" .. t, "No-Class"), "a class that isn't one is dropped")
      T.ok(not heard("B|1|7|60|500|" .. t, "Old-Format"), "a message of the old format (five parts) is left alone")
      T.ok(not heard("G|Old-Gossip,7,60,500,1796400000,5", "Old-Gossip2"), "and so is the old gossip")
      T.ok(not heard("B|3|7|60|500|" .. t, "New-Format"), "and one of a format to come")
      T.ok(not heard("B|2|7|60|500", "Short-One"), "a message cut short is dropped")
      T.ok(not heard("B|2|7|60|500|" .. t, "Arin-Ashby"), "your own message coming back is ignored")
      T.ok(not heard("H|Arin-Ashby,7,60,999,1796400000,5", "Good-One2"), "nobody else says what your number is")
      T.eq(B.list("everyone")[2] and B.list("everyone")[2].p, 463, "you stay at your own number")
      T.ok(not B.onMessage("B|2|8|60|800|" .. t, "Good-One", "CHANNEL"), "the same sender again within seconds is ignored")
      -- a since in the future is taken as now
      T.ok(heard("B|2|5|60|200|" .. (T0 + 99999), "Late-Clock"), "a clock ahead is taken")
      local late
      for _, e in ipairs(B.list("everyone")) do if e.name == "Late-Clock" then late = e end end
      T.ok(late and late.s <= T0, "as now, not as the future")
      -- sharing off
      local x = N.copy("Xan-Quiet", { c = "ROGUE", l = 40, p = 200 }, "Iron Lantern")
      x.sharing = false
      local y = N.copy("Yel-Loud", { c = "ROGUE", l = 40, p = 200 }, "Iron Lantern")
      N.run(5)   -- (a's replies to the players above go out first)
      local sent = #N.sent
      T.ok(not x.B.announce("GUILD"), "with sharing off nothing is announced")
      x.B.onMessage("Q|", "Yel-Loud", "GUILD"); N.run(10)
      T.eq(#N.sent, sent, "nor is a guildmate's question answered")
      y.B.announce("GUILD"); N.run(1)
      T.ok(names(x.B.list("guild")):find("Yel-Loud", 1, true), "but the others still show on its board")
      -- not heard of for a month: off the board
      N.run(31 * 86400)
      B.prune()
      T.eq(#B.list("everyone"), 1, "a month later only you are left")
    end,
  },
  {
    name = "compboard-one-of-you",
    about = "your name with its surname and without it is one character: you're on your boards once (the user's screenshot, 2026-12-06), what v1.83.0 kept twice becomes one, and your own message coming back gives your full name",
    run = function(T)
      local N = network(T.RG.__newCompBoard)
      local a = N.copy("Plucky-Recks", { c = "MAGE", l = 60, p = 463 }, "Dirty Socks")
      a.id = "Player-5-0A1B2C3D"
      -- what v1.83.0 left: the same character under both forms of its name
      a.store.mine = {
        ["plucky-recks"] = { name = "Plucky-Recks", c = "MAGE", l = 60, p = 463, s = T0 - 900, t = T0 - 600, g = "Dirty Socks" },
        ["plucky"] = { name = "Plucky", c = "MAGE", l = 60, p = 463, s = T0 - 800, t = T0 - 500, g = "Dirty Socks" },
      }
      a.short = "Plucky"
      a.B.noteMine()
      local n = 0
      for _ in pairs(a.store.mine) do n = n + 1 end
      T.eq(n, 1, "the two records are one")
      local g = a.B.list("guild")
      T.eq(#g, 1, "you're on your Guild board once")
      T.ok(g[1] and g[1].me and g[1].name == "Plucky-Recks", "as you, with your full name: " .. tostring(g[1] and g[1].name))
      T.eq(g[1] and g[1].s, T0 - 900, "and since the earlier of the two")
      -- your name comes with its surname again: still one
      a.short = nil; a.B.noteMine(); a.short = "Plucky"; a.B.noteMine()
      T.eq(#a.B.list("everyone"), 1, "whichever form the game gives, one line")
      -- somebody passes you on, under your full name: not a second you
      T.ok(not a.B.onMessage("H|Plucky-Recks,7,60,463,1796400000,5", "Some-One", "CHANNEL"), "nobody else adds you")
      T.eq(#a.B.list("everyone"), 1, "still one line")
      -- a new character that only knows its first name learns its full one from its own message coming back
      local b = N.copy("Bel-Vane", { c = "PRIEST", l = 30, p = 200 }, "Dirty Socks")
      b.id, b.short = "Player-5-0B000001", "Bel"
      b.B.noteMine()
      T.eq(b.B.list("everyone")[1].name, "Bel", "at first only its first name")
      b.B.onMessage(b.B.announceText(), "Bel-Vane", "GUILD")
      T.eq(b.B.list("everyone")[1].name, "Bel-Vane", "its own message coming back gives the surname")
      -- the board v1.83.0 saved for the user (2026-12-06): no GUID from the game, you as "Plucky", and your own message
      -- that came back from "Plucky Recks" (WoW Forever's names have a space, not a dash) kept as another player
      local u = N.copy("Plucky", { c = "MAGE", l = 60, p = 469 }, "Dirty Socks")
      u.store.mine = { plucky = { name = "Plucky", c = "MAGE", l = 60, p = 469, s = T0 - 300, t = T0 - 100, g = "Dirty Socks" } }
      u.store.entries = { ["plucky recks"] = { name = "Plucky Recks", c = "MAGE", l = 60, p = 469, s = T0 - 300, t = T0 - 200, near = T0 - 200, g = "Dirty Socks", v = 2 },
        ["bardar tolanbjorn"] = { name = "Bardar Tolanbjorn", c = "WARRIOR", l = 45, p = 353, s = T0 - 900, t = T0 - 100, near = T0 - 100, v = 2 } }
      u.B.noteMine()
      T.eq(names(u.B.list("guild")), "Plucky", "the user's saved board: you're on Guild once")
      T.eq(names(u.B.list("everyone")), "Plucky,Bardar Tolanbjorn", "and on Everyone once, beside the others")
      T.ok(not u.store.entries["plucky recks"], "the stray copy of you is gone from the players heard of")
      T.ok(not u.B.onMessage(u.B.announceText(), "Plucky Recks", "GUILD"), "your own message coming back is you")
      T.eq(names(u.B.list("guild")), "Plucky Recks", "and gives your surname")
      T.ok(u.B.onMessage("B|2|1|60|500|" .. (T0 - 50), "Plucky Stone", "CHANNEL"), "Plucky Stone is somebody else")
      -- another player with the same first name and another surname is someone else
      T.ok(b.B.onMessage("B|2|1|60|500|" .. (T0 - 50), "Bel-Stone", "CHANNEL"), "Bel Stone is somebody else")
      T.eq(#b.B.list("everyone"), 2, "and has a line of their own")
    end,
  },
  {
    name = "compboard-details",
    about = "tier sets, professions and riding go out after your numbers, are passed on to players who never met you, and are dropped when they can't be right (the user's ask, 2026-12-28)",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local N = network(RG.__newCompBoard)
      local D = "0:1:8:8/0.5:1:3:8/1:1:0:6_9:300/3:265_2"
      local a = N.copy("Arin-Ashby", { c = "MAGE", l = 60, p = 463, d = D })
      local b = N.copy("Bela-Vane", { c = "PRIEST", l = 60, p = 740 })
      local function of(copy, name) for _, e in ipairs(copy.B.list("everyone")) do if e.name == name then return e end end end
      a.B.announce("CHANNEL"); N.run(10)
      T.eq(of(b, "Arin-Ashby").d, D, "b has a's details")
      b.B.announce("CHANNEL"); N.run(10)
      T.ok(of(a, "Bela-Vane") and not of(a, "Bela-Vane").d, "b, whose version sends none, has none")
      -- c never hears a itself: a's numbers and details through b
      a.away = true
      local c = N.copy("Cosk-Hale", { c = "WARRIOR", l = 55, p = 300 })
      c.B.onMessage(b.B.detailsText(), "Bela-Vane", "CHANNEL")
      T.ok(not of(c, "Arin-Ashby"), "details alone put nobody on a board")
      N.run(10)
      c.B.onMessage(b.B.gossipText(), "Bela-Vane", "CHANNEL"); c.B.onMessage(b.B.detailsText(), "Bela-Vane", "CHANNEL")
      T.eq(of(c, "Arin-Ashby").d, D, "c has a's details through b")
      N.run(10)
      T.ok(not c.B.onMessage("X|Arin-Ashby,5000,-_-_0", "Other-One", "CHANNEL"), "older ones don't replace newer ones")
      for _, bad in ipairs({ "0:1:9:8_-_0", "0:1:8:8_9:301_0", "0:1:8:8_99:20_0", "0:1:8:8_1:5/2:5/3:5_0", "0:1:8:8_-_3", "|cffx_-_0", "", "-_-" }) do
        T.ok(not RG.CompBoardDetails(bad), "dropped: " .. bad)
      end
      T.ok(RG.CompBoardDetails("-_-_-"), "nothing learned, riding not known")
      a.sharing = false
      local sent = #N.sent
      a.B.announce("CHANNEL")
      T.eq(#N.sent, sent, "with sharing off no details go out")
      a.sharing = true; a.me.d = "0:1:8:8/0.5:1:4:8/1:1:0:6_9:300/3:265_2"
      T.ok(a.B.noteMine(), "one more piece is a change to share")
      -- this character's own, written from its completion
      local real = RG.__compBoardWrite(RG.Completion(), "MAGE")
      local r = RG.CompBoardDetails(real)
      T.ok(r and #r.tiers == 3, "a Mage's three tiers: " .. tostring(real))
      T.eq(RG.__compBoardWrite({ parts = { level = { skills = { { kind = "riding", rank = 75 } } },
        profs = { list = { { name = "Mining", main = true, learned = true, skill = 120 }, { name = "Tailoring", main = true, learned = false, skill = 0 }, { name = "Cooking", skill = 50, learned = true } } },
        gear = { sets = { { tier = "Tier 1", name = "Grovekeeper Eclipse", have = 2, total = 6 } } } } }, "DRUID"), "1:3:2:6_7:120_1", "a Druid's third Tier 1 set, one profession, Apprentice")
      -- the panel
      local B, now = RG.CompBoard, RG.CompBoardNow()
      B.onMessage("B|2|7|60|990|" .. (now - 5000), "Squid Zero", "CHANNEL")
      RG.UIState.cbPick = { everyone = "squid zero" }
      open(T, "chareveryone")
      T.ok(page(T):find("Not shared yet", 1, true), "a player whose version sends none: Not shared yet")
      B.onMessage("D|1|" .. D, "Squid Zero", "CHANNEL"); RG.RefreshUINow(); T.step(0.5)
      local txt = page(T)
      for _, w in ipairs({ "TIER SETS", "Magister's Regalia", "8 / 8", "3 / 8", "PROFESSIONS", "Tailoring", "300 / 300", "265 / 300", "RIDING", "Journeyman Riding" }) do
        T.ok(txt:find(w, 1, true), "the panel has " .. w)
      end
      noError(T, "the panel with details")
      RG.UIState.cbPick = nil
      if T.G.WaypathDB then T.G.WaypathDB.compBoard = nil end
    end,
  },
  {
    name = "compboard-roster",
    about = "a guildmate whose numbers only came passed on by others is on Guild once the guild's roster says they're in it (the user's saved board, 2026-12-06: Squid Zero and Needmore Beers on Everyone, not on Guild)",
    run = function(T)
      local N = network(T.RG.__newCompBoard)
      local u = N.copy("Plucky Recks", { c = "MAGE", l = 60, p = 478 }, "Dirty Socks")
      u.id = "#player-6796-006c952a"
      -- the user's board as saved: two heard on the guild's channel, two guildmates and others only passed on
      u.store.mine = { ["#player-6796-006c952a"] = { name = "Plucky Recks", c = "MAGE", l = 60, p = 478, s = T0 - 900, t = T0 - 100, g = "Dirty Socks" } }
      u.store.entries = {
        ["scott frost"] = { name = "Scott Frost", c = "PALADIN", l = 60, p = 565, s = T0 - 400, t = T0 - 100, near = T0 - 200, g = "Dirty Socks", v = 2 },
        ["hotdog nomustard"] = { name = "Hotdog Nomustard", c = "HUNTER", l = 35, p = 216, s = T0 - 2000, t = T0 - 1000, near = T0 - 9000, g = "Dirty Socks", v = 2 },
        ["squid zero"] = { name = "Squid Zero", c = "DRUID", l = 60, p = 532, s = T0 - 3000, t = T0 - 2600, v = 2 },
        ["judge reinhold"] = { name = "Judge Reinhold", c = "WARLOCK", l = 60, p = 612, s = T0 - 9000, t = T0 - 8000, v = 2 },
      }
      u.B.noteMine()
      T.eq(names(u.B.list("guild")), "Scott Frost,Plucky Recks,Hotdog Nomustard", "before the roster: only the two heard on the guild's channel")
      -- the roster comes in: Squid Zero and Needmore Beers are in the guild, Judge Reinhold isn't
      local list = { "Plucky Recks", "Scott Frost", "Hotdog Nomustard", "Squid Zero", "Needmore Beers", "Alt Nobody" }
      T.ok(u.B.setRoster(list, true), "the roster moves the Guild board")
      T.eq(names(u.B.list("guild")), "Scott Frost,Squid Zero,Plucky Recks,Hotdog Nomustard", "Squid Zero is on Guild now")
      T.ok(not names(u.B.list("guild")):find("Judge", 1, true), "and nobody outside the guild")
      -- Needmore Beers passed on after the roster was read: on Guild at once
      T.ok(u.B.onMessage("H|Needmore Beers,1,60,423," .. (T0 - 1500) .. ",5", "Lucidra Mookitty", "CHANNEL"), "Needmore Beers passed on")
      T.eq(names(u.B.list("guild")), "Scott Frost,Squid Zero,Plucky Recks,Needmore Beers,Hotdog Nomustard", "on Guild as soon as heard of")
      T.eq(#u.B.list("everyone"), 6, "Everyone is as it was, plus Needmore Beers")
      -- the roster read again without Hotdog Nomustard: left the guild
      T.ok(u.B.setRoster({ "Plucky Recks", "Scott Frost", "Squid Zero", "Needmore Beers" }, true), "a whole roster without one of them")
      T.ok(not names(u.B.list("guild")):find("Hotdog", 1, true), "who left is off Guild")
      -- a roster read only in part, or one whose names don't have you in them (another form): nobody is taken off
      T.ok(not u.B.setRoster({ "Plucky Recks", "Scott Frost" }, false), "half a roster takes nobody off")
      T.ok(names(u.B.list("guild")):find("Squid Zero", 1, true), "Squid Zero is still there")
      T.ok(not u.B.setRoster({ "Scott Frost-Somewhere" }, true), "a roster you're not in takes nobody off")
      T.ok(names(u.B.list("guild")):find("Needmore Beers", 1, true), "Needmore Beers is still there")
      -- names with a dash or without a surname are the same character
      local v = N.copy("Bel", { c = "PRIEST", l = 30, p = 200 }, "Dirty Socks")
      v.B.noteMine()
      T.ok(v.B.onMessage("B|2|7|50|300|" .. (T0 - 50), "Kel Vane", "CHANNEL"), "Kel Vane heard on the hidden channel")
      v.B.setRoster({ "Bel", "Kel-Vane" }, true)
      T.eq(names(v.B.list("guild")), "Kel Vane,Bel", "a roster's Kel-Vane is Kel Vane")
      -- another guild: its roster says nothing about this one
      v.guild = "Other Guild"
      T.eq(names(v.B.list("guild")), "Bel", "in another guild, Kel Vane isn't on its board")
    end,
  },
  {
    name = "compboard-alts",
    about = "your other characters are on your boards from their last login, marked as yours; on Guild only the ones in this guild",
    run = function(T)
      local N = network(T.RG.__newCompBoard)
      local a = N.copy("Arin-Ashby", { c = "MAGE", l = 60, p = 463 }, "Iron Lantern")
      a.B.noteMine()
      a.store.mine["alto-ashby"] = { name = "Alto-Ashby", c = "HUNTER", l = 42, p = 250, s = T0 - 900, t = T0 - 600, g = "Iron Lantern" }
      a.store.mine["bank-ashby"] = { name = "Bank-Ashby", c = "PRIEST", l = 5, p = 30, s = T0 - 900, t = T0 - 600 }
      local g, ev = a.B.list("guild"), a.B.list("everyone")
      T.eq(names(g), "Arin-Ashby,Alto-Ashby", "Guild: you and the alt in this guild")
      T.eq(names(ev), "Arin-Ashby,Alto-Ashby,Bank-Ashby", "Everyone: all your characters")
      T.ok(ev[1].me and ev[2].mine and not ev[2].me, "the one you're on is you, the others are yours")
      -- somebody passes on your alt: your own record stays
      T.ok(not a.B.onMessage("H|Alto-Ashby,3,42,999,1796400000,5", "Some-One", "CHANNEL"), "nobody else says what your alt's number is")
    end,
  },
  {
    name = "compboard-page",
    about = "Character > Guild and Everyone: a podium for the top three, a line a player, the gap on Everyone, and the panel for you and for another player",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG, G = T.RG, T.G
      local realGuild, realInfo = rawget(G, "IsInGuild"), rawget(G, "GetGuildInfo")
      open(T, "charguild")
      T.ok(page(T):find("Not in a guild", 1, true), "out of a guild, the Guild tab says so")
      noError(T, "the Guild tab out of a guild")
      rawset(G, "IsInGuild", function() return true end)
      rawset(G, "GetGuildInfo", function() return "Iron Lantern" end)
      local now = RG.CompBoardNow()
      local B = RG.CompBoard
      local CLS = { 1, 3, 4, 5, 6, 7, 8, 9 }
      -- two guildmates, and thirty others on the hidden channel, most of them ahead of you
      B.onMessage("B|2|5|60|740|" .. (now - 5000), "Bela-Vane", "GUILD")
      B.onMessage("B|2|8|60|520|" .. (now - 5000), "Morwen-Ashby", "GUILD")
      for i = 1, 30 do
        B.onMessage("B|2|" .. CLS[i % 8 + 1] .. "|60|" .. (990 - i * 10) .. "|" .. (now - 9000), "Player" .. string.char(64 + i) .. "-Test", "CHANNEL")
      end
      RG.RefreshUINow(); T.step(0.5)
      local txt = page(T)
      T.ok(txt:lower():find("iron lantern", 1, true), "the Guild tab names the guild")
      T.ok(txt:find("Bela", 1, true) and txt:find("Morwen", 1, true), "with the guildmates")
      T.ok(not txt:find("PlayerA", 1, true), "and nobody from outside it")
      T.ok(txt:find("1st", 1, true) and txt:find("2nd", 1, true) and txt:find("3rd", 1, true), "the top three stand on the podium")
      T.ok(txt:lower():find("next above you", 1, true), "your panel: the one just above you")
      noError(T, "the Guild tab")
      -- the game's guild roster comes in: PlayerB, heard only on the hidden channel, is a guildmate
      local realNum, realRoster = rawget(G, "GetNumGuildMembers"), rawget(G, "GetGuildRosterInfo")
      local roster = { "Bela-Vane", "Morwen-Ashby", "PlayerB-Test" }
      rawset(G, "GetNumGuildMembers", function() return #roster, #roster, #roster end)
      rawset(G, "GetGuildRosterInfo", function(i) return roster[i] end)
      T.W.fire("GUILD_ROSTER_UPDATE"); T.step(3)
      RG.RefreshUINow(); T.step(0.5)
      txt = page(T)
      T.ok(txt:find("PlayerB", 1, true), "a guildmate on the roster, heard only on the hidden channel, is on Guild")
      T.ok(not txt:find("PlayerC", 1, true), "and still nobody from outside the guild")
      rawset(G, "GetNumGuildMembers", realNum); rawset(G, "GetGuildRosterInfo", realRoster)
      open(T, "chareveryone")
      txt = page(T)
      T.ok(txt:find("PlayerA", 1, true), "Everyone has the players heard on the channel")
      T.ok(txt:find("more", 1, true), "and folds the middle of a long board into one line")
      T.ok(not txt:find("PlayerT", 1, true), "(whose players aren't drawn)")
      noError(T, "the Everyone tab")
      RG.UIState.cbAll = true; RG.RefreshUINow(); T.step(0.5)
      T.ok(page(T):find("PlayerT", 1, true), "a click on the gap shows them all")
      -- another player picked: the panel is theirs, with a button to whisper them
      local key
      for _, e in ipairs(B.list("everyone")) do if not e.me and not e.mine then key = e.key; break end end
      RG.UIState.cbPick = { everyone = key }; RG.RefreshUINow(); T.step(0.5)
      txt = page(T)
      T.ok(txt:find("Whisper", 1, true), "another player picked: a button to whisper them")
      T.ok(txt:lower():find("ahead of you", 1, true), "and how far ahead of you they are")
      noError(T, "the Everyone tab with a player picked")
      RG.UIState.cbPick, RG.UIState.cbAll = nil, nil
      rawset(G, "IsInGuild", realGuild); rawset(G, "GetGuildInfo", realInfo)
      if G.WaypathDB then G.WaypathDB.compBoard = nil end
    end,
  },
  {
    name = "compboard-when",
    about = "your completion is counted for the boards only after something that can move it (a quest handed in, a level, gear, back out of a dungeon), at most every two minutes; never on a clock, on a loot, in a fight or inside an instance (StutterAlert, 2026-12-06)",
    race = "Orc", class = "MAGE", level = 30,
    run = function(T)
      local RG, G, W = T.RG, T.G, T.W
      local real = RG.Completion
      local n = 0
      -- (a visit to the hidden channel, every 15 minutes by the clock on the wall, counts too when something has moved: left
      -- out, or this fails for a few minutes of every quarter of an hour)
      local visit = RG.CompBoardVisit
      RG.CompBoardVisit = function() end
      RG.Completion = function(...) n = n + 1; return real(...) end
      T.step(40)   -- (the count after login)
      n = 0
      T.step(300)
      T.eq(n, 0, "nothing happening: no count in five minutes (a visit to the hidden channel shares the last count)")
      for _ = 1, 20 do W.fire("LOOT_OPENED"); W.fire("BAG_UPDATE", 0); W.fire("BAG_UPDATE_DELAYED"); W.fire("LOOT_CLOSED"); T.step(5) end
      T.eq(n, 0, "looting for 100 seconds: no count")
      W.fire("QUEST_TURNED_IN", 1, 100, 0); T.step(5)
      T.eq(n, 0, "a quest handed in: not counted at once")
      T.step(30)
      T.eq(n, 1, "but some 20 seconds later, once")
      W.fire("QUEST_TURNED_IN", 2, 100, 0); W.fire("PLAYER_EQUIPMENT_CHANGED", 1, false); T.step(60)
      T.eq(n, 1, "more of them within two minutes of a count: they wait")
      T.step(90)
      T.eq(n, 2, "and are counted together after the two minutes")
      -- inside a dungeon: nothing, whatever happens; once back out, one count
      local realInst = rawget(G, "IsInInstance")
      rawset(G, "IsInInstance", function() return true, "party" end)
      W.fire("PLAYER_ENTERING_WORLD", false, false); T.step(5)
      for _ = 1, 5 do W.fire("QUEST_TURNED_IN", 3, 100, 0); W.fire("PLAYER_EQUIPMENT_CHANGED", 1, false); W.fire("GROUP_ROSTER_UPDATE"); T.step(60) end
      T.eq(n, 2, "inside an instance: no count in five minutes of quests, gear and a group")
      rawset(G, "IsInInstance", realInst)
      W.fire("PLAYER_ENTERING_WORLD", false, false); T.step(30)
      T.eq(n, 3, "back out: counted once")
      -- in a fight: waits for it to end
      T.step(150)
      W.combat = true; W.fire("PLAYER_REGEN_DISABLED"); W.fire("PLAYER_LEVEL_UP", 31); T.step(150)
      T.eq(n, 3, "a level in a fight: not counted while it lasts")
      W.combat = false; W.fire("PLAYER_REGEN_ENABLED"); T.step(30)
      T.eq(n, 4, "counted once it's over")
      RG.CompBoardVisit = visit
      RG.Completion = real
    end,
  },
  {
    name = "completion-warm",
    about = "the boards' count does its slow parts (every quest, every dungeon) a few milliseconds a frame: at once it was a 100 ms frame in the game (StutterAlert, 2026-12-07); the answer is the same as counted at once; a fight starting stops it",
    race = "Orc", class = "MAGE", level = 30,
    run = function(T)
      local RG, W = T.RG, T.W
      T.step(40)
      RG.CompletionForget()
      local got
      RG.CompletionWarm(function(whole) got = whole end)
      T.eq(got, nil, "not counted in one go")
      T.step(3)
      T.eq(got, true, "done a few frames later")
      local spread = RG.Completion()
      RG.CompletionForget()
      local once = RG.Completion()
      T.eq(spread.pct, once.pct, "the same whole as counted at once")
      for _, k in ipairs({ "quests", "dungeons" }) do
        local a, b = spread.parts[k], once.parts[k]
        T.ok(a and b and a.have == b.have and a.total == b.total, k .. ": the same " .. tostring(a and a.have) .. " / " .. tostring(a and a.total)
          .. " as at once (" .. tostring(b and b.have) .. " / " .. tostring(b and b.total) .. ")")
      end
      RG.CompletionForget()
      got = nil
      RG.CompletionWarm(function(whole) got = whole end, function() return not W.combat end)
      -- (on a fast run this second count, its slow reads done, is over in its first few milliseconds: nothing left to stop)
      local atOnce = got
      W.combat = true; W.fire("PLAYER_REGEN_DISABLED")
      T.step(3)
      if atOnce == nil then T.eq(got, false, "a fight starting stops it") end
      W.combat = false; W.fire("PLAYER_REGEN_ENABLED")
    end,
  },
}
