-- The settings page (UI.lua): categories in a list at the left, switches, choices, swatches, sliders, actions and the route style cards;
-- and the tracker's route block at the top.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
-- a visible button whose label (field `field`) reads `text`
local function button(T, field, text)
  for _, f in ipairs(T.W.frames()) do
    local fs = rawget(f, field)
    if fs and type(fs) == "table" and fs.GetText and f.IsVisible and f:IsVisible() and clean(fs:GetText()) == text then return f end
  end
end
local function click(f) local fn = f:GetScript("OnClick"); if fn then fn(f, "LeftButton") end end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function openSettings(T, cat)
  T.RG.ShowTab("settings"); T.step(1)
  if cat then
    local b = button(T, "t", cat)
    T.ok(b, "the category " .. cat .. " is in the list")
    if b then click(b); T.step(1) end
  end
end

return {
  {
    name = "settings-every-category",
    about = "every settings category opens and shows its settings; every option is on some page",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      openSettings(T)
      local seen = {}
      for _, c in ipairs(T.RG.SETTING_CATS) do
        local b = button(T, "t", c[2])
        T.ok(b, "category " .. c[2] .. " is listed")
        if b then
          click(b); T.step(1)
          local txt = page(T)
          T.ok(not txt:find("This page hit an error", 1, true), c[2] .. " draws without an error")
          T.ok(#txt > 40, c[2] .. " shows something")
          for _, k in ipairs(c[3]) do seen[k] = true end
        end
      end
      T.ok(page(T):find("Run setup again", 1, true), "This character has the actions")
      -- the search looks through every category
      local fr = T.W.G.WaypathFrame
      openSettings(T, "Look")
      fr.search:SetText("fishing hud"); T.RG.UIState.search = "fishing hud"; T.RG.RefreshUINow(); T.step(1)
      T.ok(page(T):find("Fishing HUD", 1, true), "searching \"fishing hud\" finds it from another category")
      fr.search:SetText(""); T.RG.UIState.search = ""; T.RG.RefreshUINow(); T.step(1)
    end,
  },
  {
    name = "settings-controls",
    about = "a switch turns its option off, a choice and a swatch are picked by clicking them, a slider sets its value",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      local RG = T.RG
      -- accent: click a swatch, it's that colour (no cycling)
      openSettings(T, "Look")
      local mint = button(T, "t", "Mint")
      T.ok(mint, "there's a Mint swatch")
      if mint then click(mint); T.step(1) end
      T.eq(RG.db.accent, "mint", "clicking Mint picks Mint")
      local rose = button(T, "t", "Rose")
      if rose then click(rose); T.step(1) end
      T.eq(RG.db.accent, "rose", "clicking Rose picks Rose")
      -- the tracker size slider
      local sl
      for _, f in ipairs(T.W.frames()) do local sp = rawget(f, "spec"); if sp and sp.name == "Tracker size" and f:IsVisible() then sl = f end end
      T.ok(sl, "there's a Tracker size slider")
      if sl then
        sl:SetValue(120); local fn = sl:GetScript("OnValueChanged"); if fn then fn(sl, 120, true) end; T.step(1)
        T.ok(math.abs((RG.db.trackerScale or 1) - 1.2) < 0.001, "the slider sets the tracker to 120% (" .. tostring(RG.db.trackerScale) .. ")")
      end
      -- a segmented choice
      openSettings(T, "Tracker")
      local fold = button(T, "t", "Fold up")
      local fade = button(T, "t", "Fade")
      T.ok(fade and fold, "In a fight offers Fade and Fold up")
      if fade then click(fade); T.step(1) end
      T.ok(RG.Opt("trackerFade") and not RG.Opt("trackerCombatFold"), "picking Fade fades, and doesn't fold")
      local every = button(T, "t", "Everything")
      if every then click(every); T.step(1) end
      T.ok(not RG.Opt("compactTracker"), "picking Everything turns the short tracker off")
      -- a switch: Lock in place
      local row
      for _, f in ipairs(T.W.frames()) do local t = rawget(f, "title"); if t and f:IsVisible() and rawget(f, "onClick") and clean(t:GetText()) == "Lock in place" then row = f end end
      T.ok(row, "there's a Lock in place switch")
      local before = RG.Opt("trackerLocked")
      if row then row.onClick(row); T.step(1) end
      T.ok(RG.Opt("trackerLocked") ~= before, "clicking it flips it")
      -- what to follow: three cards
      RG.db.routeGuide = true
      openSettings(T, "Tracker")
      T.ok(page(T):find("Zone Quests", 1, true) and page(T):find("My Quest Log", 1, true), "the three things to follow are explained")
      local zq = button(T, "t", "Zone Quests")
      if zq then click(zq); T.step(1) end
      T.eq(RG.RouteMode(), "zone", "clicking Zone Quests picks it")
      local guide = button(T, "t", "Ordered Guide")
      if guide then click(guide); T.step(1) end
      T.eq(RG.RouteMode(), "guide", "clicking Ordered Guide picks it")
      T.ok(page(T):find("Smart zone order", 1, true), "with the smart zone order beside it")
      T.ok(not button(T, "t", "Leave out"), "and no switch for dungeon quests (the guide recommends dungeons instead)")
    end,
  },
  {
    name = "settings-merged-controls",
    about = "one control stands for the switches that were one decision: quest objectives, level-up, tooltip scores, ore and herb alerts; actions sit with their settings",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      local RG = T.RG
      local function pick(cat, label) openSettings(T, cat); local b = button(T, "t", label); T.ok(b, cat .. " offers " .. label); if b then click(b); T.step(1) end end
      pick("Tracker", "One line per quest")
      T.ok(not RG.Opt("trackerObjectives"), "One line per quest turns the objectives off")
      pick("Tracker", "The quest I'm on")
      T.ok(RG.Opt("trackerObjectives") and RG.Opt("trackerFocus"), "The quest I'm on lists one quest's objectives")
      pick("Tracker", "Every quest")
      T.ok(RG.Opt("trackerObjectives") and not RG.Opt("trackerFocus"), "Every quest lists them all")
      pick("Reminders", "Report")
      T.ok(RG.Opt("levelReport") and not RG.Opt("levelBanner"), "Report: the line, no banner")
      pick("Reminders", "Both")
      T.ok(RG.Opt("levelReport") and RG.Opt("levelBanner"), "Both: the banner and the line")
      pick("Gear", "Score")
      T.ok(RG.Opt("tooltip") and not RG.Opt("tooltipBest"), "Score: no best-for-my-level line")
      pick("Gear", "Score and best for my level")
      T.ok(RG.Opt("tooltip") and RG.Opt("tooltipBest"), "and with it")
      pick("Professions & fishing", "Every node")
      T.ok(RG.Opt("oreAlert") and RG.Opt("herbAlert") and RG.Opt("oreAlertAll"), "Every node: ore and herbs, skill or not")
      pick("Professions & fishing", "Ones that give skill")
      T.ok(RG.Opt("oreAlert") and RG.Opt("herbAlert") and not RG.Opt("oreAlertAll"), "Ones that give skill")
      -- nothing was dropped: every option has a place
      local lost = {}
      for _, o in ipairs(RG.OPTIONS) do if o.label and not RG.SettingHome(o.key) then lost[#lost + 1] = o.key end end
      T.eq(table.concat(lost, " "), "", "options with no place in the settings")
      -- the actions that moved beside their settings
      openSettings(T, "Tracker")
      T.ok(page(T):find("Move the tracker back", 1, true), "Move the tracker back is under Tracker")
      openSettings(T, "Gear")
      T.ok(page(T):find("Swap to 2nd spec gear", 1, true), "the gear swap is under Gear")
      openSettings(T, "Look")
      T.ok(page(T):find("Reset the look", 1, true), "Reset the look is on Look")
      -- placing things: from Settings, with a Done button to leave
      local place = button(T, "t", "Place them")
      T.ok(place, "Look offers to move the pop-ups and on-screen pieces")
      if place then click(place); T.step(1) end
      local bar = T.W.G.WaypathMoveBar
      T.ok(RG.MoversOn() and not T.W.G.WaypathFrame:IsShown(), "it closes the window and starts placing")
      T.ok(bar and bar:IsShown() and bar.done:IsShown(), "a bar with Done shows while placing")
      if bar then click(bar.done); T.step(1) end
      T.ok(not RG.MoversOn() and bar and not bar:IsShown(), "Done ends it and puts the bar away")
      T.slash("/wp move"); T.ok(RG.MoversOn() and bar:IsShown(), "/wp move shows the bar too")
      T.slash("/wp move"); T.ok(not RG.MoversOn() and not bar:IsShown(), "and /wp move again ends it")
      openSettings(T, "Look")
      local f = T.W.G.WaypathFrame
      T.ok(not f.show:IsShown(), "no panel: what a setting does is under its name")
    end,
  },
  {
    name = "tracker-follows-mode",
    about = "the ordered guide and zone quests show the zone's steps (no quest list); my quest log shows your quests (no steps); the menu at the top switches",
    race = "Orc", class = "WARRIOR", level = 1,
    run = function(T)
      local RG = T.RG
      RG.db.routeGuide = true; RG.db.trackerMore = true
      T.accept(4641)   -- Your Place In The World
      T.step(2)
      local function has(pat) for _, t in ipairs(T.tracker()) do if clean(t):lower():find(pat) then return true end end return false end
      RG.SetRouteMode("guide", true); T.step(2)
      -- (the ordered guide plans its whole zone, as zone quests does: its steps are the plan's stops, nearest first)
      T.ok(has("^steps · valley of trials"), "the guide shows the steps of the zone it's on: " .. table.concat(T.tracker(), " | "))
      T.ok(not has("^quests$"), "and not your quest list")
      T.ok(T.trackerFind("Ordered Guide"), "the header says what it follows")
      T.ok(has("^hand in your place in the world"), "the step the current step shows is in that list")
      RG.SetRouteMode("log", true); T.step(2)
      T.ok(has("^quests$"), "my quest log shows your quests: " .. table.concat(T.tracker(), " | "))
      T.ok(not has("^route · ") and not has("^steps · "), "and not the route's steps")
      RG.SetRouteMode("zone", true); T.step(2)
      T.ok(has("^steps · valley of trials"), "zone quests shows the steps of the zone you're in, nearest first: " .. table.concat(T.tracker(), " | "))
      T.ok(has("^hand in your place in the world"), "the step the current step shows is in that list")
      -- the menu at the top: Professions, then back
      local tr = T.W.G.WaypathTracker
      T.ok(tr and tr.modeBtn and tr.modeBtn:IsVisible(), "the menu button is at the top")
      RG.SetTrackerView("prof"); T.step(2)
      T.eq(RG.TrackerView(), "prof", "the menu can show professions")
      T.ok(T.trackerFind("Professions"), "and the tracker says so")
      RG.SetTrackerView("guide"); T.step(2)
      T.eq(RG.TrackerView(), "guide", "and goes back to the guide")
    end,
  },
  {
    name = "zone-pick-resets-at-login",
    about = "zone quests can keep to a zone you pick; it lasts through /reload and resets when you log in",
    race = "Orc", class = "WARRIOR", level = 12,
    run = function(T)
      local RG = T.RG
      RG.db.routeGuide = true
      RG.SetZonePick("The Barrens"); T.step(1)
      T.eq(RG.RouteMode(), "zone", "picking a zone switches to zone quests")
      local z, picked = RG.FollowZone()
      T.ok(z == "The Barrens" and picked, "it follows the zone you picked (" .. tostring(z) .. ")")
      local r = RG.CurrentRouteEntry()
      T.eq(r and r.zone, "The Barrens", "and the route is that zone's")
      T.W.fire("PLAYER_ENTERING_WORLD", false, true); T.step(1)
      T.eq(RG.db.zonePick, "The Barrens", "a /reload keeps it")
      T.W.fire("PLAYER_ENTERING_WORLD", true, false); T.step(1)
      T.eq(RG.db.zonePick, nil, "logging in resets it")
    end,
  },
  {
    name = "dungeon-quests-left-out",
    about = "a dungeon quest stays out of the ordered guide and zone quests; your quest log and the dungeon's own view show it",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      local id, dname
      for name, dq in pairs(RG.DUNGEON_QUESTS or {}) do
        for _, q in ipairs(dq.quests or {}) do if q.id and not id and RG.QDATA and RG.QDATA[q.id] then id, dname = q.id, name end end
      end
      T.ok(id, "there's a dungeon quest in the data")
      if not id then return end
      T.ok(RG.IsDungeonQuest(id), "it counts as a dungeon quest")
      RG.SetRouteMode("guide", true); T.step(2)
      T.ok(RG.DungeonQuestHidden(id), "the ordered guide leaves it out")
      RG.SetRouteMode("zone", true); T.step(1)
      T.ok(RG.DungeonQuestHidden(id), "and so do zone quests")
      RG.SetRouteMode("log", true); T.step(1)
      T.ok(not RG.DungeonQuestHidden(id), "My Quest Log shows it")
      RG.SetPrepDungeon(dname); T.step(1)
      T.ok(not RG.DungeonQuestHidden(id), "and so does Preobtain Dungeon Quests")
      RG.SetRouteMode("guide", true)
    end,
  },
}
