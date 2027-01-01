-- Text outside its box (tools/perf/README.md): a check file for run.lua --check-one, run by tools/perf/run.sh.
-- Opens every page of the main window at its smallest, its usual and a large size, the tracker in every view and the
-- copy box, and lists every piece of text that reaches outside the window it's in, outside the box (a card, a
-- button) it's written on, or over another piece of text. Text is measured with the real fonts (tools/harness/look.lua).
local OUT = os.getenv("OVERFLOW_OUT") or "overflow.txt"
local LEVEL = tonumber(os.getenv("OVERFLOW_LEVEL") or 24)
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("\n", " / ")) end

return {
  {
    name = "overflow",
    about = "text outside its box",
    race = os.getenv("OVERFLOW_RACE") or "Orc", class = os.getenv("OVERFLOW_CLASS") or "MAGE", level = 1,
    run = function(T)
      local W, RG, G = T.W, T.RG, T.G
      local L = require("look")
      local S = W.S
      local fh = assert(io.open(OUT, "w"))
      if RG.db then RG.db.setupDone, RG.db.welcomed = true, true end
      if LEVEL > 1 then
        local P = require("play")
        P.run(W, T.Wd, RG, { until_level = math.min(LEVEL, 30), max_actions = 6000, card = true }, T.Inv, T.I)
        if LEVEL > 30 then T.setLevel(LEVEL) end
      end
      if RG.db then RG.db.setupDone, RG.db.welcomed = true, true; RG.db.seenTips = RG.db.seenTips or {}; RG.db.seenTips.search, RG.db.seenTips.cards = true, true end
      local TS = tonumber(os.getenv("OVERFLOW_TS") or "")
      if TS and RG.db then RG.db.textSize = TS end
      T.step(2)
      local seen = {}
      local total = 0
      local function visible(w)
        local st = S[w]
        while st do
          if not st.shown then return false end
          if (st.alpha or 1) <= 0.01 then return false end
          st = st.parent and S[st.parent]
        end
        return true
      end
      local function top(w)
        local cur = w
        while S[cur] and S[cur].parent and S[cur].parent ~= G.UIParent do cur = S[cur].parent end
        return cur
      end
      -- the part of the screen a widget can show in: every ancestor that clips (scroll frames, clipsChildren)
      local function clip(w)
        local l, b, r, t = -1e9, -1e9, 1e9, 1e9
        local cur = S[w] and S[w].parent
        while cur and S[cur] do
          local st = S[cur]
          if st.clips or st.type == "ScrollFrame" then
            local cl, cb, cr, ct = L.rect(cur)
            if cl then l, b, r, t = math.max(l, cl), math.max(b, cb), math.min(r, cr), math.min(t, ct) end
          end
          cur = st.parent
        end
        return l, b, r, t
      end
      -- text that hangs off another frame than the one it's made on (the tracker's count at its right edge, made on
      -- the "Selected Zone" box's button): it isn't meant to stay inside that box
      local function anchoredElsewhere(fs, parent)
        for _, p in ipairs(S[fs].points or {}) do
          local rel = p[2]
          if type(rel) == "table" and rel ~= parent and S[rel] and S[rel].type ~= "FontString" and S[rel].type ~= "Texture" then return true end
        end
        return false
      end
      local function name(w)
        local st = S[w]
        return (st and (st.name or ("a " .. st.type .. " made at " .. tostring(st.madeAt)))) or "?"
      end
      local function audit(scene)
        local found = {}
        local function report(kind, fs, detail)
          local st = S[fs]
          local at = tostring(S[st.parent] and S[st.parent].madeAt)
          local key = kind .. "|" .. at .. "|" .. clean(st.text):sub(1, 30)
          local line = string.format("  %-9s %-26s %s  [%s]", kind, at, detail, clean(st.text):sub(1, 70))
          if not seen[key] then seen[key] = true; found[#found + 1] = line; total = total + 1 end
        end
        local all = {}
        for _, f in ipairs(W.frames()) do
          local fst = S[f]
          if fst and not fst.owned and visible(f) then
            local texts = {}
            for _, fs in ipairs(fst.regions or {}) do
              local st = S[fs]
              if st and st.type == "FontString" and st.shown and (st.alpha or 1) > 0.01 and (st.text or "") ~= "" and clean(st.text):find("%S") then
                local l, b, r, t = L.rect(fs)
                if l then
                  local cl, cb, cr, ct = clip(fs)
                  -- (what the clip leaves of it: nothing = not on screen)
                  local vl, vb, vr, vt = math.max(l, cl), math.max(b, cb), math.min(r, cr), math.min(t, ct)
                  if vr > vl + 1 and vt > vb + 1 then
                    texts[#texts + 1] = { fs, vl, vb, vr, vt }
                    all[#all + 1] = { fs, vl, vb, vr, vt, f, top(f) }
                    -- 1. outside the window it belongs to
                    local root = top(f)
                    local rl, rb, rr, rt = L.rect(root)
                    if rl and root ~= f and (vl < rl - 1.5 or vr > rr + 1.5 or vb < rb - 1.5 or vt > rt + 1.5) then
                      report("WINDOW", fs, string.format("%.0f past %s's %s edge", math.max(rl - vl, vr - rr, rb - vb, vt - rt), name(root),
                        (vr > rr + 1.5 and "right") or (vl < rl - 1.5 and "left") or (vb < rb - 1.5 and "bottom") or "top"))
                    end
                    -- 2. outside the box it's written on (a frame with a backdrop or a button with a size)
                    local pl, pb, pr, pt = L.rect(f)
                    local boxed = fst.bdColor or fst.type == "Button" or fst.type == "CheckButton" or fst.type == "EditBox"
                    if pl and boxed and (pr - pl) > 8 and (pt - pb) > 8 and not anchoredElsewhere(fs, f) then
                      if vr > pr + 1.5 or vl < pl - 1.5 then
                        report("BOX-W", fs, string.format("%.0f past its box's %s edge (box %.0f wide)", math.max(pl - vl, vr - pr), vr > pr + 1.5 and "right" or "left", pr - pl))
                      elseif vt > pt + 2.5 or vb < pb - 2.5 then
                        report("BOX-H", fs, string.format("%.0f past its box's %s edge (box %.0f tall)", math.max(pb - vb, vt - pt), vt > pt + 2.5 and "top" or "bottom", pt - pb))
                      end
                    end
                  end
                end
              end
            end
            -- 3. two pieces of text on the same frame, one over the other
            for i = 1, #texts do
              for j = i + 1, #texts do
                local a, c = texts[i], texts[j]
                local ow, oh = math.min(a[4], c[4]) - math.max(a[2], c[2]), math.min(a[5], c[5]) - math.max(a[3], c[3])
                if ow > 3 and oh > 3 then report("OVERLAP", a[1], string.format("%.0f x %.0f over [%s]", ow, oh, clean(S[c[1]].text):sub(1, 30))) end
              end
            end
          end
        end
        -- 4. text of one frame over text of another in the same window (cards beside each other, a column over the next)
        for i = 1, #all do
          for j = i + 1, #all do
            local a, c = all[i], all[j]
            -- (not a frame drawn well above the other on purpose: the tracker's "more below" bar over its last row)
            if a[6] ~= c[6] and a[7] == c[7] and math.abs((S[a[6]].level or 0) - (S[c[6]].level or 0)) < 10 then
              local ow, oh = math.min(a[4], c[4]) - math.max(a[2], c[2]), math.min(a[5], c[5]) - math.max(a[3], c[3])
              if ow > 3 and oh > 3 then report("ACROSS", a[1], string.format("%.0f x %.0f over [%s] of %s", ow, oh, clean(S[c[1]].text):sub(1, 30), tostring(S[c[6]].madeAt))) end
            end
          end
        end
        fh:write(string.format("== %s: %d\n", scene, #found))
        for _, l in ipairs(found) do fh:write(l .. "\n") end
        fh:flush()
      end
      local function closeMenus()
        for _, n in ipairs({ "WaypathMenu", "WaypathDropDown", "WaypathTrailBox" }) do if G[n] and G[n].Hide then G[n]:Hide() end end
      end

      -- the tracker, each view, at three widths
      local main = G.WaypathFrame
      if main then main:Hide() end
      for _, width in ipairs({ 240, 300, 420 }) do   -- (240: the narrowest the tracker's grip allows)
        RG.db.trackerWidth = width
        for _, v in ipairs({ "guide", "zone", "log", "prof", "dungeon", "raid", "gear", "misc" }) do
          local ok = pcall(function() RG.SetTrackerView(v); RG.RefreshTracker(); T.step(1.5) end)
          if ok then audit("tracker " .. v .. " at " .. width) end
        end
        pcall(function() RG.TrackerModeMenu(G.WaypathTracker); T.step(0.5); audit("tracker menu at " .. width); closeMenus() end)
      end
      RG.db.trackerWidth = nil
      pcall(function() RG.SetTrackerView("guide"); RG.RefreshTracker() end)
      if G.WaypathTracker then G.WaypathTracker:Hide() end
      if G.WaypathArrow then G.WaypathArrow:Hide() end

      -- the main window: every page at its smallest, its usual and a large size
      RG.ShowTab("route"); T.step(1)
      main = G.WaypathFrame
      local pages = { "character", "chargains", "charguild", "chareveryone", "rep", "repwrits", "repcrates", "route", "plan", "dungeons", "attune", "raids", "flights", "misc", "gear", "bis", "tiers", "prof", "fish", "cook", "ah", "gold", "mail", "cards", "settings" }
      for _, size in ipairs({ { 700, 480 }, { 980, 640 }, { 1400, 900 } }) do
        -- (the game lays the window out again as its size changes; the fake one has to be told)
        main:SetSize(size[1], size[2]); if RG.FitMainWindow then pcall(RG.FitMainWindow) end; if RG.UIRelayout then RG.UIRelayout() end; RG.RefreshUINow(); T.step(0.5)
        for _, page in ipairs(pages) do
          local ok, err = pcall(function() RG.ShowTab(page); RG.RefreshUINow(); T.step(0.7) end)
          audit("main " .. page .. " at " .. size[1] .. "x" .. size[2] .. (ok and "" or (" (error: " .. tostring(err) .. ")")))
        end
        for _, c in ipairs(RG.SETTING_CATS or {}) do
          RG.db.settingsCat = c[1]
          pcall(function() RG.ShowTab("settings"); RG.RefreshUINow(); T.step(0.4) end)
          audit("main settings/" .. tostring(c[1]) .. " at " .. size[1] .. "x" .. size[2])
        end
        -- Character > Overview with each of its six parts picked (they're tabs over their own content)
        pcall(function()
          for _, key in ipairs({ "level", "quests", "dungeons", "profs", "gear", "raids" }) do
            RG.db.charPart = key
            RG.ShowTab("character"); RG.RefreshUINow(); T.step(0.7)
            audit("main character (" .. key .. " picked) at " .. size[1] .. "x" .. size[2])
          end
          RG.db.charPart = nil
        end)
        -- the Character leaderboards, full: a guild with a long name, players with the longest names, another one picked
        pcall(function()
          local B = RG.CompBoard
          if not B then return end
          local inGuild, info = rawget(G, "IsInGuild"), rawget(G, "GetGuildInfo")
          rawset(G, "IsInGuild", function() return true end)
          rawset(G, "GetGuildInfo", function() return "The Order of the Long Name" end)
          local now = RG.CompBoardNow()
          for i = 1, 24 do
            B.onMessage("B|1|" .. (i % 9 + 1) .. "|60|" .. (999 - i * 30) .. "|" .. (now - 3000),
              "Bartholomew" .. string.char(96 + i) .. "-Featherstone", i % 2 == 0 and "GUILD" or "CHANNEL")
          end
          for _, tab in ipairs({ "charguild", "chareveryone" }) do
            RG.ShowTab(tab); RG.RefreshUINow(); T.step(0.7)
            audit("main " .. tab .. " (full) at " .. size[1] .. "x" .. size[2])
            local key
            for _, e in ipairs(B.list(tab == "charguild" and "guild" or "everyone")) do if not e.me then key = e.key; break end end
            RG.UIState.cbPick = { guild = key, everyone = key }; RG.RefreshUINow(); T.step(0.7)
            audit("main " .. tab .. " (a player picked) at " .. size[1] .. "x" .. size[2])
            RG.UIState.cbPick = nil
          end
          rawset(G, "IsInGuild", inGuild); rawset(G, "GetGuildInfo", info)
          if G.WaypathDB then G.WaypathDB.compBoard = nil end
        end)
        -- Tier 0.5: its tiles, and its quest chain under them folded and opened
        pcall(function()
          for i, s in ipairs(RG.TierList and RG.TierList() or {}) do if s.chain then RG.UIState.tierSet = i end end
          RG.UIState.tierChainOpen = false
          RG.ShowTab("tiers"); RG.RefreshUINow(); T.step(0.7)
          audit("main tiers (tier 0.5) at " .. size[1] .. "x" .. size[2])
          RG.UIState.tierChainOpen = true; RG.RefreshUINow(); T.step(0.7)
          audit("main tiers (tier 0.5, its chain opened) at " .. size[1] .. "x" .. size[2])
          RG.UIState.tierChainOpen, RG.UIState.tierSet = nil, nil
        end)
        -- the gear pages on a 2nd spec, a goal set of your own, a slot picked
        pcall(function()
          local specs = RG.SpecList and RG.SpecList() or nil
          if RG.SetSecondSpec then
            for _, k in ipairs({ "frost", "fire", "arcane", "prot", "fury", "arms" }) do if pcall(RG.SetSecondSpec, k) then break end end
          end
          T.step(0.5)
          if RG.ShowSecondSet then RG.ShowSecondSet(); T.step(0.7); audit("main gear (2nd spec) at " .. size[1] .. "x" .. size[2]) end
          RG.UIState.gearSpec2 = nil
          -- Current Gear with each kind of slot in its panel (the Gear Guide: an upgrade's cards, a slot at its best)
          for _, slot in ipairs({ 16, 1, 11, 13, 17 }) do
            RG.UIState.wearSel = slot
            RG.ShowTab("gear"); RG.RefreshUINow(); T.step(0.5); audit("main gear (slot " .. slot .. ") at " .. size[1] .. "x" .. size[2])
          end
          RG.UIState.wearSel = nil
          if RG.NewGoalSet and RG.GoalSets and #RG.GoalSets() == 0 then RG.NewGoalSet("My raid set with a long name") end
          if RG.ShowBestInSlot and RG.GoalSets and RG.GoalSets()[1] then
            RG.ShowBestInSlot(RG.GoalSets()[1].id); T.step(0.7); audit("main bis (own set) at " .. size[1] .. "x" .. size[2])
            RG.UIState.bisNaming = RG.GoalSets()[1].id; RG.RefreshUINow(); T.step(0.5); audit("main bis (naming a set) at " .. size[1] .. "x" .. size[2])
            RG.UIState.bisNaming = nil
          end
          RG.ShowBestInSlot("pre"); T.step(0.5)
          for _, slot in ipairs({ 16, 1 }) do
            RG.UIState.bisPick = slot; RG.RefreshUINow(); T.step(0.5); audit("main bis (picker, slot " .. slot .. ") at " .. size[1] .. "x" .. size[2])
          end
          RG.UIState.bisFind = "ring"; RG.UIState.bisPick = 11; RG.RefreshUINow(); T.step(0.5); audit("main bis (picker, a search) at " .. size[1] .. "x" .. size[2])
          RG.UIState.bisPick, RG.UIState.bisFind = nil, nil
        end)
        -- Sim me's box
        pcall(function()
          if RG.SimExport then
            RG.SimExport.show({ name = "Frost", key = "frost", tab = 3 }, {}); T.step(0.5); audit("sim me box at " .. size[1] .. "x" .. size[2]); closeMenus()
          end
        end)
      end
      fh:write("\nTOTAL " .. total .. "\n")
      fh:close()
      T.ok(true, "audited")
    end,
  },
}
