-- The Ordered Guide's plan, shown (PlanView.lua; the user's picks of 2026-12-21: the tracker's T-A to T-D, Journey >
-- Quests' J-B). An Undead Priest at 22 on the Barrens stop the plan came to at 20, Ruins of Lordaeron next: the tracker
-- has a box for the next dungeon (with an x that
-- hides it), offers a catch up, and a step's right-click has the skips; Journey > Quests has the ruler and the plan in
-- its panel.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
-- the Barrens stop the plan comes to at 20, the character on it
local function onBarrens(T)
  local RG = T.RG
  T.step(35)
  RG.SetRouteMode("guide", true)
  RG.ListState()
  local at
  for i = 1, #(RG.ZONE_LIST or {}) do
    if RG.ZONE_LIST[i] == "The Barrens" and (RG.ZONE_LIST.level[i] or 0) >= 18 then at = i break end
  end
  if not T.ok(at, "an Undead's list comes to the Barrens around 20") then return nil end
  RG.db.listAt, RG.db.listOff, RG.db.listHold = at, nil, nil
  RG.TryChanged()
  T.go({ 1413, 51.9, 30.3 })   -- (the Crossroads)
  RG.MarkObjectiveDirty(); RG.Objective(true); RG.RefreshTracker(); T.step(3)
  return at
end
-- the tracker's line (a frame) whose text matches
local function line(T, pat)
  for _, f in ipairs(T.W.frames()) do
    local t = rawget(f, "text")
    if f:IsVisible() and rawget(f, "secF") and t and t.GetText and clean(t:GetText()):find(pat) then return f end
  end
end

return {
  {
    name = "plan-on-the-tracker",
    about = "an Undead Priest at 22 on the Barrens stop the plan came to at 20: the tracker has the next dungeon in a box an x hides, the catch-up offer (Catch up leaves out what isn't needed later and Undo brings it back), Skip the rest of the stop and its Undo, and a step's right-click menu",
    race = "Scourge", class = "PRIEST", level = 22,
    run = function(T)
      local RG = T.RG
      local at = onBarrens(T)
      if not at then return end
      local w = RG.PlanWhere()
      if not T.ok(w, "the plan's place is known") then return end
      T.eq(w.zone, "The Barrens", "on the Barrens")
      T.eq(w.you, 22, "you're 22")
      local F = T.G.WaypathTracker.planF
      T.ok(F and F:IsVisible() and F.dun:IsVisible(), "the plan strip is over the step card")
      T.ok(not rawget(F, "where"), "with no where-you-are box (the user: the tracker got too tall, 2026-12-21)")
      T.ok(T.G.WaypathTracker.ctx:IsVisible() and T.trackerFind("^The Barrens  ·  stop " .. at .. " of "), "under the line under the header, which names the stop")
      -- the next dungeon
      local m = RG.PlanMilestones(1)[1]
      T.eq(m and m.name, "Ruins of Lordaeron", "the next dungeon on the plan is Ruins of Lordaeron")
      local card = F and F.dun
      T.ok(card and card:IsVisible() and card.title:GetText() == "Ruins of Lordaeron", "the strip has its card")
      local xb = card and card.x
      T.ok(xb and xb:IsVisible(), "with an x")
      if xb then xb:GetScript("OnClick")(xb, "LeftButton"); T.step(1) end
      T.eq(RG.db.planBoxOff, true, "the x hides it")
      T.ok(not card:IsVisible(), "and it's gone from the tracker")
      RG.db.planBoxOff = nil; RG.RefreshTracker(); T.step(1)
      -- the catch-up offer, 2 levels past the plan
      local sp = RG.CatchUpSplit()
      T.ok(sp and #sp.drop + #sp.keep > 0, "the stop's quests split into what goes and what stays (" .. (sp and (#sp.drop .. " go, " .. #sp.keep .. " stay") or "none") .. ")")
      for _, k in ipairs(sp and sp.keep or {}) do
        if k.dungeon then T.ok(RG.WeaveVisit(k.dungeon), "a quest of a dungeon on the plan stays: " .. tostring(k.title) .. " (" .. tostring(k.dungeon) .. ")") break end
      end
      if w.you - (w.plan or w.you) >= 2 and sp and #sp.drop > 0 then
        T.ok(T.trackerFind("levels? past The Barrens"), "the tracker offers a catch up")
        local go = F.offer.go
        T.ok(go:IsVisible() and go.t:GetText() == "Catch up", "with a Catch up button")
        go:GetScript("OnClick")(go, "LeftButton"); T.step(2)
        local dropped = RG.db.caughtUp or {}
        T.ok(next(dropped) ~= nil, "a catch up leaves quests out")
        local back = false
        for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
          for _, it in ipairs(st.items) do if it.id and dropped[it.id] and it.act ~= "turnin" then back = it.title end end
        end
        T.ok(not back, "none of them is planned any more" .. (back and (" (" .. tostring(back) .. ")") or ""))
        T.ok(T.trackerFind("^Caught up: %d+ dropped, %d+ kept$") and F.done.undo:IsVisible(), "the tracker says so, with its Undo")
        -- (for a minute: the user, "does this banner never go away?", 2026-12-21)
        local t0 = RG.db.planUndo.t
        RG.db.planUndo.t = t0 - 61; RG.RefreshTracker(); T.step(1)
        T.ok(not F.done:IsVisible(), "a minute on, the line has gone")
        T.ok(RG.PlanUndoable(), "and /wp undo still undoes it")
        RG.db.planUndo.t = t0; RG.RefreshTracker(); T.step(1)
        T.ok(not T.trackerFind("levels? past The Barrens"), "and the offer is gone")
        T.slash("/wp undo")
        T.eq(RG.db.caughtUp, nil, "/wp undo brings them back")
        T.eq(RG.db.listAt, at, "on the same stop")
        RG.CatchUpNo(); T.step(1)
        T.ok(not T.trackerFind("levels? past The Barrens"), "the offer's x: not for this stop")
      end
      -- Skip the rest of the stop
      RG.SkipRestOfStop(); T.step(2)
      T.ok((RG.db.listAt or 0) > at, "Skip the rest: the list moves on (" .. tostring(RG.db.listAt) .. ")")
      T.ok(T.trackerFind("Skipped the rest of The Barrens"), "the tracker says so")
      RG.PlanUndo(); T.step(2)
      T.eq(RG.db.listAt, at, "Undo: back on the Barrens")
      -- a step's right-click menu
      local row
      for _, f in ipairs(T.W.frames()) do
        if f:IsVisible() and rawget(f, "_step") and f.onRightClick then row = f break end
      end
      if T.ok(row, "a step row to right-click") then
        row.onRightClick(); T.step(0.5)
        local menu = table.concat(T.W.visibleTexts(T.G.WaypathMenu), "\n")
        T.ok(menu:find("Skip this step", 1, true) and menu:find("for an hour", 1, true), "the menu skips the step")
        T.ok(menu:find("Skip the rest of The Barrens", 1, true), "or the rest of the stop")
        T.G.WaypathMenu:Hide()
      end
    end,
  },
  {
    name = "plan-dungeon-card-when",
    about = "the next dungeon's card on the tracker: at 12 Ruins of Lordaeron (level 18) is only a line under Coming up; the card comes once one of its quests is in the log, or 2 levels before it",
    race = "Scourge", class = "ROGUE", level = 12,
    run = function(T)
      local RG = T.RG
      T.step(35)
      RG.SetRouteMode("guide", true); RG.RefreshTracker(); T.step(3)
      local m = RG.PlanMilestones(1)[1]
      if not T.eq(m and m.name, "Ruins of Lordaeron", "the next dungeon is Ruins of Lordaeron") then return end
      local function card() local F = T.G.WaypathTracker.planF; return (F and F:IsVisible() and F.dun:IsVisible()) and true or false end
      T.eq(m.st.have, 0, "none of its quests in the log")
      T.eq(card(), false, "no card at 12")
      T.ok(line(T, "^Ruins of Lordaeron"), "it's a line under Coming up")
      T.setLevel(15); RG.RefreshTracker(); T.step(2)
      T.eq(card(), false, "no card at 15")
      m = RG.PlanMilestones(1)[1]
      local p = m and m.picks[1]
      if T.ok(p, "a quest of it to pick up") then
        T.accept(p.id); RG.RefreshTracker(); T.step(2)
        m = RG.PlanMilestones(1)[1]
        T.ok(m and m.st.have > 0, "one of its quests is in the log")
        T.eq(card(), true, "with it, the card is there at 15")
      end
    end,
  },
  {
    name = "plan-dungeon-card-level",
    about = "2 levels before the next dungeon, none of its quests in the log: the card is on the tracker",
    race = "Scourge", class = "ROGUE", level = 16,
    run = function(T)
      local RG = T.RG
      T.step(35)
      RG.SetRouteMode("guide", true); RG.RefreshTracker(); T.step(3)
      local m = RG.PlanMilestones(1)[1]
      if not T.eq(m and m.at, 18, "the next dungeon is at 18") then return end
      T.eq(m.st.have, 0, "none of its quests in the log")
      local F = T.G.WaypathTracker.planF
      T.ok(F and F:IsVisible() and F.dun:IsVisible(), "the card is there at 16")
    end,
  },
  {
    name = "plan-ruler-page",
    about = "Journey > Quests on the planned order: a ruler of ten levels with the stops as blocks, the Barrens the stop it's on; the panel shows the plan (the next dungeons, Catch up, Skip the rest) until a step is picked; a click on a later stop lists its steps",
    race = "Scourge", class = "PRIEST", level = 22,
    run = function(T)
      local RG = T.RG
      local at = onBarrens(T)
      if not at then return end
      RG.ShowTab("route"); T.step(2)
      local ruler
      for _, f in ipairs(T.W.frames()) do
        local c = rawget(f, "ctl") and rawget(f.ctl, "qruler")
        if f:IsVisible() and c then ruler = c break end
      end
      if not T.ok(ruler, "the ruler is on the page") then return end
      local names, later = {}, nil
      for _, b in ipairs(ruler.btnP or {}) do
        if b:IsVisible() and b.t then
          local t = clean(b.t:GetText())
          names[#names + 1] = t
          if not later and t ~= "The Barrens" and t ~= "<" and t ~= ">" and b.tip and b.tip:find("Coming up", 1, true) then later = b end
        end
      end
      local all = table.concat(names, ", ")
      T.ok(all:find("The Barrens", 1, true), "with the Barrens on it (" .. all .. ")")
      local show = clean(table.concat(T.W.visibleTexts(T.G.WaypathFrame), "\n")):lower()
      T.ok(show:find("next dungeons", 1, true) and show:find("wailing caverns", 1, true), "the panel shows the next dungeons")
      T.ok(show:find("skip the rest of the barrens", 1, true) and show:find("catch up", 1, true), "and the plan's buttons")
      if T.ok(later, "a later stop to click") then
        local z = clean(later.t:GetText())
        later.fn(); T.step(1)
        local page = table.concat(T.W.visibleTexts(T.G.WaypathFrame), "\n")
        T.ok(page:find("Back to the stop the guide is on", 1, true), "a click on " .. z .. " lists its steps, with the way back")
      end
    end,
  },
}
