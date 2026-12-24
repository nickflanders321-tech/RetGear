-- Waypath+ in the world, a trial of two things:
-- 1. The quest NPC the guide sends you to: a star over its head (the game's own raid marker, placed once the NPC is
--    your target, under your mouse or has a nameplate; never in a group) and a line in its tooltip saying what the
--    guide wants there. Settings > Guide, "npcMark".
-- 2. A path to follow, drawn on the screen over the world: /wp path dots | beacon | compass | feet | off.
--    The game tells an add-on neither the camera's angle nor the height of the ground. The camera's direction is
--    read off the game's own marker over the map pin when it is on screen (C_Navigation.GetFrame), and is otherwise
--    taken to be behind your character; the ground is taken to be flat. So dots, beacon and feet drift on slopes and
--    while you swing the camera round; the compass only needs the way you face. /wp path test says what this game
--    client gives.
local _, RG = ...
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
local sin, cos, atan, atan2, tan, sqrt, floor, pi = math.sin, math.cos, math.atan, math.atan2, math.tan, math.sqrt, math.floor, math.pi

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
-- 2. A path over the world
-- ===========================================================================
local MODES = { dots = "Dots on the ground", beacon = "Beacon at the next turn", compass = "Compass strip", feet = "Arrows at your feet" }
local function mode()
  local m = RG.db and RG.db.worldPath
  return MODES[m] and m or nil
end

-- The camera, as far as it can be told: where it looks (yaw: 0 north, turning left goes up, as GetPlayerFacing) and how
-- far down (pitch). It sits `zoom` yards behind a point EYE yards over your feet.
local EYE = 2.0
local camYaw, camPitch, camFrom = 0, 0.35, "behind you"
local cw, sw, cp, sp, camN, camW, camU = 1, 0, 1, 0, 0, 0, 0
local SW, SH, K = 1024, 768, 800
local function setCam(yaw, pitch, zoom)
  cw, sw, cp, sp = cos(yaw), sin(yaw), cos(pitch), sin(pitch)
  camN, camW, camU = -cp * cw * zoom, -cp * sw * zoom, EYE + sp * zoom
end
-- A point north, west and up of your feet (yards) -> where it is on the screen (UIParent's units), and how deep
local function project(n, w, u)
  local vn, vw, vu = n - camN, w - camW, u - camU
  local depth = vn * cp * cw + vw * cp * sw - vu * sp
  if depth < 0.6 then return nil end
  return SW / 2 + (vn * sw - vw * cw) / depth * K, SH / 2 + (vn * sp * cw + vw * sp * sw + vu * cp) / depth * K, depth
end
local function screen()
  SW, SH = UIParent:GetWidth(), UIParent:GetHeight()
  local v = RG.db and tonumber(RG.db.worldPathFov)
  if not v then
    -- (the game's field of view is taken as the screen's diagonal)
    local d = tonumber(GetCVar and GetCVar("cameraFov")) or 90
    v = 2 * math.deg(atan(tan(math.rad(d) / 2) * SH / sqrt(SW * SW + SH * SH)))
  end
  K = (SH / 2) / tan(math.rad(math.max(20, math.min(120, v))) / 2)
end
-- The game's own marker over the pin: where it is on the screen (nil when there's none, or it's held at the edge)
local function gameMarker()
  local N = C_Navigation
  if not (N and N.GetFrame) then return nil end
  local ok, f = pcall(N.GetFrame)
  if not (ok and f and f.GetCenter) then return nil end
  if N.WasClampedToScreen then
    local okc, c = pcall(N.WasClampedToScreen)
    if okc and c and not secret(c) then return nil end
  end
  local okp, x, y = pcall(f.GetCenter, f)
  if not (okp and x and y) or secret(x) or secret(y) then return nil end
  local s = (f.GetEffectiveScale and f:GetEffectiveScale() or 1) / UIParent:GetEffectiveScale()
  x, y = x * s, y * s
  if x < 4 or y < 4 or x > SW - 4 or y > SH - 4 then return nil end
  return x, y
end
-- Turn the camera until a point of the world (the pin, tn/tw yards off, taken to be at your feet's height) falls where
-- the game draws its marker. The pitch is only trusted from a pin some way off: near by, a few yards up or down a
-- slope would read as a camera looking at the sky.
local function aimCamera(facing, zoom, tn, tw, td)
  local mx, my = gameMarker()
  if mx and td > 15 then
    local yaw, pitch = camFrom == "the game's marker" and camYaw or facing, camPitch
    local fit
    for _ = 1, 8 do
      setCam(yaw, pitch, zoom)
      local ex, ey = project(tn, tw, 0)
      if not ex then break end
      local ax, ay = mx - ex, my - ey
      if ax * ax + ay * ay < 4 then fit = true break end
      yaw = yaw + atan(ax / K)
      if td > 40 then pitch = math.max(-0.4, math.min(1.5, pitch + atan(ay / K))) end
    end
    if fit or td <= 40 then
      camYaw, camPitch, camFrom = yaw, pitch, "the game's marker"
      setCam(yaw, pitch, zoom)
      return
    end
  end
  local p = RG.db and tonumber(RG.db.worldPathPitch)
  if p then camPitch = math.rad(p) end
  camYaw, camFrom = facing, "behind you"
  setCam(camYaw, camPitch, zoom)
end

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
-- The point `d` yards along the way from where you stand: north, west (nil past the pin)
local function along(pn, pw, d)
  local an, aw = pn, pw
  for i = 1, lineCount do
    local bn, bw = lineN[i], lineW[i]
    local seg = sqrt((bn - an) ^ 2 + (bw - aw) ^ 2)
    if d <= seg and seg > 0 then return an + (bn - an) * d / seg, aw + (bw - aw) * d / seg end
    d = d - seg
    an, aw = bn, bw
  end
end

-- What's drawn. One frame over the whole screen, under every window, that takes no clicks.
local canvas, dots, feet, beacon, strip
local DOTS, FEET = 18, 3
local function make()
  canvas = CreateFrame("Frame", "WaypathWorldPath", UIParent)
  canvas:SetAllPoints(UIParent)
  canvas:SetFrameStrata("BACKGROUND")
  canvas:Hide()
  dots, feet = {}, {}
  for i = 1, DOTS do
    local t = canvas:CreateTexture(nil, "ARTWORK")
    t:SetTexture(MEDIA .. "Disc"); t:SetVertexColor(1, 0.82, 0.12); t:Hide()
    dots[i] = t
  end
  for i = 1, FEET do
    local t = canvas:CreateTexture(nil, "ARTWORK")
    t:SetTexture("Interface\\Minimap\\MinimapArrow"); t:SetVertexColor(1, 0.82, 0.12); t:Hide()
    feet[i] = t
  end
  beacon = { beam = canvas:CreateTexture(nil, "BACKGROUND"), gem = canvas:CreateTexture(nil, "ARTWORK"),
    text = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormal") }
  beacon.beam:SetTexture("Interface\\Buttons\\WHITE8X8"); beacon.beam:SetVertexColor(1, 0.82, 0.12, 0.45)
  beacon.gem:SetTexture("Interface\\Buttons\\WHITE8X8"); beacon.gem:SetVertexColor(1, 0.82, 0.12); beacon.gem:SetRotation(pi / 4)
  beacon.text:SetTextColor(1, 0.82, 0.12)
  -- the compass: a strip at the top of the screen, the eight directions sliding along it as you turn
  strip = CreateFrame("Frame", nil, canvas)
  strip:SetSize(340, 34); strip:SetPoint("TOP", UIParent, "TOP", 0, -90)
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
end
local function hideWorld()
  for i = 1, DOTS do dots[i]:Hide() end
  for i = 1, FEET do feet[i]:Hide() end
  beacon.beam:Hide(); beacon.gem:Hide(); beacon.text:Hide()
end
local function place(t, x, y, w, h)
  t:ClearAllPoints()
  t:SetPoint("CENTER", canvas, "BOTTOMLEFT", x, y)
  t:SetSize(w, h or w)
  t:Show()
end

local function drawDots(pn, pw)
  -- a dot every 4 yards from 4 to 72 ahead, each a disc lying on the ground (flatter the lower the camera looks)
  local flat = math.max(0.22, math.min(1, sp))
  for i = 1, DOTS do
    local t = dots[i]
    local n, w = along(pn, pw, i * 4)
    local x, y, depth
    if n then x, y, depth = project(n - pn, w - pw, 0) end
    if x and x > -20 and x < SW + 20 and y > -20 and y < SH then
      local size = math.max(3, 0.9 * K / depth)
      place(t, x, y, size, size * flat)
      t:SetAlpha(i > DOTS - 5 and (DOTS - i + 1) / 6 or 1)
    else t:Hide() end
  end
end
local function drawFeet(pn, pw)
  for i = 1, FEET do
    local t = feet[i]
    local d = 2 + i * 2.5
    local n, w = along(pn, pw, d)
    local n2, w2 = along(pn, pw, d + 1)
    local x, y, depth, x2, y2
    if n and n2 then
      x, y, depth = project(n - pn, w - pw, 0)
      x2, y2 = project(n2 - pn, w2 - pw, 0)
    end
    if x and x2 then
      t:SetRotation(atan2(y2 - y, x2 - x) - pi / 2)
      place(t, x, y, math.max(14, 3 * K / depth))
    else t:Hide() end
  end
end
local beaconSaid
local function drawBeacon(pn, pw)
  -- the next turn when the way bends; else the pin itself, where the game shows no marker of its own
  local n, w, text
  if lineCount > 1 then n, w, text = lineN[1], lineW[1], turnText
  elseif lineCount == 1 and not gameMarker() then n, w = lineN[1], lineW[1] end
  local x, y, x0, y0
  if n then
    x0, y0 = project(n - pn, w - pw, 0)
    x, y = project(n - pn, w - pw, 4)
  end
  if not (x and x0) or x < 0 or x > SW or y < 0 or y > SH then
    beacon.beam:Hide(); beacon.gem:Hide(); beacon.text:Hide()
    return
  end
  place(beacon.gem, x, y, 16)
  if y - y0 > 10 then
    beacon.beam:ClearAllPoints()
    beacon.beam:SetPoint("BOTTOM", canvas, "BOTTOMLEFT", x0, y0)
    beacon.beam:SetSize(3, y - y0 - 8)
    beacon.beam:Show()
  else beacon.beam:Hide() end
  local yd = floor(sqrt((n - pn) ^ 2 + (w - pw) ^ 2))
  local say = (text and (text .. "  \194\183  ") or "") .. yd .. " yd"
  if say ~= beaconSaid then beaconSaid = say; beacon.text:SetText(say) end
  beacon.text:ClearAllPoints()
  beacon.text:SetPoint("LEFT", canvas, "BOTTOMLEFT", x + 16, y)
  beacon.text:Show()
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

local acc, trackAcc = 1, 0
local function tick(_, dt)
  local m = mode()
  if not m or RG.CardsOnly() then canvas:Hide() return end
  local pn, pw = here()
  local facing = GetPlayerFacing and GetPlayerFacing()
  if secret(facing) then facing = nil end
  if not (pn and facing) or (IsInInstance and IsInInstance()) or (UnitOnTaxi and UnitOnTaxi("player")) then
    hideWorld(); strip:Hide()
    return
  end
  acc = acc + dt
  if acc >= 0.15 then
    acc = 0
    screen()
    buildLine(pn, pw)
  end
  -- (the game draws its marker over the pin only while the pin is what it tracks: asked for when nothing else is)
  trackAcc = trackAcc + dt
  if trackAcc > 2 then
    trackAcc = 0
    local S = C_SuperTrack
    if pinKey and S and S.SetSuperTrackedUserWaypoint and S.IsSuperTrackingAnything and not fighting() then
      local ok, any = pcall(S.IsSuperTrackingAnything)
      if ok and not any then pcall(S.SetSuperTrackedUserWaypoint, true) end
    end
  end
  if m == "compass" then
    hideWorld()
    strip:Show()
    drawStrip(pn, pw, facing)
    return
  end
  strip:Hide()
  if lineCount == 0 then hideWorld() return end
  local zoom = GetCameraZoom and GetCameraZoom() or 10
  if type(zoom) ~= "number" or secret(zoom) then zoom = 10 end
  local tn, tw = pinN - pn, pinW - pw
  aimCamera(facing, zoom, tn, tw, sqrt(tn * tn + tw * tw))
  if m ~= "dots" then for i = 1, DOTS do dots[i]:Hide() end end
  if m ~= "feet" then for i = 1, FEET do feet[i]:Hide() end end
  if m ~= "beacon" then beacon.beam:Hide(); beacon.gem:Hide(); beacon.text:Hide() end
  if m == "dots" then drawDots(pn, pw) elseif m == "feet" then drawFeet(pn, pw) else drawBeacon(pn, pw) end
end
local function start()
  if not canvas then
    make()
    canvas:SetScript("OnUpdate", RG.PerfWrap("world path", tick))
  end
  acc = 1
  hideWorld(); strip:Hide()
  canvas:SetShown(mode() ~= nil)
end
--- (for the checks) The way ahead as it's drawn: how many points, the turn's words, and where the camera was read from
function RG.WorldPathState() return lineCount, turnText, camFrom, canvas and canvas:IsShown() or false end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function() if mode() then start() end end)

local function test()
  local P = RG.Print
  local function yes(v, what, more) P((v and (GREEN .. "yes|r  ") or (GREY .. "no|r   ")) .. what .. (more and (GREY .. "  " .. more .. "|r") or "")) end
  P(GOLD .. "What this game gives a path in the world:|r")
  yes(SetRaidTarget and GetRaidTargetIndex, "Raid markers (the quest NPC's star)", (IsInGroup and IsInGroup()) and "in a group: none placed" or nil)
  local pn, pw = here()
  yes(pn, "Where you stand", pn and string.format("%.0f, %.0f", pn, pw) or nil)
  local facing = GetPlayerFacing and GetPlayerFacing()
  yes(facing and not secret(facing), "The way you face")
  local zoom = GetCameraZoom and GetCameraZoom()
  yes(type(zoom) == "number", "The camera's distance", type(zoom) == "number" and string.format("%.1f yd", zoom) or nil)
  local N = C_Navigation
  local okf, f = pcall(function() return N and N.GetFrame and N.GetFrame() end)
  yes(okf and f, "The game's marker over the pin (C_Navigation.GetFrame)")
  if okf and f and f.GetCenter then
    local ok, x, y = pcall(f.GetCenter, f)
    P("   its place on screen: " .. ((ok and x and y and not secret(x)) and string.format("%.0f, %.0f", x, y) or "none right now"))
    if N.WasClampedToScreen then local okc, c = pcall(N.WasClampedToScreen); P("   held at the screen's edge: " .. tostring(okc and c)) end
    if N.GetDistance then local okd, d = pcall(N.GetDistance); P("   its distance: " .. tostring(okd and d)) end
  end
  local S = C_SuperTrack
  if S and S.IsSuperTrackingUserWaypoint then local ok, v = pcall(S.IsSuperTrackingUserWaypoint); P("   the game is tracking the pin: " .. tostring(ok and v)) end
  screen()
  P("Screen " .. floor(SW) .. " x " .. floor(SH) .. ", field of view setting " .. tostring(GetCVar and GetCVar("cameraFov") or "?")
    .. ", camera read from " .. camFrom .. string.format(": looking %.0f\194\176 down", math.deg(camPitch)))
  P("Path: " .. (mode() and MODES[mode()] or "off") .. ", " .. lineCount .. " point" .. (lineCount == 1 and "" or "s") .. " ahead" .. (turnText and (", " .. turnText:lower()) or ""))
end

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd, arg, val = (msg or ""):lower():match("^%s*(%S+)%s*(%S*)%s*(%S*)")
  if cmd ~= "path" then return base(msg) end
  if not RG.db then return end
  if arg == "test" then return test() end
  if arg == "pitch" or arg == "fov" then
    local key = arg == "pitch" and "worldPathPitch" or "worldPathFov"
    RG.db[key] = tonumber(val)
    RG.Print(arg == "pitch" and (RG.db[key] and ("Camera taken to look " .. RG.db[key] .. "\194\176 down when the game's marker isn't on screen.") or "Camera pitch: back to its own guess.")
      or (RG.db[key] and ("Field of view taken as " .. RG.db[key] .. "\194\176 top to bottom.") or "Field of view: back to the game's setting."))
    return
  end
  if MODES[arg] or arg == "off" then
    RG.db.worldPath = MODES[arg] and arg or nil
    start()
    RG.Print("Path in the world: " .. (MODES[arg] and (GREEN .. MODES[arg] .. "|r") or (GREY .. "off|r")))
    return
  end
  RG.Print(GOLD .. "A path in the world (a trial):|r now " .. (mode() and MODES[mode()] or "off"))
  RG.Print("  /wp path dots | beacon | compass | feet | off")
  RG.Print("  /wp path test" .. GREY .. ": what this game client gives|r")
  RG.Print("  /wp path pitch N, /wp path fov N" .. GREY .. ": degrees, to line the drawing up by hand (no number: back to its own)|r")
end
