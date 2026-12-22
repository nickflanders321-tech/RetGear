-- Waypath+ quality-of-life: toasts, upgrade pop-ups, level-up banner, vendor
-- helper, paladin and mining reminders, welcome screen and minimap button.
local _, RG = ...
local GOLD, GREEN, RED, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.RED, RG.COLORS.GREY
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GOLDC = RG.ACCENT or { 0.847, 0.71, 0.416 }

-- Settings with their defaults. The Settings tab shows these as checkboxes.
RG.OPTIONS = {
  { key = "tracker",      label = "Show the on-screen tracker",            default = true },
  { key = "upgradeToast", label = "Pop up when I get a gear upgrade",       default = true },
  { key = "levelBanner",  label = "Show a banner when I level up",          default = true },
  { key = "sellJunk",     label = "Sell grey junk at vendors",              default = true },
  { key = "autoRepair",   label = "Repair my gear at vendors",              default = true },
  { key = "reminders",    label = "Remind me about Blessings and Seals",    default = true },
  { key = "mineReminder", label = "Remind me to turn on Find Minerals",     default = true },
  { key = "profReminder", label = "Remind me to pick up professions when I am near their trainers", default = true },
  { key = "profQuests",   label = "Put profession starter quests (Camping 101, Craftsman's Writ...) in my route", default = false },
  { key = "tooltip",      label = "Show upgrade scores on item tooltips",       default = true },
  { key = "tooltipAH",    label = "Show Waypath+ Auction House prices on item tooltips", default = true },
  { key = "autoScan",     label = "Check prices when I open the Auction House", default = true },
  { key = "sharePrices",  label = "Share Auction House prices with other Waypath+ players, and use theirs where you have none", default = true },
  { key = "ahProgress",   label = "Show price-scan progress above the Auction House", default = true },
  { key = "minimap",      label = "Show the minimap button",                default = true },
  { key = "trackerInter", label = "Modern font in the tracker (turn off if its text looks blank)", default = true },
  { key = "sounds",       label = "Play sounds for pop-ups",                default = true },
}
-- Options whose default steps back when Questie already does the same thing (your own choice always wins)
RG.BESIDE_QUESTIE = { newQuests = "available", nameplateAlert = "nameplates", mapPins = "map" }
local optDefault, optN = {}, -1   -- each option's default by key (rebuilt while files add options as they load)
function RG.Opt(key)
  local v = RG.db and RG.db[key]
  if v == nil then
    local q = RG.BESIDE_QUESTIE[key]
    if q and RG.QuestieDoes and RG.QuestieDoes(q) then return false end
    if optN ~= #RG.OPTIONS then
      optDefault, optN = {}, #RG.OPTIONS
      for _, o in ipairs(RG.OPTIONS) do if optDefault[o.key] == nil then optDefault[o.key] = o.default end end
    end
    return optDefault[key]
  end
  return v ~= false
end
local function sound(id) if RG.Opt("sounds") and PlaySound and id then pcall(PlaySound, id) end end
local SND = SOUNDKIT or {}

-- Rounded panel. Media/Round.tga is a solid white nine-slice with rounded outer corners; the backdrop's
-- edge and fill are tinted the same colour, so the frame reads as one filled, rounded card.
local WHITE8 = "Interface\\Buttons\\WHITE8X8"
local ROUND = "Interface\\AddOns\\Waypath\\Media\\Round"
function RG.Round(f, r, g, b, a, radius)
  if not f.SetBackdrop then Mixin(f, BackdropTemplateMixin) end
  radius = radius or 8
  if not rawget(f, "rgRound") then
    f.rgRound = radius
    local setC, setB = f.SetBackdropColor, f.SetBackdropBorderColor
    f.SetBackdropColor = function(self, cr, cg, cb, ca) setC(self, cr, cg, cb, ca); setB(self, cr, cg, cb, ca) end
    f.SetBackdropBorderColor = function() end   -- the fill is the whole look; old border tints are ignored
  elseif f.rgRound ~= radius then f.rgRound = radius end
  f:SetBackdrop({ bgFile = WHITE8, edgeFile = ROUND, edgeSize = radius, insets = { left = radius, right = radius, top = radius, bottom = radius } })
  f:SetBackdropColor(r, g, b, a or 1)
end
-- Old call shape: bg = {r,g,b,a}. Outline-only boxes (clear fill) keep the flat 1px border.
local function backdrop(f, bg, edge, radius)
  if not f.SetBackdrop then Mixin(f, BackdropTemplateMixin) end
  if (bg[4] or 1) <= 0.01 then
    f:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    f:SetBackdropColor(0, 0, 0, 0); f:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
    return
  end
  -- a square brass tile, warm and dark whatever tint was asked for
  f:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
  f:SetBackdropColor(bg[1] * 0.4 + 0.07, bg[2] * 0.35 + 0.058, bg[3] * 0.3 + 0.04, bg[4] or 1)
  f:SetBackdropBorderColor(0.4, 0.341, 0.224, 1)
end
-- The window, as the main window is framed: near black, a 2 px gold edge, a thin line inside it and a gold stud in
-- each corner. Fully opaque: at .97 a nameplate or unit name behind the window showed through as ghost text.
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
function RG.DialogBackdrop(f)
  if not f.SetBackdrop then Mixin(f, BackdropTemplateMixin) end
  f:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 2, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
  f:SetBackdropColor(0.067, 0.059, 0.043, 1); f:SetBackdropBorderColor(0.66, 0.52, 0.25, 1)
  if rawget(f, "rgBrass") then return end
  f.rgBrass = true
  for _, c in ipairs({ { "TOPLEFT", 1, -1 }, { "TOPRIGHT", -1, -1 }, { "BOTTOMLEFT", 1, 1 }, { "BOTTOMRIGHT", -1, 1 } }) do
    local d = f:CreateTexture(nil, "OVERLAY"); d:SetSize(10, 10); d:SetTexture(MEDIA .. "Disc"); d:SetVertexColor(0.86, 0.69, 0.36, 1)
    d:SetPoint("CENTER", f, c[1], c[2], c[3])
  end
end
-- Window title, top left, in the headings' face. (Returns nil for the old banner texture, then the text.)
local TITLE_FONT = MEDIA .. "Fonts\\Cinzel-ExtraBold.ttf"
function RG.DialogHeader(f, text)
  local t = f:CreateFontString(nil, "OVERLAY")
  if not t:SetFont(TITLE_FONT, 16, "") then RG.Font(t, "display", 17) end
  t:SetPoint("TOPLEFT", 18, -14); t:SetText(text); t:SetTextColor(0.96, 0.82, 0.45)
  return nil, t
end
RG.Backdrop = backdrop

-- One look for every Waypath+ window: the palette, a button and a close "×" (the main window, the gear panel, setup,
-- the tour, the source window, the error log, trail import and the stat weights all use these).
RG.THEME = {
  bg = { 0.067, 0.059, 0.043, 1 }, raised = { 0.227, 0.153, 0.086, 1 }, edge = { 0.36, 0.25, 0.13, 1 },
  line = { 0.54, 0.416, 0.227, 1 }, text = { 0.918, 0.82, 0.623 }, dim = { 0.663, 0.612, 0.502 }, gold = RG.ACCENT,
}
local TH = RG.THEME
function RG.ThemeButton(parent, text, w, h, onClick)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w or 110, h or 24)
  b:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
  b:SetBackdropColor(TH.raised[1], TH.raised[2], TH.raised[3], 1); b:SetBackdropBorderColor(TH.line[1], TH.line[2], TH.line[3], 1)
  local l = b:CreateFontString(nil, "OVERLAY"); RG.Font(l, "medium", 12); l:SetPoint("CENTER", 0, 0); l:SetTextColor(TH.text[1], TH.text[2], TH.text[3])
  b:SetFontString(l); b.label = l
  local function paint(self, hover)
    local on = self:IsEnabled()
    if self.picked then   -- the chosen one of a set: filled with the accent
      local g = TH.gold
      local k = (hover and on) and 1.12 or 1
      self:SetBackdropColor(math.min(1, g[1] * k), math.min(1, g[2] * k), math.min(1, g[3] * k), on and 1 or 0.55)
      l:SetTextColor(TH.bg[1], TH.bg[2], TH.bg[3])
      return
    end
    local c = (hover and on) and TH.edge or TH.raised
    self:SetBackdropColor(c[1], c[2], c[3], on and 1 or 0.55)
    local t = not on and TH.dim or (hover and TH.gold or TH.text)
    l:SetTextColor(t[1], t[2], t[3])
  end
  -- one of a set of choices: show whether it's the picked one
  function b.SetPicked(self, v) self.picked = v and true or nil; paint(self, self:IsMouseOver()) end
  b:SetScript("OnEnter", function(self) paint(self, true) end)
  b:SetScript("OnLeave", function(self) paint(self, false) end)
  b:SetScript("OnEnable", function(self) paint(self, false) end)
  b:SetScript("OnDisable", function(self) paint(self, false) end)
  if onClick then b:SetScript("OnClick", onClick) end
  if text then b:SetText(text) end
  return b
end
function RG.ThemeClose(parent, onClick)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(24, 22); b:SetPoint("TOPRIGHT", -9, -9)
  b:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
  b:SetBackdropColor(0.11, 0.098, 0.075, 1); b:SetBackdropBorderColor(TH.line[1], TH.line[2], TH.line[3], 1)
  b.x = b:CreateFontString(nil, "OVERLAY"); RG.Font(b.x, "medium", 17); b.x:SetPoint("CENTER", 0, 1); b.x:SetText("\195\151"); b.x:SetTextColor(TH.text[1], TH.text[2], TH.text[3])
  b:SetScript("OnEnter", function(self) self.x:SetTextColor(TH.gold[1], TH.gold[2], TH.gold[3]); self:SetBackdropBorderColor(TH.gold[1], TH.gold[2], TH.gold[3], 1) end)
  b:SetScript("OnLeave", function(self) self.x:SetTextColor(TH.text[1], TH.text[2], TH.text[3]); self:SetBackdropBorderColor(TH.line[1], TH.line[2], TH.line[3], 1) end)
  b:SetScript("OnClick", onClick or function() parent:Hide() end)
  return b
end

-- ---------------------------------------------------------------------------
-- Toasts: a golden card near the top of the screen. Stacks up to three.
-- ---------------------------------------------------------------------------
local toasts = {}
-- where the stack starts: an invisible box you can place in Edit Mode or with /wp move (Movers.lua)
local toastAnchor
function RG.ToastAnchor()
  if toastAnchor then return toastAnchor end
  toastAnchor = CreateFrame("Frame", "WaypathToastAnchor", UIParent, "BackdropTemplate")
  toastAnchor:SetSize(400, 96); toastAnchor:SetFrameStrata("DIALOG"); toastAnchor:SetPoint("TOP", UIParent, "TOP", 0, -120); toastAnchor:Hide()
  if RG.RegisterMover then
    RG.RegisterMover(toastAnchor, "toasts", "Level-up and news cards", { "TOP", "TOP", 0, -120 }, function(f)
      if not f.sample then
        RG.DialogBackdrop(f)
        f.sample = RG.NewText(f, "GameFontNormalLarge"); f.sample:SetPoint("CENTER", 0, 8); f.sample:SetText("Level up!")
        f.sample2 = RG.NewText(f, "GameFontHighlight"); f.sample2:SetPoint("TOP", f.sample, "BOTTOM", 0, -5); f.sample2:SetText("Waypath+ cards appear here")
      end
    end)
  end
  return toastAnchor
end
local function layoutToasts()
  local a = RG.ToastAnchor()
  -- (placed in the lower half of the screen: the cards stack upwards, so they stay on screen)
  local _, ay = a:GetCenter()
  local _, uy = UIParent:GetCenter()
  local up = ay and uy and ay < uy
  local y = 0
  for _, t in ipairs(toasts) do
    t:ClearAllPoints()
    if up then t:SetPoint("BOTTOM", a, "BOTTOM", 0, y) else t:SetPoint("TOP", a, "TOP", 0, -y) end
    y = y + (t:GetHeight() or 96) + 4
  end
end
function RG.Toast(title, text, icon, button, onButton, seconds)
  local t = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  t:SetSize(400, 96); t:SetFrameStrata("DIALOG")
  RG.DialogBackdrop(t)
  local ic = t:CreateTexture(nil, "ARTWORK"); ic:SetSize(40, 40); ic:SetPoint("TOPLEFT", 24, -28); ic:SetTexture(icon or RG.LOGO)
  local ring = t:CreateTexture(nil, "OVERLAY"); ring:SetSize(68, 68); ring:SetPoint("CENTER", ic, "CENTER"); ring:SetTexture("Interface\\Buttons\\UI-Quickslot2")
  local h = RG.NewText(t, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", ic, "TOPRIGHT", 14, 2); h:SetText(title)
  local b = RG.NewText(t, "GameFontHighlight"); b:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -5); b:SetWidth(button and 210 or 290); b:SetJustifyH("LEFT"); b:SetText(text or "")
  -- as tall as its words (a level-up's three lines ran out of the bottom of the box)
  -- (measured again once it's on screen: the words' height isn't final until the game has drawn them)
  local function fit()
    local want = math.max(96, math.ceil(26 + (h:GetStringHeight() or 16) + 5 + (b:GetStringHeight() or 30) + 18))
    if math.abs(want - (t:GetHeight() or 0)) < 1 then return false end
    t:SetHeight(want)
    return true
  end
  fit()
  local x = RG.ThemeClose(t)
  local function close()
    for i, v in ipairs(toasts) do if v == t then table.remove(toasts, i) break end end
    t:Hide(); layoutToasts()
  end
  x:SetScript("OnClick", close)
  if button then
    local btn = RG.ThemeButton(t)
    btn:SetSize(96, 24); btn:SetPoint("BOTTOMRIGHT", -18, 16); btn:SetText(button)
    btn:SetScript("OnClick", function() if onButton then onButton() end; close() end)
  end
  -- fade in, wait, fade out
  t:SetAlpha(0); t:Show()
  local elapsed, life = 0, seconds or 8
  t:SetScript("OnUpdate", function(self, dt)
    elapsed = elapsed + dt
    if elapsed < 0.5 and fit() then layoutToasts() end
    if elapsed < 0.3 then self:SetAlpha(elapsed / 0.3)
    elseif self:IsMouseOver() then elapsed = math.min(elapsed, life - 1); self:SetAlpha(1)
    elseif elapsed > life then close()
    elseif elapsed > life - 1 then self:SetAlpha(life - elapsed) else self:SetAlpha(1) end
  end)
  table.insert(toasts, 1, t)
  while #toasts > 3 do toasts[#toasts]:Hide(); table.remove(toasts) end
  layoutToasts()
  return t
end

-- ---------------------------------------------------------------------------
-- One thing at a time when you first log in: setup, then its short tour, then the card gift (Arcade.lua), then the
-- upgrade pop-ups. What would otherwise land on top of an earlier one waits for it to close.
-- ---------------------------------------------------------------------------
function RG.FirstRunBusy()
  if not RG.db then return false end
  local now = GetTime and GetTime() or 0
  local setup, tour = _G.WaypathSetup, _G.WaypathTour
  if (setup and setup:IsShown()) or (tour and tour:IsShown()) then return true end
  if StaticPopup_Visible and StaticPopup_Visible("WAYPATH_NEW_CHAR") then return true end
  if (RG.tourDue or 0) > now then return true end   -- (setup just finished: its tour is on the way)
  -- a new character in the first seconds: setup hasn't come up yet
  return not RG.db.setupDone and now - (RG.loginAt or -100) < 10
end

-- ---------------------------------------------------------------------------
-- Upgrade pop-up when an equippable upgrade lands in your bags
-- ---------------------------------------------------------------------------
local seen, primed, held = {}, false, false
local function bagLinks()
  local out = {}
  local C = C_Container
  for bag = 0, 4 do
    local n = (C and C.GetContainerNumSlots or GetContainerNumSlots)(bag) or 0
    for slot = 1, n do
      local link
      if C and C.GetContainerItemInfo then local info = C.GetContainerItemInfo(bag, slot); link = info and info.hyperlink
      elseif GetContainerItemLink then link = GetContainerItemLink(bag, slot) end
      if link then out[#out + 1] = link end
    end
  end
  return out
end
-- Every item this character has had on, or in their bags, kept between sessions by its number. A piece that was worn
-- and goes back in the bags (swapping to your other spec's gear and carrying the first set), or comes out of the bank,
-- isn't a find: no "Upgrade!" for gear you have had (the user's report, 2026-12-12).
local function itemNo(link) return link and tonumber(tostring(link):match("item:(%d+)")) end
local function markHad(links)
  local had = RG.db.gearHad
  if not had then had = {}; RG.db.gearHad = had end
  for slot = 1, 19 do local n = itemNo(GetInventoryItemLink and GetInventoryItemLink("player", slot)); if n then had[n] = true end end
  for _, l in ipairs(links or {}) do local n = itemNo(l); if n then had[n] = true end end
  for _, l in ipairs(RG.db.healBank or {}) do local n = itemNo(l); if n then had[n] = true end end
  return had
end
local function checkUpgrades()
  local links = bagLinks()
  if not primed then for _, l in ipairs(links) do seen[l] = true end; markHad(links); primed = true; return end
  -- (not over setup, nor over a card pack being opened: it's looked at again once they're gone)
  local pack = _G.WaypathArcadePack
  if RG.FirstRunBusy() or (pack and pack:IsShown()) then
    if not held then held = true; C_Timer.After(4, function() held = false; checkUpgrades() end) end
    return
  end
  local had = RG.db.gearHad or markHad(nil)
  local worn = {}
  for slot = 1, 19 do local n = itemNo(GetInventoryItemLink and GetInventoryItemLink("player", slot)); if n then worn[n] = true end end
  for _, link in ipairs(links) do
    if not seen[link] then
      seen[link] = true
      local no = itemNo(link)
      local hadIt = no and (had[no] or worn[no])
      if no then had[no] = true end
      local loc = (not hadIt) and RG.EquipLoc(link)
      local _, _, _, _, minLevel = RG.ItemInfo(link)
      if loc and RG.EQUIP_SLOTS[loc] and RG.Opt("upgradeToast") and (minLevel or 0) <= UnitLevel("player") then
        local delta = RG.CompareFree(link)   -- (a slot you keep: no toast, RG.KeptSlot)
        if delta and delta >= 5 then
          local icon = select(5, (C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(link))
          RG.Toast("Upgrade!", link .. "\n" .. GREEN .. string.format("+%.0f %s", delta, RG.SCORE_NAME) .. "|r" .. GREY .. " over what you're wearing|r", icon, "Equip", function()
            if InCombatLockdown() then RG.Print("You can't change gear in combat. Equip it after the fight."); return end
            local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
            if equip then equip(link) end
          end, 12)
          sound(SND.UI_EPICLOOT_TOAST or SND.UI_LEGENDARY_LOOT_TOAST or 8959)
        end
      end
    end
  end
end

-- ---------------------------------------------------------------------------
-- Level-up banner
-- ---------------------------------------------------------------------------
local function plural(n) return n == 1 and "1 upgrade" or (n .. " upgrades") end
local function levelBanner(lvl)
  if not RG.Opt("levelBanner") then return end
  local lines = {}
  if lvl % 2 == 0 then lines[#lines + 1] = "Visit your class trainer for new spells." end
  local ups = 0
  for _, g in ipairs(RG.GUIDE) do if g.id and g.lvl == lvl and RG.GearGettable(g) then local d = RG.GuideDelta(g); if d and d > 0.5 then ups = ups + 1 end end end
  if ups > 0 then lines[#lines + 1] = GREEN .. plural(ups) .. "|r now in reach. Check the Gear guide." end
  for _, r in ipairs(RG.ROUTE or {}) do if r.from == lvl and r.kind ~= "pala" then lines[#lines + 1] = "Next: " .. GOLD .. r.zone .. "|r" break end end
  RG.Toast("Level " .. lvl .. "!", table.concat(lines, "\n"), RG.LOGO, "Open guide", function() if RG.ToggleUI then RG.ToggleUI() end end, 10)
  sound(SND.UI_LEVEL_UP or 888)
end

-- ---------------------------------------------------------------------------
-- Vendor helper: sell junk, repair
-- ---------------------------------------------------------------------------
local function atMerchant()
  local msgs = {}
  if RG.Opt("sellJunk") then
    local before = GetMoney()
    -- Grey items worth more on the AH are left alone, so if any are in your
    -- bags we sell junk one slot at a time instead of using "sell all".
    local skip, kept = {}, 0
    if RG.ProfitSkip then skip = RG.ProfitSkip() end
    for k in pairs(skip) do
      local b, sl = k:match("(%d+):(%d+)")
      local info = C_Container and C_Container.GetContainerItemInfo(tonumber(b), tonumber(sl))
      if info and info.quality == 0 then kept = kept + 1 end
    end
    if kept > 0 then msgs[#msgs + 1] = "kept " .. kept .. " grey item" .. (kept > 1 and "s" or "") .. " worth more on the AH" end
    if kept == 0 and C_MerchantFrame and C_MerchantFrame.SellAllJunkItems then
      C_MerchantFrame.SellAllJunkItems()
      C_Timer.After(1, function() local got = GetMoney() - before; if got > 0 then RG.Print("Sold your junk for " .. RG.Money(got) .. ".") end end)
    else
      local C = C_Container
      local sold, value = 0, 0
      for bag = 0, 4 do
        for slot = 1, ((C and C.GetContainerNumSlots or GetContainerNumSlots)(bag) or 0) do
          local info = C and C.GetContainerItemInfo and C.GetContainerItemInfo(bag, slot)
          if info and info.quality == 0 and not info.hasNoValue and not skip[bag .. ":" .. slot] then
            local price = select(11, RG.ItemInfo(info.itemID)) or 0
            value = value + price * (info.stackCount or 1); sold = sold + 1
            C.UseContainerItem(bag, slot)
          end
        end
      end
      if sold > 0 then msgs[#msgs + 1] = "sold " .. sold .. " junk item" .. (sold > 1 and "s" or "") .. " for " .. RG.Money(value) end
    end
  end
  if RG.Opt("autoRepair") and CanMerchantRepair and CanMerchantRepair() then
    local cost, can = GetRepairAllCost()
    if can and cost and cost > 0 then
      if cost <= GetMoney() then RepairAllItems(); msgs[#msgs + 1] = "repaired your gear for " .. RG.Money(cost)
      else msgs[#msgs + 1] = RED .. "not enough gold to repair (" .. RG.Money(cost) .. ")|r" end
    end
  end
  if #msgs > 0 then RG.Print(table.concat(msgs, ", ") .. ".") end
end

-- ---------------------------------------------------------------------------
-- Reminders (shown in the tracker): Blessing, Seal, Find Minerals, trainer
-- ---------------------------------------------------------------------------
local function hasAura(names)
  for _, n in ipairs(names) do
    local a, blocked = RG.PlayerBuff(n)
    if blocked then return nil end
    if a then return true end
  end
  return false
end
local function knows(name)
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(name)
    return info and (not IsPlayerSpell or IsPlayerSpell(info.spellID))
  end
  return GetSpellInfo and GetSpellInfo(name) ~= nil
end
local BLESSINGS = { "Blessing of Might", "Blessing of Kings", "Greater Blessing of Might", "Greater Blessing of Kings", "Blessing of Wisdom", "Battle Shout" }
local SEALS = { "Seal of Command", "Seal of Righteousness", "Seal of the Crusader", "Seal of Justice", "Seal of Wisdom", "Seal of Light" }

-- Find Minerals: index in the minimap tracking list, and whether it's on.
local function findMinerals()
  if not (C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo) then return nil end
  for i = 1, C_Minimap.GetNumTrackingTypes() do
    local info = C_Minimap.GetTrackingInfo(i)
    local name, active = info and (info.name or info[1]), info and info.active
    if type(info) ~= "table" then name, _, active = C_Minimap.GetTrackingInfo(i) end
    if name == "Find Minerals" then return i, active end
  end
end
function RG.EnableFindMinerals()
  local i, active = findMinerals()
  if i and not active and C_Minimap.SetTracking then C_Minimap.SetTracking(i, true); RG.Print("Find Minerals is on. Ore shows on your minimap.") end
  if RG.RefreshTracker then RG.RefreshTracker() end
end

-- Returns a list of { text, onClick } reminders for the tracker.
function RG.Reminders()
  local out = {}
  if UnitIsDeadOrGhost("player") then return out end
  if RG.Opt("mineReminder") and RG.Skill and RG.Skill("Mining") then
    local i, active = findMinerals()
    if i and not active then out[#out + 1] = { GOLD .. "Turn on Find Minerals|r" .. GREY .. "  (click)|r", RG.EnableFindMinerals } end
  end
  if RG.Opt("reminders") and not InCombatLockdown() then
    local _, class = UnitClass("player")
    if class == "PALADIN" and (not RG.MainIsMelee or RG.MainIsMelee()) then
      if knows("Blessing of Might") and hasAura(BLESSINGS) == false then out[#out + 1] = { GOLD .. "Cast Blessing of Might on yourself|r" } end
      if (knows("Seal of Command") or knows("Seal of Righteousness")) and hasAura(SEALS) == false and RG.SafeCall(UnitExists, "target") and RG.SafeCall(UnitCanAttack, "player", "target") then
        out[#out + 1] = { GOLD .. "Put a Seal up before you pull|r" .. GREY .. "  (Seal of Command)|r" }
      end
    end
  end
  if RG.db and RG.db.trainerDue then out[#out + 1] = { GOLD .. "New spells at your class trainer|r", function() RG.db.trainerDue = nil; if RG.RefreshTracker then RG.RefreshTracker() end end } end
  return out
end

-- ---------------------------------------------------------------------------
-- Welcome screen (first run)
-- ---------------------------------------------------------------------------
function RG.ShowWelcome()
  local f = CreateFrame("Frame", "WaypathWelcome", UIParent, "BackdropTemplate")
  f:SetSize(480, 450); f:SetPoint("CENTER", 0, 60); f:SetFrameStrata("DIALOG")
  RG.DialogBackdrop(f)
  RG.DialogHeader(f, "Waypath+", 300)
  local crest = f:CreateTexture(nil, "ARTWORK"); crest:SetSize(52, 52); crest:SetPoint("TOP", 0, -30); crest:SetTexture(RG.LOGO_LARGE)
  local ring = f:CreateTexture(nil, "OVERLAY"); ring:SetSize(74, 74); ring:SetPoint("CENTER", crest, "CENTER"); ring:SetTexture("Interface\\Buttons\\UI-Quickslot2")
  local t = f:CreateFontString(nil, "OVERLAY"); RG.Font(t, "semibold", 24); t:SetPoint("TOP", crest, "BOTTOM", 0, -12); t:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3]); t:SetShadowColor(0, 0, 0, 1); t:SetShadowOffset(1, -1)
  t:SetText("Welcome, " .. (UnitName("player") or "adventurer") .. "!")
  local b = RG.NewText(f, "GameFontHighlight"); b:SetPoint("TOP", t, "BOTTOM", 0, -12); b:SetWidth(390); b:SetJustifyH("LEFT"); b:SetSpacing(2)
  b:SetWidth(410)
  b:SetText(GOLD .. "Waypath+|r walks you from level 1 to 60.\n\n"
    .. GOLD .. "•|r The " .. GOLD .. "tracker|r on the right shows your next steps and the most important reminders.\n"
    .. GOLD .. "•|r Quests are " .. GOLD .. "accepted and turned in for you|r (hold Shift to pause), and the best reward is picked.\n"
    .. GOLD .. "•|r Tooltips show a " .. GOLD .. RG.SCORE_NAME .. "|r, and better gear pops up with an Equip button.\n"
    .. GOLD .. "•|r Make " .. GOLD .. "camp|r for an hour of buffs.\n"
    .. GOLD .. "•|r Items worth more on the AH get a " .. GOLD .. "gold coin|r and are never vendored.\n"
    .. GOLD .. "•|r Everything else lives in " .. GOLD .. "/wp|r or the minimap button. Settings turns any of it off.")
  local function btn(label, x, fn, primary)
    local o = RG.ThemeButton(f); o:SetSize(150, 24); o:SetPoint("BOTTOM", x, 22); o:SetText(label)
    o:SetScript("OnClick", function() RG.db.welcomed = true; f:Hide(); if fn then fn() end end)
  end
  btn("Open the guide", -80, function() if RG.ToggleUI then RG.ToggleUI() end end, true)
  btn("Take the tour", 80, function() if RG.ShowTour then RG.ShowTour(1) end end)
  f:Show()
  sound(SND.UI_QUEST_ROLLING_FORWARD_01 or 862)
end

-- ---------------------------------------------------------------------------
-- Tour: three notes on the real screen, one at a time, each beside the thing it's about: the tracker, the arrow, the
-- minimap button (once after setup; /wp tour shows it again). It was seven pages in a window that named tabs that are
-- gone; the user picked this, 2026-12-05. A note whose thing isn't showing stands in the middle of the screen.
-- ---------------------------------------------------------------------------
local TOUR = {
  { "Your tracker", "The step you're on, then your quests. Click a heading to fold it; Ctrl and the mouse wheel resize it.",
    target = function() return _G.WaypathTracker end, side = "left" },
  { "The arrow", "It points where to go. Right-click a line on the tracker to make the arrow follow it.",
    target = function() return _G.WaypathArrow end, side = "below" },
  { "The window", "Everything else is in the window: this button opens it, or type /wp.",
    target = function() return _G.WaypathMinimapButton end, side = "left" },
}
function RG.ShowTour(page)
  page = math.max(1, math.min(#TOUR, page or 1))
  local f = _G.WaypathTour
  if not f then
    f = CreateFrame("Frame", "WaypathTour", UIParent, "BackdropTemplate")
    f:SetSize(300, 130); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(0.09, 0.063, 0.039, 0.98); f:SetBackdropBorderColor(GOLDC[1], GOLDC[2], GOLDC[3], 1)
    -- the number in a gold disc, the title beside it
    f.no = f:CreateTexture(nil, "ARTWORK"); f.no:SetSize(22, 22); f.no:SetPoint("TOPLEFT", 14, -12); f.no:SetTexture(MEDIA .. "Disc")
    f.noT = f:CreateFontString(nil, "OVERLAY"); RG.Font(f.noT, "semibold", 12); f.noT:SetPoint("CENTER", f.no, "CENTER", 0, 0); f.noT:SetTextColor(0.1, 0.07, 0.03)
    f.title = f:CreateFontString(nil, "OVERLAY")
    if not f.title:SetFont(MEDIA .. "Fonts\\Marcellus-Regular.ttf", 16, "") then RG.Font(f.title, "semibold", 15) end
    f.title:SetPoint("LEFT", f.no, "RIGHT", 10, 0)
    f.body = RG.NewText(f, "GameFontHighlight"); f.body:SetPoint("TOPLEFT", 14, -46); f.body:SetWidth(272); f.body:SetJustifyH("LEFT"); f.body:SetSpacing(2)
    -- Skip at the left, Next (Done on the last) at the right
    f.skip = CreateFrame("Button", nil, f); f.skip:SetSize(110, 22); f.skip:SetPoint("BOTTOMLEFT", 12, 10)
    f.skip.t = f.skip:CreateFontString(nil, "OVERLAY"); RG.Font(f.skip.t, "regular", 12); f.skip.t:SetPoint("LEFT", 0, 0); f.skip.t:SetText("Skip the tour"); f.skip.t:SetTextColor(0.62, 0.56, 0.44)
    f.skip:SetScript("OnClick", function() RG.db.tourSeen = true; f:Hide() end)
    f.next = CreateFrame("Button", nil, f, "BackdropTemplate"); f.next:SetSize(90, 26); f.next:SetPoint("BOTTOMRIGHT", -12, 10)
    f.next:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f.next.t = f.next:CreateFontString(nil, "OVERLAY")
    if not f.next.t:SetFont(MEDIA .. "Fonts\\Marcellus-Regular.ttf", 14, "") then RG.Font(f.next.t, "semibold", 13) end
    f.next.t:SetPoint("CENTER", 0, 0); f.next.t:SetTextColor(0.1, 0.07, 0.03)
    local hl = f.next:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.12)
    f.next:SetScript("OnClick", function() if f.page >= #TOUR then RG.db.tourSeen = true; f:Hide() else RG.ShowTour(f.page + 1) end end)
    -- a short gold line from the note to its thing
    f.link = f:CreateTexture(nil, "ARTWORK")
    tinsert(UISpecialFrames, "WaypathTour")
  end
  f.page = page
  local e = TOUR[page]
  local gold = RG.ACCENT or GOLDC
  f:SetBackdropBorderColor(gold[1], gold[2], gold[3], 1)
  f.no:SetVertexColor(gold[1], gold[2], gold[3], 1); f.noT:SetText(page)
  f.title:SetText(e[1]); f.title:SetTextColor(0.96, 0.82, 0.45)
  f.body:SetText(e[2])
  f.next:SetBackdropColor(gold[1], gold[2], gold[3], 1); f.next:SetBackdropBorderColor(gold[1], gold[2], gold[3], 1)
  f.next.t:SetText(page >= #TOUR and "Done" or "Next")
  -- (room for three lines of text over the buttons: a height measured from the text can come back one line short
  -- before the game has laid it out, and the last line then ran under Skip the tour)
  f:SetHeight(152)
  -- beside its thing, or in the middle of the screen when it isn't showing
  local tgt = e.target()
  f:ClearAllPoints(); f.link:ClearAllPoints(); f.link:SetColorTexture(gold[1], gold[2], gold[3], 1)
  if tgt and tgt.IsVisible and tgt:IsVisible() then
    if e.side == "below" then
      f:SetPoint("TOP", tgt, "BOTTOM", 0, -20)
      f.link:SetSize(2, 18); f.link:SetPoint("BOTTOM", f, "TOP", 0, 0)
    else
      f:SetPoint("RIGHT", tgt, "LEFT", -22, 0)
      f.link:SetSize(20, 2); f.link:SetPoint("LEFT", f, "RIGHT", 0, 0)
    end
    f.link:Show()
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    f.link:Hide()
  end
  f:Show()
end

-- ---------------------------------------------------------------------------
-- Minimap button (drag it around the minimap)
-- ---------------------------------------------------------------------------
local mm
local function placeMinimap()
  local a = math.rad(RG.db.mmAngle or 200)
  mm:ClearAllPoints(); mm:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 104, math.sin(a) * 104)
end
-- The minimap button's right-click menu: everything Waypath+ has, one click away (our own small frame, not the game's
-- dropdown menus, so it can't taint anything)
local mmMenu
local function menuItems()
  local co = RG.CardsOnly and RG.CardsOnly()
  local items = {}
  local function add(label, fn, on) items[#items + 1] = { label, fn, on } end
  if not co then
    add("Guide", function() if RG.ToggleUI then RG.ToggleUI() end end)
    add("Tracker", function() RG.db.tracker = not RG.Opt("tracker"); if RG.RefreshTracker then RG.RefreshTracker() end end, RG.Opt("tracker"))
    add("Arrow", function() RG.ToggleArrow() end, RG.ArrowOnState())
  end
  add("Trading cards", function() if RG.ShowArcade then RG.ShowArcade() end end)
  add("Arena", function() if RG.ShowBattle then RG.ShowBattle() end end)
  add((RG.Match and RG.Match.searching) and "Stop searching" or "Find an Arena match", function() if RG.MatchToggle then RG.MatchToggle() end end)
  add("Leaderboard", function() if RG.Leaderboard then RG.Leaderboard() end end)
  if not co then add("Settings", function() if RG.ShowTab then RG.ShowTab("settings") end end) end
  add(co and "Turn Cards only off" or "Cards only mode", function()
    if RG.SetCardsOnly then RG.SetCardsOnly(not co); if ReloadUI then ReloadUI() end end
  end)
  return items
end
local function showMenu(anchor)
  if not mmMenu then
    mmMenu = CreateFrame("Frame", "WaypathMinimapMenu", UIParent, "BackdropTemplate")
    mmMenu:SetFrameStrata("DIALOG"); mmMenu:SetClampedToScreen(true); mmMenu:EnableMouse(true)
    RG.Round(mmMenu, 0.063, 0.11, 0.153, 0.98, 8)
    mmMenu.rows = {}
    mmMenu:SetScript("OnUpdate", function(self, dt)
      -- closes once the mouse has been away for a moment
      if self:IsMouseOver(8, -8, -8, 8) or (anchor and anchor:IsMouseOver()) then self.away = 0 else self.away = (self.away or 0) + dt; if self.away > 0.6 then self:Hide() end end
    end)
    tinsert(UISpecialFrames, "WaypathMinimapMenu")
  end
  local items = menuItems()
  local W, RH = 190, 22
  for i, it in ipairs(items) do
    local b = mmMenu.rows[i]
    if not b then
      b = CreateFrame("Button", nil, mmMenu)
      b:SetSize(W - 12, RH); b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * RH)
      b.hl = b:CreateTexture(nil, "BACKGROUND"); b.hl:SetAllPoints(); b.hl:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 0.15); b.hl:Hide()
      b.t = RG.NewText(b, "GameFontHighlightSmall"); b.t:SetPoint("LEFT", 8, 0); b.t:SetJustifyH("LEFT")
      b.state = RG.NewText(b, "GameFontHighlightSmall"); b.state:SetPoint("RIGHT", -8, 0)
      b:SetScript("OnEnter", function(self) self.hl:Show() end)
      b:SetScript("OnLeave", function(self) self.hl:Hide() end)
      mmMenu.rows[i] = b
    end
    b.t:SetText(it[1])
    if it[3] == nil then b.state:SetText("") else b.state:SetText(it[3] and (GREEN .. "on|r") or (GREY .. "off|r")) end
    b:SetScript("OnClick", function() mmMenu:Hide(); pcall(it[2]) end)
    b:Show()
  end
  for i = #items + 1, #mmMenu.rows do mmMenu.rows[i]:Hide() end
  mmMenu:SetSize(W, #items * RH + 12)
  mmMenu:ClearAllPoints(); mmMenu:SetPoint("TOPRIGHT", anchor, "BOTTOMLEFT", 8, 8)
  mmMenu.away = 0
  mmMenu:Show()
end
RG.ShowMinimapMenu = showMenu

function RG.MinimapButton()
  if not Minimap then return end
  if not mm then
    mm = CreateFrame("Button", "WaypathMinimapButton", Minimap)
    mm:SetSize(32, 32); mm:SetFrameStrata("MEDIUM"); mm:SetFrameLevel(8)
    local ic = mm:CreateTexture(nil, "BACKGROUND"); ic:SetSize(22, 22); ic:SetPoint("CENTER", 0, 1); ic:SetTexture(RG.LOGO); ic:SetTexCoord(0, 1, 0, 1)
    local ring = mm:CreateTexture(nil, "OVERLAY"); ring:SetSize(54, 54); ring:SetPoint("TOPLEFT"); ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    mm:RegisterForClicks("LeftButtonUp", "RightButtonUp"); mm:RegisterForDrag("LeftButton")
    mm:SetScript("OnClick", function(self, btn)
      if btn == "RightButton" then if mmMenu and mmMenu:IsShown() then mmMenu:Hide() else showMenu(self) end
      elseif RG.CardsOnly and RG.CardsOnly() then if RG.ShowArcade then RG.ShowArcade() end
      elseif IsShiftKeyDown and IsShiftKeyDown() then RG.ToggleArrow()
      elseif IsControlKeyDown and IsControlKeyDown() then if RG.ShowTab then RG.ShowTab("settings") end
      elseif RG.ToggleUI then RG.ToggleUI() end
    end)
    mm:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter(); local cx, cy = GetCursorPosition(); local s = Minimap:GetEffectiveScale()
      RG.db.mmAngle = math.deg(math.atan2(cy / s - my, cx / s - mx)); placeMinimap()
    end) end)
    mm:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mm:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText("Waypath+", GOLDC[1], GOLDC[2], GOLDC[3])
      if RG.CardsOnly and RG.CardsOnly() then
        GameTooltip:AddLine("Click: trading cards", 1, 1, 1); GameTooltip:AddLine("Right-click: menu (Arena, match, leaderboard)", 1, 1, 1)
      else
        GameTooltip:AddLine("Click: open the guide", 1, 1, 1); GameTooltip:AddLine("Right-click: menu (tracker, arrow, cards, Arena...)", 1, 1, 1)
        GameTooltip:AddLine("Shift-click: arrow on or off", 1, 1, 1); GameTooltip:AddLine("Ctrl-click: settings", 1, 1, 1)
      end
      GameTooltip:AddLine("Drag: move this button", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    mm:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  placeMinimap()
  mm:SetShown(RG.Opt("minimap"))
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "MERCHANT_SHOW", "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED", "MINIMAP_UPDATE_TRACKING", "ZONE_CHANGED_NEW_AREA" }) do pcall(f.RegisterEvent, f, e) end
-- (your own auras only: every nameplate in sight fires UNIT_AURA too)
if f.RegisterUnitEvent then pcall(f.RegisterUnitEvent, f, "UNIT_AURA", "player") else pcall(f.RegisterEvent, f, "UNIT_AURA") end
local bagTimer, upGen
f:SetScript("OnEvent", function(_, event, a1)
  if RG.IsAlt and RG.IsAlt() and event ~= "MERCHANT_SHOW" then
    -- bank alt: only the vendor helper and minimap button
    if event == "PLAYER_LOGIN" then C_Timer.After(3, RG.MinimapButton) end
    return
  end
  if event == "PLAYER_LOGIN" then
    RG.loginAt = GetTime and GetTime() or 0
    C_Timer.After(3, function()
      checkUpgrades(); RG.MinimapButton()
      -- a brand new character is asked "new profile or bank alt?" first (Core.lua)
      if not RG.db.setupDone and RG.CharMode and RG.CharMode() then RG.ShowWelcome() end
    end)
  elseif event == "BAG_UPDATE_DELAYED" then
    if bagTimer then return end
    bagTimer = true
    C_Timer.After(0.4, function()
      bagTimer = nil
      -- (only when an item came into your bags, RG.BagGen in Core.lua: a stack that grew or a coin looted is no
      -- upgrade, and this read every bag slot's link each time)
      local gen = RG.BagGen and RG.BagGen() or nil
      if gen ~= nil and gen == upGen then return end
      upGen = gen
      checkUpgrades()
    end)
  elseif event == "PLAYER_LEVEL_UP" then
    if a1 and a1 % 2 == 0 then RG.db.trainerDue = true end
    C_Timer.After(1, function() levelBanner(a1) end)
  elseif event == "MERCHANT_SHOW" then
    atMerchant()
  elseif event == "PLAYER_TARGET_CHANGED" and InCombatLockdown and InCombatLockdown() then
    -- (a target picked in a fight, again and again: the tracker's own target line follows it, TrackerExtras.lua; a whole
    -- redraw for each, up to 30 ms, was found with tools/harness/checks/combatsim.lua)
    return
  elseif event == "UNIT_AURA" and (a1 ~= "player" or (InCombatLockdown and InCombatLockdown())) then
    -- (auras can't be read in a fight: nothing on the tracker can change from one, and the fight's end refreshes it)
    return
  end
  -- (your own auras change all the time out of a fight, eating, drinking, a buff running out: the draw waits 3 seconds and takes them together)
  if RG.QueueTracker then RG.QueueTracker(event == "UNIT_AURA" and 3 or nil) end
end)

-- More slash commands: /wp tracker, /wp welcome, /wp settings
local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd = (msg or ""):match("^%s*(%S+)")
  cmd = cmd and cmd:lower()
  if cmd == "tracker" then RG.db.tracker = not RG.Opt("tracker"); RG.RefreshTracker(); RG.Print("Tracker " .. (RG.Opt("tracker") and "shown." or "hidden.")); return end
  if cmd == "welcome" then RG.ShowWelcome(); return end
  if cmd == "settings" then if RG.ShowTab then RG.ShowTab("settings") end; return end
  return base(msg)
end

-- Key Bindings (Esc > Options > Keybindings > AddOns > Waypath+)
BINDING_HEADER_WAYPATH = "Waypath+"
BINDING_NAME_WAYPATH_TOGGLE = "Open or close the guide"
BINDING_NAME_WAYPATH_NEXT = "Next objective (arrow to it, or skip to the next stop)"
BINDING_NAME_WAYPATH_ARROW = "Arrow on or off"
BINDING_NAME_WAYPATH_TRACKER = "Show or hide the tracker"
BINDING_NAME_WAYPATH_UNDO = "Undo my last ticked task"
BINDING_NAME_WAYPATH_SORT = "Sort my bags"
_G["BINDING_NAME_CLICK WaypathFishEasy:LeftButton"] = "Cast Fishing (a lure first when yours ran out)"
function Waypath_Bind(action)
  if action == "toggle" then if RG.ToggleUI then RG.ToggleUI() end
  elseif action == "next" then SlashCmdList.WAYPATH("next")
  elseif action == "arrow" then RG.ToggleArrow()
  elseif action == "tracker" then RG.db.tracker = not RG.Opt("tracker"); if RG.RefreshTracker then RG.RefreshTracker() end
  elseif action == "undo" then SlashCmdList.WAYPATH("undo")
  elseif action == "sort" then if RG.SortBags then RG.SortBags(BankFrame and BankFrame:IsShown()) end end
end
