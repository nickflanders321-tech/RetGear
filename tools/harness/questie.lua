-- A stand-in for Questie, the quest add-on nearly every player runs beside Waypath+ (run.lua --questie, or a check's
-- `questie = true`). Waypath+ behaves differently beside it: it lets go of its own objective spots for quests away
-- from your level (Speed.lua) and asks Questie's database instead (GPS.lua), steps back from what Questie already
-- shows (Core.lua's RG.QuestieDoes) and keeps its tracker off Questie's (Tracker.lua). Bugs in those paths only
-- showed up in the game, so the harness can now run with Questie "installed".
--
-- It answers only what Waypath+ asks of Questie, from its own copy of Objectives.lua (QuestieDB's Forever data
-- already, in map coordinates), read before Waypath+ loads, as Questie keeps a database of its own:
--   QuestieLoader:ImportModule("QuestieDB"): GetQuest (startedBy, finishedBy, ObjectiveData), GetNPC, GetItem,
--     GetObject (name, spawns by zone, the NPCs that drop an item)
--   QuestieLoader:ImportModule("ZoneDB"): GetUiMapIdByAreaId (the stand-in's zones are map IDs already)
--   Questie.db.profile: Questie's default settings
--   Questie_BaseFrame: Questie's tracker, at the top right
-- Like the real one, its database answers nothing until a few seconds after login (Questie builds it in the
-- background), so code that asks too early and keeps the answer is caught.
local M = {}
M.READY_AFTER = 5   -- seconds of game time after login before the database answers

function M.install(W, root)
  local G = W.G
  local chunk = assert(loadfile(root .. "/Objectives.lua"))
  local data = {}
  chunk(nil, data)
  local QD = data.QDATA or {}

  -- its own database, built once from the quest data
  local npcs, items, objects, quests = {}, {}, {}, {}
  local function spawn(t, id, name, map, x, y)
    if not id then return end
    local e = t[id]
    if not e then e = { id = id, name = name, spawns = {} }; t[id] = e end
    e.name = e.name or name
    if map and x and y then
      local l = e.spawns[map]
      if not l then l = {}; e.spawns[map] = l end
      if #l < 40 then l[#l + 1] = { x, y } end
    end
    return e
  end
  for qid, d in pairs(QD) do
    local q = { Id = qid, name = d.n, startedBy = { {} }, finishedBy = { {} }, ObjectiveData = {} }
    if d.s and d.s[5] then spawn(npcs, d.s[5], d.s[4], d.s[1], d.s[2], d.s[3]); q.startedBy[1][1] = d.s[5] end
    if d.e and d.e[5] then spawn(npcs, d.e[5], d.e[4], d.e[1], d.e[2], d.e[3]); q.finishedBy[1][1] = d.e[5] end
    for _, o in ipairs(d.o or {}) do
      local kind, label, mobs, pts, ids, thing = o[1], o[2], o[3] or {}, o[4] or {}, o[5] or {}, o[6]
      -- the mobs (k, and the ones an item drops from), each with its spots (a spot's 4th value is its mob's number)
      for i, mid in ipairs(ids) do
        local e = spawn(npcs, mid, mobs[i])
        for _, p in ipairs(pts) do if p[4] == i then spawn(npcs, mid, mobs[i], p[1], p[2], p[3]) end end
        if not next(e.spawns) and (kind == "k" or kind == "t") then for _, p in ipairs(pts) do spawn(npcs, mid, mobs[i], p[1], p[2], p[3]) end end
      end
      -- (someone to talk to, "t", is a creature objective to Questie too)
      -- (any of several creatures: Questie's "killcredit", with all of them)
      if kind == "k" and #ids > 1 then
        q.ObjectiveData[#q.ObjectiveData + 1] = { Type = "killcredit", IdList = ids, RootId = ids[1], Text = label }
      elseif (kind == "k" or kind == "t") and ids[1] then
        q.ObjectiveData[#q.ObjectiveData + 1] = { Type = "monster", Id = ids[1], Text = label }
      elseif kind == "i" and thing then
        local it = items[thing] or { id = thing, name = label, npcDrops = {}, objectDrops = {} }
        items[thing] = it
        for _, mid in ipairs(ids) do
          local seen = false
          for _, x in ipairs(it.npcDrops) do if x == mid then seen = true end end
          if not seen then it.npcDrops[#it.npcDrops + 1] = mid end
        end
        q.ObjectiveData[#q.ObjectiveData + 1] = { Type = "item", Id = thing, Text = label }
      elseif kind == "o" and thing then
        for _, p in ipairs(pts) do spawn(objects, thing, label, p[1], p[2], p[3]) end
        q.ObjectiveData[#q.ObjectiveData + 1] = { Type = "object", Id = thing, Text = label }
      else
        q.ObjectiveData[#q.ObjectiveData + 1] = { Type = "event", Text = label }
      end
    end
    quests[qid] = q
  end

  -- (Waypath+ checks Questie's database works with quest 783, A Threat Within, the first Human quest: every Questie
  -- has it, our quest data may not)
  quests[783] = quests[783] or { Id = 783, name = "A Threat Within", startedBy = { { 823 } }, finishedBy = { { 197 } }, ObjectiveData = {} }
  -- (the clock starts at login: M.login)
  local function ready()
    return M.readyAt ~= nil and (G.GetTime and G.GetTime() or 0) >= M.readyAt
  end
  M.ready = ready
  -- (as Questie defines them: GetQuest is called with a dot, the others with a colon. Called the other way they get no
  -- ID and answer nothing, with no error: Waypath+ did, and this stand-in took it, until 2026-12-30)
  local DB, ZoneDB = {}, {}
  function DB.GetQuest(id) if ready() then return quests[id] end end
  function DB:GetNPC(id) if id and ready() then return npcs[id] end end
  function DB:GetItem(id) if id and ready() then return items[id] end end
  function DB:GetObject(id) if id and ready() then return objects[id] end end
  function ZoneDB:GetUiMapIdByAreaId(area) return area end
  local modules = { QuestieDB = DB, ZoneDB = ZoneDB }
  G.QuestieLoader = { ImportModule = function(_, name) return modules[name] end }
  -- Questie's settings, as a fresh install has them
  G.Questie = { db = { profile = {
    autoAccept = { enabled = false }, autocomplete = false, trackerEnabled = true, nameplateEnabled = true,
    enableMapIcons = true, enableAvailable = true,
  } } }
  W.otherAddons.Questie = true
  M.quests, M.npcs, M.items, M.objects = quests, npcs, items, objects
  return M
end

-- At login: Questie starts building its database (ready a few seconds later) and shows its tracker
function M.login(W)
  local G = W.G
  M.readyAt = (G.GetTime and G.GetTime() or 0) + M.READY_AFTER
  if G.Questie_BaseFrame or not G.CreateFrame then return end
  local f = G.CreateFrame("Frame", "Questie_BaseFrame", G.UIParent)
  f:SetSize(280, 360)
  f:SetPoint("TOPRIGHT", G.UIParent, "TOPRIGHT", -60, -220)
  f:Show()
end

return M
