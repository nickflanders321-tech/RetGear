-- The bot (run.lua --play): plays a character by doing only what Waypath+ says, in the simulated world (world.lua).
--
-- Each turn it asks the guide for the route entry (RG.CurrentRouteEntry) and the step (RG.NextStep), then:
--   * a step with quests (RG.StepQuestLines): the first quest to hand in, else to pick up, else to work on. It walks
--     to the waypoint the guide gives for it, and hands in / accepts / does the objectives there;
--   * a hand-written step (no quests): walks to its waypoint, if any, and ticks it, as a player would;
--   * nothing to do at this level: grinds a level (a guide problem: the route has more quests than a character needs,
--     and with --verbose it lists what each zone still had).
-- It reports where the guide went wrong: a quest it can't pick up, a waypoint where the objective isn't, a step it
-- keeps coming back to without anything changing. Those are failures, like Lua errors.
local P = {}

function P.run(W, Wd, RG, opts, Inv, I)
  local S = Wd.state
  local me = W.me
  local M = Wd.MODEL   -- (the clock: how long a hand-in, a kill, a flight takes)
  local untilLevel = tonumber(opts.until_level) or 20
  local maxActions = tonumber(opts.max_actions) or 4000
  local R = { actions = 0, problems = {}, ticked = 0, tickedHand = 0, ground = {}, startLevel = me.level, steps = {}, log = {} }
  local problemSeen = {}
  local function problem(kind, text, where)
    local key = kind .. "|" .. text
    if problemSeen[key] then problemSeen[key].count = problemSeen[key].count + 1 return end
    local p = { kind = kind, text = text, where = where, level = me.level, count = 1 }
    problemSeen[key] = p
    R.problems[#R.problems + 1] = p
  end
  local function note(s) R.log[#R.log + 1] = string.format("[%2d] %s", me.level, s) end

  -- time passes: timers and per-frame updates (coarse while walking: one frame a second, at most a minute of them)
  -- kind: what it went on ("walk", "travel", "talk", "grind"; the world notes its own kills and gathering)
  local function wait(secs, kind)
    S.stats.seconds = S.stats.seconds + secs
    if kind then Wd.spend(kind, secs) end
    if opts.replay then return end   -- (a replay: only the clock moves; the guide isn't asked anything)
    local framed = math.min(secs, 60)
    W.step(framed, 1)
    -- (the rest ten minutes at a time: hours of kills in one go ran into W.advance's guard against a runaway timer,
    -- and FIFTY! YEP!'s 146 kills were reported as a Lua error)
    local rest = secs - framed
    while rest > 0 do local part = math.min(rest, 600); W.advance(part); rest = rest - part end
  end
  -- the zones the bot goes through, in order, with the levels it was there ({ zone, from, to, why }): how much it mixes
  -- zones, and what the guide sent it there for (R.why: the route entry, step and the one thing it was doing)
  R.path = {}
  local function notePlace()
    local z = Wd.mapName(S.map)
    local last = R.path[#R.path]
    if last and last.zone == z then last.to = me.level
    else R.path[#R.path + 1] = { zone = z, from = me.level, to = me.level, why = R.why } end
  end
  -- Trips back: at every quest giver the bot visits, the route's quests that giver could hand it right then; coming back
  -- later (after walking away) for one of those is a trip the guide could have saved (Islen Waterseer offers Cleansed
  -- Water Returns to Felwood the moment you hand in Seeking Spiritual Aid there)
  local givers   -- giver NPC ID -> { quest IDs in the route }
  local visits = {}   -- giver NPC ID -> { avail = {id = true}, level, map, x, y, left }
  local function availableAt(npc)
    if not givers then
      givers = {}
      local inRoute = {}
      for _, list in pairs(RG.STEP_QUESTS or {}) do for _, ids in pairs(list) do for _, id in ipairs(ids) do inRoute[id] = true end end end
      for id in pairs(inRoute) do
        local d = RG.QDATA[id]
        if d and d.s and d.s[5] and not d.rep then givers[d.s[5]] = givers[d.s[5]] or {}; table.insert(givers[d.s[5]], id) end
      end
    end
    local out = {}
    for _, id in ipairs(givers[npc] or {}) do
      local d = RG.QDATA[id]
      if not S.done[id] and not Wd.entry(id) and (not RG.QuestForMe or RG.QuestForMe(d)) and not (RG.HideProfQuest and RG.HideProfQuest(id))
        and not (RG.QuestIsGrey and RG.QuestIsGrey(d.l)) and not RG.QuestHeld(id, d) then out[id] = true end
    end
    return out
  end
  local function atGiver(npc, acceptedId, where)
    if not npc then return end
    local prev = visits[npc]
    if acceptedId and prev and prev.left and prev.avail[acceptedId] then
      local d = RG.QDATA[acceptedId]
      problem("revisit", "came back to " .. tostring(d and d.s and d.s[4]) .. " for " .. tostring(d and d.n) .. " (" .. acceptedId ..
        "), which it could have taken on its visit at level " .. prev.level, where)
    end
    visits[npc] = { avail = availableAt(npc), level = me.level, map = S.map, x = S.x, y = S.y }
  end
  local function leaveGivers(wp)
    for _, v in pairs(visits) do
      if not v.left and (wp[1] ~= v.map or (Wd.yards(v.map, v.x, v.y, wp[1], wp[2] / 100, wp[3] / 100) or 0) > 150) then v.left = true end
    end
  end
  -- go to a waypoint { uiMapID, x 0-100, y 0-100 }: on foot (or the mount), by the flight paths learned so far, by
  -- zeppelin or boat (travel.lua works out which, and how long it takes)
  R.trips = { walk = 0, fly = 0, ride = 0, far = 0 }
  local moved = 0   -- (seconds spent getting somewhere so far: the dungeons' ledger, below)
  local movedFar = 0   -- (of them, to another zone or by flight)
  local function walk(wp)
    if not wp or not wp[1] then return end
    leaveGivers(wp)
    local tx, ty = wp[2] / 100, wp[3] / 100
    local secs, how = Wd.tripTo(wp)
    moved = moved + secs
    if wp[1] ~= S.map or how ~= "walk" then
      -- to another zone, or a flight within this one: there in one go
      movedFar = movedFar + secs
      notePlace()
      W.context = "travelling to " .. Wd.mapName(wp[1])
      if wp[1] ~= S.map then
        R.trips[how] = (R.trips[how] or 0) + 1
        if opts.verbose then note(string.format("  TRIP %s %.0fs %s -> %s | %s", how, secs, Wd.mapName(S.map), Wd.mapName(wp[1]), tostring(R.why))) end
      end
      Wd.setPos(wp[1], tx, ty)
      notePlace()
      wait(secs, "travel")
      return
    end
    local n = math.max(1, math.min(30, math.floor(secs / 2)))
    local x0, y0 = S.x, S.y
    W.context = "walking"
    for k = 1, n do
      Wd.setPos(S.map, x0 + (tx - x0) * k / n, y0 + (ty - y0) * k / n)
      wait(secs / n, "walk")
    end
  end

  -- The tape (--tape FILE): everything the bot did to the world, in order, one thing a line, so a run can be played
  -- again without the guide (--replay FILE), in the same order or another (tools/harness/weave/README, "The tape").
  --   go MAP X Y | accept ID [1: from the bags] | work ID | ww (the wait that follows a work: its seconds, 5 at least)
  --   handin ID | abandon ID | buy ID WHAT | fill ID | farm ID | dungeon MINS NAMES IDS | wait SECS KIND | xp N | grind
  --   T LEVEL KEY ACT ID NAME ZONE SECS MOVED FAR XP CONTINENT WX WY MAP X Y REQ QLEVEL: the end of a turn, and what it was
  --   k SPAWNS KILLS LEVEL:RANK:KILLS;... | o SECS: after a work, each camp fought and the seconds that weren't kills
  --   (for tools/harness/weave/*.py; a replay skips them and writes its own)
  -- Only what changed the world is on it: an accept or a hand-in the game refused isn't.
  local tape, pendingWork, taping = (opts.tape or opts.replay) and {} or nil, nil, true
  local tapeProg = {}
  local function rec(...) if tape and taping then tape[#tape + 1] = table.concat({ ... }, "\t") end end
  local world0 = {}
  if tape then
    local wait0, walk0 = wait, walk
    wait = function(secs, kind)
      if kind == nil and pendingWork and math.abs(secs - math.max(pendingWork, 5)) < 1e-6 then rec("ww"); pendingWork = nil
      else rec("wait", string.format("%.3f", secs), kind or "-") end
      local was = taping
      taping = false; wait0(secs, kind); taping = was
    end
    walk = function(wp)
      if not wp or not wp[1] then return end
      local c, wx, wy = Wd.worldPos(wp[1], wp[2] / 100, wp[3] / 100)
      rec("go", wp[1], string.format("%.3f", wp[2]), string.format("%.3f", wp[3]), c or -1, string.format("%.1f", wx or 0), string.format("%.1f", wy or 0))
      pendingWork = nil
      local was = taping
      taping = false; walk0(wp); taping = was
    end
    for _, k in ipairs({ "accept", "work", "handIn", "abandon", "buy", "runDungeon" }) do world0[k] = Wd[k] end
    Wd.accept = function(id, bag)
      local ok, why = world0.accept(id, bag)
      if ok then rec("accept", id, bag and 1 or 0) end
      return ok, why
    end
    Wd.work = function(id)
      local a, b, c, d = world0.work(id)
      rec("work", id); pendingWork = b or 0
      -- (what the work was, for a model that weighs it at another level: each camp's spawns, kills and mobs as
      -- level:rank:kills, and the seconds that weren't kills)
      for _, pl in ipairs(Wd.lastPools or {}) do
        local ms = {}
        for _, m in ipairs(pl.mobs) do ms[#ms + 1] = string.format("%g:%d:%d", m[1], m[2], m[3]) end
        rec("k", pl.spawns, pl.n, table.concat(ms, ";"))
      end
      if (Wd.lastOther or 0) > 0 then rec("o", string.format("%.1f", Wd.lastOther)) end
      return a, b, c, d
    end
    Wd.handIn = function(id)
      local ok, why = world0.handIn(id)
      if ok then rec("handin", id) end
      return ok, why
    end
    Wd.abandon = function(id) local ok = world0.abandon(id); if ok then rec("abandon", id) end return ok end
    Wd.buy = function(id, what) local n = world0.buy(id, what); if n > 0 then rec("buy", id, what) end return n end
    Wd.runDungeon = function(names, mins, ids)
      local l = {}
      for id in pairs(ids) do l[#l + 1] = id end
      table.sort(l)
      rec("dungeon", mins, table.concat(names, ";"), table.concat(l, ","))
      return world0.runDungeon(names, mins, ids)
    end
  end

  -- What the route still has: each zone entry's quests that aren't done, by what keeps the guide from them: the game
  -- gives them now (the entry is outside its levels), they've gone grey, the guide holds them for a level or leaves
  -- them out, they need a level within 3, or they wait on another quest. Lines for the log, the entries with most
  -- to take now first; xp: with each entry's quest XP still to be had (the facts' own, at the quest's level).
  local function routeLeft(lvl, max, xp)
    local rows = {}
    for _, r in ipairs(RG.ROUTE or {}) do
      local key = r.zone .. "|" .. r.from
      local seen, c, names, sum = {}, { now = 0, grey = 0, gate = 0, left = 0, soon = 0, after = 0, other = 0 }, {}, 0
      for _, ids in pairs(r.kind == "zone" and (RG.STEP_QUESTS or {})[key] or {}) do
        for _, id in ipairs(ids) do
          local d = RG.QDATA[id]
          if d and not seen[id] and not d.rep and not RG.QuestDone(id) and not Wd.entry(id) and (not RG.QuestForMe or RG.QuestForMe(d)) then
            seen[id] = true
            local game, held = RG.QuestBlocked(id), RG.QuestHeld(id)
            local kind
            if not game and not held then kind = (RG.QuestIsGrey and RG.QuestIsGrey(d.l)) and "grey" or "now"
            elseif not game then kind = tostring(held):find("left out", 1, true) and "left" or "gate"
            elseif (d.r or 1) > lvl and tostring(game):find("at level", 1, true) then kind = (d.r - lvl <= 3) and "soon" or "other"
            elseif tostring(game):find("after", 1, true) then kind = "after"
            else kind = "other" end
            c[kind] = c[kind] + 1
            if kind ~= "grey" and kind ~= "other" then sum = sum + (Wd.questXP(id, d.l, d.l) or 0) end
            if kind == "now" or kind == "gate" or kind == "left" or kind == "soon" then
              names[#names + 1] = string.format("%s (%d, %s%s)", tostring(d.n), d.l or 0, kind, kind == "soon" and (" " .. d.r) or "")
            end
          end
        end
      end
      if c.now + c.gate + c.left + c.soon + (xp and c.after or 0) > 0 then
        local a, b = RG.GuideWindow(r)
        rows[#rows + 1] = { n = xp and sum or (c.now * 1000 + c.gate + c.left + c.soon), text = string.format(
          "%s (the guide goes at %d-%d): %d to take now, %d held for a level, %d left out, %d need a level within 3, %d grey, %d after another quest%s",
          key, a, b, c.now, c.gate, c.left, c.soon, c.grey, c.after,
          xp and string.format(": %d XP", sum) or (": " .. table.concat(names, "; ", 1, math.min(#names, 8)))) }
      end
    end
    table.sort(rows, function(x, y) return x.n > y.n end)
    local out = {}
    for k = 1, math.min(#rows, max) do out[k] = rows[k].text end
    return out
  end
  local function grind(why)
    local from = me.level
    -- what the zone ranking had to offer instead (none: every zone for this level waits on something)
    local offer = {}
    if RG.SmartRankNow then
      for k, o in ipairs(RG.SmartRankNow()) do if k <= 3 then offer[#offer + 1] = o.r.zone .. " " .. string.format("%.1f", o.score) end end
    end
    why = why .. "; the zone ranking offered: " .. (#offer > 0 and table.concat(offer, ", ") or "nothing")
    if os.getenv("BOT_DEBUG") then
      local r = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
      if r then
        local key = r.zone .. "|" .. r.from
        RG.ForgetNextStep()
        why = why .. "\n      entry " .. key .. ", next step " .. tostring(RG.NextStep(r)) .. ", smartStepOrder " .. tostring(RG.Opt("smartStepOrder"))
        for i, ids in ipairs((RG.STEP_QUESTS or {})[key] or {}) do
          if not RG.StepIsDone(r, i) then
            local acts = {}
            for _, l in ipairs(RG.StepQuestLines(r, i) or {}) do acts[#acts + 1] = l.act .. ":" .. tostring(l.id) .. (l.away and "(away)" or "") end
            local alls = {}
            for _, id in ipairs(ids) do alls[#alls + 1] = tostring(id) end
            why = why .. "\n      step " .. i .. " ids " .. table.concat(alls, ",") .. " lines " .. table.concat(acts, " ")
          end
        end
      end
    end
    -- (--verbose) what the route still had that the guide didn't offer
    if opts.verbose and RG.QuestBlocked then
      for _, t in ipairs(routeLeft(from, 14)) do why = why .. "\n      had: " .. t end
    end
    note("grinds a level: " .. why)
    -- (a guide problem: the route has more quests than a character needs, so a level of nothing but killing for XP is
    -- the guide's zone pick gone wrong; RG.TRY.reach, Smart.lua)
    problem("grind", "the guide had nothing to do at level " .. from .. " and the bot killed mobs for the level: " .. tostring(why:match("^[^\n]*")), "level " .. from)
    R.ground[#R.ground + 1] = { level = from, why = why:match("^[^\n]*") }
    W.context = "grinding"
    local guard = 0
    rec("grind")
    local was = taping
    taping = false
    while me.level == from and me.level < 60 and guard < 4000 do
      guard = guard + 1
      S.stats.kills = S.stats.kills + 1
      Wd.giveXP(Wd.killXP(me.level, me.level), "kill")
      if guard % 10 == 0 then wait(10 * Wd.killSeconds(me.level, me.level, 0), "grind") end
    end
    taping = was
  end

  -- tick a step by hand, as a player clicking it would (and a moment passes: the guide works out its pick at most once a second)
  local botTicked = {}   -- steps the bot ticked to get past a problem: what they held, it never did
  local function tick(key, i, text, forced)
    RG.TickStep(key .. "#" .. i, text)
    if forced then for _, id in ipairs(RG.STEP_QUESTS[key] and RG.STEP_QUESTS[key][i] or {}) do botTicked[id] = key .. " step " .. i end end
    wait(2)
  end

  -- where each quest is in the route (entry order, step), to say why a quest's prerequisite was never done
  local routeOrder, questAt = {}, {}
  for n, r in ipairs(RG.ROUTE or {}) do routeOrder[r.zone .. "|" .. r.from] = n end
  for key, list in pairs(RG.STEP_QUESTS or {}) do
    for i, ids in pairs(list) do
      for _, id in ipairs(ids) do
        local cur = questAt[id]
        local o = routeOrder[key] or 999
        if not cur or o < cur.o or (o == cur.o and i < cur.i) then questAt[id] = { key = key, i = i, o = o } end
      end
    end
  end
  -- Why a quest of the step at (key, i) is blocked: the first missing prerequisite and what happened to it.
  -- Returns the kind ("cascade" when the bot itself skipped the prerequisite) and a sentence.
  local function blockedWhy(id, key, i)
    local Q = RG.QDATA
    local d = Q[id] or {}
    local missing = {}
    for _, p in ipairs(d.pg or {}) do if not S.done[p] then missing[#missing + 1] = p end end
    if d.ps and #d.ps > 0 then
      local any = false
      for _, p in ipairs(d.ps) do if S.done[p] then any = true end end
      if not any then for _, p in ipairs(d.ps) do missing[#missing + 1] = p end end
    end
    -- only while its parent quest is in the log
    if d.pa and not Wd.entry(d.pa) then missing[#missing + 1] = d.pa end
    if #missing == 0 then return "other", "blocked, but not by an earlier quest" end
    local p = missing[1]
    local pd = Q[p] or {}
    local pname = tostring(pd.n or ("quest " .. p)) .. " (" .. p .. ")"
    if botTicked[p] then return "cascade", "needs " .. pname .. ", which the bot skipped at " .. botTicked[p] end
    local at = questAt[p]
    -- one that starts from an item or object (no quest giver): a player finds it on the way, the bot can't
    if not at and not pd.s then return "item-start", "needs " .. pname .. ", which starts from an item or object the bot couldn't take yet" end
    if not at then return "not-in-route", "needs " .. pname .. ", which isn't in the route" end
    -- in this same step and blocked too: it follows from that quest's own problem
    if at.key == key and at.i == i then return "cascade", "needs " .. pname .. ", in this same step and blocked itself" end
    local here = routeOrder[key] or 999
    if at.o > here or (at.o == here and at.i > i) then return "order", "needs " .. pname .. ", which comes later in the route (" .. at.key .. " step " .. at.i .. ")" end
    -- why the guide counts that earlier step as done (its own words)
    local stepWhy
    for _, rr in ipairs(RG.ROUTE or {}) do
      if rr.zone .. "|" .. rr.from == at.key then local d2, w2 = RG.StepIsDone(rr, at.i); stepWhy = d2 and tostring(w2 or "done") or "not done" end
    end
    if stepWhy and stepWhy:lower():find("grey") then
      return "grey-prereq", "needs " .. pname .. " (" .. at.key .. " step " .. at.i .. "), which the guide skipped as grey (it says: " .. stepWhy .. ")"
    end
    if stepWhy == "not done" then
      return "skipped-step", "needs " .. pname .. " (" .. at.key .. " step " .. at.i .. "), whose step isn't done, but the guide moved on to this one"
    end
    -- what the guide itself thinks of the prerequisite
    local isDone = function(q) return S.done[q] == true end
    local why, never
    if RG.QuestHeld then why, never = RG.QuestHeld(p, pd, isDone) end
    if never then
      return "hidden-prereq", "needs " .. pname .. " (" .. at.key .. " step " .. at.i .. "), which the guide hides as never available: " .. tostring(why)
    end
    return "earlier", "needs " .. pname .. " from an earlier step (" .. at.key .. " step " .. at.i .. ") that counted as done without it" ..
      (why and (" (the guide says it's blocked: " .. tostring(why) .. ")") or "")
  end

  -- Gear: equip what the add-on calls an upgrade (RG.Compare), and check it doesn't contradict itself
  R.gear = { equips = {}, score = {} }
  local equipCount, noFlip = {}, {}
  local function gearUp()
    if not Inv then return end
    for _ = 1, 20 do
      local did = false
      for _, x in ipairs(Inv.bagItems()) do
        local it = I.get(x.id)
        if it and Inv.EQUIP[it.loc] and it.req <= me.level and not noFlip[x.id] then
          local d, slot = RG.Compare(it.link)
          if d and d > 0.5 then
            local before = Inv.gearScore(RG)
            local beforeEquip = {}
            for s2, id2 in pairs(Inv.equip) do beforeEquip[s2] = id2 end
            local ok, eslot, old = Inv.equipFrom(x.bag, x.slot, slot)
            if ok then
              did = true
              equipCount[x.id] = (equipCount[x.id] or 0) + 1
              note(string.format("equips %s (+%.0f)%s", it.name, d, old and (" over " .. I.get(old).name) or ""))
              -- the whole outfit, by the add-on's own scoring, must not get worse (a shield taking off a two-hander...)
              local after = Inv.gearScore(RG)
              if after < before - 0.5 then
                local lost = {}
                for s2, id2 in pairs(beforeEquip) do if Inv.equip[s2] ~= id2 and s2 ~= eslot then lost[#lost + 1] = I.get(id2).name end end
                problem("downgrade", string.format("the add-on called %s a +%.0f upgrade, but putting it on lowered the score of everything worn from %.0f to %.0f%s",
                  it.name, d, before, after, #lost > 0 and (" (it took off " .. table.concat(lost, ", ") .. ")") or ""), "level " .. me.level)
              end
              R.gear.equips[#R.gear.equips + 1] = { level = me.level, name = it.name, delta = d }
              wait(1)
              if equipCount[x.id] > 1 then
                problem("flip-flop", "the bot equipped " .. it.name .. " (" .. x.id .. ") more than once: the add-on keeps calling items it replaced upgrades again", "level " .. me.level)
                noFlip[x.id] = true
              end
              if old then
                local od = RG.Compare(I.get(old).link, eslot)
                if od and od > 0.5 then
                  problem("flip-flop", string.format("right after %s replaced %s, the add-on calls %s an upgrade again (+%.0f)", it.name, I.get(old).name, I.get(old).name, od), "level " .. me.level)
                  noFlip[old] = true
                end
              end
              break   -- the bags changed: look again
            end
          end
        end
      end
      if not did then break end
    end
  end
  -- a vendor visit: the add-on gets its turn first (selling junk), then the bot sells what isn't an upgrade
  local handedAtVendor = 0
  local function vendor()
    if not Inv then return end
    Inv.visitVendor(function(x)
      local it = I.get(x.id)
      if not it or it.classID == 12 then return false end
      if it.quality == 0 then return true end
      if Inv.EQUIP[it.loc] and it.req <= me.level then
        local d = RG.Compare(it.link)
        return not d or d <= 0
      end
      return false
    end)
  end
  local lastLevel, lastHanded = me.level, 0

  -- Quests that start from an object or an item aren't in the route (no giver to send you to): a player comes across
  -- them. When the step's quests wait on one, the bot goes where it starts, takes it, does it and hands it in.
  R.found = 0
  local function missingStarter(id, depth)
    depth = depth or 0
    local d = RG.QDATA[id]
    if not d or depth > 8 then return nil end
    local missing = {}
    for _, p in ipairs(d.pg or {}) do if not S.done[p] and not Wd.entry(p) then missing[#missing + 1] = p end end
    if d.ps and #d.ps > 0 then
      local any = false
      for _, p in ipairs(d.ps) do if S.done[p] or Wd.entry(p) then any = true end end
      if not any then for _, p in ipairs(d.ps) do missing[#missing + 1] = p end end
    end
    for _, p in ipairs(missing) do
      local pd = RG.QDATA[p]
      if pd and not pd.s and Wd.canAccept(p) then return p end
      -- further up the chain: Book Return waits on Shhh!, which waits on ... Nibbled-On Book, found on the way
      local deeper = pd and missingStarter(p, depth + 1)
      if deeper then return deeper end
    end
  end
  local function doFound(p)
    local pd = RG.QDATA[p]
    R.why = "found: " .. tostring(pd.n)
    walk(Wd.starterSpot(p))
    local ok, why = Wd.accept(p)
    if not ok then return false, why end
    R.found = R.found + 1
    note("finds " .. tostring(pd.n) .. " (starts from " .. ((Wd.starters[p] or {}).k == "i" and "a dropped item" or "an object") .. ")")
    for _ = 1, 8 do
      local sp = Wd.objectiveSpot(p)
      if not sp then break end
      walk(sp); local _, secs = Wd.work(p); wait(math.max(secs, 5))
    end
    Wd.work(p)
    if pd.e then walk(pd.e) end
    Wd.handIn(p)
    wait(5)
    return true
  end

  -- Class quests: the route's steps carry most of them; the rest the tracker lists beside the route ("Class quests:
  -- pick up now", RG.ClassQuests). A player does those on the way: when the giver is in the zone they're in or the
  -- one the guide sends them to next (or when the route has nothing else for them), not by crossing the world at once.
  -- The bot does the same, and notes when each one became available and when it was handed in.
  R.classQuests = {}
  local cqSeen, cqSkip = {}, {}
  local function doClassQuests()
    if not RG.ClassQuests then return end
    local moment = S.stats.handedIn .. ":" .. me.level   -- (a quest it couldn't take is tried again after the next change)
    -- where the guide goes next (its step's map), or nil when the route has nothing for now
    local r = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
    local ni = r and RG.NextStep(r)
    local nextWp = ni and RG.StepWaypoint and RG.StepWaypoint(r, ni)
    local function onTheWay(wp) return not ni or (wp and (wp[1] == S.map or (nextWp and wp[1] == nextWp[1]))) end
    for _, q in ipairs(RG.ClassQuests(5)) do
      if not cqSeen[q.id] then cqSeen[q.id] = { id = q.id, name = q.name, lvl = q.lvl, req = q.req, listed = me.level } end
      local rec = cqSeen[q.id]
      -- "pick up now" for a quest well above your level (Brutal Armor, level 30, at 20): noted; the bot, like a
      -- player, waits until it's within 3 levels (the world can't make a quest harder for being above you)
      if q.now and q.lvl and q.lvl > me.level + 3 then rec.tooHigh = rec.tooHigh or me.level end
      if q.now and (not q.lvl or q.lvl <= me.level + 3) and cqSkip[q.id] ~= moment and not S.done[q.id] and onTheWay(q.wp) then
        rec.now = rec.now or me.level
        W.phase = "class quest " .. tostring(q.name)
        R.why = "class quest (side list): " .. tostring(q.name)
        walk(q.wp)
        local ok, why = Wd.accept(q.id)
        if not ok then cqSkip[q.id] = moment; rec.failed = why
        else
          note("class quest: " .. tostring(q.name))
          local d = RG.QDATA[q.id]
          for _ = 1, 8 do local sp = Wd.objectiveSpot(q.id); if not sp then break end; walk(sp); local _, secs = Wd.work(q.id); wait(math.max(secs, 5)) end
          Wd.work(q.id)
          if d and d.e then walk(d.e) end
          local handed = Wd.handIn(q.id)
          if handed then rec.done = me.level; rec.failed = nil; R.classQuests[#R.classQuests + 1] = rec else cqSkip[q.id] = moment; rec.failed = "couldn't hand it in" end
          wait(5)
        end
        return true
      end
    end
  end

  -- --card: the step card as the tracker has it now (RG.Objective: the plan's first stop), worked out afresh: the bot
  -- doesn't wait for the guide's once-a-second beat. It's what a player following the arrow does, where the bot
  -- without --card takes the step's quest lines in their listed order.
  local function card()
    if RG.ForgetQuestSpots then RG.ForgetQuestSpots() end
    if RG.ForgetNextStep then RG.ForgetNextStep() end
    RG.lastGuideError = nil
    local obj = RG.Objective(true)
    if RG.lastGuideError then problem("plan-error", "the plan failed: " .. tostring(RG.lastGuideError), "level " .. me.level) end
    return obj
  end
  local function complete(e) for _, o in ipairs(e.objs) do if o.have < o.need then return false end end return true end
  local function qname(id) local d = RG.QDATA[id]; return tostring(d and d.n or "?") .. " (" .. tostring(id) .. ")" end
  -- --zone-list FILE (with --card): the guide's zones come from a list, one zone a line, as tools/harness/weave/zones.py
  -- plans them (visits.py --zones-out writes the file from a plan's replay), not from its ranking: RG.TRY.list
  -- (Profile.lua; Smart.lua RG.ListZone, Guide.lua buildTasks). The guide's plan is then the list's zone: every route
  -- quest that can be taken there and every quest of the log with something there, and nothing out of it. The bot
  -- stays with a zone of the list while the card has a stop, then moves the place in the list on to the next zone
  -- that has one (a dungeon's Run step and the shopping stop come as the guide has them). A line can end with the
  -- level the plan came to the zone at (a tab, then the level): the list isn't moved on to a zone meant for more than
  -- --zone-ahead levels (2) above the character's; with nothing to do where it is, the guide's own ranking picks
  -- until the level is there (a list planned for another character of the side: its first zones have nothing for
  -- this one, and without the levels the whole list was passed over at level 1). Past the list's end the rule goes
  -- off and the ranking picks for good.
  local zlist, zlHold
  local zlAhead = tonumber(opts.zone_ahead) or 2
  -- (--zone-behind N: a zone of the list meant for more than N levels under the character's is passed over, whatever
  -- it still has: a character with more XP than the plan had, rested, outgrows the list's zones, and played in the
  -- list's order it was slower than the guide's own ranking from half as much XP again. Off without it.)
  local zlBehind = tonumber(opts.zone_behind)
  R.zoneList = nil
  if opts.zone_list and opts.card then
    zlist = { level = {} }
    for line in io.lines(opts.zone_list) do
      line = line:gsub("%s+$", "")
      local zone, lv = line:match("^(.-)\t(%d+)$")
      zone = zone or line
      if zone ~= "" and zone ~= zlist[#zlist] then zlist[#zlist + 1] = zone; zlist.level[#zlist] = tonumber(lv) end
    end
    -- (--zone-quests FILE: the plan's own quests, an id a line; the guide on the list picks up no other)
    if opts.zone_quests then
      -- (a line can go on with the level the plan takes the quest at and the level it first works on it: with
      -- --zone-early N the guide leaves a quest until it's within N levels of that, as the plan leaves it for a
      -- later visit)
      zlist.keep = {}
      local early = tonumber(opts.zone_early)
      if early then zlist.at, zlist.work, zlist.early = {}, {}, early end
      for line in io.lines(opts.zone_quests) do
        local id, a, w = line:match("^%s*(%d+)%s*(%d*)%s*(%d*)")
        id = tonumber(id)
        if id then
          zlist.keep[id] = true
          if early then zlist.at[id], zlist.work[id] = tonumber(a), tonumber(w) end
        end
      end
    end
    RG.ZONE_LIST = zlist
    RG.TRY.list = true
    RG.db.listAt = 1
    if RG.TryChanged then RG.TryChanged() elseif RG.Touch then RG.Touch() end
    R.zoneList = { n = #zlist, used = 1, passed = 0, past = 0, held = 0 }
  end
  local function zlWork(obj) return obj ~= nil and (obj.stop ~= nil or obj.kind == "run" or obj.kind == "shop") end
  local function zlSwitch(on)
    RG.TRY.list = on or nil
    if RG.TryChanged then RG.TryChanged() elseif RG.Touch then RG.Touch() end
  end
  local function zlPick()
    if not zlist then return end
    if zlHold then zlHold = nil; zlSwitch(true) end   -- (it waited for a level: asked again)
    if not RG.TRY.list then R.zoneList.past = R.zoneList.past + 1 return end
    local at0 = RG.db.listAt
    while RG.db.listAt <= #zlist do
      local here, nxt = zlist.level[RG.db.listAt], zlist.level[RG.db.listAt + 1]
      local outgrown = zlBehind and here and nxt and nxt < me.level - zlBehind
      if outgrown then R.zoneList.outgrown = (R.zoneList.outgrown or 0) + 1
      elseif zlWork(card()) then break end
      local nl = zlist.level[RG.db.listAt + 1]
      if nl and nl > me.level + zlAhead then zlHold = true break end
      RG.db.listAt = RG.db.listAt + 1
      R.zoneList.passed = R.zoneList.passed + 1
      if RG.Touch then RG.Touch() end
    end
    if RG.db.listAt > #zlist then
      -- (the list is over: the guide's own ranking from here)
      zlSwitch(false)
      note("zone list: over (" .. #zlist .. " zones), the guide's ranking from here")
    elseif zlHold then
      -- (nothing here, and the list's next zone is for a later level: the ranking picks for this turn)
      R.zoneList.held = R.zoneList.held + 1
      zlSwitch(false)
    elseif RG.db.listAt ~= at0 then
      R.zoneList.used = R.zoneList.used + 1
      note("zone list: " .. tostring(zlist[RG.db.listAt]) .. " (" .. RG.db.listAt .. " of " .. #zlist .. ")")
    end
  end
  R.cardActs, R.lineActs = 0, 0
  R.notBefore, R.gaveUps = {}, 0   -- what the bot wouldn't fight or see through (a player's judgement: world.lua's camp), and the level it would at
  -- everything done, in order, for --play-dump: { seconds so far, level, XP so far, route entry, step, what, quest, map }
  R.events = {}
  local function event(key, i, act, id)
    R.events[#R.events + 1] = { math.floor(S.stats.seconds), me.level, S.stats.questXP + S.stats.killXP, key or "", i or 0, act or "", id or 0, S.map or 0 }
  end

  -- the Ordered Guide's dungeons (--dungeons, DungeonWeave.lua): the card's "Run" step is run with a group (world.lua's
  -- Wd.runDungeon: the group's wait, the minutes inside, the kills' XP, the quests of it done), and what the guide puts
  -- before its plan for a dungeon (a quest of it to fetch before the run, one to hand in after) is done as the card says.
  -- True when it did one.
  R.dungeons = {}
  -- The dungeons' ledger: what each dungeon cost and gave, to weigh it against the route's own pace at that level.
  -- R.ledger[visit] = { secs (everything done for it), collect / go / inside / after (seconds: its quests and what leads
  -- to them before the run, getting to the door, the group's wait and the run, handing in), back (the trip of the first
  -- thing done after it: getting back to the route, at most), xp, levels (the XP as parts of the level it came at),
  -- from (the level its first thing was done at) }. An action is a dungeon's when the card's item says so (task.dungeon).
  -- R.errands: each of those actions in turn, { visit, act, quest id, zone it was done in, seconds, of them getting
  -- there, XP, level }: which quest's pick-up or hand-in cost a trip, and what it gave (--verbose lists them).
  R.ledger, R.ledgerOrder, R.errands = {}, {}, {}
  local ledTag, ledKind, ledLast, ledIt
  local function ledgerOf(name)
    local L = R.ledger[name]
    if not L then
      L = { name = name, secs = 0, collect = 0, go = 0, inside = 0, after = 0, back = 0, xp = 0, levels = 0, from = me.level }
      R.ledger[name] = L; R.ledgerOrder[#R.ledgerOrder + 1] = L
    end
    return L
  end
  -- (the dungeon's own quest an errand is for: itself, or the one its chain leads to, as the dungeon's plan has it the
  -- first time the quest is seen, when the chain is still whole)
  local targetOf = {}
  local function targetFor(name, id)
    if not id or targetOf[id] then return targetOf[id] end
    local v = RG.WeaveVisit and RG.WeaveVisit(name)
    for _, dn in ipairs(v or {}) do
      RG.PrepForget()
      for _, t in ipairs(RG.PrepPlan(dn).quests or {}) do
        for _, st in ipairs(t.chain or {}) do if not targetOf[st.id] then targetOf[st.id] = t.id end end
      end
    end
    RG.PrepForget()
    targetOf[id] = targetOf[id] or id
    return targetOf[id]
  end
  local function ledgerMark(name, it)
    local v = RG.WeaveVisit and RG.WeaveVisit(name)
    ledTag, ledIt = name, it
    if it and it.id then it.target = targetFor(name, it.id) end
    ledKind = (v and RG.db.dungeonRan and RG.db.dungeonRan[v[1]]) and "after" or "collect"
  end
  local function dungeonStep()
    if not (opts.card and RG.WeaveOn and RG.WeaveOn()) then return false end
    local obj = card()
    if obj and obj.kind == "run" and obj.visit then
      local v = obj.visit
      if not obj.wp then problem("dungeon", "no entrance for " .. tostring(RG.WeaveName(v)), "level " .. me.level) end
      local m0 = moved
      walk(obj.wp)
      ledTag, ledKind = RG.WeaveName(v), "inside"
      local L = ledgerOf(ledTag)
      L.go = L.go + (moved - m0); L.inside = L.inside - (moved - m0)
      L.ranAt = me.level
      local ids, n = {}, 0
      for _, q in ipairs(RG.WeaveInLog(v).left) do ids[q.id] = true; n = n + 1 end
      local names = {}
      for _, name in ipairs(v) do names[#names + 1] = name end
      -- (the quests that start inside, from someone there or from a drop, are taken and done in the same run, as a
      -- group does: The Unsent Letter from VanCleef, Willix the Importer's escort. One still above you waits.)
      local inside = 0
      for _, name in ipairs(names) do
        RG.PrepForget()
        for _, t in ipairs(RG.PrepPlan(name).quests or {}) do
          if t.state == "inside" and not ids[t.id] and Wd.accept(t.id, true) then ids[t.id] = true; n = n + 1; inside = inside + 1 end
        end
      end
      local from, xp0 = me.level, S.stats.questXP + S.stats.killXP
      wait((RG.WEAVE_GROUP_WAIT or 10) * 60, "group")
      local xp = Wd.runDungeon(names, v.mins, ids)
      wait(v.mins * 60, "dungeon")
      -- (a quest of the run that is handed in inside the dungeon, with no one outside to take it, is handed in there,
      -- as a group does on its way through: The Sparklematic 5200!, Legends of Maraudon, The Love Potion. Left in the
      -- log, seven of them had it full at 40 by level 57, and the guide's next pick-ups were refused)
      local handedInside = {}
      for id in pairs(ids) do handedInside[#handedInside + 1] = id end
      table.sort(handedInside)
      local insideIn = 0
      for _, id in ipairs(handedInside) do
        local d, e = RG.QDATA[id], Wd.entry(id)
        if e and d and not (d.e and d.e[1]) and complete(e) and Wd.handIn(id) then insideIn = insideIn + 1 end
      end
      RG.db.dungeonRan = RG.db.dungeonRan or {}
      for _, name in ipairs(names) do RG.db.dungeonRan[name] = true end
      if RG.Touch then RG.Touch() end
      note(string.format("runs %s at %d: %d quests (%d taken inside, %d handed in inside), %d XP from its mobs", tostring(RG.WeaveName(v)), from, n, inside, insideIn, xp))
      -- (and the dungeon's quests it went in without, and why: what the guide could collect better)
      for _, name in ipairs(names) do
        RG.PrepForget()
        for _, t in ipairs(RG.PrepPlan(name).quests or {}) do
          if t.state ~= "have" and t.state ~= "ready" then
            note(string.format("   without %s (%d): %s%s", tostring(t.name), t.id, tostring(t.state), t.why and (", " .. tostring(t.why)) or ""))
          end
        end
      end
      R.dungeons[#R.dungeons + 1] = { name = RG.WeaveName(v), level = from, quests = n, xp = xp, at = S.stats.seconds }
      event(nil, nil, "dungeon")
      return true
    end
    local it = obj and obj.stop and obj.stop.items and obj.stop.items[1]
    if it and it.dungeon and it.id and (it.act == "pickup" or it.act == "turnin") then
      ledgerMark(it.dungeon, it)
      walk(obj.wp)
      local ok, why
      if it.act == "pickup" then ok, why = Wd.accept(it.id) else ok, why = Wd.handIn(it.id) end
      if ok then note((it.act == "pickup" and "accepts " or "hands in ") .. qname(it.id) .. " for " .. it.dungeon)
      else
        problem("dungeon", "the card says " .. (it.act == "pickup" and "pick up " or "hand in ") .. qname(it.id) .. " for " .. it.dungeon .. ", but the game says: " .. tostring(why), "level " .. me.level)
        if RG.SkipStop then RG.SkipStop(obj.stop) end
      end
      wait(M.talk, "talk")
      event(nil, nil, it.act, it.id)
      return true
    end
    return false
  end

  -- R.turns: every turn of the loop below, { level, key (the route entry it was for: "Felwood|51"), act, id, zone (where
  -- it ended), secs, moved (of them getting there), far (of them to another zone), xp, part (the XP as a part of the
  -- level) }: where a level's hours went, zone by zone (--verbose lists them; tools/harness/zones/).
  R.turns = {}
  local function turnMark() return { t = S.stats.seconds, xp = S.stats.questXP + S.stats.killXP, moved = moved, far = movedFar, max = W.G.UnitXPMax("player"), level = me.level } end
  local function turnNote(t0, key, act, id)
    local dx = (S.stats.questXP + S.stats.killXP) - t0.xp
    R.turns[#R.turns + 1] = { level = t0.level, key = key or "-", act = act or "-", id = id or 0, zone = Wd.mapName(S.map), secs = S.stats.seconds - t0.t,
      moved = moved - t0.moved, far = movedFar - t0.far, xp = dx, part = t0.max > 0 and dx / t0.max or 0 }
    if tape then
      -- (which quests of the log this turn moved on, and which it finished: a kill counts for every quest that wants
      -- the mob, so another order has to keep a quest in the log for the turns that moved it on)
      local now = {}
      for _, e in ipairs(S.log) do
        local have, full = 0, true
        for _, o in ipairs(e.objs) do have = have + o.have; if o.have < o.need then full = false end end
        local was = tapeProg[e.id]
        if was and have > was.have + 1e-9 then rec("prog", e.id) end
        if full and not (was and was.full) then rec("done", e.id) end
        now[e.id] = { have = have, full = full }
      end
      tapeProg = now
      local c, wx, wy = Wd.worldPos(S.map, S.x, S.y)
      local d = RG.QDATA[id or 0]
      rec("T", t0.level, key or "-", act or "-", id or 0, d and d.n or "-", Wd.mapName(S.map), string.format("%.1f", S.stats.seconds - t0.t),
        string.format("%.1f", moved - t0.moved), string.format("%.1f", movedFar - t0.far), dx, c or -1, string.format("%.1f", wx or 0), string.format("%.1f", wy or 0),
        S.map or 0, string.format("%.3f", S.x * 100), string.format("%.3f", S.y * 100), d and d.r or 0, d and d.l or 0)
    end
  end
  -- --nudge "49=4000": that much XP out of nowhere on reaching that level. Two runs that differ by a nudge show how
  -- much of a difference in hours is the route's own unsteadiness (tools/harness/zones/).
  local nudges = {}
  for lv, n in tostring(opts.nudge or ""):gmatch("(%d+)=(%d+)") do nudges[tonumber(lv)] = tonumber(n) end
  -- --replay FILE: a tape played again, as it is or in another order (tools/harness/weave/tape.py makes them): the
  -- world does what the tape says and keeps its own clock; the guide isn't asked anything. What the game refuses is
  -- counted (R.replay: an accept or a hand-in that didn't go through, a work the player gave up on), not made up for.
  if opts.replay then
    R.replay = { lines = 0, refused = {}, gaveUp = 0 }
    local function refused(what, id, why)
      local d = RG.QDATA[id]
      local t = R.replay.refused
      t[#t + 1] = string.format("level %d: %s %s (%d): %s [turn %d]", me.level, what, tostring(d and d.n), id, tostring(why), R.actions)
    end
    local lastSecs = 0
    local t0 = turnMark()
    for line in io.lines(opts.replay) do
      local f = {}
      for v in (line .. "\t"):gmatch("(.-)\t") do f[#f + 1] = v end
      local op, id = f[1], tonumber(f[2])
      R.replay.lines = R.replay.lines + 1
      if op == "go" then walk({ tonumber(f[2]), tonumber(f[3]), tonumber(f[4]) })
      elseif op == "accept" then
        local ok, why = Wd.accept(id, f[3] == "1")
        if not ok then refused("accept", id, why) end
      elseif op == "work" then
        local moved, secs, gaveUp, notBefore = Wd.work(id)
        -- (in another order the place on the tape can be one the mob isn't known at yet: the add-on learned it from a
        -- kill made for another quest, which now comes later. The player goes to the quest's own spot, as the bot
        -- does when the guide's waypoint isn't at the objective; counted: R.replay.elsewhere)
        if (moved or 0) == 0 and not gaveUp then
          local sp = Wd.objectiveSpot(id)
          if sp and not Wd.near(sp, 0.03) then
            walk(sp)
            moved, secs, gaveUp, notBefore = Wd.work(id)
            R.replay.elsewhere = (R.replay.elsewhere or 0) + 1
          end
        end
        lastSecs = secs or 0
        pendingWork = lastSecs
        if gaveUp then
          -- (the turn it was, counted from 0, and the level the world says it can be done at: tools/harness/weave/zones.py
          -- reads this line and keeps that turn for then)
          R.replay.gaveUp = R.replay.gaveUp + 1
          local d = RG.QDATA[id]
          note(string.format("gives up on %s (%d): %s [turn %d, again at %d]", tostring(d and d.n), id, tostring(gaveUp), R.actions, notBefore or 99))
        end
      elseif op == "ww" then wait(math.max(lastSecs, 5))
      elseif op == "wait" then wait(tonumber(f[2]), f[3] ~= "-" and f[3] or nil)
      elseif op == "handin" then
        local ok, why = Wd.handIn(id)
        -- (in another order a quest can come to its hand-in a few kills short: a kill counts for every quest in the
        -- log, and how many a turn makes depends on what else wanted them. The player goes back and finishes it, and
        -- that's counted: R.replay.wentBack, with what it took)
        if not ok and why == "not complete" then
        local back = { S.map, S.x * 100, S.y * 100 }
          local t1 = S.stats.seconds
          for _ = 1, 8 do
            local sp = Wd.objectiveSpot(id)
            if not sp then break end
            walk(sp)
            local _, secs, gaveUp = Wd.work(id)
            if gaveUp then break end
            wait(math.max(secs or 0, 5))
          end
          walk(back)
          ok, why = Wd.handIn(id)
          R.replay.wentBack = (R.replay.wentBack or 0) + 1
          R.replay.wentBackSecs = (R.replay.wentBackSecs or 0) + (S.stats.seconds - t1)
        end
        if not ok then refused("hand in", id, why) end
      elseif op == "abandon" then Wd.abandon(id)
      elseif op == "buy" then Wd.buy(id, f[3])
      elseif op == "fill" then
        local e = Wd.entry(id)
        if e then for _, o in ipairs(e.objs) do o.have = o.need end end
        rec("fill", id)
      elseif op == "farm" then
        local secs = 0
        for _, fb in ipairs(RG.BringFarmable(RG.QDATA[id]) or {}) do secs = secs + Wd.farm(fb.o, fb.need, (RG.QDATA[id] or {}).l) end
        lastSecs = secs
        rec("farm", id); pendingWork = secs
      elseif op == "dungeon" then
        local names, ids = {}, {}
        for n in tostring(f[3]):gmatch("[^;]+") do names[#names + 1] = n end
        for q in tostring(f[4] or ""):gmatch("%d+") do ids[tonumber(q)] = true end
        Wd.runDungeon(names, tonumber(f[2]), ids)
      elseif op == "xp" then Wd.giveXP(id, "kill"); rec("xp", id)
      elseif op == "grind" then grind("the tape says so")
      elseif op == "T" then
        R.actions = R.actions + 1
        if #S.log > (R.maxLog or 0) then R.maxLog, R.maxLogAt = #S.log, me.level end
        turnNote(t0, f[3], f[4], tonumber(f[5]))
        t0 = turnMark()
        if me.level >= untilLevel then break end
      end
    end
  end
  local lastSig, same = nil, 0
  while not opts.replay and me.level < untilLevel and R.actions < maxActions do
    if nudges[me.level] then local n = nudges[me.level]; nudges[me.level] = nil; Wd.giveXP(n, "kill"); rec("xp", n) end
    -- the tracker's class quests come first when it says "pick up now"
    local c0 = turnMark()
    -- (RG.TRY.errand: the guide's own plan carries them now, where it goes anyway)
    if not (RG.TRY and (RG.TRY.errand or RG.TRY.list)) and doClassQuests() then R.actions = R.actions + 1; turnNote(c0, "class quests", "class", 0) end
    -- after a hand-in or a level-up: put on upgrades; every 10 hand-ins (or with full bags), a vendor
    if Inv and (S.stats.handedIn ~= lastHanded or me.level ~= lastLevel) then
      if me.level ~= lastLevel and me.level % 10 == 0 then
        local sc, n = Inv.gearScore(RG)
        R.gear.score[#R.gear.score + 1] = { level = me.level, score = sc, slots = n }
      end
      lastHanded, lastLevel = S.stats.handedIn, me.level
      W.phase = "gear (level " .. me.level .. ")"
      gearUp()
      local freeSlots = 56 - #Inv.bagItems()
      if S.stats.handedIn - handedAtVendor >= 10 or freeSlots < 8 then handedAtVendor = S.stats.handedIn; vendor() end
    end
    R.actions = R.actions + 1
    -- (how full the quest log gets: it holds 40, and the guide can't pick up a 41st)
    if #S.log > (R.maxLog or 0) then R.maxLog, R.maxLogAt = #S.log, me.level end
    W.phase = "playing (level " .. me.level .. ")"
    zlPick()
    local zlNow = zlist and RG.TRY.list and true or false
    local r = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
    if not r and zlNow then for _, e in ipairs(RG.ROUTE or {}) do if e.kind == "zone" then r = e break end end end
    local led0 = { t = S.stats.seconds, xp = S.stats.questXP + S.stats.killXP, moved = moved, max = W.G.UnitXPMax("player"), level = me.level }
    ledTag, ledKind, ledIt = nil, nil, nil
    local t0, tKey, tAct, tId = turnMark(), nil, nil, nil
    if dungeonStep() then
      -- (a dungeon's run, or what the guide has you do for one: done above)
    elseif not r then
      tKey, tAct = "no entry", "grind"
      grind("the guide has no route entry for this level")
      event(nil, nil, "grind")
    else
      local i = RG.NextStep(r)
      -- (--zone-list: the list's zone has a stop on the card with every step of its entry done: a quest of the log
      -- that ends there. The card is followed all the same)
      if not i and zlNow then i = 1 end
      local key = r.zone .. "|" .. r.from
      local text = i and RG.STEPS[key] and RG.STEPS[key][i] or nil
      tKey, tAct = key, "grind"
      if not i then
        grind("every step in " .. r.zone .. " (" .. r.from .. "-" .. r.to .. ") is done")
        event(key, nil, "grind")
      else
        local where = key .. " step " .. i
        R.steps[where] = true
        local lines = RG.StepQuestLines(r, i)
        local l
        for _, x in ipairs(lines or {}) do if x.act ~= "later" then l = x break end end
        -- (--card) what the card says to do comes before the step's own lines: its first thing, where it says
        local obj = opts.card and card() or nil
        local it = obj and obj.stop and obj.stop.items and obj.stop.items[1]
        if it and it.dungeon then ledgerMark(it.dungeon, it) end
        if it and it.id then
          local line = l
          local e = Wd.entry(it.id)
          local d = RG.QDATA[it.id]
          l = { act = it.act, id = it.id, name = it.title or (d and d.n), wp = obj.wp, card = obj, label = it.label }
          if it.act == "turnin" and not e and d and d.bi and RG.HasBringItems and RG.HasBringItems(d) then l.bi = true
          elseif it.act == "doing" and not e and RG.BringFarmable and RG.BringFarmable(d) then l.farm = true
          elseif it.act ~= "pickup" and not e then
            problem("card", "the card heads with " .. (it.act == "turnin" and "handing in " or "working on ") .. qname(it.id) .. ", which isn't in the quest log", where)
            if RG.SkipStop then RG.SkipStop(obj.stop) end
            l = line
          elseif it.act == "turnin" and not complete(e) then
            local left = {}
            for _, o in ipairs(e.objs) do if o.have < o.need then left[#left + 1] = o.label .. " " .. math.floor(o.have) .. "/" .. o.need end end
            problem("card", "the card heads with handing in " .. qname(it.id) .. " while its objectives aren't done (" .. table.concat(left, ", ") .. ")", where)
          end
          if l and l.card then R.cardActs = R.cardActs + 1 end
        elseif obj and obj.kind == "shop" then
          -- the shopping stop before a new zone: the nearest auction house, and what the zone's quests ask you to bring
          R.why = where .. ": shopping for " .. r.zone
          walk(obj.wp)
          for _, e in ipairs(RG.BringList(r) or {}) do if Inv and Inv.add then Inv.add(e.item, e.need) end end
          RG.db.shopDone = RG.db.shopDone or {}; RG.db.shopDone[obj.shopKey] = true
          note("shops for " .. r.zone)
          wait(60, "talk")
          l, lines = { act = "shopped", id = 0 }, lines or {}
        elseif zlNow then
          l = nil   -- (--zone-list: only what the card says; the step's own lines are the zone ranking's guide)
        elseif opts.card and l then
          -- the card has no stop for something the step's lines say can be done now: the bot goes by the line, and says so
          R.lineActs = R.lineActs + 1
          problem("no-card", "the card (" .. tostring(obj and (tostring(obj.kind) .. ": " .. tostring(obj.text)) or "empty") .. ") has no stop for " ..
            l.act .. " " .. qname(l.id) .. ", which the step lists as something to do now", where)
        end
        -- (RG.TRY.visit) all the step has left waits for a visit to another zone, and the card has no stop: the guide is
        -- in a zone with nothing to do. A guide problem; the bot makes the trip, as it would have without the rule.
        if not l and lines then
          for _, x in ipairs(lines) do
            if x.visit then
              problem("visit", "all this step has left waits for a visit to " .. tostring(x.visit) .. " (" .. qname(x.id) .. ") and the card has no stop: the bot made the trip", where)
              l = { act = x.visitAct, id = x.id, name = x.name, wp = x.wp, prog = x.prog }
              break
            end
          end
        end
        R.why = where .. ": " .. (l and (l.act .. " " .. tostring(l.name)) or "step")
        local progress = 0
        for _, e in ipairs(S.log) do for _, o in ipairs(e.objs) do progress = progress + o.have end end
        local sig = where .. ":" .. (l and (l.act .. ":" .. l.id .. ":" .. tostring(l.label or "")) or "none") .. ":" .. #S.log .. ":" .. Wd.state.stats.handedIn .. ":" .. me.level .. ":" .. progress
        if sig == lastSig then same = same + 1 else same = 0 end
        lastSig = sig
        if zlNow and not l then
          wait(1)   -- (the card had a stop a moment ago and has none now: the list moves on at the next turn)
        elseif l and l.act == "shopped" then
          -- (done above)
        elseif l and l.act == "pickup" and R.notBefore[l.id] and me.level < R.notBefore[l.id] then
          -- a quest the bot gave up on, offered again before it's the level for it: left alone, as a player who knows it
          -- would (the add-on's own "not offered", which lasts until the next level)
          RG.db.notOffered = RG.db.notOffered or {}
          RG.db.notOffered[l.id] = me.level
          if RG.MarkQuestsDirty then RG.MarkQuestsDirty() end
          if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end
          R.declined = (R.declined or 0) + 1
          same = 0
          wait(1)
        elseif same >= 3 and l and l.card and same < 6 then
          -- the card stuck on one stop: skip it, as a player pressing Skip would (the step is ticked if that doesn't help)
          problem("stuck", "the card keeps saying " .. l.act .. " " .. qname(l.id) .. " with nothing changing; the bot skipped the stop", where .. ": " .. tostring(text))
          if RG.SkipStop then RG.SkipStop(l.card.stop) end
        elseif same >= 3 then
          problem("stuck", "the guide keeps sending the bot to the same thing with nothing changing: " ..
            (l and (l.act .. " " .. tostring(l.name) .. " (" .. l.id .. ")") or "this step") .. ". The bot ticked the step to move on.", where .. ": " .. tostring(text))
          tick(key, i, text, true); R.tickedHand = R.tickedHand + 1; same = 0
        elseif lines == nil and not (l and l.card) then
          -- a hand-written step: go there and tick it
          local wp = RG.StepWaypoint and RG.StepWaypoint(r, i)
          walk(wp)
          if not RG.StepIsDone(r, i) then
            note("ticks: " .. tostring(text):sub(1, 90))
            tick(key, i, text); R.ticked = R.ticked + 1
          end
        elseif not l then
          if lines == nil then
            -- (a hand-written step the card had nothing for either: handled above)
          elseif #lines == 0 then
            problem("empty", "a step that isn't done has no quests left to do; the bot ticked it", where .. ": " .. tostring(text))
            tick(key, i, text, true); R.tickedHand = R.tickedHand + 1
          else
            -- everything here opens later: for your level, grind; otherwise say why each quest is blocked
            local why, levelOnly = {}, true
            for _, x in ipairs(lines) do
              why[#why + 1] = tostring(x.name) .. ": " .. tostring(x.npc)
              -- (a quest the bot is leaving until it's the level for it waits for a level too)
              if not tostring(x.npc):lower():find("level") and not tostring(x.npc):find("not offered yet", 1, true) then levelOnly = false end
            end
            local starter
            for _, x in ipairs(lines) do starter = starter or missingStarter(x.id) end
            if starter then
              local ok, why2 = doFound(starter)
              if not ok then
                problem("starter", "the step waits on " .. tostring(RG.QDATA[starter].n) .. " (" .. starter .. "), which starts from an item or object, but the bot couldn't take it: " .. tostring(why2), where)
                tick(key, i, text, true); R.tickedHand = R.tickedHand + 1
              end
            elseif levelOnly then grind("the step's quests need a higher level (" .. table.concat(why, "; ") .. ")")
            else
              -- one problem per blocked quest, by cause; a cascade (the bot skipped the prerequisite) isn't the guide's fault
              for _, x in ipairs(lines) do
                if not tostring(x.npc):lower():find("level") and not tostring(x.npc):find("not offered yet", 1, true) then
                  local kind, sentence = blockedWhy(x.id, key, i)
                  problem(kind, tostring(x.name) .. " (" .. x.id .. ") is blocked: " .. sentence, where .. ": " .. tostring(text))
                end
              end
              tick(key, i, text, true); R.tickedHand = R.tickedHand + 1
            end
          end
        elseif l.act == "pickup" then
          if not l.wp then problem("no-waypoint", "no waypoint to pick up " .. tostring(l.name) .. " (" .. l.id .. ")", where) end
          walk(l.wp)
          local ok, why = Wd.accept(l.id)
          if ok then
            note("accepts " .. tostring(l.name))
            local d = RG.QDATA[l.id]
            atGiver(d and d.s and d.s[5], l.id, where .. ": " .. tostring(text))
          else
            problem("pickup", "the guide says pick up " .. tostring(l.name) .. " (" .. l.id .. "), but the game says: " .. tostring(why), where .. ": " .. tostring(text))
            -- (a full quest log, the first time: what's in it, by the route entry each quest is of and the level it was
            -- taken at; "dungeon": kept for a dungeon's run)
            if tostring(why):find("log is full", 1, true) and not R.fullLog then
              R.fullLog = true
              local by, order = {}, {}
              for _, e in ipairs(S.log) do
                local at = questAt[e.id]
                local k = (RG.IsDungeonQuest and RG.IsDungeonQuest(e.id) and "dungeon") or (at and at.key) or "not on the route"
                if not by[k] then by[k] = {}; order[#order + 1] = k end
                by[k][#by[k] + 1] = tostring(e.name or (RG.QDATA[e.id] and RG.QDATA[e.id].n)) .. " (" .. tostring(e.level or "?") .. (complete(e) and ", done" or "") .. ")"
              end
              table.sort(order, function(x, y) return #by[x] > #by[y] end)
              for _, k in ipairs(order) do note("  full quest log: " .. k .. ": " .. table.concat(by[k], "; ")) end
            end
          end
          wait(M.talk, "talk")
        elseif l.act == "doing" and l.farm then
          -- items to collect for a quest you take by handing them in (Salve via Hunting): the world gives them where
          -- they drop, as a player killing there would get them
          walk(l.wp)
          local secs = 0
          for _, f in ipairs(RG.BringFarmable(RG.QDATA[l.id]) or {}) do
            if Inv then Inv.add(f.item, f.need) end
            secs = secs + Wd.farm(f.o, f.need, (RG.QDATA[l.id] or {}).l)
          end
          rec("farm", l.id); pendingWork = secs
          note("collects the items for " .. tostring(l.name))
          wait(math.max(secs, 5))
        elseif l.act == "doing" then
          local wp = l.wp
          if not wp then
            local sp = Wd.objectiveSpot(l.id)
            wp = sp
          end
          walk(wp)
          local moved, secs = 0, 0
          -- (the card's "Buy 10 Zesty Clam Meat at the auction house": bought there, into the bags)
          if l.card and tostring(l.label):match("^Buy ") then
            moved, secs = Wd.buy(l.id, l.label), 30
            for _, b in ipairs((RG.QDATA[l.id] or {}).br or {}) do
              local name = W.G.GetItemInfo and W.G.GetItemInfo(b[1])
              if Inv and Inv.add and (not name or tostring(l.label):find(name, 1, true)) then Inv.add(b[1], b[2]); moved = moved + 1 end
            end
            if moved > 0 then note("buys " .. tostring(l.label):gsub("^Buy ", "")) end
          end
          local gaveUp, notBefore
          if moved == 0 then moved, secs, gaveUp, notBefore = Wd.work(l.id) end
          if moved == 0 and not gaveUp then
            -- the guide's waypoint isn't where the objective is: try the world's own spot, and say so
            local sp = Wd.objectiveSpot(l.id)
            if sp and l.wp then
              problem("waypoint", "the guide's waypoint for " .. tostring(l.name) .. " (" .. l.id .. ") isn't near its objective", where)
              walk(sp)
              moved, secs, gaveUp, notBefore = Wd.work(l.id)
            end
          end
          if moved > 0 then note("works on " .. tostring(l.name) .. (#(Wd.lastWork or {}) > 0 and (": " .. table.concat(Wd.lastWork, "; ")) or "")) end
          if gaveUp then
            -- what a player alone wouldn't take on, or see through: they find out when they get there, drop the quest
            -- and leave it until they're the level for it (if ever)
            R.gaveUps = R.gaveUps + 1
            R.notBefore[l.id] = notBefore or 99
            problem("not-now", "the guide sent the bot to " .. tostring(l.name) .. " (" .. l.id .. ") at level " .. me.level .. ": " .. tostring(gaveUp), where)
            note("gives up on " .. tostring(l.name) .. ": " .. tostring(gaveUp) .. (notBefore and notBefore < 99 and (" (again at " .. notBefore .. ")") or ""))
            wait(M.giveUp, "wasted")
            Wd.abandon(l.id)
            RG.db.notOffered = RG.db.notOffered or {}
            RG.db.notOffered[l.id] = me.level
            if RG.MarkQuestsDirty then RG.MarkQuestsDirty() end
          end
          wait(math.max(secs, 5))
        elseif l.act == "turnin" then
          walk(l.wp)
          if l.bi and not Wd.entry(l.id) then
            -- a quest you take by handing in its items (Salve via Hunting): talking to the giver takes it and hands it
            -- in at once, the items out of your bags
            Wd.accept(l.id)
            local e = Wd.entry(l.id)
            if e then for _, o in ipairs(e.objs) do o.have = o.need end; rec("fill", l.id) end
            for _, b in ipairs((RG.QDATA[l.id] or {}).bi or {}) do if Inv and Inv.remove then Inv.remove(b[1], b[2]) end end
          end
          local ok, why = Wd.handIn(l.id)
          if ok then
            note("hands in " .. tostring(l.name))
            local d = RG.QDATA[l.id]
            atGiver(d and d.e and d.e[5], nil, where)
          else
            problem("turnin", "the guide says hand in " .. tostring(l.name) .. " (" .. l.id .. "), but: " .. tostring(why), where)
          end
          wait(M.talk, "talk")
        end
        event(key, i, l and l.act or "step", l and l.id)
        tAct, tId = l and l.act or "step", l and l.id
      end
    end
    turnNote(t0, ledTag and ("dungeon: " .. ledTag) or tKey, tAct or (ledIt and ledIt.act) or (ledTag and "run"), tId or (ledIt and ledIt.id))
    -- (the dungeons' ledger: what this turn took and gave, to the dungeon it was for; the trip of the first turn after
    -- a dungeon's, to that dungeon as its way back)
    if ledTag then
      local L = ledgerOf(ledTag)
      local dt, dx = S.stats.seconds - led0.t, (S.stats.questXP + S.stats.killXP) - led0.xp
      L.secs = L.secs + dt; L[ledKind] = L[ledKind] + dt
      L.xp = L.xp + dx; L.levels = L.levels + (led0.max > 0 and dx / led0.max or 0)
      R.errands[#R.errands + 1] = { visit = ledTag, act = ledIt and ledIt.act or "run", id = ledIt and ledIt.id or 0, zone = Wd.mapName(S.map),
        target = ledIt and ledIt.target or 0,
        secs = dt, moved = moved - led0.moved, xp = dx, level = led0.level }
      ledLast = ledTag
    elseif ledLast then
      ledgerOf(ledLast).back = ledgerOf(ledLast).back + (moved - led0.moved)
      ledLast = nil
    end
  end
  R.endLevel = me.level
  notePlace()
  -- (--verbose) what the route had left at the end, the entries with most quest XP unused first: how much more there
  -- is than a character needs, and where
  if opts.verbose and RG.QuestBlocked then
    for _, t in ipairs(routeLeft(me.level, 40, true)) do note("left at the end: " .. t) end
  end
  R.classSeen = {}
  for _, c in pairs(cqSeen) do R.classSeen[#R.classSeen + 1] = c end
  -- (the tape, written out; the world's own functions back as they were)
  for k, fn in pairs(world0) do Wd[k] = fn end
  if opts.tape and tape then
    local fh = assert(io.open(opts.tape, "w"))
    -- (what tape.py needs to weigh another order without the world: the clock's numbers, the XP of each level, the
    -- flight masters and the zeppelins and boats in world yards, and each quest's level and what it needs first. A
    -- replay skips these lines.)
    local head = {}
    local function h(...) head[#head + 1] = table.concat({ ... }, "\t") end
    h("C", me.race or "?", me.class or "?", me.faction or "?")
    for k, v in pairs(M) do if type(v) == "number" then h("M", k, v) end end
    h("X", table.concat(Wd.XPMAX, ","))
    local side = me.faction == "Alliance" and "A" or "H"
    for _, f in ipairs(RG.FLIGHTS or {}) do
      local c, wx, wy = Wd.worldPos(f[3], f[4] / 100, f[5] / 100)
      if c and (f[6] == "N" or f[6] == side) then h("F", f[1] .. ", " .. f[2], c, string.format("%.1f", wx), string.format("%.1f", wy), f[3]) end
    end
    for _, r in ipairs(Wd.travel.RIDES or {}) do
      if not r[1] or r[1] == side then
        local c1, x1, y1 = Wd.worldPos(r[2][1], r[2][2] / 100, r[2][3] / 100)
        local c2, x2, y2 = Wd.worldPos(r[3][1], r[3][2] / 100, r[3][3] / 100)
        if c1 and c2 then h("R", c1, string.format("%.1f", x1), string.format("%.1f", y1), c2, string.format("%.1f", x2), string.format("%.1f", y2), r[4]) end
      end
    end
    local seen = {}
    for _, line in ipairs(tape) do
      local op, id = line:match("^(%a+)\t(%d+)")
      id = tonumber(id)
      local d = (op == "accept" or op == "handin" or op == "work") and not seen[id] and RG.QDATA[id]
      if d then
        seen[id] = true
        h("Q", id, d.r or 0, d.l or 0, table.concat(d.pg or {}, ","), table.concat(d.ps or {}, ","), table.concat(d.x or {}, ","), d.nx or 0,
          d.cq and 1 or 0, (RG.IsDungeonQuest and RG.IsDungeonQuest(id)) and 1 or 0, d.n or "?", Wd.questXP(id, d.l, d.l) or 0)
      end
    end
    fh:write(table.concat(head, "\n"), "\n")
    fh:write(table.concat(tape, "\n"), "\n")
    fh:close()
  end
  table.sort(R.classSeen, function(a, b) return (a.req or 0) < (b.req or 0) end)
  -- cascades are reported, but only the first cause counts as a failure
  R.info = {}
  local keep = {}
  for _, p in ipairs(R.problems) do
    if p.kind == "cascade" or p.kind == "item-start" or p.kind == "revisit" or p.kind == "no-card" or p.kind == "not-now" then R.info[#R.info + 1] = p else keep[#keep + 1] = p end
  end
  R.problems = keep
  return R
end

return P
