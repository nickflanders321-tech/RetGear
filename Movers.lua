-- Waypath+ movers: our pop-up alerts can be placed wherever you like.
--   Open the game's Edit Mode (or type /wp move) and each of our pop-ups and on-screen pieces shows a sample with a
--   green outline and its name: drag it where you want it, right-click it to put it back. Leave Edit Mode (or /wp move
--   again, or the Done button on the bar at the top of the screen) to finish. Windows that already drag by their title (the guide, the card album...) keep doing that.
--   Only our own frames are moved; Blizzard's Edit Mode is only watched (HookScript), never changed.
local _, RG = ...

local movers, on = {}, false
RG.__movers = movers   -- (for tests)
local function pos() RG.db.movers = RG.db.movers or {}; return RG.db.movers end

local function place(m)
  if m.own then pcall(m.own.apply, m.frame) return end   -- (the tracker and the arrow keep their own saved places)
  local p = RG.db and pos()[m.key] or m.default
  m.frame:ClearAllPoints()
  m.frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

local function overlay(m)
  if m.ov then return m.ov end
  local f = m.frame
  local ov = CreateFrame("Button", nil, f)
  ov:SetAllPoints(f); ov:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
  ov.bg = ov:CreateTexture(nil, "OVERLAY"); ov.bg:SetAllPoints(); ov.bg:SetColorTexture(0.25, 0.85, 0.45, 0.16)
  for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }) do
    local l = ov:CreateTexture(nil, "OVERLAY"); l:SetHeight(1); l:SetPoint(side[1]); l:SetPoint(side[2]); l:SetColorTexture(0.4, 1, 0.55, 0.9)
  end
  for _, side in ipairs({ { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local l = ov:CreateTexture(nil, "OVERLAY"); l:SetWidth(1); l:SetPoint(side[1]); l:SetPoint(side[2]); l:SetColorTexture(0.4, 1, 0.55, 0.9)
  end
  ov.name = ov:CreateFontString(nil, "OVERLAY"); RG.Font(ov.name, "semibold", 11); ov.name:SetPoint("BOTTOM", ov, "TOP", 0, 3)
  ov.name:SetTextColor(0.55, 1, 0.65); ov.name:SetShadowColor(0, 0, 0, 1); ov.name:SetShadowOffset(1, -1)
  ov.name:SetText("Waypath+: " .. m.label)
  ov:RegisterForDrag("LeftButton"); ov:RegisterForClicks("RightButtonUp")
  ov:SetScript("OnDragStart", function() f:SetMovable(true); f:StartMoving() end)
  ov:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    if m.own then pcall(m.own.save, f); place(m) return end
    -- (kept by its centre, relative to the middle of the screen: the same spot at any screen size)
    local cx, cy = f:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local s, us = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if cx and ux then
      local x, y = cx - ux * us / s, cy - uy * us / s   -- (in the frame's own units: SetPoint offsets use its scale)
      pos()[m.key] = { "CENTER", "CENTER", math.floor(x + 0.5), math.floor(y + 0.5) }
      place(m)
    end
  end)
  ov:SetScript("OnClick", function() if m.own then pcall(m.own.reset, f) else pos()[m.key] = nil end; place(m) end)
  ov:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Waypath+: " .. m.label, 1, 0.93, 0.74)
    GameTooltip:AddLine("Drag to move  ·  right-click to put it back", 0.85, 0.85, 0.85)
    GameTooltip:Show()
  end)
  ov:SetScript("OnLeave", function() GameTooltip:Hide() end)
  m.ov = ov
  return ov
end

local function show(m)
  if m.ov and m.ov:IsShown() then return end
  m.wasShown = m.frame:IsShown()
  if m.preview then pcall(m.preview, m.frame, m.wasShown) end
  m.frame:SetAlpha(1); m.frame:Show()
  overlay(m):Show()
end
local function hide(m)
  if m.ov then m.ov:Hide() end
  if m.done then pcall(m.done, m.frame, m.wasShown) end
  if not m.wasShown then m.frame:Hide() end
end

-- frame: ours; key: where its place is saved; label: its name while placing; default: { point, relativePoint, x, y }
-- preview(frame, wasShown): fill it with a sample while it's being placed
-- opts (optional): done(frame, wasShown) once placing ends; own = { apply(f), save(f), reset(f) } for a frame that keeps
--   its own saved place
function RG.RegisterMover(frame, key, label, default, preview, opts)
  for _, o in ipairs(movers) do if o.key == key then return o end end
  opts = opts or {}
  local m = { frame = frame, key = key, label = label, default = default, preview = preview, own = opts.own, done = opts.done }
  movers[#movers + 1] = m
  place(m)
  if on then show(m) end
  return m
end
function RG.MoversOn() return on end

-- the alerts made only when first needed: make them now so they can be placed
local makers = {}
function RG.RegisterMoverMaker(fn) makers[#makers + 1] = fn end

-- While placing with /wp move: a bar at the top of the screen that says what to do, with Reset all and Done. (In the
-- game's Edit Mode there's no bar: leaving Edit Mode is the way out.)
local bar
local function moveBar()
  if bar then return bar end
  bar = CreateFrame("Frame", "WaypathMoveBar", UIParent, "BackdropTemplate")
  bar:SetFrameStrata("DIALOG"); bar:SetPoint("TOP", UIParent, "TOP", 0, -90); bar:SetHeight(40)
  bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  bar:SetBackdropColor(0.071, 0.051, 0.035, 0.96); bar:SetBackdropBorderColor(0.66, 0.52, 0.25, 1)
  bar:EnableMouse(true)
  bar.text = bar:CreateFontString(nil, "OVERLAY"); RG.Font(bar.text, "medium", 12); bar.text:SetPoint("LEFT", 14, 0)
  bar.text:SetTextColor(0.949, 0.918, 0.847)
  bar.text:SetText("|cffffd100Placing Waypath+|r   Drag the green boxes  \194\183  right-click one to put it back")
  local function button(label, gold, fn, tip)
    local b = CreateFrame("Button", nil, bar, "BackdropTemplate")
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    if gold then b:SetBackdropColor(0.79, 0.65, 0.29, 1); b:SetBackdropBorderColor(0.94, 0.78, 0.37, 1)
    else b:SetBackdropColor(0.227, 0.153, 0.086, 1); b:SetBackdropBorderColor(0.42, 0.32, 0.15, 1) end
    b.t = b:CreateFontString(nil, "OVERLAY"); RG.Font(b.t, "semibold", 12); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(label)
    if gold then b.t:SetTextColor(0.102, 0.078, 0.031) else b.t:SetTextColor(0.918, 0.82, 0.623) end
    b:SetSize(math.ceil(b.t:GetStringWidth() or 40) + 28, 26)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.1)
    b:SetScript("OnClick", fn)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(tip, 1, 1, 1, 1, true); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  bar.done = button("Done", true, function() RG.MoveMode(false) end, "Stop placing: everything stays where you put it. Also: /wp move")
  bar.done:SetPoint("RIGHT", -8, 0)
  bar.reset = button("Reset all", false, function() if SlashCmdList.WAYPATH then SlashCmdList.WAYPATH("move reset") end end, "Put every Waypath+ piece back in its usual place. Also: /wp move reset")
  bar.reset:SetPoint("RIGHT", bar.done, "LEFT", -8, 0)
  bar:SetWidth(14 + math.ceil(bar.text:GetStringWidth() or 300) + 24 + bar.reset:GetWidth() + 8 + bar.done:GetWidth() + 8)
  bar:Hide()
  return bar
end

function RG.MoveMode(state)
  if state == nil then state = not on end
  if state == on then return end
  if state and InCombatLockdown and InCombatLockdown() then RG.Print("Not during a fight: try again once it's over.") return end
  if state then for _, fn in ipairs(makers) do pcall(fn) end end   -- (made first, while still hidden: then shown as samples)
  on = state
  for _, m in ipairs(movers) do if on then show(m) else hide(m) end end
  if on and not RG.__editMode then moveBar():Show() elseif bar then bar:Hide() end
  if on and not RG.__moveHint then
    RG.__moveHint = true
    RG.Print("Placing Waypath+ pop-ups: drag the green boxes, right-click one to put it back. " .. (RG.__editMode and "Close Edit Mode" or "Click Done at the top of the screen (or type /wp move again)") .. " when you're done.")
  end
end

-- the ones from files loaded before this one (the later files register their own)
RG.RegisterMoverMaker(function() if RG.ToastAnchor then RG.ToastAnchor() end end)       -- QoL.lua: level-up and news cards

-- the game's Edit Mode, when this client has it: follow it in and out
local function hookEdit()
  local em = _G.EditModeManagerFrame
  if not em or RG.__editHooked then return end
  RG.__editHooked = true
  em:HookScript("OnShow", function() RG.__editMode = true; RG.MoveMode(true) end)
  em:HookScript("OnHide", function() RG.MoveMode(false); RG.__editMode = nil end)
end
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then pcall(hookEdit)
  elseif event == "PLAYER_REGEN_DISABLED" and on and not RG.__editMode then RG.MoveMode(false) end   -- (a fight starts: done placing)
end)

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd = (msg or ""):match("^%s*(%S+)")
  if cmd and cmd:lower() == "move" then
    local rest = (msg or ""):match("^%s*%S+%s+(%S+)")
    if rest and rest:lower() == "reset" then
      RG.db.movers = nil
      for _, m in ipairs(movers) do if m.own then pcall(m.own.reset, m.frame) end; place(m) end
      RG.Print("Waypath+ pop-ups are back in their usual places.")
    else RG.MoveMode() end
    return
  end
  return base(msg)
end
