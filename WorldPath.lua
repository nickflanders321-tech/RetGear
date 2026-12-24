-- Waypath+ in the world, a trial of two things:
-- 1. The quest NPC the guide sends you to: a star over its head (the game's own raid marker, placed once the NPC is
--    your target, under your mouse or has a nameplate; never in a group) and a line in its tooltip saying what the
--    guide wants there. Settings > Guide, "npcMark".
-- 2. A compass strip at the top of the screen that shows which way the route goes: /wp path compass | off.
--    (Dots on the ground, a beacon at the next turn and arrows at your feet were tried too, drawn over the world from a
--    guessed camera: the game tells an add-on neither the camera's angle nor the ground's height, and they looked
--    terrible in play, 2026-12-24. Gone.)
local _, RG = ...
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local atan2, sqrt, floor, pi = math.atan2, math.sqrt, math.floor, math.pi

table.insert(RG.OPTIONS, { key = "npcMark", label = "Mark the quest NPC the guide sends me to (a star over its head, a line in its tooltip)", default = true })

local function secret(v) return RG.IsSecret and RG.IsSecret(v) end
local function fighting() return InCombatLockdown and InCombatLockdown() end

-- ===========================================================================
-- 1. The quest NPC: star and tooltip line
-- ===========================================================================
local want, mark, builtAt = {}, {}, -99   -- NPC name -> { "hand in ...", ... }; NPC name -> true (the stop you're sent to)
local function note(name, text)
  local l = want[name]
  if not l then l = {}; want[name] = l end
  for _, t in ipairs(l) do if t == text then return end end
  l[#l + 1] = text
end
local function build()
  local now = GetTime and GetTime() or 0
  if now - builtAt < 1 and now >= builtAt then return end
  builtAt = now
  want, mark = {}, {}
  -- every finished quest in your log, at who takes it
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
    local d = q.complete and RG.QDATA and RG.QDATA[q.id]
    local n = d and d.e and d.e[4]
    if n and n ~= "" then note(n, "hand in " .. (d.n or q.title or "a quest")) end
  end
  -- the guide's stops: what to pick up and hand in at each, the first one being where you're sent now
  local ok, plan = pcall(RG.GuidePlan or error)
  for si, s in ipairs(ok and type(plan) == "table" and plan.stops or {}) do
    for _, t in ipairs(s.items or {}) do
      local n = t.label
      if type(n) == "string" and n ~= "" and (t.act == "turnin" or t.act == "pickup") then
        note(n, (t.act == "turnin" and "hand in " or "pick up ") .. (t.title or "a quest"))
        if si == 1 then mark[n] = true end
      end
    end
  end
end
--- (for the checks) What the guide wants at an NPC, by name: a list of lines or nil; and whether it gets the star
function RG.NpcWanted(name)
  builtAt = -99
  build()
  return want[name], mark[name] == true
end

local STAR = 1
local starred = {}   -- GUIDs of the NPCs we put a star on, to take it off again once the guide has moved on
local function see(unit)
  if not RG.Opt("npcMark") or RG.CardsOnly() or not (SetRaidTarget and GetRaidTargetIndex) then return end
  if fighting() or (IsInGroup and IsInGroup()) then return end
  if RG.SafeUnit(UnitIsPlayer, unit) then return end
  local name = RG.SafeName(unit)
  local guid = RG.SafeUnit(UnitGUID, unit)
  if not (name and guid) then return end
  build()
  local ok, idx = pcall(GetRaidTargetIndex, unit)
  if not ok or secret(idx) then return end
  if mark[name] and not RG.SafeUnit(UnitIsDead, unit) then
    if not idx then
      if pcall(SetRaidTarget, unit, STAR) then starred[guid] = true end
    end
  elseif starred[guid] then
    starred[guid] = nil
    if idx == STAR then pcall(SetRaidTarget, unit, 0) end
  end
end
local markFrame = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED" }) do pcall(markFrame.RegisterEvent, markFrame, e) end
markFrame:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_TARGET_CHANGED" then unit = "target" elseif event == "UPDATE_MOUSEOVER_UNIT" then unit = "mouseover" end
  if unit then pcall(see, unit) end
end)

local function onUnitTip(tt)
  if tt ~= GameTooltip or not RG.Opt("npcMark") or RG.CardsOnly() then return end
  local unit
  if tt.GetUnit then
    local ok, _, u = pcall(tt.GetUnit, tt)
    if ok and u and not secret(u) then unit = u end
  end
  unit = unit or "mouseover"
  if RG.SafeUnit(UnitIsPlayer, unit) then return end
  local name = RG.SafeName(unit)
  if not name then return end
  build()
  local lines = want[name]
  if not lines then return end
  for _, t in ipairs(lines) do tt:AddLine("Waypath+: " .. t, 1, 0.82, 0.12, true) end
  tt:Show()
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) pcall(onUnitTip, tt) end)
elseif GameTooltip and GameTooltip.HookScript then
  pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(tt) pcall(onUnitTip, tt) end)
end

-- ===========================================================================
-- 2. The compass strip
-- ===========================================================================
local function mode() return RG.db and RG.db.worldPath == "compass" and "compass" or nil end

-- Where you are (north, west, in yards, as the walking routes count) every frame, without making anything
local hereC
local function here()
  if UnitPosition then
    local ok, x, y = pcall(UnitPosition, "player")
    if ok and type(x) == "number" and type(y) == "number" and not secret(x) and (x ~= 0 or y ~= 0) then return x, y end
  end
  if RG.PlayerWorld then
    local c, x, y = RG.PlayerWorld()
    if c and x then hereC = c; return x, y end
  end
end

-- The way ahead: the points to walk through, the last being the pin (rebuilt a few times a second)
local lineN, lineW, lineCount = {}, {}, 0
local pinKey, pinC, pinN, pinW
local turnText, turnIn
local function near(ax, ay, bx, by) return ax and bx and (ax - bx) ^ 2 + (ay - by) ^ 2 < 100 end
local function buildLine(pn, pw)
  lineCount, turnText, turnIn = 0, nil, nil
  local wp = C_Map and C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
  if not (wp and wp.position and RG.ToWorld) then pinKey = nil return end
  local key = wp.uiMapID * 1e8 + floor(wp.position.x * 1000) * 1e4 + floor(wp.position.y * 1000)
  if key ~= pinKey then
    pinKey = key
    pinC, pinN, pinW = RG.ToWorld(wp.uiMapID, wp.position.x * 100, wp.position.y * 100)
  end
  if not (pinC and pinN) then return end
  if RG.PlayerWorld then local c = RG.PlayerWorld(); if c then hereC = c end end
  if hereC and hereC ~= pinC then return end
  local path, from
  if RG.WalkState then
    local _, p, r = RG.WalkState()
    if p and r and r.aim and near(r.tx, r.ty, pinN, pinW) then path, from = p, r.aim end
  end
  if not path and RG.CityWalkState then
    local _, r = RG.CityWalkState()
    if r and r.path and r.aim and not r.straight and near(r.tx, r.ty, pinN, pinW) then path, from = r.path, r.aim end
  end
  if path then
    for i = from, #path do
      lineCount = lineCount + 1
      lineN[lineCount], lineW[lineCount] = path[i][1], path[i][2]
    end
  end
  if lineCount == 0 or not near(lineN[lineCount], lineW[lineCount], pinN, pinW) then
    lineCount = lineCount + 1
    lineN[lineCount], lineW[lineCount] = pinN, pinW
  end
  -- the next turn: where the way bends after the first point you can walk straight to
  if lineCount > 1 then
    local j = math.min(lineCount, 6)
    local a1 = atan2(lineW[1] - pw, lineN[1] - pn)
    local a2 = atan2(lineW[j] - lineW[1], lineN[j] - lineN[1])
    local turn = (a2 - a1 + pi) % (2 * pi) - pi
    turnIn = sqrt((lineN[1] - pn) ^ 2 + (lineW[1] - pw) ^ 2)
    turnText = math.abs(turn) < 0.35 and "Straight on" or (turn > 0 and "Turn left" or "Turn right")
  end
end
local strip
local function make()
  -- a strip at the top of the screen, the eight directions sliding along it as you turn
  strip = CreateFrame("Frame", "WaypathCompass", UIParent)
  strip:SetFrameStrata("BACKGROUND")
  strip:SetSize(340, 34); strip:SetPoint("TOP", UIParent, "TOP", 0, -90)
  strip:Hide()
  local bg = strip:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetTexture("Interface\\Buttons\\WHITE8X8"); bg:SetVertexColor(0.08, 0.06, 0.05, 0.85)
  strip.letters = {}
  for i, l in ipairs({ "N", "NW", "W", "SW", "S", "SE", "E", "NE" }) do
    local fs = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetText(l)
    strip.letters[i] = fs
  end
  strip.mark = strip:CreateTexture(nil, "OVERLAY")
  strip.mark:SetTexture("Interface\\Minimap\\MinimapArrow"); strip.mark:SetVertexColor(1, 0.82, 0.12); strip.mark:SetSize(26, 26)
  strip.text = strip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  strip.text:SetPoint("TOP", strip, "BOTTOM", 0, -12); strip.text:SetTextColor(1, 0.82, 0.12)
  -- (placed like our other on-screen pieces: /wp move or the game's Edit Mode, drag it, right-click to put it back)
  if RG.RegisterMover then pcall(RG.RegisterMover, strip, "compass", "Compass strip", { "TOP", "TOP", 0, -90 }) end
end

local stripSaid
local function drawStrip(pn, pw, facing)
  local half = strip:GetWidth() / 2 - 14
  for i, fs in ipairs(strip.letters) do
    local rel = ((i - 1) * pi / 4 - facing + pi) % (2 * pi) - pi   -- (left of where you face is above 0)
    if math.abs(rel) < pi / 2 then
      fs:ClearAllPoints()
      fs:SetPoint("CENTER", strip, "CENTER", -rel / (pi / 2) * half, 6)
      fs:Show()
    else fs:Hide() end
  end
  if lineCount == 0 then strip.mark:Hide(); strip.text:SetText(""); stripSaid = nil return end
  local rel = (atan2(lineW[1] - pw, lineN[1] - pn) - facing + pi) % (2 * pi) - pi
  local at = math.max(-1, math.min(1, -rel / (pi / 2)))
  strip.mark:ClearAllPoints()
  strip.mark:SetPoint("CENTER", strip, "BOTTOM", at * half, -2)
  -- (behind you: the mark waits at the strip's end, greyed)
  strip.mark:SetAlpha(math.abs(rel) > pi / 2 and 0.5 or 1)
  strip.mark:Show()
  local yd = floor(sqrt((pinN - pn) ^ 2 + (pinW - pw) ^ 2))
  local say = yd .. " yd" .. (turnText and turnIn and ("  \194\183  " .. turnText:lower() .. " in " .. floor(turnIn) .. " yd") or "")
  if say ~= stripSaid then stripSaid = say; strip.text:SetText(say) end
end

local acc = 1
local function tick(self, dt)
  if not mode() or RG.CardsOnly() then self:Hide() return end
  local pn, pw = here()
  local facing = GetPlayerFacing and GetPlayerFacing()
  if secret(facing) then facing = nil end
  local off = not (pn and facing) or (IsInInstance and IsInInstance()) or (UnitOnTaxi and UnitOnTaxi("player"))
  strip:SetAlpha(off and 0 or 1)
  if off then return end
  acc = acc + dt
  if acc >= 0.15 then acc = 0; buildLine(pn, pw) end
  drawStrip(pn, pw, facing)
end
local function start()
  if not strip then
    make()
    strip:SetScript("OnUpdate", RG.PerfWrap("compass strip", tick))
  end
  acc = 1
  strip:SetShown(mode() ~= nil)
end
--- (for the checks) The way ahead as the compass reads it: how many points, the turn's words, and whether it's on
function RG.WorldPathState() return lineCount, turnText, strip and strip:IsShown() or false end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
  -- (a view of the trial that is gone)
  if RG.db and RG.db.worldPath and RG.db.worldPath ~= "compass" then RG.db.worldPath = nil end
  if RG.db then RG.db.worldPathPitch, RG.db.worldPathFov = nil, nil end
  if mode() then start() end
end)

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd, arg = (msg or ""):lower():match("^%s*(%S+)%s*(%S*)")
  if cmd ~= "path" then return base(msg) end
  if not RG.db then return end
  if arg == "compass" or arg == "off" then
    RG.db.worldPath = arg == "compass" and arg or nil
    start()
    RG.Print("Compass strip: " .. (arg == "compass" and (GREEN .. "on|r") or (GREY .. "off|r")))
    return
  end
  RG.Print(GOLD .. "Compass strip (a trial):|r now " .. (mode() and "on" or "off") .. GREY .. "  \194\183  /wp path compass | off|r")
end
