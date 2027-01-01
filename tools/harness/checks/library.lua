-- The tracker's Misc mode (Library.lua): the library books by trip, with the hand-ins and the four rewards, and the quest
-- lines of Journey > Misc. The user's pick of 2027-01-01: by trip, five books a side left out.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function broke(T) local e = T.RG.db.errors and T.RG.db.errors[1]; return e and tostring(e.msg) or nil end
local function row(T, text)
  for _, b in pairs(T.G.WaypathTracker.rowList or {}) do
    if b:IsShown() and b.text and clean(b.text:GetText()):find(text, 1, true) then return b end
  end
end
local function click(T, b) local fn = b and b:GetScript("OnClick"); if fn then fn(b, "LeftButton") end; T.step(1) end
local function inDB(T, q) return T.RG.QDATA[q] end

-- the whole hunt as the card says it: the book where the arrow points picked up, the hand-ins handed in, the rewards taken
local function hunt(T, max)
  local RG, Wd = T.RG, T.Wd
  local lib = RG.LIBRARY
  local log, hands = {}, 0
  for _ = 1, max or 120 do
    local p = RG.LibraryPlan()
    if p.finished then break end
    local o = RG.Objective(true)
    local wp = o and o.wp
    if not (o and o.kind == "misc" and wp) then log[#log + 1] = "nowhere to go at " .. p.total .. " books: " .. tostring(o and o.text) break end
    if p.due then
      hands = hands + 1
      T.go(wp); p = RG.LibraryPlan()
      if p.toLibrarian + p.toMage > 0 then
        for q, st in pairs(p.state) do if st == "bags" then Wd.state.done[q] = true; T.Inv.remove(lib.books[q][1], 1) end end
      elseif p.ready then Wd.state.done[lib.parts[p.part].quest] = true
      else log[#log + 1] = "a hand-in with nothing to hand in" break end
      T.W.fire("QUEST_LOG_UPDATE")
    else
      local b = lib.books[p.cur]
      if not (wp[1] == b[3] and wp[2] == b[4]) then log[#log + 1] = "the arrow isn't at book " .. p.cur break end
      T.go(wp); T.Inv.add(b[1], 1)
    end
    T.W.fire("BAG_UPDATE_DELAYED"); T.step(1)
  end
  return log, hands
end

local function whole(T, city)
  local RG = T.RG
  RG.SetMiscLine("books"); T.step(1)
  T.eq(RG.TrackerView(), "misc", "the tracker is on Misc")
  local log, hands = hunt(T)
  T.eq(table.concat(log, "; "), "", "every step has its place")
  local p = RG.LibraryPlan()
  T.ok(p.finished, "all four rewards taken (" .. p.total .. " books, " .. p.handed .. " handed in)")
  T.eq(p.handed, 35, "with 35 books")
  T.ok(hands >= 2, "handed in on the way")
  for _, q in ipairs(p.side.out) do T.ok(not p.state[q], "without book " .. q) end
  T.ok(T.trackerFind("All four rewards are yours"), "the card says it's done")
  T.eq(p.side.city, city, "in " .. city)
  T.eq(broke(T), nil, "no error")
end

return {
  {
    name = "library-data",
    about = "every library book is in exactly one place of each side's plan, 35 in the trips and 5 left out, its item is its quest's, and its spot is the quest data's within 5 points (or says the other one too); none is a Children's Week quest or offered by the guides",
    race = "Human", class = "MAGE", level = 60,
    run = function(T)
      local lib = T.RG.LIBRARY
      local n = 0
      for q, b in pairs(lib.books) do
        n = n + 1
        local d = inDB(T, q)
        if T.ok(d, "book quest " .. q .. " is in the data") then
          T.ok(d.lib and not d.ho, q .. " is a library quest, no event's")
          T.ok(d.bi and d.bi[1][1] == b[1], q .. "'s book is item " .. b[1])
          local near
          for _, s in ipairs(d.o and d.o[1] and d.o[1][4] or {}) do
            if s[1] == b[3] then
              for _, xy in ipairs({ { b[4], b[5] }, b.alt }) do if math.abs(s[2] - xy[1]) < 0.6 and math.abs(s[3] - xy[2]) < 0.6 then near = true end end
            end
          end
          T.ok(near, q .. "'s spot is the data's")
          local _, never = T.RG.QuestHeld(q, d)
          T.ok(T.RG.QuestHeld(q, d) and not never, q .. " isn't offered by the guide")
        end
      end
      T.eq(n, 40, "40 books")
      for name, S in pairs(lib.sides) do
        local seen, k = {}, 0
        for t = 1, #S do for i = 2, #S[t] do k = k + 1; T.ok(lib.books[S[t][i]] and not seen[S[t][i]], name .. ": " .. tostring(S[t][i]) .. " once"); seen[S[t][i]] = true end end
        T.eq(k, 35, name .. ": 35 in the trips")
        for _, q in ipairs(S.out) do T.ok(lib.books[q] and not seen[q], name .. ": " .. q .. " left out"); seen[q] = true end
        T.eq(#S.out, 5, name .. ": five left out")
      end
    end,
  },
  { name = "library-whole-horde", about = "a level 60 Orc does the whole hunt as the card says it: 35 books, handed in at Undercity on the way and at the end, the four rewards",
    race = "Orc", class = "MAGE", level = 60, run = function(T) whole(T, "Undercity") end },
  { name = "library-whole-alliance", about = "a level 60 Human the same, at Stormwind",
    race = "Human", class = "WARRIOR", level = 60, run = function(T) whole(T, "Stormwind") end },
  {
    name = "library-tracker",
    about = "the list: the trip's books, what's coming up with its hand-ins, the five left out folded; a click on a book gets that one, Skip puts it at the end and /wp undo brings it back; a book found moves the card on; the rewards' box hides in another mode",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.SetMiscLine("books"); T.step(2)
      for _, s in ipairs({ "Going for: Library Books", "0/35", "Near Undercity", "0 of 3", "The Plaguelands", "Hand in at Undercity", "parts 1 and 2", "parts 3 and 4", "Longest rides for the Horde", "0 of 35 books", "Rewards", "10 more for part 1" }) do
        T.ok(T.trackerFind(s), "the tracker says " .. s)
      end
      local p = RG.LibraryPlan()
      T.eq(p.cur, 79095, "the first book of the first trip")
      T.ok(T.trackerFind("Click the Apothecary Society Primer"), "the card says what to click")
      T.ok(T.near(T.arrow(), { 1420, 59.4, 52.3 }), "and the arrow is there")
      click(T, row(T, "Ataeric"))
      T.eq(RG.LibraryPlan().cur, 79096, "a click: that one")
      T.ok(T.near(T.arrow(), { 1421, 43.4, 41.2 }), "with the arrow")
      RG.SkipCurrentStep(); T.step(1)
      T.eq(RG.LibraryPlan().cur, 79095, "skipped: back to the first")
      T.ok(RG.UndoableSkip(), "Unskip has it")
      T.slash("/wp undo")
      T.eq(RG.LibraryPlan().cur, 79096, "/wp undo brings it back")
      T.give(210177); T.W.fire("BAG_UPDATE_DELAYED"); T.step(1)
      T.eq(RG.LibraryPlan().cur, 79095, "found: on to the next")
      T.ok(T.trackerFind("in your bags"), "its line says it's in your bags")
      click(T, row(T, "Longest rides"))
      T.ok(T.trackerFind("Goaz Scrolls"), "the left-out ones open with a click")
      T.go({ 1458, 73.0, 33.0 }); T.step(1)
      T.ok(RG.LibraryPlan().due, "in Undercity with a book: hand it in")
      T.ok(T.trackerFind("Hand in 1 to Owen Thadd"), "the card says so")
      RG.SetTrackerView("log"); T.step(1)
      T.ok(not T.trackerFind("Rewards"), "the rewards are gone in another mode")
      T.ok(T.trackerFind("Goaz Scrolls") == nil, "and the books")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "library-level",
    about = "a level 15 character: part 1 is given at 10 books, part 2 waits for level 20 and nothing is asked for before that, and with 35 books no more are looked for",
    race = "Orc", class = "MAGE", level = 15,
    run = function(T)
      local RG = T.RG
      local lib = RG.LIBRARY
      for t = 1, #lib.sides.Horde do for i = 2, #lib.sides.Horde[t] do T.Wd.state.done[lib.sides.Horde[t][i]] = true end end
      T.Wd.state.done[78150] = true
      T.W.fire("QUEST_LOG_UPDATE"); RG.SetMiscLine("books"); T.step(1)
      T.ok(T.trackerFind("Part 2 opens at level 20"), "part 2 waits for its level")
      T.eq(#RG.LibraryPlan().left, 0, "no book left to find")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "misc-mode-lines",
    about = "the Misc mode on each quest line: the header, the card and the arrow on its next quest, its quests in the list; finished, the card says so; the menu lists all six",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      for _, m in ipairs(RG.MISC) do
        RG.SetMiscLine(m.id); T.step(1)
        local pl = RG.MiscPlan(m.id)
        T.ok(T.trackerFind("Going for: " .. m.name), m.name .. " in the header")
        local o = RG.Objective(true)
        T.ok(o and o.kind == "misc" and o.id == pl.next.live, m.name .. ": the card is on its next quest (" .. tostring(o and o.text) .. ")")
        T.ok(row(T, pl.next.name), m.name .. ": in the list")
        if o and o.wp then T.ok(T.near(T.arrow(), o.wp), m.name .. ": the arrow on it") end
      end
      RG.TrackerMiscMenu(T.G.WaypathTracker); T.step(0.5)
      local menu = clean(table.concat(T.W.visibleTexts(T.G.WaypathMenu), "\n"))
      for _, s in ipairs({ "Library Books", "Sleeping Bag", "Explorer's Knapsack", "Thawpelt Sack", "Demon Hide Sack", "Red Bag" }) do T.ok(menu:find(s, 1, true), "the menu has " .. s) end
      T.G.WaypathMenu:Hide()
      for _, st in ipairs(RG.MiscPlan("redbag").stages) do for _, s in ipairs(st.steps) do T.Wd.state.done[s.id] = true end end
      RG.SetMiscLine("redbag"); T.W.fire("QUEST_LOG_UPDATE"); T.step(1)
      T.ok(T.trackerFind("You've finished this line"), "a finished line says so")
      RG.ShowTab("misc"); T.step(1)
      T.ok(clean(table.concat(T.W.visibleTexts(T.G.WaypathFrame), "\n")):find("Library Books", 1, true), "Journey > Misc has the books too")
      T.eq(broke(T), nil, "no error")
    end,
  },
}
