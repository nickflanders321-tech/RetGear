-- Waypath+ Arena: the camp object cards. One card for each camp object you can reach skill 300 for (the Master Forge, the
-- Loom, the Fishing Hut and so on): earned, never found in a pack. Reach 300 in the profession and the card is yours,
-- as a Full art. Their art is each object's own model from the game on a painted backdrop (Media/Arcade/CampCard01..11.tga,
-- made by tools/arcade/camp/art_camp.py --tga), drawn exactly like the Mythic mounts' (Arcade.lua's ArcadePaintMythic).
--   In the Arena a camp object is a "Camp object": a 0 Attack structure whose end-of-turn effect is the job the object does.
--   The cheap ones also draw a card if you already control another one. Rules and balance: tools/arcade/camp/camp_designs.lua
--   and csim.lua (self-play: 49 to 52% for a deck that holds any one of them).
-- Not done yet: the Seed Hybridizer (Herbalism) and the Expert Campfire have no model to draw.
local _, RG = ...

-- { kind, name, tier, ref, text, dungeon, field, bound }  (bound: not in packs, can't be traded or crafted)
local ROWS = {
  { 2, "Master Forge", 5, 0, "Camp object. Needed for the finest arms.", "Camp objects", nil, true },
  { 2, "Alchemy Laboratory", 5, 0, "Camp object. Bubbling since midnight.", "Camp objects", nil, true },
  { 2, "Fishing Hut", 5, 0, "Camp object. Rare fish, and bait for all.", "Camp objects", nil, true },
  { 2, "Loom", 5, 0, "Camp object. Many recipes start here.", "Camp objects", nil, true },
  { 2, "Sewing Machine", 5, 0, "Camp object. Stitched to measure.", "Camp objects", nil, true },
  { 2, "Iron Oven", 5, 0, "Camp object. For the most advanced recipes.", "Camp objects", nil, true },
  { 2, "Molten Foundry", 5, 0, "Camp object. Heavy Thorium starts here.", "Camp objects", nil, true },
  { 2, "Arcane Forge", 5, 0, "Camp object. Hammered from pure magic.", "Camp objects", nil, true },
  { 2, "Anarchist's Workbench", 5, 0, "Camp object. Sparks fly, rules do not.", "Camp objects", nil, true },
  { 2, "Plague Doctor's Laboratory", 5, 0, "Camp object. Poultices and potions.", "Camp objects", nil, true },
  { 2, "Trapper's Workbench", 5, 0, "Camp object. A bench with a bite.", "Camp objects", nil, true },
}
-- name -> art texture, collector number, type line, an icon for small views, glow colour, the profession and the skill that earns it
RG.ARCADE_CAMP = {
  ["Master Forge"]                = { art = "CampCard01", num = "C-01", type = "Camp object  ·  Blacksmithing  ·  300", icon = "Trade_BlackSmithing", glow = { 1, 0.59, 0.24 }, prof = "Blacksmithing", skill = 300, camp = true },
  ["Alchemy Laboratory"]          = { art = "CampCard02", num = "C-02", type = "Camp object  ·  Alchemy  ·  300", icon = "Trade_Alchemy", glow = { 0.55, 1, 0.75 }, prof = "Alchemy", skill = 300, camp = true },
  ["Fishing Hut"]                 = { art = "CampCard03", num = "C-03", type = "Camp object  ·  Fishing  ·  300", icon = "Trade_Fishing", glow = { 0.7, 0.98, 0.94 }, prof = "Fishing", skill = 300, camp = true },
  ["Loom"]                        = { art = "CampCard04", num = "C-04", type = "Camp object  ·  Tailoring  ·  300", icon = "Trade_Tailoring", glow = { 1, 0.78, 0.59 }, prof = "Tailoring", skill = 300, camp = true },
  ["Sewing Machine"]              = { art = "CampCard05", num = "C-05", type = "Camp object  ·  Leatherworking  ·  300", icon = "Trade_LeatherWorking", glow = { 0.86, 0.67, 1 }, prof = "Leatherworking", skill = 300, camp = true },
  ["Iron Oven"]                   = { art = "CampCard06", num = "C-06", type = "Camp object  ·  Cooking  ·  300", icon = "INV_Misc_Food_15", glow = { 1, 0.67, 0.31 }, prof = "Cooking", skill = 300, camp = true },
  ["Molten Foundry"]              = { art = "CampCard07", num = "C-07", type = "Camp object  ·  Mining  ·  300", icon = "Trade_Mining", glow = { 1, 0.47, 0.16 }, prof = "Mining", skill = 300, camp = true },
  ["Arcane Forge"]                = { art = "CampCard08", num = "C-08", type = "Camp object  ·  Enchanting  ·  300", icon = "Trade_Engraving", glow = { 0.67, 0.59, 1 }, prof = "Enchanting", skill = 300, camp = true },
  ["Anarchist's Workbench"]       = { art = "CampCard09", num = "C-09", type = "Camp object  ·  Engineering  ·  300", icon = "Trade_Engineering", glow = { 0.47, 0.78, 1 }, prof = "Engineering", skill = 300, camp = true },
  ["Plague Doctor's Laboratory"]  = { art = "CampCard10", num = "C-10", type = "Camp object  ·  First Aid  ·  300", icon = "Spell_Holy_SealOfSacrifice", glow = { 0.78, 0.94, 0.47 }, prof = "First Aid", skill = 300, camp = true },
  ["Trapper's Workbench"]         = { art = "CampCard11", num = "C-11", type = "Camp object  ·  Skinning  ·  300", icon = "INV_Misc_Pelt_Wolf_01", glow = { 0.94, 0.85, 0.5 }, prof = "Skinning", skill = 300, camp = true },
}
RG.ARCADE_CAMP_ORDER = {}
RG.ARCADE_DATA = RG.ARCADE_DATA or {}
for _, r in ipairs(ROWS) do
  RG.ARCADE_DATA[#RG.ARCADE_DATA + 1] = r
  RG.ARCADE_CAMP_ORDER[#RG.ARCADE_CAMP_ORDER + 1] = r[2]
end

-- Battle rules: { design, text } as in Battle.lua's MYTHIC; Battle.lua hands over its own helpers once it has loaded
function RG.ARCADE_CAMP_RULES(dmg, heal, buff, draw, armor, summon, IF)
  local ctrl = { k = "ctrl", tribe = "camp" }
  local GIZMO = { name = "Gizmo", atk = 1, hp = 1, icon = "INV_Gizmo_01", token = true }
  return {
    ["Master Forge"] = { { "m", 4, 0, 3, "camp", nil, { bc = { { op = "weapon", a = 1, d = 3 } }, eot = { { op = "wbuff", a = 1, d = 0 } } } },
      "Battlecry: Equip a 1/3 weapon. At the end of your turn, give your weapon +1 Attack." },
    ["Alchemy Laboratory"] = { { "m", 3, 0, 2, "camp", nil, { bc = { heal(4, "fface") }, eot = { buff(0, 1, "self") } } },
      "Battlecry: Restore 4 Health to your hero. At the end of your turn, gain +0/+1." },
    ["Fishing Hut"] = { { "m", 2, 0, 3, "camp", nil, { bc = { IF(ctrl, { draw(1) }) }, eot = { heal(2, "fface") } } },
      "Battlecry: If you control another Camp object, draw a card. At the end of your turn, restore 2 Health to your hero." },
    ["Loom"] = { { "m", 2, 0, 3, "camp", nil, { bc = { IF(ctrl, { draw(1) }) }, eot = { armor(1) } } },
      "Battlecry: If you control another Camp object, draw a card. At the end of your turn, gain 1 Armor." },
    ["Sewing Machine"] = { { "m", 3, 0, 3, "camp", nil, { eot = { buff(0, 1, "fother") } } },
      "At the end of your turn, give your other minions +0/+1." },
    ["Iron Oven"] = { { "m", 3, 0, 4, "camp", nil, { eot = { heal(1, "fall") } } },
      "At the end of your turn, restore 1 Health to all your characters." },
    ["Molten Foundry"] = { { "m", 4, 0, 4, "camp", nil, { eot = { dmg(1, "rand") } } },
      "At the end of your turn, deal 1 damage to a random enemy." },
    ["Arcane Forge"] = { { "m", 3, 0, 4, "camp", nil, { sp = 1 } },
      "Spell Damage +1" },
    ["Anarchist's Workbench"] = { { "m", 4, 0, 3, "camp", nil, { eot = { summon(1, GIZMO) } } },
      "At the end of your turn, summon a 1/1 Gizmo." },
    ["Plague Doctor's Laboratory"] = { { "m", 3, 0, 4, "camp", nil, { eot = { dmg(1, "randmin"), heal(1, "fface") } } },
      "At the end of your turn, deal 1 damage to a random enemy minion and restore 1 Health to your hero." },
    ["Trapper's Workbench"] = { { "m", 3, 0, 3, "camp", { taunt = true }, { dr = { dmg(2, "randmin") } } },
      "Taunt. Deathrattle: Deal 2 damage to a random enemy minion." },
  }
end

-- ---------------------------------------------------------------------------
-- Earning them: skill 300 in the profession (checked at login and whenever a skill changes)
-- ---------------------------------------------------------------------------
local function U() return RG.ArcadeUI end
local function store() local u = U(); return u and u.store and u.store() end

local function check()
  local u, a = U(), store()
  if not (u and a and u.byKey and RG.Professions and RG.ArcadeAddPull) then return end
  local profs = RG.Professions()
  a.campGiven = a.campGiven or {}
  for name, my in pairs(RG.ARCADE_CAMP) do
    local p = profs[my.prof]
    if p and (p.rank or 0) >= my.skill and not a.campGiven[name] then
      local c = u.byKey[name]
      if c then
        a.campGiven[name] = true   -- (once: selling or cracking it later doesn't earn it again)
        local g = RG.ArcadeAddPull(c, 4)
        if g then RG.Print("|cffffd24aCamp object card:|r " .. name .. " (" .. my.prof .. " " .. my.skill .. "). Find it in your Cards collection.") end
      end
    end
  end
end
RG.ArcadeCampCheck = check

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "SKILL_LINES_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
local pending
ev:SetScript("OnEvent", function()
  if pending then return end
  pending = true
  local function go() pending = nil; pcall(check) end
  if C_Timer and C_Timer.After then C_Timer.After(5, go) else go() end   -- (after the Arena has loaded its collection; and skill changes arrive in bursts)
end)

-- where an unowned camp card comes from (the collection's tooltip: ArcadeTipHooks)
RG.ArcadeTipHooks = RG.ArcadeTipHooks or {}
table.insert(RG.ArcadeTipHooks, function(cd)
  local my = cd and RG.ARCADE_CAMP[cd.name]
  if not my then return false end
  GameTooltip:AddLine("Reach " .. my.prof .. " " .. my.skill .. " to earn it", 0.55, 0.8, 1, true)
  return true
end)
