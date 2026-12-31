local _, RG = ...
-- Looks picked by hand for the creatures the game has no picture for (display ids of the client's own models).
-- The game's true model for these can't be drawn: an unseen thing whose look is a spell, or a model whose files the install lacks.
-- So each borrows the closest one the game does have: fog for the fog, a ghost for the ghost, a grey treant for the stone one.
RG.ARCADE_NPC = RG.ARCADE_NPC or {}
RG.ARCADE_LOOKALIKE = {
  ["Dream Fog"] = 140148,
  ["Spirit of the Damned"] = 10700,
  ["Petrified Treant"] = 6352,
  ["Gnarl Leafbrother"] = 1921,
  -- (the small treant model has no bark in this client's files, only floating leaves: its big brother stands in)
  ["Vengeful Ancient"] = 8811,
  ["Petrified Guardian"] = 5850,
  ["Suffused Treant"] = 2429,
  ["Primeval Elemental"] = 144878,
  ["Legion Hulk"] = 144642,
  ["Mosh'gra"] = 10708,
  ["Gharalis the Abyssal"] = 7950,   -- (the game names a model for him that isn't in its files yet: an infernal, till it is)
  -- (two Hyjal bosses are several creatures at once: the card shows their leader)
  ["Time-Lost Battalion"] = 136165,
  ["Council of Thorns"] = 136168,
  -- (Hyjal Summit's guards, in the data before their own models are known: their like from elsewhere, till they are)
  ["Ancient Protector"] = 2429,
  ["Druid of the Talon"] = 2572,
  ["Blackthorne Huntress"] = 14418,
  ["Blackthorne Ranger"] = 1682,
  ["Blackthorne Sentinel"] = 2306,
}
for k, v in pairs(RG.ARCADE_LOOKALIKE) do RG.ARCADE_NPC[k] = v end
if RG.ARCADE_CAMFIX then RG.ARCADE_CAMFIX["Gharalis the Abyssal"] = 1.35 end

-- Creatures that share one model of the game's (Firemaw and Ebonroc, a boss and its ghost): each stands its own way, in light of its
-- own colour, before its own side of the picture. RG.ArcadeTwin(name) -> which of them this is (1, 2...), or nil when it is the only one
local twin
local SAME = { [6352] = 5850, [144642] = 7950 }   -- (one body under two numbers: the two petrified treants, the infernals)
function RG.ArcadeTwin(name)
  if not twin then
    local by = {}
    for n, id in pairs(RG.ARCADE_NPC) do id = SAME[id] or id; by[id] = by[id] or {}; table.insert(by[id], n) end
    twin = {}
    for _, l in pairs(by) do
      if #l > 1 then table.sort(l); for i, n in ipairs(l) do twin[n] = i end end
    end
  end
  return twin[name]
end
function RG.ArcadeTwinsChanged() twin = nil end   -- (the game told the add-on about another creature)
RG.ARCADE_TWIN_LOOK = {   -- facing, camera (closer < 1), light
  { 0.5, 1, { 1, 1, 1 } }, { -0.5, 0.94, { 1.3, 0.88, 0.62 } }, { 0.95, 1, { 0.6, 0.9, 1.35 } }, { -0.95, 0.94, { 0.78, 1.2, 0.7 } },
}

-- The light on a creature: the game's own, turned up a little, more for the big and the dark ones, and a twin's in its own colour.
-- What the game answers for its light is what is changed and handed back, so a client that can't say how it lights a model is left alone.
local function colour(c, t) local k = math.max(t[1], t[2], t[3], 1); return CreateColor(c.r * t[1] / k, c.g * t[2] / k, c.b * t[3] / k) end
function RG.ArcadeLight(m, c)
  if not (m and m.GetLight and m.SetLight) then return end
  pcall(function()
    local b = rawget(m, "ownLight")
    if not b then b = { m:GetLight() }; rawset(m, "ownLight", b) end
    local lift, tint = 1, { 1, 1, 1 }
    if c then
      lift = RG.ARCADE_DIM and RG.ARCADE_DIM[c.name] or (c.tier or 1) >= 4 and 1.18 or 1.08
      local i = RG.ArcadeTwin(c.name)
      if i then tint = RG.ARCADE_TWIN_LOOK[(i - 1) % #RG.ARCADE_TWIN_LOOK + 1][3]; lift = lift * math.max(tint[1], tint[2], tint[3]) end   -- (a colour can only take light away: the strength makes up for it)
    end
    local L = b[2]
    if type(L) == "table" and L.ambientColor and L.diffuseColor and CreateColor then
      local n = {}; for k, v in pairs(L) do n[k] = v end
      n.ambientIntensity = (L.ambientIntensity or 0.7) * lift; n.diffuseIntensity = (L.diffuseIntensity or 1) * lift
      n.ambientColor, n.diffuseColor = colour(L.ambientColor, tint), colour(L.diffuseColor, tint)
      m:SetLight(b[1], n)
    elseif type(b[6]) == "number" and type(b[13]) == "number" then   -- (the older way: one long list of numbers)
      m:SetLight(b[1], b[2], b[3], b[4], b[5], b[6] * lift, b[7] * tint[1], b[8] * tint[2], b[9] * tint[3], b[10] * lift, b[11] * tint[1], b[12] * tint[2], b[13] * tint[3])
    end
  end)
end
