local _, RG = ...
-- Waypath+ current step and drop rates.
--   * Drop rates: how often a quest's items drop and from what (Objectives.lua carries them, from Polestar forever-db's
--     item sources, the cMaNGOS loot tables and ForeverDB; else the rate you counted yourself, DropRecord.lua).
--     Shown in the tracker's tooltips (RG.DropTip) and on the current step.
--   * The current step: a card under the tracker's header that says what to do right now (it follows RG.Objective):
--     where, how often its items drop, a 3D model of the mob (or the item's icon, or the quest giver) to look for,
--     why it's next and what comes after.
-- Models are only asked for out in the world: never inside an instance (as the card game does, see v1.60.2).
local GOLD, GREY, GREEN = RG.COLORS.GOLD, RG.COLORS.GREY, RG.COLORS.GREEN
local GOLDC = { 0.80, 0.60, 0.28 }   -- the tracker's gold (the restyle's fixed colours, Tracker.lua's RG.TPAL)


-- ---------------------------------------------------------------------------------------------------------------------
-- Drop rates
-- ---------------------------------------------------------------------------------------------------------------------
local function pct(c)
  if not c or c <= 0 then return nil end
  if c >= 10 then return string.format("%d%%", math.floor(c + 0.5)) end
  return (string.format("%.1f", c):gsub("%.0$", "")) .. "%"
end
-- "from Riverpaw Gnoll, Riverpaw Mongrel and 2 more · 80%", or "from Burning Blade Fanatic · 20%, Burning Blade Apprentice · 5%";
-- without chances (a quest the loot tables don't have yet), just who drops it: "from Angerclaw Bear, Angerclaw Grizzly and 1 more"
local function names(list)
  local n = {}
  for i = 1, math.min(2, #list) do n[i] = list[i][1] end
  return table.concat(n, #list == 2 and " and " or ", ") .. (#list > 2 and (" and " .. (#list - 2) .. " more") or "")
end
-- A listed 100% is mostly the old Classic databases' way to say "only drops while you're on the quest", not a rate
-- anybody measured (the user, 2026-12-28: the Brilliant Sword of Zealotry said 100% and didn't drop): not shown as a rate.
-- The step card counts your own kills instead, as for an item with no listed rate. Kept: the ones seen in play to always
-- drop (tools/objectives/rates.json's 100s; the harness checks that the two lists are the same).
RG.DROP_SEEN_SURE = { [268997] = true, [5098] = true }   -- Wormwing Pinfeather, Altered Snapjaw Shell
-- the mobs that drop an item, with the unproven 100s taken out: mobs, npcs, chances (nil when no rate is known; -1 for a
-- mob whose rate isn't, beside others whose is), and how many of them were a listed 100%
local function provenRates(mobs, npcs, chances, item)
  if not chances or RG.DROP_SEEN_SURE[item or 0] then return mobs, npcs, chances, 0 end
  local m, n, c, sure, known = {}, {}, {}, 0, 0
  for i, name in ipairs(mobs or {}) do
    local x = chances[i]
    if x and x > 0 then
      local k = #m + 1
      m[k], n[k] = name, npcs and npcs[i] or false
      if x >= 100 then c[k] = -1; sure = sure + 1 else c[k] = x; known = known + 1 end
    end
  end
  if sure == 0 then return mobs, npcs, chances, 0 end
  return m, n, known > 0 and c or nil, sure
end
local function dropPhrase(mobs, chances, rough)
  if not mobs then return nil end
  -- (a rate from few kills of your own: "~25%")
  local pct = rough and function(c) local s = pct(c); return s and ("~" .. s) end or pct
  local list = {}
  if not chances then
    for _, name in ipairs(mobs) do list[#list + 1] = { name } end
    return #list > 0 and ("from " .. names(list)) or nil
  end
  for i, name in ipairs(mobs) do if chances[i] and chances[i] ~= 0 then list[#list + 1] = { name, chances[i] } end end
  if #list == 0 then return nil end
  table.sort(list, function(a, b) return a[2] > b[2] end)
  local same = true
  for _, x in ipairs(list) do if pct(x[2]) ~= pct(list[1][2]) then same = false end end
  if same then return "from " .. names(list) .. " · " .. (pct(list[1][2]) or "no rate yet") end
  local parts = {}
  for i = 1, math.min(3, #list) do parts[i] = list[i][1] .. " · " .. (pct(list[i][2]) or "no rate yet") end
  return "from " .. table.concat(parts, ", ") .. (#list > 3 and (", " .. (#list - 3) .. " more") or "")
end
RG.DropPhrase = dropPhrase
local ROUGH_KILLS = 30   -- a rate you counted from fewer kills than this is marked as rough
-- The mobs that drop an item, one a row, for the step card's table, in the data's order (the quest zone's own mobs
-- first, the likeliest of them first): { { name, npc, rate = percent or nil, mine = counted by you, rough = from few
-- kills, kills, dropped = kills that dropped it, drops = how many were looted }, ... }, all their kills and drops
-- together, and the account's kills and drops behind the rate. The kills and drops are this character's on this quest
-- (qid, RG.QuestDropCounts: 0 when it's just been taken); a rate of your own is from every character's (RG.db.drops,
-- DropRecord.lua). A mob the data says never drops it is left out, and so are the client's placeholder
-- names ("[DNT] ..."). The rate is how many kills drop it; a kill can drop more than one (Wormwing Pinfeathers).
local function dropRows(mobs, npcs, chances, item, qid)
  local rows, kills, drops, allK, allD = {}, 0, 0, 0, 0
  local byNpc = item and RG.db and RG.db.drops and RG.db.drops[item]
  for i, name in ipairs(mobs or {}) do
    local c = chances and chances[i]
    if (not chances or (c and c ~= 0)) and not tostring(name):find("^%[DNT%]") then
      local nid = npcs and npcs[i]
      local r = byNpc and nid and byNpc[nid]
      local ak, ad = r and r[1] or 0, r and r[2] or 0
      local row = { name = tostring(name), npc = nid, rate = (c and c > 0) and c or nil, kills = 0, dropped = 0, drops = 0 }
      if qid and nid and RG.QuestDropCounts then row.kills, row.dropped, row.drops = RG.QuestDropCounts(qid, item, nid) end
      if not row.rate and ak >= (RG.DROP_MIN_KILLS or 10) and ad > 0 then
        row.rate, row.mine, row.rough = 100 * ad / ak, true, ak < ROUGH_KILLS
      end
      rows[#rows + 1] = row
      kills, drops = kills + row.kills, drops + row.drops
      allK, allD = allK + ak, allD + (r and (r[3] or r[2]) or 0)
    end
  end
  return rows, kills, drops, allK, allD
end
-- The quest's items and how they drop: { { item = name, text = phrase, rate = true when the chances are known,
-- listed = true when they're the data's (not counted by you), rows, kills, drops = the table above }, ... } (objectives with known rates, or at least known mobs that drop them).
-- label: just the objective with that name (the quest log's wording may differ a little: a match either way counts).
function RG.DropInfo(id, label)
  local d = id and RG.QDATA and RG.QDATA[id]
  if not d then return {} end
  local out, want = {}, label and label:lower()
  for _, o in ipairs(d.o or {}) do
    -- (an item to loot before an object is used, Samuel's Remains from Samuel Fipps: as an item objective of its own)
    o = (RG.FetchAsItem and RG.FetchAsItem(o)) or RG.FirstAsItem(o, label) or o
    -- (no chances: only when the item's sources are mobs, o[5] their NPC ids; an item from a chest isn't "dropped")
    if o[1] == "i" and (o[7] or (o[5] and #o[5] > 0)) then
      -- (an item made from another, Coagulated Rot: the one that drops, Living Rot)
      local name = tostring((o[8] and o[8][4]) or o[2] or "?")
      local l = name:lower()
      if not want or l == want or want:find(l, 1, true) or l:find(want, 1, true) then
        -- (no rate in the data: the one you counted yourself, DropRecord.lua, marked as yours: a rough one, "~25% (rough:
        -- 3 in 12 of your kills)", until ROUGH_KILLS; before there's a rate at all, what you've counted so far, from the
        -- first kill: "no drops in 4 kills yet", "1 in 6 kills so far")
        -- (a listed 100% nobody measured is no rate: provenRates)
        local mobs, npcs, listed, sure = provenRates(o[3], o[5], o[7], o[6])
        local chances, mine = listed, nil
        if not chances and RG.MyDropChances then chances, mine = RG.MyDropChances(o[6], npcs) end
        local kills, drops = 0, 0
        if not listed and RG.MyDropCounts then kills, drops = RG.MyDropCounts(o[6], npcs) end
        local rough = mine and kills < ROUGH_KILLS
        local text = dropPhrase(mobs, chances, rough)
        if text and mine then
          text = text .. (rough and (" (rough: " .. drops .. " in " .. kills .. " of your kills)") or (" (your " .. kills .. " kills)"))
        elseif text and kills > 0 then
          text = text .. " · " .. (drops == 0 and ("no drops in " .. kills .. " kill" .. (kills == 1 and "" or "s") .. " yet")
            or (drops .. " in " .. kills .. " kill" .. (kills == 1 and "" or "s") .. " so far"))
        end
        if text then
          -- (each: how many one drop gives on average, when it's more than one: Objectives.lua's 9th value)
          local x = { item = name, text = text, rate = chances and true or nil, mine = mine and true or nil, listed = listed and true or nil, each = tonumber(o[9]),
            unproven = (sure > 0 and sure == #mobs) and true or nil }   -- (every mob's rate was an unproven 100%)
          x.rows, x.kills, x.drops, x.allKills, x.allDrops = dropRows(mobs, npcs, listed, o[6], id)
          out[#out + 1] = x
        end
      end
    end
  end
  -- a quest that starts from an item: how often that drops
  local si = d.si
  if not label and si and si[1] == "i" and si[8] then
    local mobs, npcs, listed, sure = provenRates(si[3], si[6], si[8], si[7])
    local text = dropPhrase(mobs, listed)
    if text then
      local x = { item = tostring(si[2]), text = text, starts = true, listed = true, unproven = (sure > 0 and sure == #mobs) and true or nil }
      x.rows, x.kills, x.drops = dropRows(mobs, npcs, listed, si[7])
      out[#out + 1] = x
    end
  end
  return out
end
-- A tooltip section for a quest's drop rates ("" when nothing is known).
function RG.DropTip(id, label)
  local info = RG.DropInfo(id, label)
  if #info == 0 then return "" end
  local t = {}
  for _, x in ipairs(info) do
    t[#t + 1] = "|cffe6e6e6" .. x.item .. (x.starts and " (starts the quest)" or "") .. ":|r " .. GREY .. "drops " .. x.text .. "|r"
  end
  return "\n\n" .. GOLD .. "Drops:|r\n" .. table.concat(t, "\n")
end

-- ---------------------------------------------------------------------------------------------------------------------
-- What to look for: the NPC (a 3D model), or the item's icon
-- ---------------------------------------------------------------------------------------------------------------------
-- the quest's objective the planner points at (its kind and label), else its first one of that kind
local function objectiveOf(d, okind, label)
  if not (d and d.o) then return nil end
  local want = label and tostring(label):lower()
  local first
  for _, o in ipairs(d.o) do
    -- (an item to get before it, or what to make of them: GetFirst.lua)
    local fi = RG.FirstAsItem(o, label)
    if fi then return fi end
    if o.first and o.first.make and o.first.make == label then return o end
    if not okind or o[1] == okind then
      first = first or o
      local l = tostring(o[2] or ""):lower()
      if want and (l == want or want:find(l, 1, true) or (l ~= "" and l:find(want, 1, true))) then return o end
    end
    -- (an item made from another: the step says "Living Rot", or "Use the Mortar and Pestle to make Coagulated Rot")
    local mk = o[8] and o[1] == "i" and want
    if mk and (want:find(tostring(o[8][4]):lower(), 1, true) or want:find(tostring(o[2] or "?"):lower(), 1, true)) then return o end
    -- (an item to loot before the object is used: the step says "Samuel's Remains", the card shows Samuel Fipps)
    local fx = want and RG.FetchAsItem and RG.FetchAsItem(o)
    if fx and (not okind or okind == "i") and want == tostring(fx[2]):lower() then return fx end
  end
  return first
end
-- An object in the world (a chest, a wanted poster, a shrine): its model (ObjectModels.lua: the game's model file), else
-- an icon for its kind (WoW Forever's new objects, whose looks no open data has yet). Object types are the game's own.
local OBJ_ICON = {
  [2] = "Interface\\Icons\\INV_Misc_Note_01",       -- quest giver (a wanted poster, a note)
  [3] = "Interface\\Icons\\INV_Box_01",             -- chest (crates, sacks, a herb or vein)
  [9] = "Interface\\Icons\\INV_Misc_Book_09",       -- text (a book, a plaque)
  [8] = "Interface\\Icons\\Spell_Holy_MindVision",  -- spell focus (a moonwell, a campfire)
  [10] = "Interface\\Icons\\INV_Misc_Gear_01",      -- something to use
}
local OBJ_ICON_ELSE = "Interface\\Icons\\INV_Misc_Gear_01"
local function objectLook(oid, name)
  local l = oid and RG.OBJ_LOOK and RG.OBJ_LOOK[oid]
  if not l then return nil end
  return { file = (l[1] and l[1] > 0) and l[1] or nil, icon = OBJ_ICON[l[2]] or OBJ_ICON_ELSE, name = name }
end
-- { npc = id, file = model file id, name = label, icon = file id or path } for the thing to do now
local function lookFor(obj, it)
  local d = it and it.id and RG.QDATA and RG.QDATA[it.id]
  if not d then return nil end
  if it.act == "turnin" then
    local e = d.e
    if e and not e[5] and d.eo then return objectLook(d.eo, e[4]) end
    return e and { npc = e[5], name = e[4] } or nil
  elseif it.act == "pickup" then
    if d.s then return { npc = d.s[5], name = d.s[4] } end
    local si = d.si
    if si and si[1] == "o" then return objectLook(si[7], si[2]) end
    if si then
      local npc = si[6] and si[6][1]
      return { npc = npc, name = npc and si[3] and si[3][1] or si[2], icon = (si[1] == "i" and si[7]) and (GetItemIcon and GetItemIcon(si[7])) or nil, item = si[1] == "i" and si[2] or nil }
    end
    return nil
  end
  -- (an item somebody trades you, RG.TRADES: what to buy for them, then them)
  local t = RG.TRADES and RG.TRADES[it.id]
  if t then
    local tr, have, text = RG.TradeStep(it.id, t.label)
    if tr and text == it.label then
      if have then return { npc = tr.npc, name = tr.who } end
      return { name = tr.name, icon = GetItemIcon and GetItemIcon(tr.item) or nil, item = tr.name }
    end
  end
  -- (items somebody hands you first, GetFirst.lua: them)
  for _, o in ipairs(d.o or {}) do
    for _, x in ipairs(it.okind == "e" and o.first and o.first.items or {}) do
      if x.who and tostring(it.label):find(x[2], 1, true) then return { npc = x.npc, name = x.who } end
    end
  end
  local o = objectiveOf(d, it.okind, it.label)
  if not o then return nil end
  if o[1] == "o" then
    local l = objectLook(o[6], o[2])
    if l then l.obj = o; return l end
  end
  local npc = o[5] and o[5][1]
  local icon = (o[1] == "i" and o[6] and GetItemIcon) and GetItemIcon(o[6]) or nil
  return { npc = (o[1] ~= "o") and npc or nil, name = (npc and o[3] and o[3][1]) or o[2], icon = icon, item = o[1] == "i" and o[2] or nil, obj = o }
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The current step: a card under the tracker's header (it's part of the tracker, not a window of its own)
-- ---------------------------------------------------------------------------------------------------------------------
-- What to do (Do / Hand in / Pick up / Go), the quest, how far, and its objective with the progress (and a thin bar
-- for it); then where it is, a picture of the mob, item or quest giver to look for, why it's next; under those, across
-- the card, who drops its items: a mob a line with your kills, your drops and the rate; then what comes after. And a
-- Skip button. Folded, the tracker keeps only the first two lines. In the professions view it shows the profession
-- step you're on (RG.ProfFocus).
local MODEL_W, MODEL_H = 80, 92   -- the picture's panel (the model fills it)
local STRIP = 27   -- the strip across the card's top: what to do, the quest, how far
local ITEM_SIZE = 46   -- the quest item's button, in the picture's panel
-- People you can't see or talk to until you use an item: Anthion Harmon (16016) and Bodley (16033), the ghosts of the
-- Tier 0.5 chain, need the Extra-Dimensional Ghost Revealer (22115; RestedXP's Tier 0.5 guide has you use it before
-- every step with them). Their card keeps the model, with the item as a small button in its bottom-right corner (the
-- user's pick, 2026-12-06), while it's in your bags.
-- Emberstrife (10321), in Onyxia's attunement for the Horde, attacks unless you've used the Amulet of Draconic Subversion
-- (16787) first: it makes you a black dragonkin for 15 minutes (the user's report, 2026-12-07; Attunement.lua).
local SEE_WITH = { [16016] = 22115, [16033] = 22115, [10321] = 16787 }
local SEE_NAME = { [22115] = "Extra-Dimensional Ghost Revealer", [16787] = "Amulet of Draconic Subversion" }   -- (for when the game hasn't loaded the item yet)
local SEE_TIP = { [16787] = "Click: use it before you go near %s, or he attacks (you look like a black dragonkin for 15 minutes)" }
local SEE_SIZE, SEE_INSET = 24, 4
local function seeItem(npc, who)
  local id = npc and SEE_WITH[npc]
  if not id or RG.Opt("trackerItems") == false or RG.ItemCount(id) < 1 then return nil end
  return { id = id, link = "item:" .. id, name = RG.ItemName(id) or SEE_NAME[id], tex = RG.ItemIcon and RG.ItemIcon(id),
    tip = SEE_TIP[id] and SEE_TIP[id]:format(who or "him") or ("Click: use it to see " .. (who or "them")) }
end
local f, model
local cardH = 0
function RG.StepCardHeight() return (f and f:IsShown()) and cardH or 0 end
-- Skip what the card shows: a stop of your quests for an hour (it comes back after), or a route step (ticked:
-- /wp undo puts it back). "Never" stops suggesting the quests to pick up there.
local function afterSkip(what)
  if RG.ForgetNextStep then RG.ForgetNextStep() end
  if RG.SyncObjective then RG.SyncObjective(RG.Objective(true)) end
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.Notify then RG.Notify("Skipped: " .. what) end
end
local function routeKey(obj) return obj and obj.kind == "route" and obj.key and obj.key:match("^route:(.+)$") end
local function skipNow()
  local obj = RG.Objective and RG.Objective()
  if not obj then return end
  -- the tracker's Misc mode: a library book goes to the end (Library.lua); a quest line has one quest to do, no skip
  if obj.kind == "misc" then
    local what = obj.canSkip and RG.LibrarySkip and RG.LibrarySkip()
    if what then afterSkip(what .. " for now") else RG.Print("Nothing here to skip.") end
    return
  end
  local rk = routeKey(obj)
  -- the Ordered Guide's "Run" step (DungeonWeave.lua): not now, it's back a few levels later
  if obj.kind == "run" and obj.visit and RG.WeaveLater then
    RG.WeaveLater(obj.visit)
    afterSkip(tostring(RG.WeaveName(obj.visit)) .. " for now")
    return
  end
  if obj.manual and RG.PickManually then
    -- one you picked yourself: back to what the plan says. When it's one of the plan's own stops, the plan would only
    -- bring the same stop straight back, so that stop is skipped too (below)
    RG.PickManually(nil)
    if not obj.stop then afterSkip("your pick (" .. tostring(obj.qtitle or obj.text or "") .. ")") return end
  end
  if rk and RG.TickStep then RG.TickStep(rk, obj.text); afterSkip((obj.text or "this step") .. " (/wp undo brings it back)")
  elseif obj.kind == "shop" and obj.shopKey then
    -- the shopping stop: not again for this zone
    RG.db.shopDone = RG.db.shopDone or {}
    RG.db.shopDone[obj.shopKey] = true
    afterSkip(obj.qtitle or "the shopping stop")
  elseif obj.stop and RG.SkipStop then
    RG.SkipStop(obj.stop)
    local after = RG.Objective(true)
    if after and after.key == obj.key then
      -- nothing else to go to, so the same stop came straight back. The ordered guide: this stop was all that's left of
      -- the route step you're on, so skip the step and move on to the next one
      local r = RG.TrackerView and RG.TrackerView() == "guide" and RG.CurrentRouteEntry and RG.CurrentRouteEntry()
      local cur = r and RG.NextStep and RG.NextStep(r)
      local key = r and (r.zone .. "|" .. r.from)
      local zone = RG.ListZone and RG.ListZone()
      local was = zone and RG.ListLeave and RG.ListLeave()
      if was then
        -- (...when that gives the card something else: the next zone too far above you, the ranking can bring back the
        -- same zone and stop, and the route step is ticked below as before: Sarkoth, at level 1 in the Valley of Trials)
        -- (and on past a zone with nothing for you, as the list does by itself once the card has been empty a moment:
        -- standing still that wait was minutes, on "All done here" with no card and no Unskip. Tirisfal Glades, all
        -- done, after Silverpine at 16; the user, 2026-12-19)
        local moved = RG.Objective(true)
        for _ = 1, 20 do
          local work = moved ~= nil and (moved.stop ~= nil or (moved.kind ~= nil and moved.kind ~= "route"))
          if work or not (RG.ListZone and RG.ListZone()) then break end
          RG.ListLeave()
          moved = RG.Objective(true)
        end
        if moved and moved.key == obj.key then RG.ListBack(was); was = nil; RG.Objective(true) end
      end
      if was then
        -- (the Ordered Guide on its planned order of zones: this stop was all the zone had left, so the guide moves on to
        -- the next zone now, as it does once a zone is done, and the stop stays skipped for its hour. A route step ticked
        -- here kept a hand-in ready in your log all the same: The Hidden Niche on Fenris Isle, among mobs above you, came
        -- straight back. The user's report, 2026-12-19. Unskip brings back the stop and the zone.)
        if RG.lastStopSkip then RG.lastStopSkip.list = was end
        local nowZone = RG.ListZone and RG.ListZone()
        afterSkip((obj.qtitle or "this stop") .. " for an hour")
        RG.Print("Nothing else to do in " .. tostring(zone) .. " for now"
          .. ((nowZone and nowZone ~= zone) and (", so on to " .. nowZone) or ", so on to the next zone") .. ". Unskip brings it back.")
      elseif r and RG.GuideWide and RG.GuideWide() and RG.TickStep then
        -- (the guide plans its whole zone: this stop was all that's left of it, so the route step its quests belong
        -- to is skipped, each of them if they're from more than one, and the guide moves on to the next zone)
        local ids, ticked = {}, false
        for _, it in ipairs(obj.stop.items or {}) do if it.id then ids[it.id] = true end end
        for i, list in pairs((RG.STEP_QUESTS and RG.STEP_QUESTS[key]) or {}) do
          local mine = false
          for _, id in ipairs(list) do if ids[id] then mine = true end end
          if mine and not RG.StepIsDone(r, i) then
            if not ticked and RG.UnskipStop then RG.UnskipStop() end
            RG.TickStep(key .. "#" .. i, RG.STEPS[key] and RG.STEPS[key][i] or ""); ticked = true
          end
        end
        if ticked then afterSkip("this step (/wp undo brings it back)")
        else
          afterSkip((obj.qtitle or "this stop") .. " for an hour")
          RG.Print("Nothing else to go to in " .. tostring(r.zone) .. ", so it stays the current step.")
        end
      elseif cur and RG.TickStep then
        -- (the stop's own skip is taken back, so /wp undo brings back the step)
        if RG.UnskipStop then RG.UnskipStop() end
        RG.TickStep(key .. "#" .. cur, RG.STEPS[key] and RG.STEPS[key][cur] or "")
        afterSkip("this step (/wp undo brings it back)")
      else
        afterSkip((obj.qtitle or "this stop") .. " for an hour")
        RG.Print("Nothing else to go to" .. ((RG.TrackerView and RG.TrackerView() == "zone" and RG.FollowZone and RG.FollowZone()) and (" in " .. RG.FollowZone()) or "") .. ", so it stays the current step.")
      end
    else afterSkip((obj.qtitle or "this stop") .. " for an hour") end
  else RG.Print("Nothing here to skip.") end
end
RG.SkipCurrentStep = skipNow   -- (the main window's Route page has a Skip step button too)
local function skipMenu()
  local obj = RG.Objective and RG.Objective()
  local e = {}
  if obj and obj.kind == "run" and obj.visit then
    local name = tostring(RG.WeaveName(obj.visit))
    e[#e + 1] = { "Not now (back in a few levels)", skipNow }
    e[#e + 1] = { "Skip " .. name .. " for good", function() RG.WeaveSkip(obj.visit); afterSkip(name) end }
  elseif routeKey(obj) then e[#e + 1] = { "Skip this route step (/wp undo brings it back)", skipNow }
  elseif obj and obj.stop then
    e[#e + 1] = { "Skip this stop for an hour", skipNow }
    local seen = {}
    for _, it in ipairs(obj.stop.items or {}) do
      if it.act == "pickup" and it.id and not seen[it.id] and RG.IgnoreQuest then
        seen[it.id] = true
        e[#e + 1] = { "Never suggest " .. tostring(it.title) .. " again", function() RG.IgnoreQuest(it.id); afterSkip(tostring(it.title)) end }
      end
    end
    -- (a quest the guide collects for a dungeon: not running that dungeon leaves all of its quests out)
    local dn = {}
    for _, it in ipairs(obj.stop.items or {}) do
      if it.dungeon and not dn[it.dungeon] and RG.WeaveSkip then
        dn[it.dungeon] = true
        local name = it.dungeon
        e[#e + 1] = { "Not running " .. name .. ": skip it for good", function() RG.WeaveSkip(name); afterSkip(name) end }
      end
    end
  end
  if #e <= 1 then skipNow() return end
  if RG.ShowMenu then RG.ShowMenu(e, "Current step") end
end
RG.StepViewSkip = skipNow
RG.StepViewSkipMenu = skipMenu   -- (right-click on Skip; the harness's checks open it)

local function inInstance() return IsInInstance and select(1, IsInInstance()) and true or false end
local function newText(parent, size, kind)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  if RG.Font then RG.Font(fs, kind or "medium", size) else fs:SetFontObject("GameFontHighlightSmall") end
  fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
  return fs
end
local function build()
  if f then return f end
  local t = _G.WaypathTracker
  if not t then return nil end
  f = CreateFrame("Button", "WaypathStepView", t)
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  -- the step you're on: a block a shade lighter than the tracker (no box round it), what to do and the quest on its
  -- top line
  local P = RG.TPAL
  if RG.TFramed then RG.TFramed(f, P.box, nil) end
  local strip = f:CreateTexture(nil, "BACKGROUND", nil, -6); strip:SetPoint("TOPLEFT", 1, -1); strip:SetPoint("TOPRIGHT", -1, -1); strip:SetHeight(STRIP - 1)
  strip:SetColorTexture(P.strip[1], P.strip[2], P.strip[3], 1)
  local rule = f:CreateTexture(nil, "BORDER"); rule:SetPoint("TOPLEFT", 1, -STRIP); rule:SetPoint("TOPRIGHT", -1, -STRIP); rule:SetHeight(1)
  rule:SetColorTexture(0, 0, 0, 0)
  local hl = f:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.02)
  if RG.TrackerDragFrom then RG.TrackerDragFrom(f) end
  -- what to do (a small brass-edged tag), the quest in Marcellus gold, how far
  f.chipF = CreateFrame("Frame", nil, f); f.chipF:SetHeight(15); f.chipF:SetPoint("TOPLEFT", 8, -6)
  if RG.TFramed then RG.TFramed(f.chipF, P.chip, nil) end
  f.verb = newText(f.chipF, 9.5, "semibold"); f.verb:SetPoint("CENTER", 0, 0); f.verb:SetJustifyH("CENTER")
  f.dist = newText(f, 11.5, "semibold"); f.dist:SetPoint("TOPRIGHT", -8, -8); f.dist:SetJustifyH("RIGHT"); f.dist:SetTextColor(P.light[1], P.light[2], P.light[3])
  f.title = f:CreateFontString(nil, "OVERLAY"); f.title:SetJustifyH("LEFT"); f.title:SetJustifyV("MIDDLE")
  if RG.TDisplayFont then RG.TDisplayFont(f.title, 14) else RG.Font(f.title, "semibold", 13) end
  f.title:SetPoint("LEFT", f.chipF, "RIGHT", 8, 0); f.title:SetPoint("RIGHT", f.dist, "LEFT", -6, 0)
  f.title:SetWordWrap(false); f.title:SetTextColor(P.ink[1], P.ink[2], P.ink[3]); f.title:SetShadowColor(0, 0, 0, 0.9); f.title:SetShadowOffset(1, -1)
  -- the objective and its progress (more lines are added beside it for a quest with several)
  f.prog = newText(f, 12, "semibold"); f.prog:SetJustifyH("RIGHT")
  f.obj = newText(f, 12); f.obj:SetWordWrap(false)
  f.obj:SetTextColor(P.ink[1], P.ink[2], P.ink[3])
  -- details: the picture (a 3D model of the NPC, or an icon) in a dark panel with a brass edge, and beside it where,
  -- drops and how. (Not round: the game draws a model in its frame's rectangle, so a round ring let arms and yawns
  -- stick out past it, and a box small enough to stay inside the ring made the model tiny.)
  f.pic = CreateFrame("Frame", nil, f); f.pic:SetSize(MODEL_W, MODEL_H); f.pic:SetPoint("TOPLEFT", 8, -(STRIP + 8))
  if RG.TFramed then RG.TFramed(f.pic, P.dark, P.ring) end
  f.icon = f.pic:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(46, 46); f.icon:SetPoint("CENTER"); f.icon:Hide()
  f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.picName = newText(f, 9); f.picName:SetPoint("TOP", f.pic, "BOTTOM", 0, -3); f.picName:SetWidth(MODEL_W + 8); f.picName:SetJustifyH("CENTER")
  f.picName:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
  f.body = newText(f, 11); f.body:SetSpacing(2); f.body:SetTextColor(P.ink[1], P.ink[2], P.ink[3])
  -- what comes after; Skip (red, like the game's close buttons) sits in the strip with the step it skips, not down by
  -- "Next", where it read as skipping what comes next
  f.line = f:CreateTexture(nil, "ARTWORK"); f.line:SetHeight(1); f.line:SetColorTexture(P.line[1], P.line[2], P.line[3], 1)
  f.skip = CreateFrame("Button", nil, f); f.skip:SetSize(40, 17); f.skip:SetPoint("TOPRIGHT", -5, -5); f.skip:Hide()   -- (shown by the layout, which moves the distance over)
  f.skip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  if RG.TFramed then RG.TFramed(f.skip, P.red, P.redEdge) end
  local sbg = f.skip:CreateTexture(nil, "ARTWORK"); sbg:SetPoint("TOPLEFT", 1, -1); sbg:SetPoint("BOTTOMRIGHT", -1, 1); sbg:SetColorTexture(0.80, 0.60, 0.28, 0);
  f.skip.label = newText(f.skip, 10.5, "semibold"); f.skip.label:SetPoint("CENTER", 0, 0); f.skip.label:SetJustifyH("CENTER"); f.skip.label:SetText("Skip")
  f.skip.label:SetTextColor(P.gold[1], P.gold[2], P.gold[3])
  f.skip:SetScript("OnClick", function(_, button)
    -- (the Gear Guide view: on to the next slot's upgrade, GearTrack.lua)
    if f.gear then if RG.GearSkipFocus then RG.GearSkipFocus() end return end
    if button == "RightButton" then skipMenu() else skipNow() end
  end)
  f.skip:SetScript("OnEnter", function(self)
    sbg:SetColorTexture(0.80, 0.60, 0.28, 0.14)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if f.gear then
      GameTooltip:AddLine("Skip this upgrade", 1, 0.93, 0.74)
      GameTooltip:AddLine("Click: on to the next slot. This one comes back when you level up, put on something else there, or a better piece turns up.", 1, 1, 1, true)
      GameTooltip:AddLine("Unskip brings back the last one, and a click on a slot's box under Slots brings that one back.", 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
      return
    end
    GameTooltip:AddLine("Skip this step", 1, 0.93, 0.74)
    if f.book then
      GameTooltip:AddLine("Click: on to the next one. It comes back at the end, or with a click on it in the list.", 1, 1, 1, true)
      GameTooltip:Show()
      return
    end
    GameTooltip:AddLine("Click: skip it (a stop of your quests for an hour; a route step until /wp undo)", 1, 1, 1, true)
    GameTooltip:AddLine("Right-click: never suggest a quest here again", 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("Skipped something by mistake? /wp undo brings back the last skip.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  f.skip:SetScript("OnLeave", function() sbg:SetColorTexture(0.80, 0.60, 0.28, 0); GameTooltip:Hide() end)
  -- Unskip, beside Skip (brass, not red): only while there's a skip to take back (what /wp undo does)
  f.unskip = CreateFrame("Button", nil, f); f.unskip:SetSize(52, 17); f.unskip:Hide()
  if RG.TFramed then RG.TFramed(f.unskip, P.chip, P.ring) end
  local ubg = f.unskip:CreateTexture(nil, "ARTWORK"); ubg:SetPoint("TOPLEFT", 1, -1); ubg:SetPoint("BOTTOMRIGHT", -1, 1); ubg:SetColorTexture(0.80, 0.60, 0.28, 0)
  f.unskip.label = newText(f.unskip, 10.5, "semibold"); f.unskip.label:SetPoint("CENTER", 0, 0); f.unskip.label:SetJustifyH("CENTER"); f.unskip.label:SetText("Unskip")
  f.unskip.label:SetTextColor(P.light[1], P.light[2], P.light[3])
  f.unskip:SetScript("OnClick", function()
    GameTooltip:Hide()
    if f.gear then if RG.GearUnskipLast then RG.GearUnskipLast() end return end
    if SlashCmdList.WAYPATH then SlashCmdList.WAYPATH("undo") end
    if RG.ForgetNextStep then RG.ForgetNextStep() end
    if RG.SyncObjective then RG.SyncObjective(RG.Objective(true)) end
    if RG.RefreshTracker then RG.RefreshTracker() end
  end)
  f.unskip:SetScript("OnEnter", function(self)
    ubg:SetColorTexture(0.80, 0.60, 0.28, 0.14)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Unskip", 1, 0.93, 0.74)
    if f.gear then
      GameTooltip:AddLine("Bring back what you skipped last: " .. tostring(RG.GearUndoableSkip and RG.GearUndoableSkip() or "nothing"), 1, 1, 1, true)
    else
      GameTooltip:AddLine("Bring back what you skipped last: " .. tostring(RG.UndoableSkip and RG.UndoableSkip() or "nothing"), 1, 1, 1, true)
      GameTooltip:AddLine("/wp undo does the same.", 0.8, 0.8, 0.8, true)
    end
    GameTooltip:Show()
  end)
  f.unskip:SetScript("OnLeave", function() ubg:SetColorTexture(0.80, 0.60, 0.28, 0); GameTooltip:Hide() end)
  f.foot = newText(f, 11); f.foot:SetPoint("BOTTOMLEFT", 8, 8); f.foot:SetPoint("RIGHT", -8, 0); f.foot:SetWordWrap(false)
  f.foot:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
  -- click: the arrow to it; right-click: skip, and more
  f:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      if self.noSkip then return end
      if self.gear then if RG.GearSkipFocus then RG.GearSkipFocus() end return end
      if not self.prof then skipNow() end
      return
    end
    -- (a step that's done with a click, not a trip: putting on a piece from your bags)
    if self.act then self.act() return end
    if self.wp and RG.Follow then RG.Follow(self.wp) return end
    -- (the page of what the Gear Guide goes for: Current Gear, Gear Sets or Tier Sets)
    if self.gear then if RG.GearOpenGoalPage then RG.GearOpenGoalPage() elseif RG.ShowTab then RG.ShowTab("guide") end end
  end)
  f:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(self.tipTitle or "The current step", 1, 0.93, 0.74, true)
    if self.tipText then GameTooltip:AddLine(self.tipText, 0.8, 0.82, 0.85, true) end
    -- who drops its items: every mob, with your kills and the rate (green: the data's; gold: counted by you)
    for _, r in ipairs(self.tipRows or {}) do
      if r[2] then GameTooltip:AddDoubleLine(r[1], r[2], 0.9, 0.9, 0.9, r[3] and 0.94 or 0.12, r[3] and 0.78 or 1, r[3] and 0.37 or 0)
      else GameTooltip:AddLine(r[1], 0.80, 0.60, 0.28) end
    end
    GameTooltip:AddLine("Click: " .. (self.actTip or "the arrow to it") .. ((self.prof or self.noSkip) and "" or "  ·  Right-click: skip it"), 1, 1, 1, true)
    if self.noSkip then -- (nothing to skip)
    elseif self.gear then
      GameTooltip:AddLine("A skipped slot comes back when you level up, put on something else there or a better piece turns up.", 0.8, 0.8, 0.8, true)
    elseif not self.prof then GameTooltip:AddLine("Skipped something by mistake? /wp undo brings back the last skip.", 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:Hide()
  return f
end

-- the model: asked for once per NPC (or object model file), checked a moment later (the game may still be fetching it);
-- the icon otherwise
local modelTry = 0
-- NPCs whose display is a druid form's customizable model (the client's ChrModel table: Ursangous has 2281, the Bear
-- Form's): a model frame draws it with no skin, all white. Drawn instead as a plain creature display with the same model
-- file and skin (client CreatureDisplayInfo, build 1.60.1).
local LOOK_AS = { [12678] = 148717 }
local function showModel(npc, icon, file, display)
  if npc and LOOK_AS[npc] and not display then display = LOOK_AS[npc] end
  -- (a creature by its NPC ID, or by its display ID when that's what is known: a dungeon's boss; an object by its model
  -- file)
  local key = (display and ("display:" .. display)) or npc or (file and ("file:" .. file)) or nil
  local function load(m)
    if display and m.SetDisplayInfo then return pcall(m.SetDisplayInfo, m, display) end
    if npc then return pcall(m.SetCreature, m, npc) end
    return pcall(m.SetModel, m, file)
  end
  if key and not inInstance() then
    if not model then
      local ok, m = pcall(CreateFrame, "DressUpModel", nil, f.pic)
      -- (the whole panel, inside its edge)
      if ok and m then
        model = m; m:SetPoint("TOPLEFT", 1, -1); m:SetPoint("BOTTOMRIGHT", -1, 1)
        -- The game sets a model's camera again when it has loaded (a creature can take a moment: the server is asked),
        -- and the camera stays fixed at the size the frame had then. A panel that grew or shrank after that showed the
        -- middle of the creature magnified (Thylaen's legs). So: the whole body again once loaded, and again whenever
        -- the panel's size on screen has changed and settled.
        local function fit(self)
          pcall(function()
            if self.SetPortraitZoom then self:SetPortraitZoom(0) end
            if self.SetPosition then self:SetPosition(0, 0, 0) end
            if self.SetFacing then self:SetFacing(0.45) end
            -- a model with no whole-body camera of its own is framed too close by the game (Hyacinth: her legs and
            -- nothing else): the camera further back, by how much its model needs (ModelCams.lua, by model file)
            if self.SetCamDistanceScale then
              local fid = self.GetModelFileID and self:GetModelFileID()
              self:SetCamDistanceScale((fid and RG.MODEL_CAM and RG.MODEL_CAM[fid]) or 1)
            end
          end)
        end
        m:SetScript("OnModelLoaded", fit)
        local lastFit, settle, acc = nil, 0, 0
        m:HookScript("OnShow", function() lastFit, settle = nil, 0.3 end)
        local function watch(self, dt)
          acc = acc + dt
          if acc < 0.1 then return end
          acc = 0
          local es, wd, ht = self:GetEffectiveScale(), self:GetWidth(), self:GetHeight()
          if type(es) ~= "number" or type(wd) ~= "number" or type(ht) ~= "number" then return end
          local key = es * (wd + ht * 1000)
          if lastFit == nil then lastFit = key return end
          if math.abs(key - lastFit) > 0.5 then lastFit, settle = key, 0.25 return end   -- still changing: wait
          if settle > 0 then settle = settle - 0.1; if settle <= 0 then fit(self) end end
        end
        m:HookScript("OnUpdate", (RG.PerfWrap and RG.PerfWrap("step model fit", watch)) or watch)
      end
    end
    if model and model.SetCreature and (npc or (display and model.SetDisplayInfo) or (file and model.SetModel)) then
      if model.cur ~= key then
        model.cur, modelTry = key, 0
        if model.ClearModel then pcall(model.ClearModel, model) end
        local ok = load(model)
        if ok then
          if model.SetPortraitZoom then pcall(model.SetPortraitZoom, model, 0) end
          if model.SetFacing then pcall(model.SetFacing, model, 0.45) end
          -- not there yet? look again shortly, twice at most; then the icon
          local function check()
            if not (model and model.cur == key) then return end
            local okF, fid = false, nil
            if model.GetModelFileID then okF, fid = pcall(model.GetModelFileID, model) end
            if okF and (not fid or fid == 0) and modelTry < 2 then
              modelTry = modelTry + 1; load(model); C_Timer.After(1, check)
            elseif okF and (not fid or fid == 0) then
              model.bad = model.bad or {}; model.bad[key] = true; model:Hide()
              if icon then f.icon:SetTexture(icon); f.icon:Show() end
            end
          end
          if C_Timer and C_Timer.After then C_Timer.After(0.6, check) end
        else model.cur = nil end
      end
      if model.cur == key and not (model.bad and model.bad[key]) then model:Show(); f.icon:Hide(); return true end
    end
  end
  if model then model:Hide() end
  if icon then f.icon:SetTexture(icon); f.icon:Show() else f.icon:Hide() end
  return icon ~= nil
end

local VERB = { turnin = { "Hand in", { 0.55, 0.88, 0.64 } }, pickup = { "Pick up", { 0.80, 0.60, 0.28 } }, doing = { "Do", { 0.62, 0.83, 1 } } }
local function zoneName(map)
  if RG.MapZone and RG.MapZone(map) then return RG.MapZone(map) end
  local i = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  return i and i.name
end
local function plain(t) return ((t or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- How to do a quest in your log, in the game's own words: the objectives summary of its quest log entry ("Fill the
-- Hardened Flasket at the moonwell..."). The game only gives it for the selected entry: it's selected for a moment and
-- your selection put back. Asked once per quest (the words never change).
local questText = {}
function RG.QuestObjectivesText(id)
  if not id then return nil end
  if questText[id] ~= nil then return questText[id] or nil end
  if not GetQuestLogQuestText then return nil end
  local QL = C_QuestLog or {}
  local byIndex = SelectQuestLogEntry and GetQuestLogSelection
  local byId = QL.SetSelectedQuest and QL.GetSelectedQuest
  if not (byIndex or byId) then return nil end
  local idx
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do if q.id == id then idx = q.idx break end end
  if not idx then return nil end   -- (not in your log: asked again once it is)
  local ok, text = pcall(function()
    local objectives
    if byIndex then
      local sel = GetQuestLogSelection()
      SelectQuestLogEntry(idx)
      objectives = select(2, GetQuestLogQuestText(idx))
      if sel ~= idx then SelectQuestLogEntry(sel or 0) end
    else
      local sel = QL.GetSelectedQuest()
      QL.SetSelectedQuest(id)
      objectives = select(2, GetQuestLogQuestText(idx))
      if sel ~= id then QL.SetSelectedQuest(sel or 0) end
    end
    return objectives
  end)
  text = ok and type(text) == "string" and text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "") or ""
  questText[id] = text ~= "" and text or false
  return questText[id] or nil
end
-- (a long one cut at a word, the whole of it in the card's tooltip)
local function shortText(t, n)
  if #t <= n then return t end
  return (t:sub(1, n):gsub("%s+%S*$", "")) .. "..."
end

-- An objective's item that can be bought on the Auction House (RG.QuestItemOnAH): "AH" and what the ones still to get
-- cost there, for a small line of its own under the objective (beside the count, it pushed the objective's words out
-- of a narrow tracker); with the price of one and where it's from for the card's
-- tooltip. nil for anything else, and once the line is done. No price known yet: "AH" alone (opening the AH checks it).
local AH_TAG = "|cffc9b88fAH|r"
local function ahTag(qid, l)
  if not (l and l.item and not l.done and RG.QuestItemOnAH and RG.QuestItemOnAH(qid, l.item)) then return nil end
  local left = math.max(1, (tonumber(l.need) or 1) - (tonumber(l.have) or 0))
  local name = RG.ItemName(l.item) or l.label or "?"
  local fmt = RG.MoneyShort or RG.Money
  local p, src, rec
  if RG.Price and RG.db and RG.db.prices then p, src, rec = RG.Price(l.item) end
  if not p then return { text = AH_TAG .. "  |cff9a8a6ano price yet|r", name = (left > 1 and (left .. " ") or "") .. name, tip = "no price yet: open the Auction House" } end
  local from = (src == "market" or src == "scan") and ((rec and rec.src) and "shared by another player" or "your scans") or tostring(src)
  return { text = AH_TAG .. "  |cffb0a58a" .. fmt(p * left) .. "|r" .. (left > 1 and ("|cff9a8a6a for " .. left .. "|r") or ""), name = (left > 1 and (left .. " ") or "") .. name,
    tip = (left > 1 and (fmt(p) .. " each, " .. fmt(p * left)) or fmt(p)) .. "  (" .. from .. ")" }
end

-- The Gear Guide's card when its piece comes from a quest (GearChain.lua's quest to do now, p.quest): the quest's own
-- card, as the quest view draws it (its objectives with their progress, where, a picture, who drops what it wants),
-- the piece in the footer and, when a later quest gives it, that quest under the lines. (The user's pick, 2026-12-06:
-- the card showed the piece and one line for the quest; the quest and its objectives say more.)
local function gearQuestInfo(p)
  local now = p.quest
  local id = now.id
  local zone = now.wp and zoneName(now.wp[1])
  local place = now.where and tostring(now.where) or nil
  local lines, it, where, why, whyFull, buys
  if now.inLog and now.verb ~= "Hand in" then
    -- (read afresh: the errands are kept a few seconds, the counts change with every kill)
    lines = {}
    -- each objective still to do says where it's done on a small line under it ("Lord Incendius · Blackrock Depths"),
    -- and a click on it is the arrow there (the user's report, 2026-12-15: Three Kings of Flame's card didn't say where
    -- its items drop, showed three of its four, and every click went to Blackrock Depths)
    local placed = false
    for i, l in ipairs(RG.QuestObjectiveLines and RG.QuestObjectiveLines(id) or {}) do
      local c = {}
      for k, v in pairs(l) do c[k] = v end
      local pl = (not l.done) and RG.QuestObjectivePlace and RG.QuestObjectivePlace(id, l) or nil
      if pl and pl.wp then
        local pz = zoneName(pl.wp[1])
        c.wp, placed = pl.wp, true
        if pl.verb == "Buy" and pl.buy == "vendor" then
          c.place = "Buy" .. (pl.cost and (" " .. pl.cost .. "g") or "") .. (pz and (" · " .. pz) or "")
          c.placeTip = tostring(pl.who or pl.where) .. (pz and (", " .. pz) or "")
          buys = buys or {}
          buys[#buys + 1] = { item = l.label, pl = pl, wp = pl.wp }
        elseif pl.verb == "Buy" then
          c.place, c.placeTip = "Auction House", "the Auction House" .. (pz and (", " .. pz) or "")
        elseif pl.verb == "Get" then
          c.place, c.placeTip = tostring(pl.where), tostring(pl.where)
        else
          -- (where first: on a narrow tracker the line is cut, and who drops it is in its table under the picture)
          local at = pl.place or pz
          c.place = (pl.who and at and (at .. " · " .. pl.who)) or pl.who or at
          c.placeTip = (pl.who and at and (pl.who .. ", " .. at)) or c.place
        end
        if pl.note then c.placeTip = (c.placeTip or "") .. "\n" .. pl.note end
      end
      lines[i] = c
    end
    local left
    for _, l in ipairs(lines) do if not l.done then left = l break end end
    it = { id = id, act = "doing", label = left and left.label, okind = left and left.okind }
    -- (each line says its own place: not the first one's again under them; the quest log's words are the tooltip's,
    -- the user's pick of 2026-12-15: on the card it only took up room)
    if not placed then where = zone and (zone .. ((place and place ~= zone) and (": " .. place) or "")) or place end
    if (now.verb == "Get" or now.buy) and not placed then
      -- (a Tier 0 piece it wants, something to buy: where it comes from)
      why = plain(RG.QuestNowWords and RG.QuestNowWords(now) or "")
    end
    whyFull = RG.QuestObjectivesText and RG.QuestObjectivesText(id) or nil
  else
    -- (to pick up or hand in: who, the zone under it)
    local hand = now.inLog and true or false
    it = { id = id, act = hand and "turnin" or "pickup" }
    lines = { { text = (hand and "Hand in" or "Pick up") .. (place and ((hand and " to " or " from ") .. place) or "") } }
    where = zone
    if now.level then why = "You can take it at level " .. now.level .. "." end
  end
  if p.more then whyFull = (whyFull and (whyFull .. "\n\n") or "") .. p.more end
  -- (the quest that gives the piece comes later: which; "Bring ..." at the one that gives it is in its objectives)
  -- (going for Tier 0.5 the tracker lists the chain's quests, with the pieces under the ones that give them: the card is
  -- the quest's alone, no piece it doesn't give and no Skip, as a quest of a chain can't be skipped: the user, 2026-12-28)
  local nextText, nextLabel = tostring(p.name or "") .. (p.slot and ("  |cff9a8a6a" .. tostring(p.slot) .. "|r") or ""), p.gives and "Gives" or "For"
  if p.chain then nextText = p.givesText end
  local after = (not p.gives) and (not p.chain) and p.note and tostring(p.note):gsub("^Then ", "|cffcc9947Then|r ") or nil
  return { verb = p.verb, col = { GOLDC[1], GOLDC[2], GOLDC[3] }, title = tostring(now.name), gear = p, questCard = true, wp = p.wp,
    lines = #lines > 0 and lines or nil, it = it, where = where, why = why or "", whyFull = whyFull, also = after, buys = buys,
    skip = not p.chain, act = p.act, actTip = p.actTip or (p.wp and "the arrow to it") or p.page or "the Gear Guide page", tipTitle = tostring(now.name),
    next = nextText, nextLabel = nextLabel }
end

-- The Gear Guide's card when its piece drops from a boss (GearTrack.lua's p.drops: a dungeon's boss, a raid's): the
-- boss as the card's picture, where a quest's card has whoever to look for; each boss that has it a line, with its
-- chance on the right and a bar for it; the dungeon under them; and the piece under a rule, with what it replaces.
-- (The user's pick, 2026-12-10: the card named the dungeon and no more.)
local function gearBossInfo(p)
  local first = p.drops[1]
  local lines, rows = {}, { { "Drops from" } }
  -- (how many times you've killed each while going for the piece, GearTrack.lua: the first boss's on the dungeon's line
  -- under the bars, another's on its own line)
  local function kills(d) return (RG.GearKills and RG.GearKills(p.id, d.who)) or 0 end
  for i, d in ipairs(p.drops) do
    local ch = RG.TierChance and RG.TierChance(d.chance)
    local k = kills(d)
    if i <= 3 then
      lines[#lines + 1] = { text = d.who .. ((d.place ~= first.place) and ("  |cff9a8a6a" .. d.place .. "|r") or "") ..
        ((i > 1 and k > 0) and ("|cff9a8a6a  ·  " .. k .. (k == 1 and " kill" or " kills") .. "|r") or ""), prog = ch,
        frac = d.chance and math.max(0, math.min(1, d.chance / 100)) or nil }
    end
    rows[#rows + 1] = { "  " .. d.who .. ", " .. d.place .. (k > 0 and ("  (" .. k .. (k == 1 and " kill" or " kills") .. ")") or ""), ch or "chance not known", true }
    if ch then rows.rated = true end
  end
  local k1 = kills(first)
  local where = first.place .. (k1 > 0 and ("|cff9a8a6a  ·  " .. (k1 == 1 and "killed once" or ("killed " .. k1 .. " times")) .. "|r") or "")
  -- (the chances are Classic's, as the dungeon's page says of its own)
  if rows.rated then rows[#rows + 1] = { "Drop chances are Classic's; WoW Forever's may differ." } end
  return { verb = p.verb, col = { GOLDC[1], GOLDC[2], GOLDC[3] }, title = "|cffc9b88f" .. tostring(p.slot or "") .. "|r", gear = p, bossCard = true, wp = p.wp,
    lines = lines, where = where, bossLook = { npc = first.npc, display = first.display }, dropRows = rows,
    skip = true, act = p.act, actTip = p.actTip or (p.wp and "the arrow to it") or p.page or "the Gear Guide page", tipTitle = p.plainName,
    whyFull = tostring(p.slot) .. ": " .. tostring(p.replaces) .. ((p.extra and p.extra ~= "materials") and ("\n" .. p.extra) or "") .. (p.more and ("\n" .. plain(p.more)) or "") }
end

-- What the card says, from the current objective (RG.Objective), or the profession step in the professions view.
local function cardInfo()
  if RG.TrackerView and RG.TrackerView() == "prof" then
    local p = RG.ProfFocus and RG.ProfFocus()
    if not p then return nil end
    return { verb = p.verb, col = { GOLDC[1], GOLDC[2], GOLDC[3] }, title = p.title, line = p.line, wp = p.wp, where = p.where,
      why = p.why, next = p.next, prof = true }
  end
  -- the Gear Guide view: the first slot's upgrade (GearTrack.lua): the slot along the top with its gain on the right, the
  -- item under it (drawGear)
  if RG.TrackerView and RG.TrackerView() == "gear" then
    local p = RG.GearFocus and RG.GearFocus()
    if not p then return nil end
    if p.quest and p.quest.id then return gearQuestInfo(p) end
    if p.drops and p.drops[1] then return gearBossInfo(p) end
    return { verb = p.verb, col = { GOLDC[1], GOLDC[2], GOLDC[3] }, title = "|cffc9b88f" .. tostring(p.slot or "") .. "|r", gear = p, wp = p.wp,
      skip = true, act = p.act, actTip = p.actTip or (p.wp and "the arrow to it") or p.page or "the Gear Guide page", tipTitle = p.plainName,
      whyFull = tostring(p.slot) .. ": " .. tostring(p.replaces) .. "\n" .. tostring(p.verb) .. " " .. plain(p.how) ..
        (p.cost and ("  ·  " .. plain(p.cost)) or "") .. ((p.extra and p.extra ~= "materials") and ("  ·  " .. p.extra) or "") .. (p.more and ("\n" .. plain(p.more)) or "") }
  end
  local obj = RG.Objective and RG.Objective()
  if not obj then return nil end
  -- the library books (Library.lua), which write their own card
  if obj.card then
    local c = obj.card
    return { verb = c.tag, col = { GOLDC[1], GOLDC[2], GOLDC[3] }, title = c.title, obj = obj, wp = obj.wp, dist = obj.dist, bossLook = c.pic,
      where = table.concat(c.lines, "\n"), next = obj.nextText, skip = obj.canSkip, noSkip = not obj.canSkip, book = true }
  end
  local it = obj.stop and obj.stop.items and obj.stop.items[1]
  local v = (it and VERB[it.act]) or (obj.kind == "route" and obj.act and VERB[obj.act]) or ((obj.kind == "route" or obj.kind == "pick") and { "Go", { 0.80, 0.60, 0.28 } }) or (obj.kind == "dungeon" and { "In", { 0.62, 0.83, 1 } }) or (obj.kind == "run" and { "Run", { 0.74, 0.68, 1 } })
    or (obj.kind == "goal" and { "Goal", { 0.80, 0.60, 0.28 } }) or (obj.kind == "prep" and { "Prep", { 0.74, 0.68, 1 } }) or (obj.kind == "raid" and { "Raid", { 0.74, 0.68, 1 } }) or (obj.kind == "misc" and { "Quest", { 0.80, 0.60, 0.28 } })
    or (obj.kind == "shop" and { "Buy", { 0.80, 0.60, 0.28 } }) or { "Next", { 0.80, 0.60, 0.28 } }
  -- (a quest from a mob's drop or an object you click: Loot / Click, not Pick up, which reads as a giver's)
  local startKind = it and it.act == "pickup" and RG.PickupStart and RG.PickupStart(it.id, it.label)
  if startKind then v = { startKind == "loot" and "Loot" or "Click", v[2] } end
  -- (look: what the picture shows when the step isn't a guide stop: raid prep's quest, Attunement.lua)
  local info = { verb = v[1], col = v[2], obj = obj, it = it, look = (not it) and obj.look or nil, wp = obj.wp, dist = obj.dist }
  info.title = obj.qtitle or plain(obj.text)
  -- (a dungeon with nothing left to collect: its name, "Entrance in Undercity" under it, and a green READY)
  local toDoor = obj.kind == "prep" and obj.wp and obj.dungeon
  if obj.kind == "prep" and obj.ready then info.verb, info.ready = "Ready", true elseif toDoor then info.verb = "Go" end
  if obj.kind == "prep" and obj.dungeon and (toDoor or obj.ready) then info.title = obj.dungeon end
  local line, prog = obj.qline, nil
  if line then
    local a, b = line:match("^(.-)%s%s+(%d+/%d+)$")
    if a then line, prog = a, b end
  end
  if not line and obj.kind ~= "goal" and obj.kind ~= "route" and obj.kind ~= "prep" then line = obj.wp and zoneName(obj.wp[1]) or nil end
  info.line, info.prog = line, prog
  if prog then
    local h, n = prog:match("(%d+)/(%d+)")
    info.done = h and n and tonumber(h) >= tonumber(n)
  end
  -- a quest with several objectives (bear organs and wolf organs): each on its own line with its own progress (raid
  -- prep's quest in your log brings its own: Warlord's Command's three bosses)
  if it and it.act == "doing" and it.id and RG.QuestObjectiveLines then
    local ls = RG.QuestObjectiveLines(it.id)
    if #ls > 1 then info.lines = ls
    -- (one: the card's own line, which knows its item when it's the same objective)
    elseif ls[1] and ls[1].item and ls[1].label and line and line:find(ls[1].label, 1, true) then info.one = ls[1] end
  elseif obj.lines and #obj.lines > 1 then
    info.lines = obj.lines
  end
  -- where (the zone, and the place's name when it says more than the quest's; an objective's spot is named after the
  -- objective, which the lines above already say)
  local zone = obj.wp and zoneName(obj.wp[1])
  local place = obj.wp and obj.wp[4]
  if place and (place == info.title or place == zone or obj.kind == "route" or ("Head to " .. place) == info.title or (it and it.act == "doing")) then place = nil end
  -- (nor a name the line above already says: "Kill Shadumbra and loot it" over "Ashenvale: Shadumbra", "Hand in to
  -- Senani Thunderheart" over "Ashenvale: Senani Thunderheart")
  if place and line and line:find(place, 1, true) then place = nil end
  info.where = zone and (zone .. (place and (": " .. place) or "")) or place
  if toDoor and zone then info.where = "Entrance in " .. zone end
  -- what it says about the step: for a quest you're doing, how to do it (the game's own words); otherwise the reason
  -- only where it tells you something (a route step's town, your own goal, how the dungeon prep stands). Not what the
  -- header and the lines above already say: what the tracker follows, the zone, the giver, that you picked it.
  -- (the quest log's words for a quest you're doing are the card's tooltip, not on the card: they only took up room,
  -- the user's pick of 2026-12-15)
  local why = ""
  if it then
    if it.act == "doing" then info.whyFull = RG.QuestObjectivesText and RG.QuestObjectivesText(it.id) or nil end
  elseif obj.kind == "route" and obj.act == "doing" and obj.why then
    -- (a route step whose quest is in your log but has no known spot: how to do it, in the quest log's words)
    info.whyFull = obj.why
  elseif obj.kind == "shop" and obj.why then
    why, info.whyFull = shortText(obj.why, 170), obj.why
  elseif obj.kind ~= "pick" then
    why = obj.why and (obj.why:match("^(.-)%s+·%s+") or obj.why) or ""
    why = why:gsub("%.+$", "")
    if why ~= "" then why = why .. "." end
  end
  -- (a quest the Ordered Guide collects for a dungeon: only worth it if you'll run that dungeon)
  if it and it.dungeon then
    local v = RG.WeaveVisit and RG.WeaveVisit(it.dungeon)
    local only = "Only if you plan to run " .. it.dungeon .. (v and (" (level " .. v.at .. ")") or "") .. ". Right-click Skip if you won't."
    why = (why ~= "" and (only .. " " .. why)) or only
    info.whyFull = info.whyFull and (only .. "\n\n" .. info.whyFull) or nil
  end
  info.why = why
  -- the others at the same stop
  if obj.stop and #obj.stop.items > 1 then
    local names, seen = {}, { [info.title] = true }
    for i = 2, #obj.stop.items do
      local x = obj.stop.items[i]
      local own = x.act == "pickup" and RG.PickupText and RG.PickupText(x)
      local t = own and (own:sub(1, 1):lower() .. own:sub(2)) or ((x.act == "turnin" and "hand in " or (x.act == "pickup" and "pick up " or "")) .. tostring(x.title))
      if not seen[t] and #names < 3 then seen[t] = true; names[#names + 1] = t end
    end
    if #names > 0 then info.also = "Also here: " .. table.concat(names, ", ") end
  end
  info.next = obj.nextText
  info.noSkip = obj.kind == "misc"
  info.skip = (obj.stop or obj.manual or routeKey(obj) or obj.kind == "shop" or obj.kind == "run") and true or false
  -- the quest's reward that's an upgrade (GearPlus.lua): at the hand-in, which one to pick; before, what it'll be
  if it and it.id and RG.QuestUpgrade and RG.Opt("questUpgradeMarks") then
    local okU, u = pcall(RG.QuestUpgrade, it.id)
    if okU and u and (u.d or u.d2) then
      local name, link, q = RG.ItemInfo(u.link or u.id)
      local hex = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] and ITEM_QUALITY_COLORS[q].hex or "|cffffffff"
      local slot
      if link and RG.Compare then local _, s = RG.Compare(link); slot = s and RG.SLOT_NAMES and RG.SLOT_NAMES[s] end
      local gain = u.d and ("|cff7dc98a+" .. string.format("%.0f", u.d) .. (slot and (" " .. slot) or "") .. "|r") or ""
      local second = u.d2 and ((u.d and " " or "") .. "|cfff58cba+" .. string.format("%.0f", u.d2) .. " 2nd spec|r") or ""
      info.reward = "|TInterface\\Buttons\\UI-MicroStream-Green:12:12:0:0|t " .. (it.act == "turnin" and "|cff7dc98aPick|r " or "|cff9a8a6aReward|r ") ..
        hex .. tostring(name or u.name or "the reward") .. "|r  " .. gain .. second
    end
  end
  return info
end
RG.StepCardInfo = cardInfo   -- (what the card says; the harness's checks read it)

local lastH
-- The card is redrawn every second, mostly with what it already shows: text and anchors are only handed to the game
-- when they change (each new anchor makes the game lay the card out again). After a /reload the game can draw our
-- font blank until the text is set again, so the tracker's repaint passes set everything afresh (gen).
local gen = 0
local function setText(fs, s)
  s = s or ""
  if fs._svT ~= s or fs._svG ~= gen then fs._svT, fs._svG = s, gen; fs:SetText(s) end
end
local function moved(r, a, b, c)
  if r._svA == a and r._svB == b and r._svC == c and r._svPG == gen then return false end
  r._svA, r._svB, r._svC, r._svPG = a, b, c, gen
  return true
end
do
  local base = RG.TrackerRepaint
  if base then RG.TrackerRepaint = function(...) gen = gen + 1; return base(...) end end
end
local function setColor(fs, c)
  if fs._svCol ~= c or fs._svCG ~= gen then fs._svCol, fs._svCG = c, gen; fs:SetTextColor(c[1], c[2], c[3]) end
end

-- Who drops the step's items: a table across the card, under the picture. A line a mob: its name, your kills of it,
-- your drops from it and the rate (the data's, green; one you counted yourself, gold, "~" while it's rough; "–" until
-- there is one). At most MAX_ROWS mobs, then "+N more" (the card's tooltip has them all); a last line with the kills
-- and drops added up and about how many more kills it takes. A quest with several items to collect (Westfall Stew has
-- four) gets that for the one the step is on; the others get a short table each (SHORT_ROWS mobs, no last line), so
-- the card doesn't take over the tracker.
local MAX_ROWS, SHORT_ROWS = 5, 2
local ROW_H, HEAD_ROW_H = 15, 13
local COL_K, COL_D, COL_R, COL_GAP = 32, 34, 54, 6   -- kills, drops, rate
local MINE_C = { 0.94, 0.78, 0.37 }
local CELLS = { "name", "k", "d", "r" }
-- (a line of the table: four texts, made once and used again; kind = "head" | "row" | "more" | "total")
-- (wide: the name runs on to the last column, the kills' and drops' columns being empty: drawBuy)
local function tableLine(i, kind, y, wide)
  f.trows = f.trows or {}
  local r = f.trows[i]
  if not r then
    r = { name = newText(f, 11), k = newText(f, 11), d = newText(f, 11), r = newText(f, 11, "semibold") }
    r.name:SetWordWrap(false)
    for _, key in ipairs({ "k", "d", "r" }) do r[key]:SetJustifyH("RIGHT"); r[key]:SetWordWrap(false) end
    r.k:SetWidth(COL_K); r.d:SetWidth(COL_D); r.r:SetWidth(COL_R)
    f.trows[i] = r
  end
  if r.kind ~= kind or r.gen ~= gen then
    -- (the column titles are smaller; a font set again needs its text set again)
    r.kind, r.gen = kind, gen
    local size = kind == "head" and 9 or 11
    for _, key in ipairs(CELLS) do
      RG.Font(r[key], (key == "r" and kind ~= "head") and "semibold" or "medium", size); r[key]._svT = nil
    end
  end
  wide = wide and true or false
  if moved(r.name, y, wide) then
    r.r:ClearAllPoints(); r.r:SetPoint("TOPRIGHT", -8, -y)
    r.d:ClearAllPoints(); r.d:SetPoint("TOPRIGHT", -(8 + COL_R + COL_GAP), -y)
    r.k:ClearAllPoints(); r.k:SetPoint("TOPRIGHT", -(8 + COL_R + COL_GAP + COL_D + COL_GAP), -y)
    r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", 8, -y); r.name:SetPoint("RIGHT", wide and r.r or r.k, "LEFT", -COL_GAP, 0)
  end
  for _, key in ipairs(CELLS) do if not r[key]:IsShown() then r[key]:Show() end end
  return r
end
local function tableRule(i, y)
  f.trules = f.trules or {}
  local t = f.trules[i]
  if not t then
    local P = RG.TPAL
    t = f:CreateTexture(nil, "ARTWORK"); t:SetHeight(1); t:SetColorTexture(P.line[1], P.line[2], P.line[3], 1)
    f.trules[i] = t
  end
  if moved(t, y) then t:ClearAllPoints(); t:SetPoint("TOPLEFT", 8, -y); t:SetPoint("TOPRIGHT", -8, -y) end
  if not t:IsShown() then t:Show() end
end
-- About how many more kills for what's left of an item: by the best rate among its mobs (the data's, times how many
-- one drop gives), else by all your own kills and what they gave together once there are enough of them. nil when
-- there's no telling. (Kills, not items: 4 feathers left at one or two a kill is about 3 kills.)
local function killsToGo(d, left)
  if not (left and left > 0) then return nil end
  local per, rough
  for _, row in ipairs(d.rows) do
    if row.rate and not row.mine then
      local p = math.min(1, row.rate / 100) * (d.each or 1)
      if not per or p > per then per = p end
    end
  end
  local ak, ad = d.allKills or d.kills, d.allDrops or d.drops   -- (every character's: what a rate of your own is from)
  if not per and ak >= (RG.DROP_MIN_KILLS or 10) and ad > 0 then per, rough = ad / ak, ak < ROUGH_KILLS end
  if not per or per <= 0 then return nil end
  return math.max(1, math.ceil(left / per - 0.001)), rough
end
-- One item's table at y (down the card): returns where it ends. st = { line, rule }: the lines and rules used so far.
-- title: what the column of names is called ("Drops from", or "Scavenger Paw from" when the quest has several items).
-- short: the short table of an item the step isn't on.
-- A sure drop that one kill finishes (Lok's Skull from Lok Orcbane, 100%, 0/1), none of them killed yet: drawTable
-- gives it one line, the item, who drops it and the rate; no column titles, no kills to go. One whose listed 100% isn't
-- proven has the same line until you've killed one, with no rate on it.
local function sureDrop(d, left)
  if d.unproven and d.kills == 0 and #d.rows <= 3 and left and left > 0 and left <= (d.each or 1) then
    for _, row in ipairs(d.rows) do if row.rate then return false end end
    return true
  end
  local togo, rough = killsToGo(d, left)
  if not (togo == 1 and not rough and d.kills == 0 and #d.rows <= 3) then return false end
  for _, row in ipairs(d.rows) do if row.mine or not (row.rate and row.rate >= 100) then return false end end
  return true
end
local function drawTable(d, title, left, y, st, short)
  local P = RG.TPAL
  local mine = not d.listed
  if sureDrop(d, left) then
    local who = {}
    for _, row in ipairs(d.rows) do who[#who + 1] = row.name end
    st.line = st.line + 1
    local l = tableLine(st.line, "row", y, true)
    setText(l.name, d.item .. "  |cff9a8a6afrom|r  " .. table.concat(who, ", ")); setColor(l.name, P.ink)
    setText(l.k, ""); setText(l.d, "")
    local rt = pct(d.rows[1].rate)
    setText(l.r, rt or "–"); setColor(l.r, rt and P.green or P.muted)
    return y + ROW_H, true
  end
  st.line = st.line + 1
  local hd = tableLine(st.line, "head", y)
  setText(hd.name, title:upper()); setText(hd.k, "KILLS"); setText(hd.d, "DROPS"); setText(hd.r, mine and "YOUR %" or "RATE")   -- ("YOUR RATE" is wider than its column: it was always cut to "YOUR RA...")
  for _, key in ipairs(CELLS) do setColor(hd[key], P.muted) end
  y = y + HEAD_ROW_H
  st.rule = st.rule + 1; tableRule(st.rule, y)
  y = y + 3
  -- (one more than fits is shown rather than "+1 more": it takes the same line)
  local shown, most = #d.rows, short and SHORT_ROWS or MAX_ROWS
  if shown > most + 1 then shown = most end
  local restK, restD = 0, 0
  for i, row in ipairs(d.rows) do
    if i <= shown then
      st.line = st.line + 1
      local l = tableLine(st.line, "row", y)
      setText(l.name, row.name); setColor(l.name, P.ink)
      setText(l.k, row.kills > 0 and tostring(row.kills) or "–"); setColor(l.k, row.kills > 0 and P.where or P.muted)
      setText(l.d, row.kills > 0 and tostring(row.drops) or "–"); setColor(l.d, row.kills > 0 and P.where or P.muted)
      local rt = pct(row.rate)
      setText(l.r, rt and ((row.rough and "~" or "") .. rt) or "–")
      setColor(l.r, (not rt and P.muted) or (row.mine and MINE_C) or P.green)
      y = y + ROW_H
    else restK, restD = restK + row.kills, restD + row.drops end
  end
  if shown < #d.rows then
    st.line = st.line + 1
    local l = tableLine(st.line, "more", y)
    setText(l.name, "+" .. (#d.rows - shown) .. " more" .. (short and "" or " (point at the card for all)")); setColor(l.name, P.muted)
    setText(l.k, restK > 0 and tostring(restK) or ""); setColor(l.k, P.where)
    setText(l.d, restK > 0 and tostring(restD) or ""); setColor(l.d, P.where)
    setText(l.r, "")
    y = y + ROW_H
  end
  -- the last line: what it adds up to, and about how many more kills
  local togo, rough
  if not short then togo, rough = killsToGo(d, left) end
  local note = togo and ("About " .. togo .. " kill" .. (togo == 1 and "" or "s") .. " to go" .. (rough and " (rough)" or ""))
    or (mine and (d.allKills or d.kills) < (RG.DROP_MIN_KILLS or 10) and "No listed rate: counting yours") or nil
  if not short and (note or d.kills > 0) then
    y = y + 1
    st.rule = st.rule + 1; tableRule(st.rule, y)
    y = y + 3
    st.line = st.line + 1
    local l = tableLine(st.line, "total", y)
    setText(l.name, note or "Your kills"); setColor(l.name, P.muted)
    setText(l.k, d.kills > 0 and tostring(d.kills) or ""); setColor(l.k, P.ink)
    setText(l.d, d.kills > 0 and tostring(d.drops) or ""); setColor(l.d, P.ink)
    setText(l.r, "")
    y = y + ROW_H
  end
  return y
end
-- Something the quest has you buy from a vendor (gearQuestInfo's buys: Three Kings of Flame's Hallowed Brazier), in the
-- drop tables' place: its name over the nearest vendor and the price, and what it takes (Honored) under them.
local function drawBuy(b, y, st)
  local P = RG.TPAL
  st.line = st.line + 1
  local hd = tableLine(st.line, "head", y, true)
  setText(hd.name, (tostring(b.item) .. " from"):upper()); setText(hd.k, ""); setText(hd.d, ""); setText(hd.r, "COST")
  for _, key in ipairs(CELLS) do setColor(hd[key], P.muted) end
  y = y + HEAD_ROW_H
  st.rule = st.rule + 1; tableRule(st.rule, y)
  y = y + 3
  st.line = st.line + 1
  local l = tableLine(st.line, "row", y, true)
  setText(l.name, tostring(b.pl.who or b.pl.where or "")); setColor(l.name, P.ink)
  setText(l.k, ""); setText(l.d, "")
  setText(l.r, b.pl.cost and (b.pl.cost .. "g") or "–"); setColor(l.r, b.pl.cost and MINE_C or P.muted)
  y = y + ROW_H
  if b.pl.rep then
    st.line = st.line + 1
    local m = tableLine(st.line, "more", y, true)
    setText(m.name, b.pl.rep); setColor(m.name, P.muted)
    setText(m.k, ""); setText(m.d, ""); setText(m.r, "")
    y = y + ROW_H
  end
  return y
end

-- A part of the card with a place of its own (an objective's line, an item's table): a click on it is the arrow there,
-- not to the step's first objective (the card's own click). Clear buttons over the card, kept and used again.
local function hitArea(n, h)
  f.hits = f.hits or {}
  local b = f.hits[n]
  if not b then
    b = CreateFrame("Button", nil, f)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.04)
    if RG.TrackerDragFrom then RG.TrackerDragFrom(b) end
    b:SetScript("OnClick", function(self, button)
      if button == "RightButton" or not self.wp then
        local fn = f:GetScript("OnClick")
        if fn then fn(f, button) end
        return
      end
      if RG.Follow then RG.Follow(self.wp) end
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine(self.tipTitle or "", 1, 0.93, 0.74, true)
      if self.tipText then GameTooltip:AddLine(self.tipText, 0.8, 0.82, 0.85, true) end
      for _, r in ipairs(self.rows or {}) do
        if r[2] then GameTooltip:AddDoubleLine(r[1], r[2], 0.9, 0.9, 0.9, r[3] and 0.94 or 0.12, r[3] and 0.78 or 1, r[3] and 0.37 or 0)
        else GameTooltip:AddLine(r[1], 0.80, 0.60, 0.28) end
      end
      GameTooltip:AddLine("Click: the arrow there" .. (f.noSkip and "" or "  ·  Right-click: skip it"), 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.hits[n] = b
  end
  if moved(b, h.x, h.y0, h.y1) then
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", h.x - 3, -h.y0); b:SetPoint("TOPRIGHT", -4, -h.y0); b:SetHeight(math.max(4, h.y1 - h.y0))
  end
  b.wp, b.tipTitle, b.tipText, b.rows = h.wp, h.title, h.tip, h.rows
  if not b:IsShown() then b:Show() end
end

-- What the quest took, at its hand-in (RG.QuestRunSummary, DropRecord.lua): beside the picture of who takes it, where
-- the table of kills and drops was while you were at it. A small label with a hairline, then a grid of numbers with a
-- word under each: kills, XP, time; then items a kill (or XP an hour, for a quest of kills alone), the coin looted and
-- what the rest of the loot sells for. Three across (two on a narrow tracker).
local function comma(n)
  local s = tostring(math.floor((n or 0) + 0.5))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end
-- (short: gold and silver, or silver alone from 10 silver; copper only under that)
local function coins(c)
  c = math.floor((c or 0) + 0.5)
  local g, s, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local GI, SI, CI = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:1:0|t", "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:1:0|t", "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:1:0|t"
  if g >= 100 then return g .. GI end
  if g > 0 then return g .. GI .. (s > 0 and (" " .. s .. SI) or "") end
  if s >= 10 then return s .. SI end
  if s > 0 then return s .. SI .. (cu > 0 and (" " .. cu .. CI) or "") end
  return cu .. CI
end
local function took(secs)
  secs = secs or 0
  if secs < 60 then return "<1 min" end
  if secs < 3600 then return math.floor(secs / 60 + 0.5) .. " min" end
  return string.format("%dh %02dm", math.floor(secs / 3600), math.floor(secs % 3600 / 60))
end
local function shortNum(n)
  if n >= 10000 then return (string.format("%.1fk", n / 1000):gsub("%.0k$", "k")) end
  return comma(n)
end
local function hideSummary()
  local s = f and f.sum
  if not (s and s.head:IsShown()) then return end
  s.head:Hide(); s.rule:Hide()
  for _, tile in ipairs(s.tiles) do tile.v:Hide(); tile.l:Hide() end
end
-- (returns how tall it is)
local function drawSummary(sum, x, y, W)
  local P = RG.TPAL
  local s = f.sum
  if not s then
    s = { tiles = {} }
    s.head = f:CreateFontString(nil, "OVERLAY"); s.head:SetJustifyH("LEFT")
    s.rule = f:CreateTexture(nil, "ARTWORK"); s.rule:SetHeight(1); s.rule:SetColorTexture(P.line[1], P.line[2], P.line[3], 1)
    for i = 1, 6 do
      local v = f:CreateFontString(nil, "OVERLAY"); v:SetJustifyH("LEFT"); v:SetWordWrap(false)
      local l = f:CreateFontString(nil, "OVERLAY"); l:SetJustifyH("LEFT"); l:SetWordWrap(false)
      s.tiles[i] = { v = v, l = l }
    end
    f.sum = s
  end
  if s.gen ~= gen then
    -- (fonts set again after a /reload's repaint, with their text)
    s.gen = gen
    if RG.TLabelFont then RG.TLabelFont(s.head, 9) else RG.Font(s.head, "semibold", 9) end
    s.head:SetTextColor(P.muted[1], P.muted[2], P.muted[3]); s.head._svT = nil
    for _, tile in ipairs(s.tiles) do
      RG.Font(tile.v, "display", 14); tile.v:SetTextColor(P.ink[1], P.ink[2], P.ink[3]); tile.v._svT = nil
      if RG.TLabelFont then RG.TLabelFont(tile.l, 8.5) else RG.Font(tile.l, "semibold", 8.5) end
      tile.l:SetTextColor(P.muted[1], P.muted[2], P.muted[3]); tile.l._svT = nil
    end
  end
  local aw = W - x - 8
  -- (three across with "party kills", a longer word than "kills": a wider first column, so a wider card)
  local cols = aw >= (sum.party and 215 or 165) and 3 or 2
  local c1, c2 = sum.party and 0.36 or 0.27, sum.party and 0.32 or 0.365
  -- (three across: the first column a little narrower, its numbers are short; the coin needs the room)
  local colX = cols == 3 and { 0, aw * c1, aw * (c1 + c2) } or { 0, aw * 0.5 }
  local colW = cols == 3 and { aw * c1, aw * c2, aw * c2 } or { aw * 0.5, aw * 0.5 }
  setText(s.head, "What it took")
  local hw = (s.head:GetStringWidth() or 60)
  if moved(s.head, x, y, aw) then
    s.head:ClearAllPoints(); s.head:SetPoint("TOPLEFT", x, -y)
    s.rule:ClearAllPoints(); s.rule:SetPoint("TOPLEFT", x + hw + 6, -(y + 6)); s.rule:SetPoint("TOPRIGHT", -8, -(y + 6))
  end
  -- the fourth: items a kill for a quest of items; XP an hour for one of kills alone (once it took a minute)
  local fourth, fourthL = "–", "per kill"
  if sum.perKill then fourth = string.format("%.1f", sum.perKill):gsub("%.0$", "")
  elseif sum.xp and sum.secs >= 60 then fourth, fourthL = shortNum(sum.xp * 3600 / sum.secs), "xp an hour" end
  local cells = {
    { comma(sum.kills), (sum.party and "party " or "") .. (sum.kills == 1 and "kill" or "kills") },
    { sum.xp and comma(sum.xp) or "–", "xp" },
    { took(sum.secs), "time" },
    { fourth, fourthL },
    { sum.copper > 0 and coins(sum.copper) or "–", "looted" },
    { sum.vendor > 0 and coins(sum.vendor) or "–", "vendor" },
  }
  local top, ROW = y + 16, 32
  for i, c in ipairs(cells) do
    local tile = s.tiles[i]
    local col, row = (i - 1) % cols + 1, math.floor((i - 1) / cols)
    local tx, ty, cw = x + colX[col], top + row * ROW, colW[col]
    if moved(tile.v, tx, ty, cw) then
      tile.v:ClearAllPoints(); tile.v:SetPoint("TOPLEFT", tx, -ty); tile.v:SetWidth(cw - 3)
      tile.l:ClearAllPoints(); tile.l:SetPoint("TOPLEFT", tx, -(ty + 17)); tile.l:SetWidth(cw - 3)
    end
    setText(tile.v, c[1]); setText(tile.l, c[2])
    if not tile.v:IsShown() then tile.v:Show(); tile.l:Show() end
  end
  if not s.head:IsShown() then s.head:Show(); s.rule:Show() end
  return 16 + math.ceil(#cells / cols) * ROW - 4
end

-- The Gear Guide view's card (GearTrack.lua's first errand): under the strip, the item's icon (point at it for the item
-- itself, then its gain, where it comes from and what it costs; Shift-click links it, Ctrl-click tries it on), its name,
-- what to do and where, what it replaces, and a button for a piece you can put on now. Folded: the name alone.
local GICON = 38
local function gearBits()
  if f.gIcon then return end
  local P = RG.TPAL
  local b = CreateFrame("Button", nil, f); b:SetSize(GICON, GICON); b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.edge = b:CreateTexture(nil, "BORDER"); b.edge:SetAllPoints()
  b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetPoint("TOPLEFT", 1, -1); b.tex:SetPoint("BOTTOMRIGHT", -1, 1); b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 1, -1); b.hl:SetPoint("BOTTOMRIGHT", -1, 1); b.hl:SetColorTexture(1, 1, 1, 0.12)
  b:SetScript("OnEnter", function(self)
    local p = f.gearInfo
    if not p then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    local shown = false
    if p.link then shown = pcall(GameTooltip.SetHyperlink, GameTooltip, p.link)
    elseif p.id and GameTooltip.SetItemByID then shown = pcall(GameTooltip.SetItemByID, GameTooltip, p.id) end
    if not shown then GameTooltip:SetText(plain(p.name or "")) end
    GameTooltip:AddLine(" ")
    if p.gain then GameTooltip:AddDoubleLine("Gain", tostring(p.gain) .. " for your " .. tostring(p.slot), 0.79, 0.72, 0.56, 0.49, 0.79, 0.54)
    elseif p.tag then GameTooltip:AddDoubleLine(p.tag == "YOUR PICK" and "Your pick" or "Going for", "your " .. tostring(p.slot), 0.79, 0.72, 0.56, 0.56, 0.83, 0.89) end
    GameTooltip:AddDoubleLine(" ", tostring(p.replaces), 0.79, 0.72, 0.56, 0.8, 0.8, 0.8)
    GameTooltip:AddDoubleLine(tostring(p.verb), plain(p.how), 0.79, 0.72, 0.56, 1, 1, 1)
    local ch = p.drops and p.drops[1] and RG.TierChance and RG.TierChance(p.drops[1].chance)
    if ch then GameTooltip:AddDoubleLine("Drop chance", ch, 0.79, 0.72, 0.56, 1, 1, 1) end
    if p.cost then GameTooltip:AddDoubleLine(p.extra == "materials" and "Materials" or "Cost", p.cost, 0.79, 0.72, 0.56, 1, 1, 1) end
    if p.extra and p.extra ~= "materials" then GameTooltip:AddLine(p.extra, 0.8, 0.8, 0.8, true) end
    if p.more then GameTooltip:AddLine(p.more, 1, 1, 1, true) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: " .. (p.actTip or (p.wp and "the arrow to it") or p.page or "the Gear Guide page") .. "  ·  Right-click: skip it", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(_, button)
    local p = f.gearInfo
    if not p then return end
    -- (Shift-click links it in chat, Ctrl-click tries it on, as the game's own item buttons do)
    if button == "LeftButton" and p.link and IsModifiedClick then
      local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
      if IsModifiedClick("CHATLINK") and insert then insert(p.link) return end
      if IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(p.link) return end
    end
    f:GetScript("OnClick")(f, button)
  end)
  f.gIcon = b
  f.gName = f:CreateFontString(nil, "OVERLAY"); f.gName:SetJustifyH("LEFT"); f.gName:SetJustifyV("TOP"); f.gName:SetWordWrap(false)
  if RG.TDisplayFont then RG.TDisplayFont(f.gName, 15) else RG.Font(f.gName, "semibold", 14) end
  f.gName:SetShadowColor(0, 0, 0, 0.9); f.gName:SetShadowOffset(1, -1)
  f.gHow = newText(f, 11.5); f.gHow:SetWordWrap(false); f.gHow:SetTextColor(P.ink[1], P.ink[2], P.ink[3])
  f.gRepl = newText(f, 11); f.gRepl:SetWordWrap(false); f.gRepl:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
  -- the one thing to do at once (put it on), as a button
  local a = CreateFrame("Button", nil, f); a:SetSize(80, 19)
  if RG.TFramed then RG.TFramed(a, P.chip, P.ring) end
  a.hl = a:CreateTexture(nil, "HIGHLIGHT"); a.hl:SetPoint("TOPLEFT", 1, -1); a.hl:SetPoint("BOTTOMRIGHT", -1, 1); a.hl:SetColorTexture(0.80, 0.60, 0.28, 0.14)
  a.label = newText(a, 11, "semibold"); a.label:SetPoint("CENTER", 0, 0); a.label:SetJustifyH("CENTER"); a.label:SetTextColor(P.light[1], P.light[2], P.light[3])
  a:SetScript("OnClick", function() if f.act then f.act() end end)
  f.gAct = a
end
local function hideGear()
  if not (f and f.gIcon) then return end
  f.gearInfo = nil
  for _, w in ipairs({ f.gIcon, f.gName, f.gHow, f.gRepl, f.gAct }) do if w:IsShown() then w:Hide() end end
end
-- (returns where the card ends; top: under the strip. under: the piece under a boss's card, gearBossInfo: its line of
-- what to do and where is the card's own lines there, so the name and what it replaces alone)
local function drawGear(p, top, details, under)
  gearBits()
  local P = RG.TPAL
  f.gearInfo = p
  local x = 8
  if details then
    if moved(f.gIcon, top) then f.gIcon:ClearAllPoints(); f.gIcon:SetPoint("TOPLEFT", 8, -top) end
    if f.gIcon._tex ~= p.icon or f.gIcon._texG ~= gen then f.gIcon._tex, f.gIcon._texG = p.icon, gen; f.gIcon.tex:SetTexture(p.icon or 134400) end
    local qc = p.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[p.quality]
    local qk = qc and p.quality or -1
    if f.gIcon._q ~= qk then
      f.gIcon._q = qk
      if qc then f.gIcon.edge:SetColorTexture(qc.r, qc.g, qc.b, 1) else f.gIcon.edge:SetColorTexture(P.ring[1], P.ring[2], P.ring[3], 1) end
    end
    if not f.gIcon:IsShown() then f.gIcon:Show() end
    x = 8 + GICON + 9
  elseif f.gIcon:IsShown() then f.gIcon:Hide() end
  if moved(f.gName, x, top) then f.gName:ClearAllPoints(); f.gName:SetPoint("TOPLEFT", x, -(top - 1)); f.gName:SetPoint("RIGHT", f, "RIGHT", -8, 0) end
  setText(f.gName, p.name)
  if not f.gName:IsShown() then f.gName:Show() end
  local y = top + 20
  if details then
    -- what to do and where, and what it costs; then what it replaces
    if not under then
      if moved(f.gHow, x, y) then f.gHow:ClearAllPoints(); f.gHow:SetPoint("TOPLEFT", x, -y); f.gHow:SetPoint("RIGHT", f, "RIGHT", -8, 0) end
      setText(f.gHow, p.line)
      y = y + 15
    end
    -- (a quest chain's piece says what the hand-in wants, or which quest gives it, instead: GearChain.lua)
    local rep = tostring(p.note or p.replaces or "")
    if moved(f.gRepl, x, y) then f.gRepl:ClearAllPoints(); f.gRepl:SetPoint("TOPLEFT", x, -y); f.gRepl:SetPoint("RIGHT", f, "RIGHT", -8, 0) end
    setText(f.gRepl, rep:sub(1, 1):upper() .. rep:sub(2))
    y = y + 14
    if not f.gRepl:IsShown() then f.gRepl:Show() end
    if f.gHow:IsShown() ~= (not under) then f.gHow:SetShown(not under) end
    y = math.max(y, top + GICON) + 7
    if p.actLabel then
      if moved(f.gAct, x, y) then f.gAct:ClearAllPoints(); f.gAct:SetPoint("TOPLEFT", x, -y) end
      setText(f.gAct.label, p.actLabel)
      f.gAct:SetWidth(math.max(64, (f.gAct.label:GetStringWidth() or 50) + 22))
      if not f.gAct:IsShown() then f.gAct:Show() end
      y = y + 19 + 7
    elseif f.gAct:IsShown() then f.gAct:Hide() end
  else
    for _, w in ipairs({ f.gHow, f.gRepl, f.gAct }) do if w:IsShown() then w:Hide() end end
    y = top + 19
  end
  return y + 1
end

function RG.RefreshStepView()
  local t = _G.WaypathTracker
  if not (t and t:IsShown()) or (RG.CardsOnly and RG.CardsOnly()) or not (RG.Opt and RG.Opt("tracker")) then
    if f then f:Hide() end
    if RG.TrackerCardItem then RG.TrackerCardItem(nil) end
    return
  end
  if not build() then return end
  -- (a quest-item button on the tracker and a fight on: the tracker holds still, and so does the card's size)
  local frozen = RG.TrackerFrozen and RG.TrackerFrozen()
  local info = cardInfo()
  local itm, itmQ
  if not info then
    if not frozen then f:Hide(); if RG.TrackerCardItem then RG.TrackerCardItem(nil) end end
    if lastH ~= 0 and not frozen then lastH = 0; if not RG.stepCardFromTracker and RG.RefreshTracker then RG.RefreshTracker() end end
    return
  end
  local W = (t:GetWidth() or 300) - 16
  local folded = RG.db.trackerCollapsed or (RG.trackerInCombat and RG.Opt("trackerCombatFold"))
  local details = not folded
  local P = RG.TPAL
  -- the strip: what to do (a brass-edged tag), the quest, how far
  local verb = info.verb:upper()
  if f.verb._svT ~= verb or f.verb._svG ~= gen then
    setText(f.verb, verb)
    if info.ready then f.verb:SetTextColor(0.49, 0.79, 0.54) else f.verb:SetTextColor(P.gold[1], P.gold[2], P.gold[3]) end
    f.chipF:SetWidth(math.max(22, (f.verb:GetStringWidth() or 20) + 12))
  end
  setText(f.title, info.title)
  -- (the Gear Guide view: the upgrade's gain where a step's distance goes; your own pick, or a piece of what the tracker
  -- goes for that isn't a gain, says so there instead)
  if info.gear then
    local gp = info.gear
    setText(f.dist, gp.gain and ("|cff7dc98a" .. tostring(gp.gain) .. "|r") or (gp.tag and ((gp.tagColor or "") .. gp.tag .. "|r")) or "")
    if info.questCard then hideGear() end
  else
    setText(f.dist, info.dist and RG.FormatYards and RG.FormatYards(math.floor(info.dist)) or "")
    hideGear()
  end
  -- the picture first: the lines go beside it when there is one (folded: no picture, the objective under the strip)
  -- (it isn't hidden and shown again on every refresh: a 3D model loads afresh each time it's shown, which made it flash
  -- once a second)
  -- the quest's usable item (a flask to fill, pinecones to throw): it takes the picture's place, a big button where you'd
  -- look for what to do, with "Use: ..." under it (a small one beside Skip didn't read as part of the step)
  if details and info.it and info.it.id and info.it.act == "doing" and RG.QuestItemFor and RG.Opt("trackerItems") ~= false then
    for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
      if q.id == info.it.id then itm, itmQ = RG.QuestItemFor(q), q break end
    end
  end
  -- (an item the quest has you get and use, the E.C.A.C. for Polly: on the model's corner, or in the picture's place
  -- when there's no model to look for)
  local firstUse
  if details and not itm and info.it and info.it.act == "doing" and RG.Opt("trackerItems") ~= false then
    local id = RG.FirstUse(info.it.id, info.it.label)
    if id then firstUse = { id = id, link = "item:" .. id, name = RG.ItemName(id), tex = RG.ItemIcon and RG.ItemIcon(id) } end
  end
  local look, shown
  if firstUse then
    look = RG.StepLookFor and RG.StepLookFor(info.obj, info.it)
    if not (look and look.npc) then itm, firstUse = firstUse, nil end
  end
  if details and itm then
    showModel(nil); shown = true
  elseif details then
    look = info.bossLook or ((info.obj or info.questCard) and RG.StepLookFor and RG.StepLookFor(info.obj, info.it or info.look))
    shown = look and showModel(look.npc, look.icon or (look.item and 134400) or nil, look.file, look.display)
  end
  local picShown = shown and true or false
  if firstUse and look then firstUse.tip = "Click: use it for " .. tostring(look.name) end
  local see = picShown and look and (seeItem(look.npc, look.name) or firstUse)   -- (a ghost: the item that shows them, in the picture's corner)
  local x = picShown and (8 + MODEL_W + 10) or 8
  local top = STRIP + 7
  -- the objective and its progress; a quest with several, one line each
  local one = info.one
  local lines = info.lines or ((info.line and info.line ~= "") and { { text = info.line, prog = info.prog, done = info.done,
    item = one and one.item, have = one and one.have, need = one and one.need } }) or {}
  if info.bossCard and not details then lines = {} end   -- (folded: the piece's name alone, as before)
  f.objs = f.objs or { { f.obj, f.prog } }
  local ahRows   -- the tooltip's rows for what can be bought on the Auction House (ahTag)
  local qid = info.it and info.it.act == "doing" and info.it.id
  local LH, BAR_H, AH_H = 16, 8, 14   -- a line; the room its bar takes under it; its Auction House line
  local ly = top
  local hits = {}   -- the parts of the card a click on is the arrow to their own place (hitArea)
  for k = 1, math.max(#lines, #f.objs) do
    local pair, l = f.objs[k], lines[k]
    if l and not pair then
      local p = newText(f, 12, "semibold"); p:SetJustifyH("RIGHT")
      local o = newText(f, 12); o:SetWordWrap(false)
      o:SetTextColor(P.ink[1], P.ink[2], P.ink[3])
      pair = { o, p }; f.objs[k] = pair
    end
    if pair then
      local y = -ly
      if moved(pair[2], y) then pair[2]:ClearAllPoints(); pair[2]:SetPoint("TOPRIGHT", -8, y) end
      if moved(pair[1], x, y) then pair[1]:ClearAllPoints(); pair[1]:SetPoint("TOPLEFT", x, y); pair[1]:SetPoint("RIGHT", pair[2], "LEFT", -6, 0) end
      setText(pair[1], l and l.text); setText(pair[2], l and l.prog)
      -- what it costs on the Auction House, when it can be bought there: a small line under it; else where it's done,
      -- when the card knows each line's place (the Gear Guide's quest card: "Lord Incendius · Blackrock Depths")
      local tag = qid and details and ahTag(qid, l)
      if tag then ahRows = ahRows or {}; ahRows[#ahRows + 1] = tag end
      local subText = (tag and tag.text) or (details and l and l.place and ("|cffc9b88f" .. l.place .. "|r")) or nil
      local sub = pair[4]
      if subText and not sub then
        sub = newText(f, 11); sub:SetWordWrap(false); sub:SetJustifyH("LEFT"); pair[4] = sub
      end
      local subH = subText and AH_H or 0
      if sub then
        if subText and moved(sub, x, ly, W) then sub:ClearAllPoints(); sub:SetPoint("TOPLEFT", x, -(ly + LH)); sub:SetPoint("RIGHT", f, "RIGHT", -8, 0) end
        setText(sub, subText)
        if sub:IsShown() ~= (subText and true or false) then sub:SetShown(subText and true or false) end
      end
      local y0 = ly
      local done = (l and l.done) and true or false
      if pair[2]._svDone ~= done then
        pair[2]._svDone = done
        if done then pair[2]:SetTextColor(P.green[1], P.green[2], P.green[3]) else pair[2]:SetTextColor(1, 1, 1) end
      end
      -- how far along it is: a thin bar under the line (something to count to: not "0/1"; not with the card folded)
      local have, need
      if l and l.prog and details then have, need = l.prog:match("^(%d+)/(%d+)$") end
      have, need = tonumber(have), tonumber(need)
      local bar = pair[3]
      -- (a boss's chance of dropping a piece: a bar for it too, gearBossInfo)
      local part = (l and l.frac and details) and l.frac or nil
      if part then have, need = part, 1 end
      if need and (need > 1 or part) then
        if not bar then
          bar = { bg = f:CreateTexture(nil, "ARTWORK", nil, 1), fill = f:CreateTexture(nil, "ARTWORK", nil, 2) }
          bar.bg:SetHeight(3); bar.bg:SetColorTexture(P.bar[1], P.bar[2], P.bar[3], 1); bar.fill:SetHeight(3)
          pair[3] = bar
        end
        local bw = math.max(10, W - x - 8)
        local frac = math.max(0, math.min(1, have / need))
        if moved(bar.bg, x, ly + subH, bw) then
          bar.bg:ClearAllPoints(); bar.bg:SetPoint("TOPLEFT", x, -(ly + LH + subH + 1)); bar.bg:SetWidth(bw)
          bar.fill:ClearAllPoints(); bar.fill:SetPoint("TOPLEFT", x, -(ly + LH + subH + 1))
        end
        if moved(bar.fill, frac, bw, done) then
          bar.fill:SetWidth(math.max(1, bw * frac))
          local c = (done or frac >= 1) and P.green or P.brass
          bar.fill:SetColorTexture(c[1], c[2], c[3], 1)
        end
        if not bar.bg:IsShown() then bar.bg:Show() end
        if bar.fill:IsShown() ~= (frac > 0) then bar.fill:SetShown(frac > 0) end
        ly = ly + BAR_H
      elseif bar and bar.bg:IsShown() then bar.bg:Hide(); bar.fill:Hide() end
      if l then ly = ly + LH + subH end
      if l and l.wp and details then
        hits[#hits + 1] = { x = x, y0 = y0, y1 = ly, wp = l.wp, title = l.label or plain(l.text), tip = l.placeTip }
      end
    end
  end
  local h = ly
  -- (cleared here and filled in below: only what ends up different from last time reaches the game)
  local picName, bodyText, footText = "", nil, ""
  local showBody, showLine, showSkip = false, false, false
  local tables, st = {}, { line = 0, rule = 0 }   -- who drops its items (drawTable)
  local tipRows
  if ahRows then
    tipRows = { { "On the Auction House" } }
    for _, r in ipairs(ahRows) do tipRows[#tipRows + 1] = { "  " .. r.name, r.tip, true } end
  end
  if details then
    -- beside the picture: where (parchment), who drops it (green, like the game's quest items), what else is here,
    -- how to do it (muted), the one thing people get wrong (orange)
    local body = {}
    if info.where then body[#body + 1] = "|cffc9b88f" .. info.where .. "|r" end
    -- (in a capital, and the place is a mage's portal away: ask for one, there's no path to follow)
    local to = (info.obj and info.obj.wp) or info.wp
    local portal = to and RG.Opt("travelTips") and RG.PortalLeg and RG.PortalLeg(to[1])
    -- (a mage who knows the teleport casts it)
    if not portal and to and RG.Opt("travelTips") and RG.TeleportLeg then portal = RG.TeleportLeg(to[1]) end
    if portal then body[#body + 1] = "|cffcc9947" .. portal .. "|r" end
    if info.reward then body[#body + 1] = info.reward end
    if info.it and info.it.act ~= "turnin" and RG.DropInfo then
      -- (several objectives: the drops of each one still to do; else the one the stop is for)
      local done, left = {}, {}
      for _, l in ipairs(info.lines or {}) do
        if l.label then
          if l.done then done[l.label:lower()] = true end
          local have, need = (l.prog or ""):match("^(%d+)/(%d+)$")
          if need then left[l.label:lower()] = tonumber(need) - tonumber(have) end
        end
      end
      -- (a quest you're still to pick up: only the item that starts it, if it starts from one. What its objectives
      -- drop from comes once you're doing it)
      local doing = info.it.act == "doing"
      local on = doing and info.it.label and tostring(info.it.label):lower() or nil
      for _, d in ipairs(RG.DropInfo(info.it.id, (doing and not info.lines) and info.it.label or nil)) do
        -- (the item that starts it, from one mob every time: the card's line already says to kill it and loot it)
        local sure = d.starts and #(d.rows or {}) == 1 and (d.unproven or (d.rows[1].rate or 0) >= 100)
        if not sure and not done[d.item:lower()] and (d.starts and true or false) == (not doing) and d.rows and #d.rows > 0 then
          -- (how many of it are still to get: its own line's, else the one line the card has)
          local need = left[d.item:lower()]
          if not need and not info.lines and info.prog and info.it.act == "doing" then
            local have, n = info.prog:match("^(%d+)/(%d+)$")
            if n then need = tonumber(n) - tonumber(have) end
          end
          if d.starts then need = 1 end
          -- (the item the step is on first, with the whole table)
          local l = d.item:lower()
          if on and not tables.on and (l == on or on:find(l, 1, true) or l:find(on, 1, true)) then
            tables.on = true
            table.insert(tables, 1, { d = d, left = need })
          else tables[#tables + 1] = { d = d, left = need } end
        end
      end
    end
    if info.also then body[#body + 1] = info.also end
    if info.why and info.why ~= "" then body[#body + 1] = "|cff9a8a6a" .. info.why .. "|r" end
    local qn = info.it and info.it.id and RG.QuestNote and RG.QuestNote(info.it.id)
    -- (the note is how to do the quest: at the hand-in it's done with, unless it's about whoever takes it, like
    -- Franclorn Forgewright, whom only a ghost can see, or a hand-kept one on a quest that is only a hand-in: Deep
    -- Cover's lockpicking, to have before you go)
    if qn and qn.n and info.it.act == "turnin" then
      local d = RG.QDATA and RG.QDATA[info.it.id]
      local taker = d and d.e and d.e[4]
      local before = d and not d.o and RG.GET_FIRST and RG.GET_FIRST[info.it.id]
      if not before and not (taker and taker ~= "" and qn.n:find(taker, 1, true)) then qn = nil end
    end
    if qn and qn.n then body[#body + 1] = "|cffff9f43" .. qn.n .. "|r" end
    -- (someone to talk to, any of the stop's: what to pick in their chat window, RG.TALK_SAY. Sputtervalve is on the
    -- dock where Trouble at the Docks is picked up)
    local stopItems = (info.obj and info.obj.stop and info.obj.stop.items) or (info.it and { info.it }) or {}
    for _, x in ipairs(RG.TALK_SAY and stopItems or {}) do
      local say = x.okind == "t" and x.id and RG.TALK_SAY[x.id]
      if say then body[#body + 1] = "|cffff9f43Talk to " .. tostring(x.label or "them") .. " and pick \"" .. say .. "\"|r" end
    end
    -- (the picture's place never changes: set when the card is built)
    if itm then
      local nm = itm.name or (itm.link and itm.link:match("%[(.-)%]")) or "the quest item"
      -- (one you wield or wear for the quest, the Torch of Retribution: clicking it equips it, so say so)
      local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
      local loc
      if instant then local ok, _, _, _, l = pcall(instant, itm.link or itm.id or nm); if ok then loc = l end end
      local wear = type(loc) == "string" and loc ~= "" and loc ~= "INVTYPE_NON_EQUIP_IGNORE" and loc ~= "INVTYPE_BAG"
      picName = "|cffcc9947" .. (wear and "Equip:" or "Use:") .. "|r " .. nm
    elseif picShown then picName = look.name or "" end
    setText(f.picName, picName)
    local by = h + (#lines > 0 and 3 or 0)
    if moved(f.body, x, by, W) then f.body:ClearAllPoints(); f.body:SetPoint("TOPLEFT", x, -by); f.body:SetWidth(W - x - 8) end
    bodyText = table.concat(body, "\n"); showBody = #body > 0
    setText(f.body, bodyText)
    local bh = showBody and (f.body:GetStringHeight() or 0) or 0
    -- what the quest took, at its hand-in: under the lines beside the picture
    local sum = info.it and info.it.act == "turnin" and info.it.id and RG.QuestRunSummary and RG.QuestRunSummary(info.it.id)
    local sh = 0
    if sum then
      local gap = showBody and 9 or 2
      sh = drawSummary(sum, x, by + bh + gap, W) + gap
      tipRows = tipRows or {}
      tipRows[#tipRows + 1] = { sum.party and "What it took your party" or "What it took" }
      for _, m in ipairs(sum.mobs) do tipRows[#tipRows + 1] = { "  " .. m[1], m[2] .. (m[2] == 1 and " kill" or " kills"), true } end
      if sum.item then tipRows[#tipRows + 1] = { "  " .. sum.item, sum.items .. " looted", true } end
    else hideSummary() end
    local ph = picShown and (STRIP + 8 + MODEL_H + 3 + math.max(10, (f.picName:GetStringHeight() or 10))) or 0
    if picShown and info.bossCard then ph = STRIP + 8 + MODEL_H end   -- (no name under a boss's picture: it's the card's line)
    h = math.max(by + bh + sh, ph) + 8
    -- who drops its items, across the card (a click on one's table: the arrow to where its line says, when it says)
    local lineOf = {}
    for _, l in ipairs(info.lines or {}) do if l.label and l.wp then lineOf[l.label:lower()] = l end end
    for i, tb in ipairs(tables) do
      local d = tb.d
      local title = (d.starts and (d.item .. " (starts the quest) from")) or (#tables > 1 and (d.item .. " from")) or "Drops from"
      local y0 = h - (i == 1 and 2 or 0)
      -- (a sure drop's one line: the next one close under it, a list rather than tables)
      local yEnd, one = drawTable(d, title, tb.left, y0, st, i > 1)
      local nxt = tables[i + 1]
      h = yEnd + ((one and nxt and sureDrop(nxt.d, nxt.left)) and 1 or 7)
      -- (the card's tooltip: every mob, also the ones the card has no room for)
      tipRows = tipRows or {}
      local first = #tipRows + 1
      tipRows[#tipRows + 1] = { d.item .. (d.starts and " (starts the quest)" or "") .. " drops from" }
      for _, row in ipairs(d.rows) do
        local rt = pct(row.rate)
        tipRows[#tipRows + 1] = { "  " .. row.name .. (row.kills > 0 and ("  (" .. row.drops .. " in " .. row.kills .. " kill" .. (row.kills == 1 and "" or "s") .. ")") or ""),
          rt and ((row.rough and "~" or "") .. rt .. (row.mine and " yours" or "")) or "no rate yet", row.mine }
      end
      local l = lineOf[d.item:lower()]
      if l then
        local rows = {}
        for r = first + 1, #tipRows do rows[#rows + 1] = tipRows[r] end
        hits[#hits + 1] = { x = 8, y0 = y0, y1 = yEnd, wp = l.wp, title = d.item, tip = l.placeTip, rows = rows }
      end
    end
    -- what it has you buy from a vendor that the quest data leaves out (Three Kings of Flame's Hallowed Brazier): its
    -- own short table, the nearest vendor and the price, with the others in the tooltip
    for _, b in ipairs(info.buys or {}) do
      local y0 = h - (#tables == 0 and 2 or 0)
      h = drawBuy(b, y0, st) + 7
      tipRows = tipRows or {}
      tipRows[#tipRows + 1] = { tostring(b.item) .. " is sold by" }
      local rows = {}
      for _, s in ipairs(b.pl.sellers or { b.wp }) do
        local row = { "  " .. tostring(s[4]), zoneName(s[1]) or "", true }
        tipRows[#tipRows + 1] = row; rows[#rows + 1] = row
      end
      hits[#hits + 1] = { x = 8, y0 = y0, y1 = h - 7, wp = b.wp, title = b.item, tip = b.pl.note, rows = rows }
    end
    -- the Gear Guide view's card: the item under the strip (a boss's piece: under the boss, past a rule)
    if info.bossCard then
      if moved(f.line, h) then f.line:ClearAllPoints(); f.line:SetPoint("TOPLEFT", 1, -h); f.line:SetPoint("TOPRIGHT", -1, -h) end
      showLine = true
      h = drawGear(info.gear, h + 8, true, true)
    elseif info.gear and not info.questCard then h = drawGear(info.gear, STRIP + 8, true) end
    -- what comes after
    showSkip = info.skip and true or false
    if info.next then
      if moved(f.line, h) then f.line:ClearAllPoints(); f.line:SetPoint("TOPLEFT", 1, -h); f.line:SetPoint("TOPRIGHT", -1, -h) end
      showLine = true
      footText = "|cffcc9947" .. (info.nextLabel or "Next") .. "|r  " .. info.next
      h = h + 28
    end
  else
    setText(f.picName, "")
    hideSummary()
    h = h + 4
    if info.gear and not info.questCard then h = drawGear(info.gear, STRIP + 6, false) end
  end
  if f.body:IsShown() ~= showBody then f.body:SetShown(showBody) end
  if f.line:IsShown() ~= showLine then f.line:SetShown(showLine) end
  -- (the table's lines and rules not used this time)
  for i = st.line + 1, #(f.trows or {}) do
    local r = f.trows[i]
    if r.name:IsShown() then r.name:Hide(); r.k:Hide(); r.d:Hide(); r.r:Hide() end
  end
  for i = st.rule + 1, #(f.trules or {}) do if f.trules[i]:IsShown() then f.trules[i]:Hide() end end
  -- (the parts with a place of their own: a click on one is the arrow there)
  for i, hp in ipairs(hits) do hitArea(i, hp) end
  for i = #hits + 1, #(f.hits or {}) do if f.hits[i]:IsShown() then f.hits[i]:Hide() end end
  f.tipRows = tipRows or info.dropRows
  -- Unskip only while there's something to bring back; the distance moves over to make room for the buttons
  -- (the Gear Guide view: a skipped slot's, GearTrack.lua)
  local undo
  if info.gear then undo = RG.GearUndoableSkip and RG.GearUndoableSkip() else undo = RG.UndoableSkip and RG.UndoableSkip() end
  local showUnskip = (details and undo) and true or false
  if f.skip:IsShown() ~= showSkip or f.unskip:IsShown() ~= showUnskip then
    f.skip:SetShown(showSkip); f.unskip:SetShown(showUnskip)
    f.unskip:ClearAllPoints()
    if showSkip then f.unskip:SetPoint("RIGHT", f.skip, "LEFT", -4, 0) else f.unskip:SetPoint("TOPRIGHT", -5, -5) end
    local leftmost = showUnskip and f.unskip or (showSkip and f.skip) or nil
    f.dist:ClearAllPoints()
    if leftmost then f.dist:SetPoint("RIGHT", leftmost, "LEFT", -7, 0) else f.dist:SetPoint("TOPRIGHT", -8, -8) end
  end
  setText(f.foot, footText)
  if f.pic:IsShown() ~= picShown then f.pic:SetShown(picShown) end
  f.wp, f.prof, f.act, f.actTip, f.gear = info.wp, info.prof, info.act, info.actTip, info.gear and true or nil
  f.noSkip = ((info.gear and info.gear.chain) or info.noSkip) and true or nil
  f.book = info.book
  f.tipTitle, f.tipText = info.tipTitle or info.title, info.whyFull
  if frozen and lastH and lastH > 0 then h = lastH end
  local headH = RG.TrackerCardTop and RG.TrackerCardTop() or ((RG.TrackerHeadH and RG.TrackerHeadH() or 50) + 4)   -- (under the plan strip, when it shows)
  if moved(f, headH, h) then
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", t, "TOPLEFT", 8, -headH); f:SetPoint("TOPRIGHT", t, "TOPRIGHT", -8, -headH)
    f:SetHeight(h)
  end
  if not f:IsShown() then f:Show() end
  cardH = h
  -- (the item button: in the middle of the picture's panel; it hangs off the tracker, so it's placed from the tracker's
  -- top-left corner: the card's left edge is 8 in, the panel 8 more, STRIP + 8 down from the card's top)
  if not frozen and RG.TrackerCardItem then
    if itm then
      RG.TrackerCardItem(itm, itmQ, 16 + (MODEL_W - ITEM_SIZE) / 2, -(headH + STRIP + 8 + (MODEL_H - ITEM_SIZE) / 2), "TOPLEFT", ITEM_SIZE)
    elseif see then
      RG.TrackerCardItem(see, nil, 16 + MODEL_W - SEE_SIZE - SEE_INSET, -(headH + STRIP + 8 + MODEL_H - SEE_SIZE - SEE_INSET), "TOPLEFT", SEE_SIZE)
    else RG.TrackerCardItem(nil) end
  end
  if h ~= lastH then
    lastH = h
    -- the list under it moves with it
    if not RG.stepCardFromTracker and not frozen and RG.RedrawTracker then RG.RedrawTracker() end
  end
end
RG.StepLookFor = function(obj, it) return lookFor(obj, it) end

-- kept up to date: a second's tick (the objective itself is worked out at most every couple of seconds)
do
  -- (not under a loading screen: the step card and its model wait until the world is back)
  local tick = function()
    if RG.WorldLoading and RG.WorldLoading() then return end
    if f or (RG.Opt and RG.Opt("tracker")) then pcall(RG.RefreshStepView) end
  end
  if RG.PerfWrap then tick = RG.PerfWrap("stepView", tick) end
  -- As a loading screen starts, the step card lets go of its 3D model. Standing at a dungeon's portal it often shows a
  -- creature from inside (a boss a quest sends you to: Lower Blackrock Spire's), and the game is about to tear down the
  -- world and load that dungeon and its creatures. Two players crashed on Lower Blackrock Spire's loading screen. It is
  -- loaded again once you're back (outside an instance: inside one the card shows the icon).
  local away = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_LEAVING_WORLD", "LOADING_SCREEN_ENABLED" }) do pcall(away.RegisterEvent, away, e) end
  away:SetScript("OnEvent", function()
    if not model then return end
    model.cur = nil
    pcall(function() model:Hide(); if model.ClearModel then model:ClearModel() end end)
  end)
  local boot = CreateFrame("Frame")
  boot:RegisterEvent("PLAYER_ENTERING_WORLD")
  boot:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(1, tick) end
    tick()
  end)
end
