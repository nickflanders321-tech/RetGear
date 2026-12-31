local _, RG = ...
-- Waypath Cards: every text fits where it's drawn. Loaded last, so it sees each card after every other file's touches
-- (a Mythic's type line, a Gilded name...):
--   * a card's type line and its rules are made a little smaller until the whole of them fits
--   * RG.ArcadeFitLine: one line of text made smaller until it fits its width (the window's message line)
--   * RG.ArcadeFitRow: a list row's left text made smaller until it fits beside the right one (Sets, Trade, Ledger...)
local function UI() return RG.ArcadeUI end
local function sizeOf(t)
  if rawget(t, "fkey") then return rawget(t, "fsize") or 12 end
  local _, sz = t:GetFont()
  return sz or 12
end
local function width(t)
  local w = t.GetUnboundedStringWidth and t:GetUnboundedStringWidth() or t:GetStringWidth()
  return type(w) == "number" and w or 0
end
-- set a text's size, in its own font (one made by the window's fs() keeps its kind of font; any other keeps its face)
local function resize(t, key, sz)
  local u = UI()
  if rawget(t, "fkey") and u and u.setfont then u.setfont(t, rawget(t, "fkey") or key, sz, rawget(t, "fflags"))
  else
    local path, _, flags = t:GetFont()
    if path then t:SetFont(path, sz, flags or "") end
  end
  t:SetText(t:GetText() or "")
end
-- smaller, half a point at a time, until fits() or the floor
local function shrink(t, key, floor, fits)
  local sz = sizeOf(t)
  for _ = 1, 24 do
    if fits() or sz <= floor then return end
    sz = math.max(floor, sz - 0.5)
    resize(t, key, sz)
  end
end

-- (size: the text's own size to start from; without one, the size it had the first time it was fitted)
function RG.ArcadeFitLine(t, maxW, size, floor, key)
  if not t then return end
  local base = size or rawget(t, "fitBase") or sizeOf(t)
  rawset(t, "fitBase", base)
  if sizeOf(t) ~= base then resize(t, key or "body", base) end
  shrink(t, key or "body", floor or 10, function() return width(t) <= maxW + 0.5 end)
end

-- a list row: the right text keeps its size; the left one fits in the rest (and is cut short with "..." only below 11)
function RG.ArcadeFitRow(b)
  if not (b and b.left and b.right) or rawget(b, "fitting") then return end
  rawset(b, "fitting", true)   -- (setting the text again below calls back here)
  pcall(function()
    local u = UI()
    local total = (b.GetWidth and b:GetWidth()) or 0
    if type(total) ~= "number" or total <= 0 then return end
    local rw = width(b.right)
    local room = total - 20 - (rw > 0 and (rw + 16) or 0)
    if u and u.setfont then u.setfont(b.left, "body", 14); b.left:SetText(b.left:GetText() or "") end
    b.left:SetWidth(room); if b.left.SetWordWrap then b.left:SetWordWrap(false) end
    shrink(b.left, "body", 11, function() return width(b.left) <= room + 0.5 end)
  end)
  rawset(b, "fitting", nil)
end

-- a box's text: smaller until it fits the box's height
function RG.ArcadeFitBox(t, room)
  if not (t and t.GetStringHeight) then return end
  shrink(t, "body", 11, function() local h = t:GetStringHeight(); return type(h) ~= "number" or h <= room + 0.5 end)
end

-- a Mythic's or a Camp card's rules, in the panel painted for them: smaller until they fit, and on the smallest cards cut short
-- with "..." like any other small card's. (These cards are painted by Arcade.lua's ArcadePaintMythic, which calls this itself.)
function RG.ArcadeFitMythic(w, room)
  local mt = w and rawget(w, "mtext")
  if not (mt and mt.GetStringHeight and mt:IsShown() and (mt:GetText() or "") ~= "") then return end
  if mt.SetMaxLines then mt:SetMaxLines(0) end
  local function high() local h = mt:GetStringHeight(); return type(h) == "number" and h or 0 end
  shrink(mt, "body", 6, function() return high() <= room + 1 end)
  if high() > room + 1 and mt.SetMaxLines then
    local n = mt.GetNumLines and mt:GetNumLines() or 0
    if n and n > 0 then mt:SetMaxLines(math.max(1, math.floor((room + 1) / (high() / n)))); mt:SetText(mt:GetText()) end
  end
end

-- the card: its type line, its rules and its name. Done when the card is drawn, and again a moment later: the game
-- only knows a text is cut short once the card has been laid out on the screen
local function fitCard(w, card)
  local u = w.u or 1
  local ty = w.type
  if ty and ty:IsShown() and (ty:GetText() or "") ~= "" then
    shrink(ty, "head", 6, function() return width(ty) <= 226 * u + 0.5 and not (ty.IsTruncated and ty:IsTruncated()) end)
  end
  local tx = w.text
  if (w.cw or 0) >= 120 and tx and tx:IsShown() and tx.IsTruncated and (tx:GetText() or "") ~= "" then
    shrink(tx, "body", (w.cw or 0) >= 190 and math.max(8, 9 * u) or 6, function() return not tx:IsTruncated() end)
  end
  -- (a big card's two-line name, and a small card's, if the game still cuts it short)
  local nm = w.name
  if (w.cw or 0) >= 190 and nm and nm.IsTruncated and nm:IsShown() and (nm:GetText() or "") ~= "" then
    shrink(nm, "title", 7, function() return not nm:IsTruncated() end)
  end
  local nb = w.nameB
  if nb and nb.IsTruncated and nb:IsShown() and (nb:GetText() or "") ~= "" then
    shrink(nb, "head", 5.5, function() return not nb:IsTruncated() end)
  end
end
RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, function(w, card, finish)
  if not card or not finish then return end
  fitCard(w, card)
  -- (one re-fit waiting per card, however many times it is painted before the next frame: a refresh paints a page of cards, often twice)
  if C_Timer and C_Timer.After and not rawget(w, "fitPending") then
    w.fitPending = true
    C_Timer.After(0, function()
      w.fitPending = nil
      local c = w.card
      if c and w:IsVisible() then fitCard(w, c) end
    end)
  end
end)

-- the Album's heading, after every other file's touch (a raid's, a holiday's and a Field Guide's write their own)
RG.ArcadeAlbumHooks = RG.ArcadeAlbumHooks or {}
table.insert(RG.ArcadeAlbumHooks, function(st, frame)
  local t = frame and rawget(frame, "albTitle")
  if t and t:IsShown() then RG.ArcadeFitLine(t, 430, 14, 8, "head") end
end)
