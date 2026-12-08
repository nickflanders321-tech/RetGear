-- The fishing HUD at work: the middle button opens its ring, a cast (the timer round the ring), a catch rising from it, another.
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/fishhud.lua --out DIR --race Orc --class WARRIOR --level 30 [--dt 0.2]
-- film-fish-NNN pictures; hudpos.txt has the HUD's centre (screen units, y up) for the crop.
return function(T, opts)
  local RG, G, W = T.RG, T.G, T.W
  local Inv = require("inventory")
  local dt = tonumber(opts.dt) or 0.2
  RG.Professions = function() return { Fishing = { rank = 152, max = 225 }, Cooking = { rank = 110, max = 150 } } end
  do
    local okI, ICONS = pcall(dofile, "tools/harness/.cache/icons.lua")
    if okI and type(ICONS) == "table" then
      local A, GG = W.apis, W.G
      local function idOf(x) return tonumber(x) or tonumber(tostring(x):match("item:(%d+)")) end
      local function pack(...) return { n = select("#", ...), ... } end
      local info0, inst0 = GG.GetItemInfo, GG.GetItemInfoInstant
      local function info(x)
        local r = pack(info0(x))
        local id = idOf(x)
        if r.n >= 10 and id and ICONS[id] then r[10] = ICONS[id] end
        return unpack(r, 1, r.n)
      end
      local function inst(x)
        local r = pack(inst0(x))
        local id = idOf(x)
        if r.n >= 5 and id and ICONS[id] then r[5] = ICONS[id] end
        return unpack(r, 1, r.n)
      end
      local function icon(x) local id = idOf(x); return (id and ICONS[id]) or 134400 end
      rawset(GG, "GetItemInfo", info); rawset(GG, "GetItemInfoInstant", inst); rawset(GG, "GetItemIcon", icon)
      if A.C_Item then A.C_Item.GetItemInfo, A.C_Item.GetItemInfoInstant, A.C_Item.GetItemIconByID = info, inst, icon end
    else print("(no item icons: python3 tools/render/icons.py builds tools/harness/.cache/icons.lua)") end
  end
  Inv.add(6365, 1)
  for _, x in ipairs(Inv.bagItems()) do if x.id == 6365 then Inv.equipFrom(x.bag, x.slot) break end end
  for _, p in ipairs({ { 6530, 20 }, { 6533, 3 }, { 6291, 14 }, { 6303, 9 }, { 6289, 6 }, { 6362, 4 } }) do pcall(Inv.add, p[1], p[2]) end
  T.slash("/wp"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  if G.WaypathFrame then G.WaypathFrame:Hide() end
  RG.db.fishHud = true
  local shot = 0
  local function film(seconds)
    local t = 0
    while t < seconds do T.step(dt); t = t + dt; shot = shot + 1; T.shoot(string.format("film-fish-%03d", shot)) end
  end
  RG.FishHUDRefresh(true); T.step(0.5)
  local hud = G.WaypathFishHUD
  local x, y = hud and hud:GetCenter()
  local f = io.open((opts.out or ".") .. "/hudpos.txt", "w"); f:write(string.format("%s %s\n", tostring(x), tostring(y))); f:close()
  film(0.6)
  RG.FishHUDToggle()                       -- the ring opens
  local d2 = dt; dt = 0.05; film(0.6); dt = d2
  film(0.8)
  local function cast(secs)
    pcall(W.fire, "UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 7620)
    film(secs)
  end
  local function catch(id, name, q)
    G.IsFishingLoot = function() return true end
    G.GetNumLootItems = function() return 1 end
    G.GetLootSlotInfo = function() return 132160, name, 1, 0, q end
    G.GetLootSlotLink = function() return "|cff1eff00|Hitem:" .. id .. "::::::::30:::::::|h[" .. name .. "]|h|r" end
    pcall(W.fire, "UNIT_SPELLCAST_CHANNEL_STOP", "player", "cast", 7620)
    pcall(W.fire, "LOOT_OPENED", 1)
    film(0.6)
    pcall(W.fire, "LOOT_CLOSED")
    film(1.8)
  end
  cast(2.4); catch(6291, "Raw Brilliant Smallfish", 1)
  cast(2.0); catch(6303, "Raw Slitherskin Mackerel", 1)
  cast(1.6); catch(6362, "Raw Rockscale Cod", 2)
  film(1.0)
  io.stdout:write(string.format("fishhud: %d pictures, hud at %s,%s\n", shot, tostring(x), tostring(y)))
end
