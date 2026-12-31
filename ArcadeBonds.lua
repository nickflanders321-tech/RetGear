-- Waypath+ cards: cards that belong together. A boss and its blade, two halves of a pair, the Four Horsemen: own them all
-- (any print) and the bond pays once, as an achievement on the Feats tab ("Linked cards"). On the inspect card, each of its
-- partners stands in a small round frame on the picture: in colour when you own it, grey when you don't; the card's tip names them.
local _, RG = ...
local U = function() return RG.ArcadeUI end
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
-- { id, name, { cards by key }, coins }
local BONDS = {
  { "glaives", "The Betrayer's Blades", { "Warglaive of Azzinoth (Left)", "Warglaive of Azzinoth (Right)" }, 200 },
  { "rivendare", "The Baron's Own Sword", { "Baron Rivendare", "Runeblade of Baron Rivendare" } },
  { "sulfuras", "By Fire Be Purged", { "Ragnaros", "Sulfuras, Hand of Ragnaros" }, 150 },
  { "ashbringer", "The Fallen Highlord", { "Highlord Mograine", "Corrupted Ashbringer" }, 150 },
  { "renault", "Arise, My Champion", { "Scarlet Commander Mograine", "High Inquisitor Whitemane" } },
  { "twins", "The Twin Emperors", { "Emperor Vek'lor", "Emperor Vek'nilash" } },
  { "thaddius", "Polarity Shift", { "Stalagg", "Feugen", "Thaddius" }, 120 },
  { "cthun", "The Old God Wakes", { "C'Thun", "Eye of C'Thun", "Mark of C'Thun" }, 150 },
  { "maexxna", "The Widow's Bite", { "Maexxna", "Maexxna's Fang" } },
  { "chromaggus", "Sharp End, Other Sharp End", { "Chromaggus", "Claw of Chromaggus" } },
  { "prestor", "The Two Faces of Lord Prestor", { "Lord Victor Nefarius", "Nefarian" } },
  { "ladyprestor", "The Two Faces of Lady Prestor", { "Lady Onyxia", "Onyxia" } },
  { "ohgan", "Ding!", { "Bloodlord Mandokir", "Ohgan" } },
  { "herod", "Blades of Light", { "Herod", "Herod's Shoulder" } },
  { "guardian", "The Last Guardian", { "Medivh", "Atiesh, Greatstaff of the Guardian" }, 150 },
  { "thunderaan", "The Windseeker", { "Prince Thunderaan", "Bindings of the Windseeker", "Dormant Wind Kissed Blade" }, 200 },
  { "moira", "The Runaway Princess", { "King Magni Bronzebeard", "Princess Moira Bronzebeard", "Emperor Dagran Thaurissan" }, 100 },
  { "horsemen", "The Four Horsemen", { "Highlord Mograine", "Thane Korth'azz", "Lady Blaumeux", "Sir Zeliek" }, 200 },
  { "bugs", "The Bug Family", { "Lord Kri", "Princess Yauj", "Vem" }, 100 },
  { "nightmare", "Dragons of Nightmare", { "Ysondre", "Lethon", "Emeriss", "Taerar" }, 200 },
  { "gluth", "Good Boy", { "Gluth", "Gluth's Missing Collar" } },
  { "sapphiron", "Both Eyes of the Frost Wyrm", { "Sapphiron", "Sapphiron's Left Eye", "Sapphiron's Right Eye" }, 150 },
  { "huhuran", "Mind the Pointy End", { "Princess Huhuran", "Huhuran's Stinger" } },
  { "loatheb", "A Hard Look in the Mirror", { "Loatheb", "Loatheb's Reflection" } },
  { "noth", "Cold Hearted", { "Noth the Plaguebringer", "Noth's Frigid Heart" } },
  { "sneed", "Some Assembly Required", { "Sneed", "Sneed's Shredder" } },
  { "vikings", "The Lost Dwarves", { "Baelog", "Eric \"The Swift\"", "Olaf" } },
  { "grubbis", "Best Friends Forever", { "Grubbis", "Chomper" } },
  { "arugal", "The Archmage's Pets", { "Archmage Arugal", "Fenrus the Devourer", "Wolf Master Nandos" } },
  { "silverlaine", "The Last Host", { "Baron Silverlaine", "Silverlaine's Family Seal" } },
  { "dreadlord", "The Demon Inside", { "Grand Crusader Dathrohan", "Balnazzar" } },
  { "zaetar", "A Love Below Ground", { "Princess Theradras", "Zaetar's Spirit" } },
  { "celebras", "Fallen and Forgiven", { "Celebras the Cursed", "Celebras the Redeemed" } },
  { "illyanna", "A Ranger and Her Bear", { "Illyanna Ravenoak", "Ferra" } },
  { "lethtendris", "The Mistress and the Imp", { "Lethtendris", "Pimgib" } },
  { "dreadsteed", "Stolen Reins", { "Lord Hel'nurath", "Xorothian Dreadsteed" } },
  { "knights", "Ten Went In", { "Knight-Captain Caldoran", "Knight Farris", "Knight Stearn" } },
  { "lagnut", "Loose Screw", { "Electrocutioner 6000", "Electrocutioner Lagnut" } },
  { "mordresh", "Eye for an Eye", { "Mordresh Fire Eye", "Glowing Eye of Mordresh" } },
  { "gandling", "Back to School", { "Darkmaster Gandling", "Headmaster's Charge" } },
  { "ironfoe", "The Emperor's Hammer", { "Emperor Dagran Thaurissan", "Ironfoe" } },
  { "horde", "The New Horde", { "Thrall", "Cairne Bloodhoof", "Vol'jin" }, 150 },
  { "lovers", "Ten Thousand Years Apart", { "Tyrande Whisperwind", "Malfurion Stormrage" }, 120 },
  { "alliance", "The Alliance Holds", { "Highlord Bolvar Fordragon", "King Magni Bronzebeard", "High Tinker Mekkatorque", "Lady Jaina Proudmoore" }, 150 },
  -- the road cards: a place by day and by night, and the views that run over three cards
  { "goldshire", "Goldshire, Dusk to Dawn", { "Goldshire by Day", "Goldshire by Night" } },
  { "stormwind", "Stormwind, Dusk to Dawn", { "Stormwind by Day", "Stormwind by Night" } },
  { "orgrimmar", "Orgrimmar, Dusk to Dawn", { "Orgrimmar by Day", "Orgrimmar by Night" } },
  { "thunderbluff", "Thunder Bluff, Dusk to Dawn", { "Thunder Bluff by Day", "Thunder Bluff by Night" } },
  { "darnassus", "Darnassus, Dusk to Dawn", { "Darnassus by Day", "Darnassus by Night" } },
  { "crossroads", "The Crossroads, Dusk to Dawn", { "The Crossroads by Day", "The Crossroads by Night" } },
  { "viewbay", "The Whole Bay", { "The Bay Bruiser", "The Harbor at Dusk", "The Bloodsail Buccaneer" }, 100 },
  { "viewstormwind", "The Long Way In", { "The Gate Watch", "The Bridge of Heroes", "The Royal Guard" }, 100 },
  { "vieworgrimmar", "Wide Open Gates", { "The Gate Grunt", "The Gates of Durotar", "The Wolf Rider" }, 100 },
  { "sleigh", "Reindeer Games", { "Greatfather Winter", "Metzen the Reindeer" } },
}
RG.ARCADE_BONDS = BONDS
local of = {}   -- card key -> its bonds
for _, b in ipairs(BONDS) do for _, k in ipairs(b[3]) do of[k] = of[k] or {}; table.insert(of[k], b) end end
local function own(key)
  local u = U(); local a = u and u.store and u.store()
  local slot = a and a.cards and a.cards[key]
  if type(slot) == "table" then for f = 1, 5 do if (slot[f] or 0) > 0 then return true end end end
  return false
end
RG.ArcadeBondsOf = function(c) return c and of[c.key or c.name] end

if RG.ArcadeFeatsAdd then
  local list = {}
  for _, b in ipairs(BONDS) do
    local text = "Own " .. table.concat(b[3], ", ", 1, #b[3] - 1) .. " and " .. b[3][#b[3]] .. "."
    list[#list + 1] = { id = "bond_" .. b[1], name = b[2], text = text, pts = #b[3] > 2 and 20 or 10, need = #b[3], reward = { coins = b[4] or 60 },
      have = function() local n = 0; for _, k in ipairs(b[3]) do if own(k) then n = n + 1 end end return n end }
  end
  RG.ArcadeFeatsAdd("bonds", "Linked cards", list)
end

-- the card's tip
local function tip(c)
  local l = RG.ArcadeBondsOf(c); if not l then return end
  for _, b in ipairs(l) do
    local parts, all = {}, true
    for _, k in ipairs(b[3]) do
      local has = own(k); all = all and has
      if k ~= (c.key or c.name) then parts[#parts + 1] = (has and "|cff7be08a" or "|cff8a8a8a") .. k .. "|r" end
    end
    GameTooltip:AddLine((all and "|cffffd36bLinked:|r " or "Linked cards: ") .. b[2] .. "  ·  " .. table.concat(parts, ", "), 0.8, 0.74, 0.6, true)
  end
end
RG.ArcadeBondTip = tip

-- the partners on the inspect card's picture
local function badge(w, i)
  local set = rawget(w, "bonds"); if not set then set = {}; rawset(w, "bonds", set) end
  local b = set[i]; if b then return b end
  local u, s = w.u or 1, 25 * (w.u or 1)
  b = { ring = w.top:CreateTexture(nil, "ARTWORK", nil, 4), pic = w.top:CreateTexture(nil, "ARTWORK", nil, 5) }
  b.ring:SetTexture(MEDIA .. "BondRing"); b.ring:SetSize(s * 1.36, s * 1.36)
  b.pic:SetSize(s, s); b.pic:SetPoint("CENTER", b.ring, "CENTER", 0, 0)
  if w.top.CreateMaskTexture and b.pic.AddMaskTexture then
    local m = w.top:CreateMaskTexture(); m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m:SetAllPoints(b.pic); b.pic:AddMaskTexture(m); b.mask = m
  end
  set[i] = b; return b
end
RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
local function partners(w, card, finish)
  for _, b in ipairs(rawget(w, "bonds") or {}) do b.ring:Hide(); b.pic:Hide() end
  if not (card and finish) or card.mythic or (w.cw or 0) < 190 or not rawget(w, "top") then return end
  local l = RG.ArcadeBondsOf(card); local u = U()
  if not (l and u and u.byKey and u.iconFor) then return end
  local n, me, seen = 0, card.key or card.name, {}
  for _, bond in ipairs(l) do
    for _, k in ipairs(bond[3]) do
      local c = u.byKey[k]
      if c and k ~= me and not seen[k] and n < 5 then
        seen[k] = true; n = n + 1
        local b, has, k1 = badge(w, n), own(k), w.u or 1
        b.ring:ClearAllPoints(); 
        if rawget(w, "roadOn") and not card.road and card.kind == 2 then b.ring:SetPoint("CENTER", w, "TOPLEFT", 17 * k1, -(58 + (n - 1) * 32) * k1)   -- (a painted boss: down the card's edge, clear of its face)
        else b.ring:SetPoint("CENTER", w, "TOPLEFT", (32 + (n - 1) * 33) * k1, -186 * k1) end
        local file, x1, x2, y1, y2
        if c.kind == 1 and RG.ItemCell then file, x1, x2, y1, y2 = RG.ItemCell(c.ref) end
        if c.road and RG.RoadBack then file, x1, x2, y1, y2 = RG.RoadBack(c) end
        b.pic:SetTexture(file or u.iconFor(c)); b.pic:SetTexCoord(x1 or 0.08, x2 or 0.92, y1 or 0.08, y2 or 0.92)
        b.pic:SetDesaturated(not has); b.pic:SetAlpha(has and 1 or 0.55); b.ring:SetDesaturated(not has); b.ring:SetAlpha(has and 1 or 0.6)
        b.ring:Show(); b.pic:Show()
      end
    end
  end
end
table.insert(RG.ArcadeCardHooks, partners)
RG.ArcadeRoadHooks = RG.ArcadeRoadHooks or {}; table.insert(RG.ArcadeRoadHooks, partners)   -- (a road card is painted by ArcadeRoad.lua)
