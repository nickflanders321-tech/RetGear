-- Waypath+ Arena: Your Reflection. One Mythic of your own character (their race, sex and class, drawn like a Raider), earned
-- by reaching the level cap. 5 mana 3/4, Taunt. Battlecry: Restore 2 Health to your hero. Deathrattle: Draw a card.
-- It is saved as a.reflection = { name, class, race, sex } and the card is made again from that each session; it is in no pack
-- (dun set), can't be traded or crafted (bound), and there is one per deck like every Mythic.
local _, RG = ...

RG.ARCADE_REFLECTION_LEVEL = 60
local KEY = "~Reflection"

-- Battle rules: { design, text } as in Battle.lua's MYTHIC; Battle.lua hands over its helpers once it has loaded
function RG.ARCADE_REFLECTION_RULES(dmg, heal, buff, draw)
  return {
    ["Your Reflection"] = { { "m", 5, 3, 4, "humanoid", { taunt = true }, { bc = { heal(2, "fface") }, dr = { draw(1) } } },
      "Taunt. Battlecry: Restore 2 Health to your hero. Deathrattle: Draw a card." },
  }
end

local function store() return RG.ArcadeUI and RG.ArcadeUI.store and RG.ArcadeUI.store() end

-- make the card from the saved character (once the card list is there)
local function make(a)
  local u = RG.ArcadeUI
  if not (u and u.CARDS and a and a.reflection) then return nil end
  if u.byKey[KEY] then return u.byKey[KEY] end
  local r = a.reflection
  local cname = (r.class or "Adventurer"):sub(1, 1) .. (r.class or "adventurer"):sub(2):lower()
  local ri = RG.ArcadeRaceInfo and RG.ArcadeRaceInfo(r.race)
  local c = { id = #u.CARDS + 1, kind = 4, key = KEY, name = "Your Reflection", tier = 7, ref = 0, class = r.class, race = r.race, sex = r.sex,
              bound = true, dun = "Reflection", reflection = true,
              text = "Mythic. " .. ((ri and ri.name) and (ri.name .. " ") or "") .. cname .. ", " .. (r.name or "you") .. ": every step counts.",
              icon = "Interface\\Icons\\ClassIcon_" .. cname }
  u.CARDS[#u.CARDS + 1] = c; u.byKey[KEY] = c
  RG.ArcadePoolsDirty = true
  return c
end
RG.ArcadeReflectionMake = make

local function check()
  local a = store(); if not a then return end
  if not a.reflection then
    local lvl = UnitLevel and UnitLevel("player") or 0
    if lvl < RG.ARCADE_REFLECTION_LEVEL then return end
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    a.reflection = { name = UnitName("player") or "you", class = class or "WARRIOR", race = race or "Human", sex = UnitSex and UnitSex("player") or 2 }
  end
  local c = make(a)
  if c and not a.reflectionGiven then
    a.reflectionGiven = true
    RG.ArcadeAddPull(c, 4)
    if RG.Print then RG.Print("Your Reflection: a Mythic of your own character, for reaching level " .. RG.ARCADE_REFLECTION_LEVEL .. ".") end
  end
end
RG.ArcadeReflectionCheck = check

RG.ArcadeTipHooks = RG.ArcadeTipHooks or {}
table.insert(RG.ArcadeTipHooks, function(cd)
  if not (cd and cd.reflection) then return false end
  GameTooltip:AddLine("Reach level " .. RG.ARCADE_REFLECTION_LEVEL .. " to earn it", 0.55, 0.8, 1, true)
  return true
end)

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LEVEL_UP" }) do pcall(ev.RegisterEvent, ev, e) end
local pending
ev:SetScript("OnEvent", function()
  if pending then return end
  pending = true
  local function go() pending = nil; pcall(check) end
  if C_Timer and C_Timer.After then C_Timer.After(6, go) else go() end
end)
