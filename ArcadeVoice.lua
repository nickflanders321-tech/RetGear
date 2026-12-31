-- Waypath+ cards: bosses that move and speak. A Legendary or Mythic creature roars (or swings, or casts: whatever its model
-- has) as its card turns over, and again when the mouse comes to its big card; those with a famous line say it, in a small
-- caption over the foot of the picture. /wp cards calm: they stand still, and the caption simply appears.
-- The lines are the ones the game's own bosses shout. Hand-made: edit here.
local _, RG = ...
RG.ARCADE_QUOTES = {
  -- dungeons
  ["Edwin VanCleef"] = "Lapdogs, all of you!", ["Mr. Smite"] = "You landlubbers are tougher than I thought! I'll have to improvise!", ["Archmage Arugal"] = "You, too, shall serve!",
  ["Herod"] = "Ah, I have been waiting for a real challenge!", ["Scarlet Commander Mograine"] = "Infidels! They must be purified!", ["High Inquisitor Whitemane"] = "Arise, my champion! Arise!",
  ["Arcanist Doan"] = "You will not defile these mysteries!", ["Houndmaster Loksey"] = "Release the hounds!", ["Interrogator Vishas"] = "Tell me... tell me everything!", ["Twilight Lord Kelris"] = "Who dares disturb my meditation?",
  ["Mekgineer Thermaplugg"] = "Usurpers! Gnomeregan is mine!", ["Grubbis"] = "We come from below! You can never stop us!", ["Electrocutioner 6000"] = "Electric justice!", ["Archaedas"] = "Awake, ye servants! Defend the discs!",
  ["Witch Doctor Zum'rah"] = "How dare you enter my sanctum!", ["Emperor Dagran Thaurissan"] = "Come to aid the Throne!", ["Grand Crusader Dathrohan"] = "Today you have unmade what took me years to create!", ["Balnazzar"] = "You fools think you can defeat me so easily?",
  ["Baron Rivendare"] = "Intruders! More pawns of the Argent Dawn, no doubt.", ["Magistrate Barthilas"] = "Intruders at the Service Gate! Lord Rivendare must be warned!", ["Narg the Taskmaster"] = "You no take candle!",
  -- Molten Core, Onyxia, Blackwing Lair
  ["Ragnaros"] = "By fire be purged!", ["Majordomo Executus"] = "None may challenge the sons of the living flame!", ["Onyxia"] = "How fortuitous. Usually, I must leave my lair in order to feed.",
  ["Razorgore the Untamed"] = "You'll pay for forcing me to do this!", ["Vaelastrasz the Corrupt"] = "Nefarius' corruption has taken hold... I cannot... control myself.", ["Broodlord Lashlayer"] = "None of your kind should be here! You've doomed only yourselves!",
  ["Lord Victor Nefarius"] = "Let the games begin!", ["Nefarian"] = "Burn! You wretches! Burn!",
  -- Zul'Gurub
  ["Hakkar"] = "Pride heralds the end of your world! Come, mortals!", ["Bloodlord Mandokir"] = "Ding!", ["Jin'do the Hexxer"] = "Welcome to da great show, friends! Step right up to die!", ["High Priestess Jeklik"] = "Lord Hir'eek, grant me wings of vengeance!",
  ["High Priest Venoxis"] = "Let the coils of hate unfurl!", ["High Priestess Mar'li"] = "Draw me to your web, mistress Shadra. Unleash your venom!", ["High Priest Thekal"] = "Shirvallah, fill me with your rage!", ["High Priestess Arlokk"] = "Bethekk, your priestess calls upon your might!",
  -- Ahn'Qiraj
  ["The Prophet Skeram"] = "Are you so eager to die? I would be happy to accommodate you.", ["Battleguard Sartura"] = "You will be judged for defiling these sacred grounds!", ["Emperor Vek'lor"] = "My brother, no!", ["Emperor Vek'nilash"] = "Vek'lor, I feel your pain!",
  ["C'Thun"] = "Your friends will abandon you.", ["Ossirian the Unscarred"] = "Sands of the desert, rise and block out the sun!", ["General Rajaxx"] = "The time of our retribution is at hand!",
  -- Naxxramas
  ["Anub'Rekhan"] = "There is no way out.", ["Grand Widow Faerlina"] = "Kneel before me, worm!", ["Noth the Plaguebringer"] = "Die, trespasser!", ["Heigan the Unclean"] = "The end is upon you.", ["Instructor Razuvious"] = "Show me what you've got!",
  ["Gothik the Harvester"] = "Foolishly you have sought your own demise.", ["Thane Korth'azz"] = "Come out and fight, ye wee ninny!", ["Lady Blaumeux"] = "The first kill goes to me! Anyone care to wager?", ["Sir Zeliek"] = "Turn away while you still can!",
  ["Highlord Mograine"] = "Enough prattling. Let them come!", ["Patchwerk"] = "Kel'Thuzad make Patchwerk his avatar of war!", ["Stalagg"] = "Stalagg crush you!", ["Feugen"] = "Feed you to master!", ["Thaddius"] = "You are too late... I... must... obey!",
  ["Kel'Thuzad"] = "Soldiers of the cold dark, obey the call of Kel'Thuzad!",
  -- the world's own
  ["Lord Kazzak"] = "All mortals will perish!", ["Azuregos"] = "This place is under my protection.", ["Ysondre"] = "The strands of life have been severed! The Dreamers must be avenged!", ["Lethon"] = "There can be no rest for the wicked!",
  ["Emeriss"] = "Hope is a disease of the soul!", ["Taerar"] = "Peace is but a fleeting dream! Let the nightmare reign!", ["Thrall"] = "For the Horde!", ["Lady Sylvanas Windrunner"] = "What are we if not slaves to this torment?",
}
local function U() return RG.ArcadeUI end
local function calm() local u = U(); local a = u and u.store and u.store(); return a and a.calm end
local function speaks(c) return c and c.kind == 2 and not c.mythic and (RG.ARCADE_QUOTES[c.name] or c.tier == 5 or c.tier == 7) end
RG.ArcadeSpeaks = speaks

local SHOW, FADE = 4.2, 0.35
local live = {}
local clock = CreateFrame("Frame"); clock:Hide()
clock:SetScript("OnUpdate", function(self, dt)
  local any
  for w, s in pairs(live) do
    s.t = s.t + dt
    if s.t >= SHOW or s.card ~= w.card or not w:IsVisible() then s.box:Hide(); live[w] = nil
    else any = true; s.box:SetAlpha(math.min(1, s.t / FADE, (SHOW - s.t) / FADE)) end
  end
  if not any then self:Hide() end
end)
local function caption(w, line)
  local u = U(); if not (u and u.fs and rawget(w, "top")) then return end
  local s = rawget(w, "voice")
  if not s then
    s = {}; rawset(w, "voice", s)
    local b = CreateFrame("Frame", nil, w.top); s.box = b
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(0.03, 0.025, 0.04, 0.8)
    for k, at in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }) do
      local e = b:CreateTexture(nil, "BORDER"); e:SetColorTexture(0.82, 0.62, 0.28, 0.9); e:SetHeight(1); e:SetPoint(at[1]); e:SetPoint(at[2]); b["edge" .. k] = e
    end
    b.text = u.fs(b, "body", 12); b.text:SetPoint("CENTER", 0, 0); b.text:SetJustifyH("CENTER"); b.text:SetTextColor(1, 0.93, 0.76)
  end
  local b, k = s.box, w.u or 1
  local wide = 224 * k
  u.setfont(b.text, "body", math.max(8, 12.5 * k)); b.text:SetWidth(wide - 14 * k); b.text:SetText("\"" .. line .. "\"")
  local h = b.text:GetStringHeight(); if type(h) ~= "number" then h = 0 end
  h = math.max(h, math.ceil((#line + 2) / 28) * 14 * k)   -- (a line just set can still give the height of the one before)
  local bonds = rawget(w, "bonds"); local over = bonds and bonds[1] and bonds[1].ring:IsShown()   -- (above its partners' frames)
  b:ClearAllPoints(); b:SetPoint("BOTTOM", w, "TOP", 0, (over and -166 or -202) * k); b:SetSize(wide, h + 9 * k)
  if b.SetFrameLevel and w.top.GetFrameLevel then b:SetFrameLevel((w.top:GetFrameLevel() or 1) + 2) end
  b:SetAlpha(0); b:Show()
  s.t, s.card = 0, w.card; live[w] = s; clock:Show()
end
-- a card speaks: its animation (unless something else is already moving it) and its line
function RG.ArcadeSpeak(w, still)
  local c = w and w.card
  if c and RG.ArcadeSceneLunge and (w.cw or 0) >= 130 then RG.ArcadeSceneLunge(w) end   -- (a Full art scene: its boss comes at you)
  if c and RG.ArcadeRoadLunge and (w.cw or 0) >= 130 and not c.road and RG.ArcadeRoadLunge(w) and not speaks(c) then return false end   -- (a painted boss too)
  if not speaks(c) or (w.cw or 0) < 130 then return false end
  if not still and not calm() and RG.ArcadeLiven then RG.ArcadeLiven(rawget(w, "model")) end
  local q = RG.ARCADE_QUOTES[c.name]
  if q then caption(w, q) end
  return true
end
RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, function(w, card, finish)
  local s = rawget(w, "voice"); if s and s.box and s.card ~= card then s.box:Hide(); live[w] = nil end
  if not (card and finish) or (w.cw or 0) < 190 or rawget(w, "voiceOn") or not w.HookScript then return end
  rawset(w, "voiceOn", true)
  pcall(w.HookScript, w, "OnEnter", function(self)
    if not self.card or not rawget(self, "known") then return end
    local now = GetTime and GetTime() or 0
    if self.card == rawget(self, "voiceCard") and now - (rawget(self, "voiceAt") or -99) < 6 then return end   -- (not at every twitch of the mouse)
    rawset(self, "voiceCard", self.card); rawset(self, "voiceAt", now)
    RG.ArcadeSpeak(self)
  end)
end)
RG.ArcadeLookHooks = RG.ArcadeLookHooks or {}; table.insert(RG.ArcadeLookHooks, RG.ArcadeCardHooks[#RG.ArcadeCardHooks])   -- (ArcadeRoad.lua)
RG.ArcadeRevealHooks = RG.ArcadeRevealHooks or {}
table.insert(RG.ArcadeRevealHooks, function(w, g) RG.ArcadeSpeak(w, RG.ArcadeRaidOf and RG.ArcadeRaidOf(g.card.name) and true) end)   -- (a raid's boss roars already: ArcadeRaidPacks.lua)
