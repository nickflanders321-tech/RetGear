-- The settings page (UI.lua): categories in a list at the left, a row a setting (its name and its control), the panel
-- at the right saying what the setting you point at does, groups that fold, rows left out when they aren't for this
-- character; and the tracker's route block at the top.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
-- a visible button whose label (field `field`) reads `text`
local function button(T, field, text)
  for _, f in ipairs(T.W.frames()) do
    local fs = rawget(f, field)
    if fs and type(fs) == "table" and fs.GetText and f.IsVisible and f:IsVisible() and clean(fs:GetText()) == text then return f end
  end
end
-- a visible settings row by its name (its name showing: a row drawn as something else keeps its old name hidden)
local function row(T, name)
  for _, f in ipairs(T.W.frames()) do
    local t = rawget(f, "title")
    if t and type(t) == "table" and t.GetText and t.IsShown and t:IsShown() and rawget(f, "kind") and f:IsVisible() and clean(t:GetText()) == name then return f end
  end
end
-- a choice's button by its label, in the row of that name (two rows can offer the same word: Main spec and 2nd spec)
local function choiceIn(T, rowName, label)
  local r = row(T, rowName)
  if not r then return nil end
  for _, f in ipairs(T.W.frames()) do
    local t = rawget(f, "t")
    local box = f.GetParent and f:GetParent()
    if t and type(t) == "table" and t.GetText and f:IsVisible() and clean(t:GetText()) == label and box and box.GetParent and box:GetParent() == r then return f end
  end
end
local function click(f) local fn = f:GetScript("OnClick"); if fn then fn(f, "LeftButton") end end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function panel(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame.show), "\n")) end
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
    about = "every settings category opens and shows its settings; every option is on some page; the one search at the top finds a setting, opens the group it folds in and shows it in the panel",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      openSettings(T)
      for _, c in ipairs(T.RG.SETTING_CATS) do
        local b = button(T, "t", c[2])
        T.ok(b, "category " .. c[2] .. " is listed")
        if b then
          click(b); T.step(1)
          local txt = page(T)
          T.ok(not txt:find("This page hit an error", 1, true), c[2] .. " draws without an error")
          T.ok(#txt > 40, c[2] .. " shows something")
        end
      end
      T.ok(page(T):find("Run setup again", 1, true), "This character has the actions")
      -- one search: the top bar's
      local fr = T.W.G.WaypathFrame
      T.ok(not fr.search:IsShown(), "no second search box on Settings")
      local hit
      for _, r in ipairs(T.RG.SearchAll("fishing hud", 40)) do if r.kind == "setting" and not hit then hit = r end end
      T.ok(hit, "the top bar's search finds the fishing HUD")
      if hit then hit.go(); T.step(1); T.RG.RefreshUINow(); T.step(0.5) end
      T.eq(T.RG.db.settingsCat, "prof", "it opens Professions & fishing")
      T.ok(row(T, "Fishing HUD"), "with the Fishing group opened")
      T.ok(fr.show:IsShown() and panel(T):find("HUD", 1, true), "and the setting in the panel")
      T.RG.db.settingsFold = nil
    end,
  },
  {
    name = "settings-controls",
    about = "a switch turns its option off, a choice and a swatch are picked by clicking them, a slider sets its value; the three ways to follow are cards, and their own switches show only with the way they belong to",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      local RG = T.RG
      -- accent: click a swatch, it's that colour (no cycling)
      openSettings(T, "Look & feel")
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
      local r = row(T, "Lock in place")
      T.ok(r and rawget(r, "onClick"), "there's a Lock in place switch")
      local before = RG.Opt("trackerLocked")
      if r then r.onClick(r); T.step(1) end
      T.ok(RG.Opt("trackerLocked") ~= before, "clicking it flips it")
      -- what to follow: three cards on Guide
      RG.db.routeGuide = true
      openSettings(T, "Guide")
      T.ok(page(T):find("Zone Quests", 1, true) and page(T):find("My Quest Log", 1, true), "the three ways to follow are there")
      local zq = button(T, "t", "Zone Quests")
      if zq then click(zq); T.step(1) end
      T.eq(RG.RouteMode(), "zone", "clicking Zone Quests picks it")
      T.ok(not row(T, "Pick the zone for me") and row(T, "Start with the step I'm on"), "zone quests: no zone picking, the step order stays")
      local guide = button(T, "t", "Ordered Guide")
      if guide then click(guide); T.step(1) end
      T.eq(RG.RouteMode(), "guide", "clicking Ordered Guide picks it")
      T.ok(row(T, "Pick the zone for me"), "with the smart zone order under it")
      local log = button(T, "t", "My Quest Log")
      if log then click(log); T.step(1) end
      T.ok(not row(T, "Pick the zone for me") and not row(T, "Start with the step I'm on"), "my quest log: neither")
      T.ok(not page(T):find("Leveling route", 1, true), "no Leveling route switch: it was this choice")
      if guide then click(guide); T.step(1) end
      T.ok(not button(T, "t", "Leave out"), "and no switch for dungeon quests (the guide recommends dungeons instead)")
    end,
  },
  {
    name = "settings-guide-dungeons",
    about = "Settings > Guide has a switch for the Ordered Guide's dungeons (the user, 2026-12-07): the panel says what switching it off costs, it asks first, and off is this character's own, said in chat and on the tracker's line; on again leaves nothing saved",
    race = "Orc", class = "WARRIOR", level = 18,
    run = function(T)
      local RG, G = T.RG, T.W.G
      RG.db.routeGuide = true; RG.SetRouteMode("guide", true); T.step(2)
      openSettings(T, "Guide")
      local r = row(T, "Dungeons in the guide")
      T.ok(r and rawget(r, "onClick"), "there's a Dungeons in the guide switch")
      if not r then return end
      T.ok(RG.GuideDungeons(), "it's on as the guide comes")
      if rawget(r, "hover") then r.hover(); T.step(0.5) end
      local p = panel(T)
      T.ok(p:find("significantly longer", 1, true), "the panel says the way to 60 gets significantly longer without them")
      T.ok(p:find("hours", 1, true), "and by how many hours (" .. clean(RG.WeaveOffCost()) .. ")")
      T.ok(page(T):find("right-click Skip", 1, true), "and, under Also, how to leave out one dungeon only")
      -- off asks first
      G.StaticPopupDialogs.WAYPATH_GUIDE_DUNGEONS = nil
      r.onClick(r); T.step(1)
      local dlg = G.StaticPopupDialogs.WAYPATH_GUIDE_DUNGEONS
      T.ok(dlg and clean(dlg.text):find("significantly longer", 1, true), "switching it off asks first, with the warning")
      T.ok(RG.GuideDungeons(), "and nothing changes until you say so")
      if not dlg then return end
      local said = {}
      local print0 = RG.Print
      RG.Print = function(s, ...) said[#said + 1] = clean(s); return print0(s, ...) end
      dlg.OnAccept(); T.step(2)
      RG.Print = print0
      T.ok(not RG.GuideDungeons() and not RG.WeaveOn(), "taken out: the guide runs no dungeons")
      T.eq(RG.db.try and RG.db.try.dungeons, false, "saved for this character")
      T.ok(table.concat(said, "\n"):find("significantly longer", 1, true), "chat says it once more")
      T.eq(RG.WeaveWork(), nil, "nothing is collected for a dungeon")
      T.ok(T.trackerFind("no dungeons"), "the tracker's line says no dungeons: " .. table.concat(T.tracker(), " | "))
      openSettings(T, "Guide")
      r = row(T, "Dungeons in the guide")
      if r and rawget(r, "hover") then r.hover(); T.step(0.5) end
      T.ok(panel(T):find("Off: the way to 60 is significantly longer", 1, true), "off, the panel leads with the warning")
      -- on again needs no question
      if r then r.onClick(r); T.step(2) end
      T.ok(RG.GuideDungeons() and RG.WeaveOn(), "a click switches them back on")
      T.eq(RG.db.try and RG.db.try.dungeons, nil, "and nothing stays saved")
      T.ok(not T.trackerFind("no dungeons"), "the tracker's line is its own again")
      -- not a choice of the other ways to follow
      RG.SetRouteMode("zone", true); openSettings(T, "Guide")
      T.ok(not row(T, "Dungeons in the guide"), "Zone Quests has no such switch")
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "settings-merged-controls",
    about = "one control stands for the switches that were one decision; the switches that did nothing or said it twice are gone; rows for other classes are left out (in a fold); the panel says what a setting does; actions sit with their settings",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      local RG = T.RG
      local function pick(cat, label) openSettings(T, cat); local b = button(T, "t", label); T.ok(b, cat .. " offers " .. label); if b then click(b); T.step(1) end end
      pick("Tracker", "One line")
      T.ok(not RG.Opt("trackerObjectives"), "One line turns the objectives off")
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
      pick("Gear", "Scores")
      T.ok(RG.Opt("paperdoll") and not RG.Opt("gearPanel"), "Character window, Scores: no gear panel")
      pick("Gear", "Scores and gear panel")
      T.ok(RG.Opt("paperdoll") and RG.Opt("gearPanel"), "and with it")
      pick("Guide", "Highlight it")
      T.ok(not RG.Opt("autoReward") and RG.Opt("rewardPicker"), "Quest rewards, Highlight it: marked, not taken")
      pick("Guide", "Pick it for me")
      T.ok(RG.Opt("autoReward") and RG.Opt("rewardPicker"), "Pick it for me: taken when it's clear")
      pick("Guide", "My pin only")
      T.ok(RG.Opt("arrow") and not RG.Opt("autoArrow"), "Arrow follows my pin only: the arrow stays on, off the route")
      pick("Guide", "The route")
      T.ok(RG.Opt("arrow") and RG.Opt("autoArrow"), "The route: it moves on to the next step")
      pick("Professions & fishing", "Every node")
      T.ok(RG.Opt("oreAlert") and RG.Opt("herbAlert") and RG.Opt("oreAlertAll"), "Every node: ore and herbs, skill or not")
      pick("Professions & fishing", "Ones that give skill")
      T.ok(RG.Opt("oreAlert") and RG.Opt("herbAlert") and not RG.Opt("oreAlertAll"), "Ones that give skill")
      -- nothing was dropped: every option has a place; the ones that did nothing or said it twice have none
      local lost, dead = {}, false
      for _, o in ipairs(RG.OPTIONS) do
        if o.label and not RG.SettingHome(o.key) then lost[#lost + 1] = o.key end
        if o.key == "trackerProfs" then dead = true end
      end
      T.eq(table.concat(lost, " "), "", "options with no place in the settings")
      T.ok(not dead, "Profession steps is gone (nothing read it)")
      for _, c in ipairs(RG.SETTING_CATS) do
        openSettings(T, c[2])
        local txt = page(T)
        for _, gone in ipairs({ "Leveling route", "Collect a 2nd spec set", "Swap to 2nd spec gear", "Profession steps" }) do
          T.ok(not txt:find(gone, 1, true), c[2] .. " has no " .. gone)
        end
      end
      -- another class's reminder is left out, in a fold at the end of its group
      openSettings(T, "Reminders")
      T.ok(row(T, "Sharpen my weapon") and row(T, "Buy ammo"), "a Warrior sharpens and buys ammo")
      T.ok(not row(T, "Blessings and Seals"), "and has no Blessings and Seals")
      T.ok(page(T):upper():find("OTHER CLASSES' REMINDERS", 1, true), "a fold holds the other classes' reminders")
      RG.db.settingsFold = { otherClass = false }; RG.RefreshUINow(); T.step(0.5)
      T.ok(row(T, "Blessings and Seals"), "opened, it shows them")
      RG.db.settingsFold = nil
      T.ok(row(T, "Efficiency tips"), "at level 10 the leveling reminders are open")
      -- the panel: the setting you point at, what it does
      openSettings(T, "Tracker")
      local f = T.W.G.WaypathFrame
      local lock = row(T, "Lock in place")
      if lock and rawget(lock, "hover") then lock.hover(); T.step(0.5) end
      T.ok(f.show:IsShown() and panel(T):find("Lock in place", 1, true) and panel(T):find("dragged by accident", 1, true), "pointing at a setting shows what it does in the panel")
      T.ok(lock and not lock.sub:IsShown(), "and the row itself has no grey line under its name")
      -- This character: what it's for, the 2nd spec (None is what the old 'Collect a 2nd spec set' switch did), professions
      openSettings(T, "This character")
      T.ok(button(T, "t", "Level with the guide") and button(T, "t", "Bank alt") and button(T, "t", "Cards only"), "what this character is for is one choice")
      local none = choiceIn(T, "2nd spec", "None")
      T.ok(none, "the 2nd spec offers None")
      if none then click(none); T.step(1) end
      T.ok(not RG.Opt("healSet") and RG.SecondSpecActive() == nil, "2nd spec None: no set is collected")
      local prot = choiceIn(T, "2nd spec", "Protection")
      T.ok(prot, "and Protection")
      if prot then click(prot); T.step(1) end
      T.ok(RG.Opt("healSet") and RG.SecondSpecActive() and RG.SecondSpecActive().name == "Protection", "a 2nd spec: its set is collected (" .. tostring(RG.SecondSpecActive() and RG.SecondSpecActive().name) .. ")")
      local before = RG.Plans("Tailoring")
      local tail
      for _, fr in ipairs(T.W.frames()) do if rawget(fr, "label") == "Tailoring" and fr:IsVisible() then tail = fr end end
      T.ok(tail, "the main professions are chips")
      if tail then click(tail); T.step(1) end
      T.ok(RG.Plans("Tailoring") ~= before, "a click ticks or unticks one")
      -- the actions that moved beside their settings
      openSettings(T, "Tracker")
      T.ok(page(T):find("Move the tracker back", 1, true), "Move the tracker back is under Tracker")
      openSettings(T, "Look & feel")
      T.ok(page(T):find("Reset the look", 1, true), "Reset the look is on Look & feel")
      -- placing things: from Settings, with a Done button to leave
      local place = button(T, "t", "Place them")
      T.ok(place, "Look & feel offers to place the on-screen pieces")
      if place then click(place); T.step(1) end
      local bar = T.W.G.WaypathMoveBar
      T.ok(RG.MoversOn() and not T.W.G.WaypathFrame:IsShown(), "it closes the window and starts placing")
      T.ok(bar and bar:IsShown() and bar.done:IsShown(), "a bar with Done shows while placing")
      if bar then click(bar.done); T.step(1) end
      T.ok(not RG.MoversOn() and bar and not bar:IsShown(), "Done ends it and puts the bar away")
      T.slash("/wp move"); T.ok(RG.MoversOn() and bar and bar:IsShown(), "/wp move shows the bar too")
      T.slash("/wp move"); T.ok(not RG.MoversOn() and bar and not bar:IsShown(), "and /wp move again ends it")
    end,
  },
  {
    name = "setup-one-screen",
    about = "the setup is one screen: your character, how to follow and the look side by side, each choice taking effect as you make it; Start ends it and the tour's three notes follow, each beside its thing",
    race = "Orc", class = "WARRIOR", level = 1,
    run = function(T)
      local RG, G = T.RG, T.W.G
      for _, n in ipairs({ "WaypathSetup", "WaypathTour" }) do if G[n] then G[n]:Hide() end end
      RG.db.setupDone, RG.db.tourSeen = nil, nil
      RG.ShowSetup(); T.step(0.5)
      local wiz = G.WaypathSetup
      T.ok(wiz and wiz:IsShown(), "the setup is up")
      if not wiz then return end
      local function says() return clean(table.concat(T.W.visibleTexts(wiz), "\n")) end
      T.ok(says():upper():find("YOUR CHARACTER", 1, true) and says():upper():find("THE GUIDE", 1, true) and says():upper():find("LOOK AND HELP", 1, true), "its three columns")
      -- (a button of the setup's own by the name on it)
      local function titled(name)
        for _, f in ipairs(T.W.frames()) do
          local t = rawget(f, "title")
          if t and type(t) == "table" and t.GetText and f:GetParent() == wiz and f:IsVisible() and clean(t:GetText()) == name and f:GetScript("OnClick") then return f end
        end
      end
      local zq = titled("Zone Quests")
      T.ok(zq, "Zone Quests is a choice")
      if zq then click(zq); T.step(0.5) end
      T.eq(RG.RouteMode(), "zone", "picking it switches the tracker at once")
      -- two main professions at most
      local function tick(p) local b = titled(p); if b then click(b); T.step(0.2) end; return b end
      T.ok(tick("Tailoring") and tick("Enchanting"), "the professions are tiles")
      T.ok(RG.Plans("Tailoring") and RG.Plans("Enchanting"), "two professions ticked")
      tick("Mining")
      T.ok(not RG.Plans("Mining"), "a third waits until you untick one")
      T.ok(says():find("You have two already", 1, true), "and it says so")
      -- a helper's switch
      local ah = titled("Accept and hand in quests")
      local before = RG.Opt("autoQuest")
      if ah then click(ah); T.step(0.2) end
      T.ok(ah and RG.Opt("autoQuest") ~= before, "a helper's switch flips its option")
      if ah then click(ah); T.step(0.2) end
      -- Start: setup done, then the tour's three notes
      click(wiz.next); T.step(0.5)
      T.ok(not wiz:IsShown() and RG.db.setupDone, "Start ends it")
      T.step(3)
      local tour = G.WaypathTour
      T.ok(tour and tour:IsShown() and clean(tour.title:GetText()) == "Your tracker", "the tour's first note is about the tracker")
      if not tour then return end
      click(tour.next); T.step(0.2)
      T.eq(clean(tour.title:GetText()), "The arrow", "then the arrow")
      click(tour.next); T.step(0.2)
      T.eq(clean(tour.title:GetText()), "The window", "then the window")
      T.eq(clean(tour.next.t:GetText()), "Done", "the last says Done")
      click(tour.next); T.step(0.2)
      T.ok(not tour:IsShown() and RG.db.tourSeen, "Done ends the tour")
      T.slash("/wp tour"); T.step(0.2)
      T.ok(tour:IsShown() and clean(tour.title:GetText()) == "Your tracker", "/wp tour shows it again")
      click(tour.skip); T.step(0.2)
      T.ok(not tour:IsShown(), "Skip the tour ends it")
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
