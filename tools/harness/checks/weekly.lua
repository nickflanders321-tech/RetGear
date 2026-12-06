-- Pix Xizzix's weekly quest (Weekly.lua, UIPages.lua P.weekly; the user's picks, 2026-12-06): at 60 the top of
-- Journey > Dungeons says what's left of the week and to pick it up; the game says which In Demand quest is up only in
-- Pix's window, so what's seen there is kept for every character and told to the guild (and a guild member's word is
-- taken); in the log, a card for each dungeon with the item and its count; ready, hand it in; handed in, done this week.
-- The tracker and Settings > Reminders say to pick it up until you have, with a switch.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function broke(T)
  local e = T.RG.db.errors and T.RG.db.errors[1]
  return page(T):find("This page hit an error", 1, true) and "page error" or (e and tostring(e.msg)) or nil
end
local LEFT = 2 * 86400 + 14 * 3600 + 120   -- (2d 14h left)

-- a level 60 character with nothing known about this week, in a guild; what goes out to the guild is in `sent`
local function setup(T)
  local W, RG = T.W, T.RG
  T.step(35)   -- (past the login's own look at the week)
  W.G.WaypathDB.pixWeek = nil
  RG.db.pixDone, RG.db.pixSeen, RG.db.pixWeekly = nil, nil, nil
  W.apis.C_DateAndTime.GetSecondsUntilWeeklyReset = function() return LEFT end
  rawset(W.G, "IsInGuild", function() return true end)
  local sent = {}
  W.apis.C_ChatInfo.SendAddonMessage = function(prefix, msg, channel)
    if prefix == "WPPX" then sent[#sent + 1] = prefix .. " " .. channel .. " " .. msg end
    return true
  end
  RG.Touch()
  return sent, (RG.PixWeekKey())
end
local function dungeons(T) T.RG.ShowTab("dungeons"); T.RG.RefreshUINow(); T.step(1) end
local function tracker(T) T.RG.RefreshTracker(); T.step(1) end
local function reminder(T)
  for _, r in ipairs(T.RG.Reminders()) do if clean(r[1]):find("Pix Xizzix", 1, true) then return clean(r[1]), r end end
end
-- a card on the page, by its key
local function card(T, key)
  for _, f in ipairs(T.W.frames()) do
    local c = rawget(f, "card")
    if type(c) == "table" and c.key == key and f:IsVisible() then return f, c end
  end
end
-- Pix's window, offering a quest (by id or only by title)
local function gossip(T, id, title)
  T.W.apis.C_GossipInfo.GetAvailableQuests = function() return { { questID = id, title = title } } end
  T.W.apis.C_GossipInfo.GetActiveQuests = function() return {} end
  T.W.fire("GOSSIP_SHOW"); T.step(4)
  T.W.apis.C_GossipInfo.GetAvailableQuests = function() return {} end
end

return {
  {
    name = "weekly-pick-up",
    about = "at 60 with nothing known: the Dungeons page's top says the time left and to pick it up from Pix; the tracker and the reminders say so too, and a click is the arrow to Pix",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      setup(T)
      dungeons(T)
      local p = page(T)
      T.ok(p:find("WEEKLY QUEST", 1, true) and p:find("2D 14H LEFT", 1, true), "a header with the time left: " .. p:sub(1, 160):gsub("\n", " | "))
      T.ok(p:find("Pick it up from Pix Xizzix", 1, true) and p:find("Booty Bay", 1, true), "a card to pick it up")
      T.ok(not p:find("WEEKLY:", 1, true) and not p:find("In Demand", 1, true), "it doesn't know which one yet")
      T.ok(not card(T, "pix1"), "no dungeon cards before the quest is known")
      T.ok(p:find("DUNGEONS", 1, true) and p:find("Blackrock Depths", 1, true), "the dungeons follow under their own header")
      local _, c = card(T, "pix")
      c.fn(); T.step(1)
      T.ok(T.near(T.arrow(), { 1434, 28.5, 75.9 }), "a click is the arrow to Pix Xizzix (" .. tostring(T.arrow() and T.arrow()[2]) .. ")")
      tracker(T)
      T.ok(T.trackerFind("Pick up this week's In Demand quest from Pix Xizzix"), "the tracker says to pick it up: " .. table.concat(T.tracker(), " | "))
      T.ok(T.trackerFind("2d 14h left"), "with the time left on its header")
      T.ok(reminder(T), "and Settings > Reminders' Now list")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "weekly-seen-at-pix",
    about = "Pix's window names this week's quest: kept for the week (every character), told to the guild once; the page shows its three dungeons with the item and the boss, a click opens the dungeon at that boss; a title alone is enough",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local sent, key = setup(T)
      gossip(T, 96088, "In Demand - Titan Relics")
      local k = T.W.G.WaypathDB.pixWeek
      T.eq(k and k.id, 96088, "this week's quest is kept, account-wide")
      T.eq(table.concat(sent, ", "), "WPPX GUILD W|" .. key .. "|96088", "and told to the guild once")
      dungeons(T)
      local p = page(T)
      T.ok(p:find("WEEKLY: IN DEMAND - TITAN RELICS", 1, true), "the header names it")
      T.ok(p:find("Pick it up from Pix Xizzix", 1, true), "the card says to pick it up")
      for _, w in ipairs({ "The Temple of Atal'Hakkar", "Ysera's Tear", "Shade of Eranikus", "Blackmaw Hold", "Mark of Xavius", "Varrox Bleakhoof",
        "The Shaper's Terrace", "Freya's Sigil", "Nanaya" }) do
        T.ok(p:find(w, 1, true), "the page shows " .. w)
      end
      local _, c = card(T, "pix2")
      c.fn(); T.step(1)
      local dp = T.RG.UIState.dp
      T.eq(dp and dp.name, "Blackmaw Hold", "a dungeon's card opens that dungeon")
      T.eq(dp and dp.tab, "bosses", "at its bosses")
      tracker(T)
      T.ok(T.trackerFind("Pick up In Demand %- Titan Relics from Pix Xizzix"), "the tracker names it: " .. table.concat(T.tracker(), " | "))
      gossip(T, 96088, "In Demand - Titan Relics")
      T.eq(#sent, 1, "seen again: nothing more to the guild")
      -- (a window that gives titles only: the quest greeting, or a client without ids)
      T.W.G.WaypathDB.pixWeek = nil
      gossip(T, nil, "In Demand - Plague Records")
      T.eq(T.W.G.WaypathDB.pixWeek and T.W.G.WaypathDB.pixWeek.id, 96087, "by its title")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "weekly-from-the-guild",
    about = "a guild member's word names the quest (said by whom in the card's tooltip); another week's, an unknown quest or junk is ignored; what you saw beats what you heard; asked, one answer goes out",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local sent, key = setup(T)
      local msg = T.RG.__pixMessage
      msg("W|" .. (key - 168) .. "|96087", "Old Week")
      msg("W|" .. key .. "|12345", "Wrong Quest")
      msg("nonsense", "Somebody")
      T.eq(T.W.G.WaypathDB.pixWeek and T.W.G.WaypathDB.pixWeek.id, nil, "another week, an unknown quest or junk: nothing learned")
      msg("W|" .. key .. "|96087", "Sandman-Skullkraken")
      T.eq(T.W.G.WaypathDB.pixWeek and T.W.G.WaypathDB.pixWeek.id, 96087, "a guild member's word is taken")
      dungeons(T)
      local p = page(T)
      T.ok(p:find("IN DEMAND - PLAGUE RECORDS", 1, true) and p:find("Headmaster's Records", 1, true) and p:find("Stratholme Living", 1, true), "the page shows it")
      local _, c = card(T, "pix")
      T.ok(c and clean(c.tip):find("heard from Sandman", 1, true), "its tooltip says who said so: " .. clean(c and c.tip or ""):gsub("\n", " | "))
      T.eq(#sent, 0, "heard, not seen: not passed on")
      msg("Q|" .. key, "Asker One"); msg("Q|" .. key, "Asker Two")
      T.step(8)
      T.eq(table.concat(sent, ", "), "WPPX GUILD W|" .. key .. "|96087", "asked twice, one answer")
      msg("Q|" .. key, "Asker Three"); msg("W|" .. key .. "|96087", "Quick Answer")
      T.step(8)
      T.eq(#sent, 1, "someone else answered first: quiet")
      gossip(T, 96088, "In Demand - Titan Relics")
      T.eq(T.W.G.WaypathDB.pixWeek.id, 96088, "seen at Pix beats what was heard")
      msg("W|" .. key .. "|96087", "Wrong Again")
      T.eq(T.W.G.WaypathDB.pixWeek.id, 96088, "and a guild member can't change it back")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "weekly-in-log-to-done",
    about = "picked up: no reminder; a card a dungeon with the item's count; all three: hand it in; handed in: done this week, for the rest of the week",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      setup(T)
      local ok, why = T.accept(96088)
      T.ok(ok, "picked up (" .. tostring(why) .. ")")
      T.eq(T.W.G.WaypathDB.pixWeek and T.W.G.WaypathDB.pixWeek.id, 96088, "the log tells which quest it is")
      tracker(T)
      T.ok(not T.trackerFind("Pix Xizzix"), "no reminder once it's in your log")
      T.ok(not reminder(T), "nor in Settings > Reminders")
      dungeons(T)
      local p = page(T)
      T.ok(not p:find("Pick it up", 1, true), "no pick-up card")
      -- (the game asks one of each; the simulated world's count can be another when it has no facts for the quest)
      local e
      for _, x in ipairs(T.Wd.state.log) do if x.id == 96088 then e = x end end
      local need = e.objs[1].need
      local _, c1 = card(T, "pix1")
      T.ok(c1 and clean(c1.tag) == "0/" .. need, "a dungeon's card counts its item: " .. tostring(c1 and clean(c1.tag)))
      -- the first item
      e.objs[1].have = need
      T.W.fire("QUEST_LOG_UPDATE"); dungeons(T)
      _, c1 = card(T, "pix1")
      local _, c2 = card(T, "pix2")
      T.ok(c1 and clean(c1.tag):match("^%s*(.-)$") == need .. "/" .. need and c1.dim, "a found item: all of it, its card steps back (" .. tostring(c1 and clean(c1.tag)) .. ")")
      T.ok(c2 and clean(c2.tag) == "0/" .. e.objs[2].need and not c2.dim, "the others still at 0")
      for _, o in ipairs(e.objs) do o.have = o.need end
      T.W.fire("QUEST_LOG_UPDATE"); dungeons(T)
      T.ok(page(T):find("Hand it in to Pix Xizzix", 1, true), "all three: hand it in")
      local hok = T.handIn(96088)
      T.ok(hok, "handed in")
      T.eq(T.RG.db.pixDone and T.RG.db.pixDone.id, 96088, "kept as done this week")
      dungeons(T)
      p = page(T)
      T.ok(p:find("Done this week", 1, true), "done this week: " .. p:sub(1, 200):gsub("\n", " | "))
      T.ok(not card(T, "pix1"), "no dungeon cards once it's done")
      tracker(T)
      T.ok(not T.trackerFind("Pix Xizzix"), "the tracker leaves it")
      T.ok(not reminder(T), "and so do the reminders")
      -- a new week: Pix has another one
      T.W.apis.C_DateAndTime.GetSecondsUntilWeeklyReset = function() return LEFT - 3 * 86400 end
      T.Wd.state.done[96088] = nil
      T.RG.Touch()
      dungeons(T)
      T.ok(page(T):find("Pick it up from Pix Xizzix", 1, true), "after the reset: pick up the new one")
      tracker(T)
      T.ok(T.trackerFind("Pick up this week's In Demand quest"), "and the tracker says so again")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "weekly-switch-and-level",
    about = "the switch in Settings > Reminders turns the tracker line and the reminder off, not the page; under 60 nothing shows",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      setup(T)
      T.RG.db.pixWeekly = false; T.RG.Touch()
      tracker(T)
      T.ok(not T.trackerFind("Pix Xizzix"), "switched off: no tracker line")
      T.ok(not reminder(T), "no reminder")
      dungeons(T)
      T.ok(page(T):find("Pick it up from Pix Xizzix", 1, true), "the Dungeons page still shows it")
      T.RG.db.pixWeekly = nil
      local was = T.W.G.UnitLevel
      T.W.G.UnitLevel = function() return 59 end
      T.RG.Touch(); tracker(T); dungeons(T)
      T.ok(not page(T):find("WEEKLY QUEST", 1, true), "at 59: no weekly section")
      T.ok(not T.trackerFind("Pix Xizzix"), "nor a tracker line")
      T.W.G.UnitLevel = was
      T.eq(broke(T), nil, "no error")
    end,
  },
}
