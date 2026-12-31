"""How each boss stands on its card (look_art.py). What isn't said here follows the rules there: standing (animation 0), turned a little,
as large as fits, its light by its kind. anim 26: ready to fight; 17: mid-swing. w: how wide (1 = the card), x: its middle, y: its top,
yaw: how far it is turned, pitch: seen from above (+) or below (-), fx: the colour of its light, flip: facing the other way."""
TRIBE=dict(undead='violet',demon='green',dragonkin='fire',beast='gold',elemental='cyan',mech='gold',murloc='cyan',pirate='cyan',totem='green',humanoid='gold')
POSE={}
def put(names,**o):
    for n in names.split(';'): POSE.setdefault(n.strip(),{}).update(o)
# those who look best ready to fight
put("Overseer Wrex;Goraluk Anvilcrack;Blackmaw Behemoth;Blackmaw Thrall;Elder Shaman Bloodmane;Gortek the Apprentice;Sabella No-Eyes;Elder Tangleclaw;Dragonmaw Saboteur;Captain Dreadrise;Twilight Commander Zarmok;Twilight Outrider;War Handler Ashka;Thrall;Warchief Rend Blackhand;Christmas Warchief Rend Blackhand;Antu'sul;Chief Ukorz Sandscalp;Nekrum Gutchewer;Ruuzlu;Sandfury Executioner;Shadowpriest Sezz'ziz;Theka the Martyr;Witch Doctor Zum'rah;Jin'do the Hexxer;High Priest Thekal;High Priest Venoxis;Vol'jin;Renataki;Wushoolay;Hazza'rah;Jammal'an the Prophet;Bloodlord Mandokir;War Master Voone;King Magni Bronzebeard;Faldrim Anvilmar;Durgen Dirgehammer;Bruegal Ironknuckle;Eric \"The Swift\";Olaf;Hurley Blackbreath;Galgann Firehammer;Cairne Bloodhoof;Commander Springvale;Lady Sylvanas Windrunner;Marduk Blackpool;Lord Blackwood;Cho'Rush the Observer;Highlord Omokk;Ok'thor the Breaker;Broodlord Lashlayer;Lord Valthalak;Majordomo Executus;Lordaeron Captain;Bossman Toof;Kroog;Overlord Mugg;Slavecrusher Grox;Cannon Master Willey;Baron Silverlaine",anim=26)
put("Thrall;Warchief Rend Blackhand;Lady Sylvanas Windrunner",yaw=.25)
put("The Banshee Queen",yaw=.2,fx='violet'); put("Lady Sylvanas Windrunner",fx='violet')
# weapons that don't fit their hands
put("Lethtendris;Tinkerer Gizlock;Captain Greenskin;Gilnid;Sneed",hold=[])
# the great dragons: close, over both edges of the frame
put("Azuregos;Anachronos;Emeriss;Lethon;Ysondre;Taerar;Eranikus the Redeemed;Eranikus, Tyrant of the Dream;Shade of Taerar;Spirit of Azuregos;Sapphiron;Vaelastrasz the Corrupt;Nefarian;Onyxia;Lady Onyxia",w=1.4,y=.03,x=.55)
put("Azuregos",fx='cyan'); put("Emeriss;Lethon;Taerar;Shade of Taerar;Eranikus the Redeemed;Eranikus, Tyrant of the Dream;Ysondre",fx='green'); put("Emeriss",fx='pink'); put("Lethon",fx='violet'); put("Taerar;Shade of Taerar",fx='cyan')
put("Anachronos",fx='gold'); put("Spirit of Azuregos",fx='violet',flip=True); put("Sapphiron",fx='cyan'); put("Vaelastrasz the Corrupt;Nefarian",fx='fire'); put("Onyxia",fx='violet'); put("Lady Onyxia",fx='fire',flip=True,anim=17,at=.42)
put("Eranikus, Tyrant of the Dream",flip=True,fx='violet',anim=17,at=.42); put("Shade of Taerar",flip=True,fx='violet')
# the drakes, on the wing
put("Blazeroar;Ebonroc;Firemaw;Flamegor;Teremus the Devourer",yaw=.8,pitch=.2,w=1.75,x=.62,y=.04,fx='fire')
put("Ebonroc",fx='violet',flip=True,x=.38); put("Firemaw",yaw=.5,w=1.7); put("Flamegor",yaw=1.1,fx='gold',x=.6); put("Teremus the Devourer",flip=True,x=.38,fx='red'); put("Blazeroar",fx='cyan')
# wings that would make their owner small
put("Lord Kazzak",yaw=.1,w=1.75,y=.03,fx='green'); put("Balnazzar;Dreadlord Malganis;Varimathras;Lord Hel'nurath",w=1.5,x=.56,y=.03,fx='violet'); put("Balnazzar;Lord Hel'nurath",fx='fire'); put("Lord Hel'nurath",fx='green',flip=True,x=.44); put("Varimathras",flip=True,x=.44)
put("Kirtonos the Herald;Rockwing Gargoyle;Rockwing Screecher",w=1.9,y=.1,yaw=.2,fx='violet'); put("Rockwing Screecher",yaw=.6,anim=17,at=.42,fx='cyan'); put("Rockwing Gargoyle",fx='green')
put("High Marshal Whirlaxis;Spawn of Hakkar",w=1.5,y=.04,yaw=.25); put("High Marshal Whirlaxis",fx='cyan'); put("Spawn of Hakkar",fx='green')
put("Atiesh",w=1.7,y=.05,yaw=.2,fx='green'); put("Moam",w=1.5,yaw=.2,fx='pink',x=.55); put("Ravus and Darlissa",fx='pink',yaw=.2); put("General Drakkisath;Razorgore the Untamed",w=1.35,yaw=.3,fx='fire'); put("Razorgore the Untamed",flip=True,fx='red')
put("Deviate Faerie Dragon",anim=0,w=1.1,y=.04,fx='pink'); put("Ayamiss the Hunter;Princess Huhuran",w=1.25,y=.04); put("Ayamiss the Hunter",fx='fire'); put("Princess Huhuran",fx='green'); put("Nythus the Dreambound",w=1.3,fx='green',y=.04)
# those that lie low: seen a little from above
put("Rotgrip;Saltspine;Marsh Skulker",yaw=.75,pitch=.24,w=1.45,y=.2,x=.54,fx='green'); put("Saltspine",flip=True,x=.46,fx='cyan'); put("Marsh Skulker",yaw=.55)
put("Hedrum the Creeper;Mother Smolderweb;Witherfang;Tunnelweb Matriarch;Khalith the Dreadspinner;Maexxna",yaw=.3,pitch=.3,w=1.4,y=.09); put("Mother Smolderweb",flip=True,yaw=.55,fx='fire'); put("Hedrum the Creeper",fx='green'); put("Witherfang",fx='red'); put("Khalith the Dreadspinner",fx='violet'); put("Maexxna",fx='green')
put("Fankriss the Unyielding;Kurinnaxx",yaw=.6,pitch=.3,w=1.4,y=.13); put("Fankriss the Unyielding",flip=True,fx='red'); put("Electrocutioner 6000",w=1.35,pitch=.1,y=.12,fx='cyan'); put("Maws",yaw=1.1,w=1.5,y=.16,x=.55,fx='cyan'); put("Withermaw",w=1.35,y=.16,fx='green')
put("Anub'Rekhan;Buru the Gorger;Colossus of Ashi;Colossus of Regal;Colossus of Zora;Lord Kri;Princess Yauj;Vem",w=1.3,y=.09,yaw=.3); put("Colossus of Ashi",flip=True,fx='violet'); put("Lord Kri",flip=True,fx='fire'); put("Princess Yauj",flip=True,fx='violet'); put("Colossus of Zora",fx='cyan'); put("Vem;Buru the Gorger",fx='red'); put("Anub'Rekhan",fx='green')
# riders: from the side, so that the rider shows
put("Baron Rivendare;Death Knight Darkreaver;Highlord Mograine;Lady Blaumeux;Sir Zeliek;Thane Korth'azz;Spirit of Blaumeux;Spirit of Korth'azz;Spirit of Mograine;Spirit of Zeliek",yaw=.8,w=1.3,y=.03,x=.54)
put("Spirit of Blaumeux;Spirit of Korth'azz;Spirit of Mograine;Spirit of Zeliek",flip=True,x=.46,yaw=.6,fx='cyan'); put("Death Knight Darkreaver",flip=True,x=.46,fx='violet'); put("Highlord Mograine",fx='fire',anim=17,at=.42); put("Thane Korth'azz",fx='green',anim=17,at=.42); put("Sir Zeliek",fx='gold',anim=17,at=.42); put("Lady Blaumeux",fx='violet')
# eyes that look at you
put("Eye of C'Thun;The Master's Eye",yaw=0.,w=1.0,y=.08,fx='violet',amb=.6); put("The Master's Eye",yaw=-.25,fx='green',w=1.2,y=.03); put("C'Thun",yaw=0.,fx='violet',w=1.25,y=.06)
# see-through ones: brighter, arms out
put("Eldreth Apparition;Eldreth Phantasm;Eldreth Spectre;Revanchion;The Unforgiven",anim=17,at=.42,gain=1.7,amb=.7,w=1.15,y=.05); put("Eldreth Apparition",fx='green'); put("Eldreth Phantasm",fx='blue'); put("Eldreth Spectre",fx='pink'); put("Revanchion;The Unforgiven",fx='cyan'); put("Revanchion",flip=True)
put("Eldreth Spirit;Lady Falther'ess;Baroness Anastari;Kathris the Haunted",fx='cyan',gain=1.3); put("Lady Falther'ess",flip=True,fx='violet')
# their light
put("Lord Incendius;Fireguard Destroyer;Magmatus;Baron Geddon;Pyroguard Emberseer;Ragnaros;Garr;Golemagg the Incinerator;Bael'Gar;Magmus;Ambassador Flamelash;Gehennas;Lucifron;Sulfuron Harbinger;Prince Skaldrenox;Majordomo Executus;Magmadar;The Beast;Galgann Firehammer;Unbound Spirit;Cinder",fx='fire')
put("Shazzrah;Arcane Anomaly;Arcanic Enigma;Arygos;Rhonin;Shade of the Archmage;Hydromancer Velratha;Tidemistress Ca'zass;Lady Sarevess;Aku'mai;Lord Skwol;Lady Jaina Proudmoore;Hydrospawn;Chillhowl;Primeval Elemental;Lokholar the Ice Lord;Gahz'rilla;Gahz'ranka;Prince Thunderaan;Kel'Thuzad;Bolt;Min'loth the Serpent",fx='cyan')
put("Unstable Sentinel;Fragmented Sentry;Mana Devourer;Amethrax;Medivh;Atrexis the Grave Knight;Sylvestris Dusksong;Twilight Outrider;Twilight Commander Zarmok",fx='pink')
put("Noxxion;Viscous Fallout;Viscidus;Grobbulus;Gluth;Loatheb;Heigan the Unclean;Noth the Plaguebringer;Malfurion Stormrage;The Wild King;Tendris Warpwood;Ironbark Protector;Arch Druid Fandral Staghelm;Fandral Staghelm;Merithra of the Dream;Ancient of Decay;Fel Ancient;Celebras the Cursed;Dream Fog;Ivus the Forest Lord;Verdan the Everliving;Lord Cobrahn;Lord Pythas;High Priest Venoxis;High Priestess Mar'li;Bandalar;Thicket Lurker;Titanosaur;Venomridge;Vitrix;Baron Kazum;Alzzin the Wildshaper;Twilight Corrupter;Mopes;Pimgib",fx='green')
put("Tyrande;Tyrande Whisperwind;Moontouched Wanderer;Elder Minderel;Anara Chillwind;Del'lynar Songwood;Time-Lost Battalion;Tracker Stillwind;Council of Thorns;Sonya Darkhallow;Nessy",fx='moon')
put("Emperor Vek'lor;The Prophet Skeram;Lord Vyletongue;Jin'do the Hexxer;High Priestess Jeklik;High Priestess Arlokk;General Rajaxx;Lieutenant General Nokhor;Qiraji Lieutenant General;Umbra;Lord Victor Nefarius",fx='violet')
put("Emperor Vek'nilash;Hakkar;Bloodlord Mandokir;Zevrim Thornhoof;Houndmaster Loksey;Interrogator Vishas;Herod;Katerina the Cleaner;The Questioner;Ouro;Taragaman the Hungerer",fx='red')
# look-alikes: the second one turned, lit or posed another way
put("Tyrande",flip=True,fx='cyan',yaw=.2); put("Fandral Staghelm",flip=True); put("Magmus",flip=True); put("Bael'Gar",yaw=.55,fx='gold'); put("Fireguard Destroyer",flip=True,fx='gold'); put("Lord Incendius",yaw=.15); put("Magmatus",anim=17,at=.42); put("Pyroguard Emberseer",flip=True,anim=17,at=.42)
put("Petrified Guardian",flip=True,fx='gold'); put("Petrified Treant",yaw=.65,fx='moon'); put("Warbringer Construct",flip=True); put("Ancient Stone Keeper",fx='gold'); put("Relic Guardian",flip=True,fx='green'); put("Ancient of Decay",flip=True); put("Solakar Flamewreath",flip=True,fx='gold'); put("Overlord Wyrmthalak",fx='red',yaw=.2)
put("Magistrate Barthilas",fx='green',yaw=.15); put("Bjork",flip=True); put("Feugen",fx='cyan'); put("Stalagg",flip=True,fx='red'); put("Sever",flip=True); put("Ramstein the Gorger",yaw=.15,fx='red'); put("Patchwerk",yaw=.5,fx='green'); put("The Baron",yaw=.6)
put("Odo the Blindwatcher",flip=True,fx='cyan'); put("Razorclaw the Butcher",fx='red',yaw=.15); put("Wolf Master Nandos",yaw=.55); put("Christmas Warchief Rend Blackhand",flip=True,fx='green'); put("Captain Kromcrush",flip=True); put("Rath'mael",fx='cyan'); put("Vectus",flip=True,fx='green')
put("Ras Frostwhisper",fx='cyan'); put("Balzaphon",flip=True,fx='cyan'); put("Gahz'ranka",flip=True,x=.46); put("Aku'mai;Gahz'rilla;Lord Skwol;Gahz'ranka",w=1.4,yaw=.2,y=.05); put("Tor'Rel",flip=True,fx='green'); put("Vitrix",flip=True); put("Sandfury Executioner",fx='red'); put("Ruuzlu",flip=True); put("Theka the Martyr",flip=True)
put("The Beast",flip=True); put("Magmadar;The Beast;Chromaggus;Omen;Immol'thar",w=1.25,y=.06); put("Omen",fx='violet'); put("Chromaggus",fx='pink'); put("Scholomance Necromancer",flip=True,fx='green'); put("Emissary Roman'khan",fx='gold'); put("Skum",flip=True,fx='green')
# the scenes' heroes keep to the middle here
put("Humar the Pridelord",w=1.2,y=.06,fx='gold'); put("Nessy",w=.95,x=.56,y=.03,pitch=.0); put("Mekgineer Thermaplugg",anim=17,at=.42,fx='fire')
# a world boss you saw fall (Field Guide): the other way round, and closer
for w,src in (("Azuregos",0),("Ysondre",0),("Lethon",0),("Emeriss",0),("Taerar",0),("Lord Kazzak",0),("Twilight Corrupter",0),("Prince Skaldrenox",0),("High Marshal Whirlaxis",0),("Baron Kazum",0),("Lord Skwol",0)):
    p=POSE.get(w,{}); q=dict(flip=True)
    if p.get('w'): q['w']=round(p['w']*1.12,2)
    if p.get('x'): q['x']=round(1-p['x'],2)
    q['yaw']=round(p.get('yaw',.35)+.2,2); POSE['Witness: '+w]=q
# after a look at the first ones
put("Azuregos;Anachronos;Emeriss;Lethon;Ysondre;Taerar;Eranikus the Redeemed;Sapphiron;Vaelastrasz the Corrupt;Nefarian;Onyxia;Witness: Azuregos;Witness: Ysondre;Witness: Lethon;Witness: Emeriss;Witness: Taerar",w=1.3); put("Azuregos;Anachronos;Emeriss;Lethon;Ysondre;Taerar;Eranikus the Redeemed;Sapphiron;Vaelastrasz the Corrupt;Nefarian;Onyxia",x=.67)
put("Eranikus, Tyrant of the Dream;Shade of Taerar;Spirit of Azuregos;Lady Onyxia;Witness: Azuregos;Witness: Ysondre;Witness: Lethon;Witness: Emeriss;Witness: Taerar",x=.33,w=1.35)
put("Blazeroar;Firemaw;Flamegor",x=.78,w=1.4); put("Ebonroc;Teremus the Devourer",x=.22,w=1.4)
put("Eye of C'Thun",yaw=-.38); put("The Master's Eye",yaw=-.5)
put("Eldreth Apparition;Eldreth Phantasm;Eldreth Spectre;Revanchion;The Unforgiven",anim=0,w=None,y=.05,dark=.4,gain=2.0); put("Eldreth Spirit;Lady Falther'ess;Baroness Anastari;Kathris the Haunted;The Abandoned",dark=.6)
put("Ayamiss the Hunter;Princess Huhuran",y=-.24,w=1.15); put("Blazeroar;Flamegor",yaw=.45,x=.72); put("Blazeroar",flip=True,x=.28); put("Flamegor",yaw=.3); put("Highlord Mograine;Thane Korth'azz;Sir Zeliek",anim=0,at=.3)
put("Maws",yaw=.4,w=1.35,x=.52,y=.14); put("King Magni Bronzebeard;Cairne Bloodhoof",anim=0); put("Emperor Vek'nilash;Grand Widow Faerlina",x=.36)
put("Eldreth Apparition;Eldreth Phantasm;Eldreth Spectre;Revanchion;The Unforgiven",w=.92,y=.07); put("Deviate Faerie Dragon",anim=17,at=.42,w=1.8,y=.12); put("Mana Devourer",w=1.15,x=.58)
put("Lord Serpentis;Bloodmage Thalnos;Taragaman the Hungerer;High Inquisitor Whitemane;Archbishop Benedictus",x=.42); put("Shadetooth;Thicket Lurker;Bolt;Cinder;Titanosaur;Ohgan",x=.58); put("Tor'Rel;Vitrix",x=.42)
put("Witness: Azuregos;Witness: Ysondre;Witness: Lethon;Witness: Emeriss;Witness: Taerar",x=.36)
put("Humar the Pridelord",w=1.05,x=.6); put("Witness: High Marshal Whirlaxis",w=1.5,x=.5,yaw=.4); put("Elder Minderel",w=1.05,x=.57); put("Nythus the Dreambound",x=.62,w=1.2); put("Venomridge",w=1.2,y=-.12); put("Bandalar",fx_=0.); put("Warchief Rend Blackhand;Christmas Warchief Rend Blackhand",w=1.3)
put("Maws",x=.68); put("Deviate Faerie Dragon",y=.0); put("Eldreth Apparition;Eldreth Phantasm;Eldreth Spectre;Revanchion;The Unforgiven",y=.17,w=.86)
