-- Strict mode (WP_STRICT=1): the things the real client refuses that the fake one otherwise lets through. The fake
-- client gives every widget every method, takes text with no font set, and hands a texture's path back where the game
-- hands back a number. Each such use by the add-on's own code is written once to WP_STRICT_LOG (default
-- /tmp/waypath-strict.log) as "file:line  what"; nothing is raised, so one finding never hides the next.
--
--   WP_STRICT=1 lua5.1 tools/harness/run.lua ... ; sort -u /tmp/waypath-strict.log
local Strict = {}

local function set(s) local t = {}; for w in s:gmatch("%S+") do t[w] = true end return t end
local REGION = set("Texture FontString MaskTexture Line")
local TEXTURE = set("Texture MaskTexture Line")
local NOTFRAME = set("Texture FontString MaskTexture Line AnimationGroup Animation Font")
local MODEL = set("Model PlayerModel DressUpModel CinematicModel TabardModel ModelScene")
local BUTTON = set("Button CheckButton ItemButton")
local FONTY = set("FontString EditBox Font MessageFrame ScrollingMessageFrame SimpleHTML")

local function frame(t) return not NOTFRAME[t] end
local function any(...) local sets = { ... }; return function(t) for _, s in ipairs(sets) do if s[t] then return true end end return false end end
local function only(s) return any(set(s)) end

-- method -> which widget types have it
local HAS = {}
local function has(pred, names) for n in names:gmatch("%S+") do HAS[n] = pred end end
has(only("FontString"), "SetWordWrap SetNonSpaceWrap SetMaxLines GetMaxLines GetStringWidth GetStringHeight GetUnboundedStringWidth IsTruncated CanWordWrap GetNumLines SetIndentedWordWrap GetLineHeight")
has(only("FontString Button CheckButton EditBox GameTooltip SimpleHTML ItemButton"), "SetText")
has(only("FontString Button CheckButton EditBox ItemButton"), "GetText SetFormattedText")
has(any(FONTY), "SetFont GetFont SetFontObject GetFontObject SetTextColor GetTextColor SetJustifyH SetJustifyV SetShadowColor SetShadowOffset SetSpacing")
has(any(TEXTURE), "SetTexture GetTexture SetColorTexture SetTexCoord GetTexCoord SetBlendMode SetDesaturated SetAtlas GetAtlas SetHorizTile SetVertTile AddMaskTexture RemoveMaskTexture SetSnapToPixelGrid SetTexelSnappingBias")
has(any(TEXTURE, set("FontString")), "SetVertexColor GetVertexColor")
has(any(TEXTURE, set("FontString"), MODEL), "SetRotation")
has(any(REGION), "SetDrawLayer GetDrawLayer")
has(frame, "SetFrameLevel GetFrameLevel SetFrameStrata GetFrameStrata RegisterEvent RegisterUnitEvent UnregisterEvent UnregisterAllEvents CreateTexture CreateFontString CreateMaskTexture CreateLine SetClampedToScreen SetClampRectInsets SetMovable SetResizable StartMoving StartSizing StopMovingOrSizing RegisterForDrag EnableMouseWheel EnableKeyboard SetClipsChildren SetToplevel SetPropagateKeyboardInput SetBackdrop SetBackdropColor SetBackdropBorderColor SetHitRectInsets SetAttribute GetAttribute SetUserPlaced")
has(any(BUTTON), "RegisterForClicks Click SetNormalTexture SetHighlightTexture SetPushedTexture SetDisabledTexture LockHighlight UnlockHighlight SetFontString GetFontString GetNormalTexture GetHighlightTexture")
has(only("Button CheckButton ItemButton EditBox Slider"), "Enable Disable SetEnabled IsEnabled")
has(only("CheckButton"), "SetChecked GetChecked")
has(only("EditBox"), "SetAutoFocus SetMaxLetters SetTextInsets HighlightText SetMultiLine HasFocus SetFocus ClearFocus GetCursorPosition SetCursorPosition")
has(only("Slider StatusBar"), "SetMinMaxValues GetMinMaxValues SetValue GetValue SetOrientation")
has(only("Slider"), "SetValueStep SetObeyStepOnDrag SetStepsPerPage SetThumbTexture GetThumbTexture")
has(only("StatusBar"), "SetStatusBarTexture GetStatusBarTexture SetStatusBarColor GetStatusBarColor SetReverseFill")
has(only("ScrollFrame"), "SetScrollChild GetScrollChild SetVerticalScroll GetVerticalScroll SetHorizontalScroll GetVerticalScrollRange GetHorizontalScrollRange")

-- scripts only some types take
local SCRIPT = {
  OnClick = any(BUTTON), OnDoubleClick = any(BUTTON), PreClick = any(BUTTON), PostClick = any(BUTTON),
  OnValueChanged = only("Slider StatusBar ColorSelect"), OnMinMaxChanged = only("Slider StatusBar"),
  OnTextChanged = only("EditBox"), OnEnterPressed = only("EditBox"), OnEscapePressed = only("EditBox"),
  OnEditFocusGained = only("EditBox"), OnEditFocusLost = only("EditBox"), OnTabPressed = only("EditBox"), OnSpacePressed = only("EditBox"),
  OnScrollRangeChanged = only("ScrollFrame"), OnVerticalScroll = only("ScrollFrame"),
  OnModelLoaded = any(MODEL), OnTooltipSetItem = only("GameTooltip"), OnTooltipCleared = only("GameTooltip"),
}
local POINTS = set("TOPLEFT TOP TOPRIGHT LEFT CENTER RIGHT BOTTOMLEFT BOTTOM BOTTOMRIGHT")

function Strict.install(W)
  local S, M, G = W.S, W.Methods, W.G
  local path = os.getenv("WP_STRICT_LOG") or "/tmp/waypath-strict.log"
  local seen = {}
  local backdrop = setmetatable({}, { __mode = "k" })
  local fonted = setmetatable({}, { __mode = "k" })

  -- the add-on's own line at stack level `level` (nil when the caller is the harness)
  local function caller(level)
    local info = debug.getinfo(level + 1, "Sl")
    if not info then return nil end
    local src = info.source or ""
    if src:sub(1, 1) ~= "@" or src:find("tools/harness", 1, true) or src:find("scripts/", 1, true) then return nil end
    local p = "@" .. (W.PREFIX or "")
    if src:sub(1, #p) ~= p then return nil end
    return src:sub(#p + 1) .. ":" .. tostring(info.currentline)
  end
  local function report(at, what)
    local line = at .. "  " .. what
    if seen[line] then return end
    seen[line] = true
    local fh = io.open(path, "a")
    if fh then fh:write(line .. "\n"); fh:close() end
  end
  local function typeOf(w) local st = S[w]; return st and st.type end
  local function num(v) return type(v) == "number" and v == v end

  local ARGS = {
    SetSize = function(a, b) if not (num(a) and num(b)) then return "SetSize needs two numbers" end end,
    SetWidth = function(a) if not num(a) then return "SetWidth needs a number" end end,
    SetHeight = function(a) if not num(a) then return "SetHeight needs a number" end end,
    SetAlpha = function(a) if not num(a) then return "SetAlpha needs a number" end end,
    SetScale = function(a) if not (num(a) and a > 0) then return "SetScale needs a number above 0" end end,
    SetFrameLevel = function(a) if not (num(a) and a >= 0 and a <= 10000) then return "SetFrameLevel outside 0..10000: " .. tostring(a) end end,
    SetValue = function(a) if not num(a) then return "SetValue needs a number" end end,
    SetTextColor = function(r, g, b) if not (num(r) and num(g) and num(b)) then return "SetTextColor needs numbers" end end,
    SetVertexColor = function(r, g, b) if not (num(r) and num(g) and num(b)) then return "SetVertexColor needs numbers" end end,
    SetColorTexture = function(r, g, b) if not (num(r) and num(g) and num(b)) then return "SetColorTexture needs numbers" end end,
    SetBackdropColor = function(r, g, b) if not (num(r) and num(g) and num(b)) then return "SetBackdropColor needs numbers" end end,
    SetBackdropBorderColor = function(r, g, b) if not (num(r) and num(g) and num(b)) then return "SetBackdropBorderColor needs numbers" end end,
    SetText = function(t) if t ~= nil and type(t) ~= "string" and type(t) ~= "number" then return "SetText given a " .. type(t) end end,
    SetFont = function(p, size) if type(p) ~= "string" or not (num(size) and size > 0) then return "SetFont needs a path and a size above 0 (" .. tostring(size) .. ")" end end,
    SetItemByID = function(id) if id == nil then return "SetItemByID(nil)" end end,
    AddLine = function(t) if t == nil then return "AddLine(nil)" end end,
    SetTexCoord = function(a, b, c, d) if not (num(a) and num(b) and num(c) and num(d)) then return "SetTexCoord needs numbers" end end,
  }

  for name, fn in pairs(M) do
    if type(fn) == "function" and (HAS[name] or ARGS[name]) then
      local pred, check = HAS[name], ARGS[name]
      M[name] = function(self, ...)
        local at = caller(2)
        if at then
          local t = typeOf(self)
          if t and pred and not pred(t) then report(at, t .. " has no method " .. name) end
          if check then local bad = check(...); if bad then report(at, bad) end end
          if name:find("^SetBackdrop") and t and frame(t) and not backdrop[self] and not (S[self] and S[self].owned) then
            report(at, name .. " on a frame made without BackdropTemplate")
          end
          if name == "SetText" and t == "FontString" and not fonted[self] and not (S[self] and S[self].font) then
            report(at, "SetText on a FontString with no font set")
          end
          if name == "GetTexture" then
            local tex = fn(self)
            if type(tex) == "string" and tex ~= "color" then local n = 0; for i = 1, #tex do n = (n * 31 + tex:byte(i)) % 1000003 end return n end
            return tex
          end
        end
        if name == "SetFontObject" then fonted[self] = true end
        return fn(self, ...)
      end
    end
  end

  local font = M.CreateFontString
  M.CreateFontString = function(self, n, layer, inherits, ...)
    local r = font(self, n, layer, inherits, ...)
    if inherits then fonted[r] = true end
    return r
  end
  local tex = M.CreateTexture
  M.CreateTexture = function(self, n, layer, inherits, sub, ...)
    local at = caller(2)
    if at and sub ~= nil and not (num(sub) and sub >= -8 and sub <= 7) then report(at, "CreateTexture sublevel outside -8..7: " .. tostring(sub)) end
    return tex(self, n, layer, inherits, sub, ...)
  end
  for _, name in ipairs({ "SetScript", "HookScript" }) do
    local fn = M[name]
    M[name] = function(self, script, f, ...)
      local at = caller(2)
      local t = typeOf(self)
      if at and t then
        if NOTFRAME[t] and t ~= "AnimationGroup" and t ~= "Animation" then report(at, name .. "(" .. tostring(script) .. ") on a " .. t)
        elseif SCRIPT[script] and not SCRIPT[script](t) then report(at, "a " .. t .. " has no " .. tostring(script) .. " script (" .. name .. ")") end
      end
      return fn(self, script, f, ...)
    end
  end
  -- anchors: a real client refuses one that depends on the thing being anchored
  local function relOf(w, a)
    if type(a) == "table" then return a end
    if type(a) == "string" then return G[a] end
    return S[w] and S[w].parent
  end
  local function dependsOn(w, target, visited)
    if w == target then return true end
    local st = w and S[w]
    if not st or visited[w] then return false end
    visited[w] = true
    for _, p in ipairs(st.points) do
      local r = relOf(w, p[2])
      if r and dependsOn(r, target, visited) then return true end
    end
    return false
  end
  local point = M.SetPoint
  M.SetPoint = function(self, p, a, b, c, d, ...)
    local at = caller(2)
    if at then
      if type(p) == "string" and not POINTS[p:upper()] then report(at, "SetPoint with unknown point " .. p) end
      if type(a) == "table" or type(a) == "string" then
        local r = relOf(self, a)
        if r == self then report(at, "SetPoint anchors a widget to itself")
        elseif r and dependsOn(r, self, {}) then report(at, "SetPoint anchors to something that depends on this widget") end
        if type(b) == "string" then
          if not POINTS[b:upper()] then report(at, "SetPoint with unknown relative point " .. b) end
          if (c ~= nil and not num(c)) or (d ~= nil and not num(d)) then report(at, "SetPoint offsets must be numbers") end
        elseif (b ~= nil and not num(b)) or (c ~= nil and not num(c)) then report(at, "SetPoint offsets must be numbers") end
      elseif a ~= nil and not num(a) then report(at, "SetPoint given a " .. type(a)) end
    end
    return point(self, p, a, b, c, d, ...)
  end
  local create = G.CreateFrame
  G.CreateFrame = function(otype, name, parent, templates, id)
    local f = create(otype, name, parent, templates, id)
    if tostring(templates or ""):find("Backdrop", 1, true) or otype == "GameTooltip" then backdrop[f] = true end
    return f
  end
  local mixin = G.Mixin
  G.Mixin = function(obj, ...)
    for i = 1, select("#", ...) do if (select(i, ...)) == G.BackdropTemplateMixin then backdrop[obj] = true end end
    return mixin(obj, ...)
  end
end

return Strict
