-- Camp object cards: prototype rules (not shipped). Returns { { name, design, text }, ... }.  A "Camp" structure is a 0-Attack minion
-- whose end-of-turn effect is the object's real job; the cheap ones also pay out if you already have another Camp object.
return function(B, RG)
  local function dmg(n, at) return { op = "dmg", n = n, at = at or "t" } end
  local function heal(n, at) return { op = "heal", n = n, at = at or "t" } end
  local function buff(a, h, at) return { op = "buff", a = a, h = h, at = at or "t" } end
  local function draw(n) return { op = "draw", n = n or 1 } end
  local function armor(n) return { op = "armor", n = n } end
  local function summon(n, tok) return { op = "summon", n = n, tok = tok } end
  local function IF(cond, ops, els) return { op = "if", cond = cond, ops = ops, els = els } end
  local ctrl = { k = "ctrl", tribe = "camp" }
  local GIZMO = { name = "Gizmo", atk = 1, hp = 1, icon = "INV_Gizmo_01", token = true }
  return {
    { "Fishing Hut",            { "m", 2, 0, 3, "camp", nil, { bc = { IF(ctrl, { draw(1) }) }, eot = { heal(2, "fface") } } } },
    { "Loom",                   { "m", 2, 0, 3, "camp", nil, { bc = { IF(ctrl, { draw(1) }) }, eot = { armor(1) } } } },
    { "Sewing Machine",         { "m", 3, 0, 3, "camp", nil, { eot = { buff(0, 1, "fother") } } } },
    { "Iron Oven",              { "m", 3, 0, 4, "camp", nil, { eot = { heal(1, "fall") } } } },
    { "Alchemy Laboratory",     { "m", 3, 0, 2, "camp", nil, { bc = { heal(4, "fface") }, eot = { buff(0, 1, "self") } } } },
    { "Plague Doctor's Laboratory", { "m", 3, 0, 4, "camp", nil, { eot = { dmg(1, "randmin"), heal(1, "fface") } } } },
    { "Molten Foundry",         { "m", 4, 0, 4, "camp", nil, { eot = { dmg(1, "rand") } } } },
    { "Master Forge",           { "m", 4, 0, 3, "camp", nil, { bc = { { op = "weapon", a = 1, d = 3 } }, eot = { { op = "wbuff", a = 1, d = 0 } } } } },
    { "Arcane Forge",           { "m", 3, 0, 4, "camp", nil, { sp = 1 } } },
    { "Anarchist's Workbench",  { "m", 4, 0, 3, "camp", nil, { eot = { summon(1, GIZMO) } } } },
    { "Trapper's Workbench",    { "m", 3, 0, 3, "camp", { taunt = true }, { dr = { dmg(2, "randmin") } } } },
    -- The Reflection (the player's own character card): the same shape as any minion, nothing class-specific
    { "Your Reflection",        { "m", 5, 3, 4, "humanoid", { taunt = true }, { bc = { heal(2, "fface") }, dr = { draw(1) } } } },
  }
end
