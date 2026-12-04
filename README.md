# Waypath+

<img src="tools/art/logo.png" width="160" alt="Waypath+ logo">

An all-in-one leveling companion for World of Warcraft: Forever, for **every class and both factions (Horde and Alliance)**: your route with an arrow, a quest tracker, travel tips, gear upgrades, a 2nd spec, professions, fishing and gold.

> **Ready for the WoW Forever launch.** Works on English game clients (enUS/enGB). Found a bug? Type `/wp report` and post it on the [issue tracker](https://github.com/nickflanders321-tech/RetGear/issues).

**What's covered:**
- **Questing, for every race, class and faction:** Horde (Orc, Troll, Tauren, Undead, Skyborne) and Alliance (Human, Dwarf, Night Elf, Gnome, Skyborne) each get their own starting zones (Horde: Valley of Trials and Durotar; Camp Narache and Mulgore; Deathknell, Brill and Silverpine; Zephras Isle; Alliance: Northshire Valley and Elwynn Forest, Coldridge Valley and Dun Morogh, Shadowglen and Teldrassil, Zephras Isle), then your faction's route to 60 with travel tips from your home city. Alliance routes are in beta. Starting-zone steps are built from WoW Forever's quest data, stop by stop, and tick themselves off. Every class sees its own class quests (including Forever's new ones, like the Forsaken paladin chain, Orc mages and Troll warlocks) on the tracker, and each dungeon lists the quests that race and class can take.
- **Gear, for every class:** each class has its own stat weights and gear guide (Arms Warrior, Beast Mastery Hunter, Combat Rogue, Shadow Priest, Enhancement Shaman, Frost Mage, Affliction Warlock, Feral Druid, Retribution Paladin), limited to the armor and weapons it can use. Tooltips, upgrade pop-ups, bag arrows, quest reward picks and each dungeon's "drops for you" all use it.
- **2nd spec, for every class and spec:** pick any spec as your 2nd and get its gear list, tooltip scores and a one-click gear swap.
- **Professions, all twelve:** Mining, Herbalism, Skinning, Blacksmithing, Engineering, Alchemy, Leatherworking, Tailoring, Enchanting, Cooking, Fishing and First Aid each have a 1-300 plan (WoW Forever's beta routes, Classic routes where Forever's aren't out yet), the closest trainer for your race and every rank's trainer after that, and their camp objects. Herbs get the same "node nearby" alerts as ore, and both use WoW Forever's spawn data for where to gather.

## Install
Install from CurseForge (pick WoW Forever), or copy the `Waypath` folder into `World of Warcraft\_forever_\Interface\AddOns\`, then restart the game. Type `/wp` (or `/waypath`) or click the minimap button.

## First launch
A three-page **setup wizard** asks for your two main professions (Cooking, Fishing and First Aid are guided for everyone), your main spec and a 2nd spec to collect gear for, and which automation and extras to turn on. Run it again with `/wp setup` or from Settings.

## On your screen
- **Tracker** (right side): the menu at its top picks what it follows: the **Ordered guide** (the fastest route to 60, zone by zone: it plans each zone as one trip, leaves a quest well above your level or an elite one for later, and leaves out quests that cost more time than they give), **Zone quests** (every quest of one zone's route: the zone you're in, or one you pick until you log out) or **My quest log** (only the quests you have), your **Professions**, **Dungeon Quest Prep** (every quest for a dungeon you pick, with the quests that lead to them, collected before you run it, and the key it asks for: the quests that give it, like Scholomance's Skeleton Key, or where it drops), or the **Gear Guide** (the best upgrade you can get now for each slot, weapons first and then head to toe; its card shows the item, with its cost and where it comes from when you point at its icon, and Skip moves on to the next slot until you level up, change that slot or a better piece turns up; your slots in a row of labelled boxes under it. The **Going for:** line under its header picks what it works toward: Upgrades now, your Pre-raid best in slot, any of your class's tier sets or one of your own goal sets, each with how many of its pieces you have; it then lists that set's pieces you don't wear yet, slot by slot, and leaves the slots the set doesn't cover alone). Under it, the **current step**: what to do, the quest, how far and its progress, the mob, item or quest giver to look for (a 3D model or icon), how often its items drop, why it's next, what comes after, and a **Skip** button. Then the guide and zone quests list the zone's steps, nearest first, each with everything to hand in, pick up and do at that stop; my quest log shows your quests grouped by zone (the zone you're in first), one line each with their level (in the game's colors), progress and distance, and new quests nearby. The ordered guide never sends you into a dungeon: a **Recommended dungeons** section lists the ones for your level that still have quests for you, a click on one switches to Dungeon Quest Prep for it (with a line back to the guide), and right-click skips one you're not running. Quests you can only finish inside a dungeon stay out of the guide and zone quests. Click a quest to open it in your quest log, double-click it to turn the arrow to it on or off, right-click to show it on the map, and click a section header to fold it. Drag it anywhere (or lock it in Settings), Ctrl + mouse wheel over it to resize, Shift + mouse wheel to make it wider or narrower; right-click the minimap button to hide it. With two or more quests ready, a **Turn-in run** line sends the arrow to each turn-in in turn, nearest first.
- **On the way**: near a trainer for a profession you picked at setup (and with the money), the tracker says to learn it and to buy the tool it needs; an upgrade in your bags is one line you click to put on; a quest step names the reward to pick.
- **Tooltips**: an upgrade score for your spec on every item (and whether it's an upgrade), **Best in slot** on your spec's best-in-slot pieces, a score for your **2nd spec** (Holy, Protection, Restoration, any spec you pick), and a gold coin line when an item sells for more on the AH than at a vendor.
- **Current step**: click it for the arrow; right-click or **Skip** moves on from a step you don't want to do, and `/wp undo` brings back the last skip. In zone quests and dungeon quests the line under the header (**Selected Zone** / **Selected Dungeon**) is a dropdown to pick another. The dungeon one groups the dungeons by where you stand with them: **Quests to collect** (how many are in your log, how many have something to do right now, and the key you're missing; the ones with something to do come first), **Ready to run (missing key)**, **Ready to run**, then **Above your level**, **Below your level, quests left** and **Done**, which stay folded to one line until you click it. The book button opens the matching part of the main window (Journey, Professions or Dungeon quests). When a quest's items drop from mobs, the current step lists each mob on its own line with your kills, your drops and its drop rate (the first five; point at the card for the rest), and about how many kills are left. Where no drop rate is known yet, the rate is worked out from your own kills. Hover a quest, an objective or a route step on the tracker to see its items' drop rates too.
- **Fishing panel** (tracker): while you hold a fishing pole, your skill and catches per point, whether fish get away in this zone, your lure timer, fish per hour this session, and raw fish to cook.
- **Immersive fishing**: cast Fishing and the interface fades away, leaving a Cast button and a small display with your skill, a cast timer, your catches and whispers. Move, press Esc or Enter, or stop casting to bring it back (`/wp fishmode` turns it off).
- **Bag icons**: a green arrow on items that are upgrades for you, your 2nd spec's icon on pieces for your 2nd set.
- **Pop-ups**: Equip button for upgrades, level-up banner, "keep for the AH" and "Buy back" warnings at vendors.
- **Ore alerts**: a heads-up when you walk near a spot where a vein you can mine (and that still gives skill) spawns, with direction and distance.
- **Cards:** a tab with a collectible card game built from the world: items, NPCs and places drop into packs (earned by playing, two free a day in launch week), every card has its own art, and Waypath Arena lets you duel the computer with the cards you own. `/wp cards` opens your collection, `/wp arena` the duel.
- **Flight paths**: a tab listing every flight master for your faction (learned or not, nearest first); click one and the arrow guides you there.
- **Misc**: a tab for quest lines off the route that are worth knowing about, each with what it gives and its quests in order; pick a quest and point the arrow at it. The first is the **Sleeping Bag**: six quests for a bag that gives 3% more XP for 2 hours once you've slept in it for 3 minutes (1 minute, if you sleep again before the 2 hours run out). The guides leave these quests out.
- **Travel tips**: when the guide sends you to another zone, the quickest way there with your hearthstone, known flight paths, zeppelins and boats.
- **Arrow size**: mouse wheel over the arrow, `/wp arrowsize 150` (50 to 300), or the Arrow size row in Settings.
- **More clickable options**: Shift + right-click any quest, the Now line or a new quest on the tracker for a small menu (arrow to it or its hand-in, open it in your log, skip it for ten minutes, or stop suggesting it; `/wp unhide` brings hidden quests back). Shift-click the arrow to move on to the next stop.
- **The arrow follows the map, too**: pick a quest on the world map or in your quest log and the arrow goes to it; Ctrl-click the minimap to send it to that spot; Ctrl-click a Questie icon (on the world map or the minimap) and it guides you there, the same way TomTom would. Turn it off in Settings ("Let map clicks drive the arrow").
- **Arrow and map pins**: the arrow follows your next route step on its own (it never overrides a pin you placed). Double-click the arrow, or right-click it, to turn it off; the arrow switch in the tracker's header turns it on or off for good. Right-click any step, or click a quest giver, dungeon or trainer, to pin it. 74 route steps, 45 quest givers, 56 dungeon entrances and the Fishing/Cooking trainers have WoW Forever coordinates from QuestieDB. `/wp way 45 60` pins any spot.

## Done for you
- Quests are **accepted and turned in automatically** (hold **Shift** to pause). The best reward is picked: your upgrade, or the best vendor value. When an upgrade for you and one for your 2nd spec compete, you choose.
- **Route steps tick themselves** from your quest log, flight paths, hearthstone, professions and spells.
- **Bags sorted** with one click: the Sort button on your bags and bank.
- **Junk is sold and gear repaired** at vendors, but anything worth more on the AH is kept.
- **AH prices** are checked every time you open the Auction House (Auctionator and TSM prices are used too). Waypath+ players also pass prices to each other on a hidden channel: every 15 minutes your add-on asks for the ones it's missing, and whoever scanned the Auction House in the last six hours answers. A shared price says "shared" on the tooltip and never replaces a newer scan of your own. Settings > Bags & Auction House > Share prices turns it off; `/wp shared` says how it's going.
- **Dual-spec gear swap**: switch to your 2nd spec and Waypath+ offers to put on its set; switch back and it re-equips your main gear (also a Swap row on the 2nd Spec tab).
- **In a party**: reminders for un-blessed party members and a missing Aura, center-screen alerts when someone needs Purify/Cleanse or is about to die, and a report after every dungeon run.

## The window (`/wp`)
Styled like the classic WoW interface: the stone-and-gold dialog frame, Character-window tabs along the bottom, tooltip-bordered rows and the purple XP bar (blue while rested). A- / A+ change the text size.

| Tab | What's in it |
|---|---|
| **Route** | Your faction's path from your starting zone to 60 in four foldable sections: **Now** (your zones and dungeons, with only the steps left to do), **Coming up** (next 5 levels), **Later** and **Done**. Dungeon quests to collect, flight paths, travel, paladin milestones, buy-and-mail quests, camping/fishing steps, and your leveling pace **My quest log** (the chip at the top) is the quest plan: the best order for the quests in your log, stop by stop, on a map |
| **Dungeon quests** (Journey) | The dungeon you're preparing for: each of its quests with the chain of quests that comes first, numbered, and what state each is in (pick up, in your log, later, after the run). Click a quest to skip it and the rest of its chain, or bring it back. A dungeon's own quests are picked up and kept; their objectives wait for the run, unless they have nothing to do with its mobs The **Keys** chip lists the keys dungeons need, which you have and the way to each |
| **Raids** (Journey) | A card a raid, saying how many upgrades it has for you and where its attunement stands. A raid's page: **Bosses** (boss by boss, every piece it drops for your class with its gain over what you wear, a tick on the bosses you killed this week), **Best for each slot** (the raid's best piece for each of your slots; a slot opens to every route to it, raid or not) and, for Onyxia's Lair, **Attunement** (the Drakefire Amulet's chain, in the fewest trips). Over the cards, Best for each slot looks at every raid at once. **Add to a goal set** puts any piece in one of your goal sets, in the slot it fills, or in Pre-raid as your pick |
| **Gear guide** | Every upgrade you can get and wear now, slot by slot (weapons first, then head to toe), for your class and spec: quest rewards (Horde and Alliance), dungeon boss drops, vendors, crafts, your bags and bank and the Auction House. Slots with nothing better are left out, and so is a slot where you wear its best in slot; your own pick for a slot (Best in Slot) comes first in it |
| **Best in Slot** | **Pre-raid**: Waypath+'s pick for every slot, laid out like the character window (the weapons under it, how far along you are in the middle): your main spec's set from the WoW Forever simulator where it has one (pick another of your specs at the top), else the best your class's gear lists have from level 50 to 60 outside raids. Click a slot for where its piece comes from; **Change item** puts any item there (pick from the list, search by name or item ID, or Shift-click it in your bags), marked YOUR PICK, and **Reset** puts Waypath+'s back. Your pick is that slot's best in slot everywhere: the Gear Guide works toward it, and once you wear it, suggests nothing more for that slot. **Your own goal sets** (for the raids): name one, then fill the slots you want; an empty slot stays empty. **Go for it** sends the tracker after the set |
| **Tier Sets** (from level 58) | A tab a tier, each set laid out like Best in Slot's character sheet: its pieces where the character window has their slots (slots the set doesn't cover are left out), and in the middle the set itself: how many pieces you have, where it comes from, **Tier 0.5**'s quest chain (how far along its 29 quests you are and the next one) and the set bonuses. Click a piece for where it drops (or its token, who takes it and what else to bring), with the arrow and its dungeon's page; Where to go lists what you still need by raid and dungeon. **Go for** sends the tracker after the set |
| **What I Wear** | What you wear, laid out like the character window (the weapons under it): each slot says where it stands, at its best (a tick), an upgrade you can get now (+gain) or better in a few levels (+gain at that level). In the middle: your gear score, how many slots are at their best, and hit % vs cap. Under it, the dungeons with the most upgrades for you. Click a slot for its next upgrade and the best piece from each kind of source (bags, quests, dungeons, crafts, the Auction House, vendors, reputation), with **Equip now** for one in your bags; click a dungeon for its upgrades and the quests to bring. Your weapon setup and stat weights are along the top, with **Sim me**: your gear, talents, race and professions as text for the WoW Forever simulator's Import > Addon box, for your real DPS |
| **Group** | Solo vs grouped XP/hr, your paladin duties (who needs a Blessing, Aura), shared quests with a Share click, LFG posts for the right dungeon or group quest, and dungeon run reports |
| **2nd Spec** | Pick any spec of your class (all 28: tanks, healers and damage). **Spec**: the stats it wants. **Gear to collect**: your best piece per slot for it (worn, bags, bank), and what to hunt for from level 30, by dungeon. Dual spec unlocks at 40; your 2nd set is never sold |
| **Professions** → *Professions* | The professions you're levelling, one open at a time: **what to do, in order** (learn the recipe, buy the materials at the Auction House or a vendor, make them, train the next rank: the same list the tracker follows, a click points the arrow), the step you're on with a table of each material (bags, bank, other characters, what you need, what to buy and what it costs), what the step costs and sells back, **why that recipe** (the others you could make, side by side), and the route and shopping list to 300 folded under it. With Auction House prices, the route is **the cheapest way to 300 from every recipe you could make**: materials at the cheapest place to buy them, the recipe's cost (trainer, vendor, or the Auction House for one that drops), less what the crafts sell back for. Finished (300) and unlearned professions are folded at the bottom. The panel says how old your prices are, what's left to spend and your next rank |
| **Professions** → *Professions* → Fishing and Cooking | Open Fishing for its step and where to fish for your skill (the route to 300), whether every fish bites in your zone, the nearest pool, goals (Nat Pagle's fish, the Stranglethorn Fishing Extravaganza), milestones, what you can catch here, poles, lures and gear, **everything fishing can bring up** (every fish, chest, clam and pool: chance per catch, which zones and pools, the skill it starts at, what containers hold, click a pool to pin it), and your trips and catch history. Open Cooking for the raw fish in your bags that still level it and fish to catch and cook (recipes, day/night and seasonal fish). Each part folds |
| **Professions** → *Camping* | Camp Benefits timer, which object to place (Sharpening Wheel vs Fish Bowl from your stats), campfires and camp objects, and the camping and cooking steps along your route |
| **Professions** → *Bank alt* | Quests you can skip farming for: what to buy and mail, with a shopping list for your bank alt |
| **Settings** | Every helper in eight categories down the left (Look, Tracker, Quests & travel, Reminders, Gear, Professions & fishing, Bags & Auction House, This character): switches, choices, accent swatches, size sliders and what the tracker follows, each with a line on what it does, and a search box. Professions & fishing has every fishing switch: one-key fishing, the fishing outfit, the HUD's layout, immersive fishing and the bobber alerts |

## Characters: profiles and bank alts
Every character has its **own profile**: its own settings, route progress, quests, flight paths, professions plan, stat weights and 2nd spec set. Auction House prices, price alerts and window positions are shared by the whole account. The first time a new character logs in with Waypath+, it asks: **New profile** (the full leveling guide, starting fresh with the setup wizard) or **Bank alt**. Settings → *This character* switches between the two, makes a character your main, or starts a character over with a brand new profile (`/wp char profile`, `/wp char alt`, `/wp char reset`).

## Bank alt
No bank alt yet? Make a new Undead on the same realm, log in and pick **Bank alt**: a secret guide on the tracker walks it to the Undercity Auction House, bank and mailbox with the arrow (`/wp bankalt` shows it on your main too).

Your **main** is the character your bank alts buy for (the first character with a profile, or whichever you pick with `/wp main`). A bank alt's tracker shows the shopping list, clicking an item searches the AH, and a button at the mailbox attaches everything and addresses it to your main. `/wp main` changes which character is your main.

## Key bindings
Esc > Options > Keybindings > AddOns > Waypath+: open the guide, pin your nearest objective, arrow on/off, show/hide the tracker, undo a tick, sort bags. Minimap button: click opens the guide, right-click hides the tracker, Shift-click toggles the arrow, Ctrl-click opens Settings.

## Commands
| Command | What it does |
|---|---|
| `/wp` | Open or close the window |
| `/wp group` · `/wp lfg Scarlet Monastery` | Group tab · post an LFG message |
| `/wp spec` · `/wp heal` (the 2nd spec page, with its gear) · `/wp fish` · `/wp cook` (Professions with Fishing or Cooking open) · `/wp camp` · `/wp mail` · `/wp settings` | Open that page |
| `/wp fp` · `/wp fp list` | Arrow to the nearest flight path you have not learned · open the Flight paths tab |
| `/wp auto` | Auto accept / turn in on or off |
| `/wp next` | Point the arrow at your current objective; press again to skip to the next stop |
| `/wp unhide` | Suggest the new quests you chose "Don't suggest" for again |
| `/wp plan` · `/wp plan chat` | Open the Route on My quest log (the quest plan) · print the planned stops in chat |
| `/wp near` · `/wp near go` | What is worth doing close by (rated) · arrow to the first |
| `/wp why` | Why the guide chose this objective, and what it needs (ticked live) |
| `/wp goto 45 60 Name` · `goto pin` · `goto list` · `goto done` · `goto clear` | Your own goals, followed one at a time (works in zones with no quest data) |
| `/wp minimal` | Tracker with only the Now line (again to bring everything back) |
| `/wp share` | Share your current objective with your party (and see theirs) |
| `/wp log` · `log copy` · `log clear` | Play-test log: arrivals, skipped stops, pins you set yourself |
| `/wp route guide` · `zone` · `log` | What the tracker follows: the ordered guide, one zone's quests (it never sends you to another zone), or only your quest log. `/wp route smart` or `guided`: the guide with the smart zone order on or off |
| `/wp undo` | Bring back the last thing you skipped: a stop of the current step, or a route step you ticked off (the tracker also shows an Undo line for 10 minutes) |
| `/wp way 45 60` | Pin a spot in your zone and follow the arrow |
| `/wpmap` · `/wpmap off` · `quests` | Clickable quest markers on the world map (Ctrl+click the map to point the arrow anywhere); turn markers or quest-log clicks on and off |
| `/wp duel` · `/wp duel party` | Open the Arena lobby · list your party and send card-game duel invites |
| `/wp pace` | Time at this level, last level and your average |
| `/wp talents` · `/wp talents check` | Open the game's talent screen · show how unspent talent points are read on this client (for bug reports) |
| `/wp sort` · `/wp sort bank` | Sort your bags or bank (also the Sort button on your bags) |
| `/wp session` | XP, quests, ore and gold this session |
| `/wp profit` | Bag items to sell on the AH; `/wp profit min 25` sets the threshold in silver; `/wp profit ignore [item]` stops flagging an item |
| `/wp track [item]` · `/wp untrack [item]` | Watch an item's AH price |
| `/wp alert [item] 25` | Tell me when it's listed for 25 gold or less |
| `/wp scan` · `/wp autoscan` | Re-check prices at the AH · turn the automatic scan on or off |
| `/wp weight STR 2.5` · `/wp hitcap 9` · `/wp talenthit 3` · `/wp reset` | Tune your upgrade score |
| `/wp turnin` | Start or stop a turn-in run (the arrow chains through your ready quests) |
| `/wp greys` | Abandon unfinished grey quests (asks first) |
| `/wp news` | What changed in the update you're running |
| `/wp where <item>` | Where an item on your gear lists drops, or which quest gives it |
| `/wp gear 2` · `/wp gear 1` | Equip your 2nd spec's set / put your main gear back on |
| `/wp spec holy` (any spec name) | Make that spec your 2nd spec |
| `/wp errors` · `/wp errors clear` | Waypath+'s caught errors, in a window you can copy from · clear them |
| `/wp setup` | Run the setup wizard again |
| `/wp tracker` · `/wp tooltip` | Show or hide the tracker / tooltip line / welcome screen |
| `/wp main` | Make this character your main (the one bank alts buy for) |
| `/wp char profile` · `/wp char alt` · `/wp char reset` | Give this character its own profile, make it a bank alt, or start it over with a brand new profile |
| `/wp learn` · `/wp learn off` · `/wp learn on` · `/wp learn share` | Your play log: what it holds · stop or restart it · what's being passed on |

## Learning from players
Waypath+ keeps a short log of how each character levels: which quests you take, finish and hand in, in what order, at what level and roughly where, and the playing time between them. It never holds your character's name, chat, gold or anything else. Copies of Waypath+ pass these logs to each other in the background (an add-on channel you don't see; nothing shows in chat), so they reach the maintainers, who use them to make the route faster for everyone. Turn it off with the option "Help improve the guide", or `/wp learn off` to stop the log too.

## Keeping it current
Twice a week (Monday and Thursday mornings), an automatic update checks the newest WoW Forever guides and refreshes the quest route, gear guide, gold tips, 2nd spec builds and gear, bank-alt quests and camping/fishing data. It also rebuilds the map waypoints, quest objectives and the gear guide from the latest WoW Forever data, so changes Blizzard makes show up even before guides catch up. Each release is listed in `CHANGELOG.md`.

Gear guide items are scored from the cMaNGOS classic item database and checked against WoW Forever's item data (`tools/gear`). Waypoints, quest objectives, starting-zone steps and dungeon quests come from [QuestieDB](https://github.com/Questie/QuestieDB)'s merged WoW Forever data (`tools/qdb`); `tools/waypoints`, `tools/objectives` and `tools/routes` rebuild them. Data sources include Icy Veins, Wowhead, Warcraft Tavern, Mobalytics, wow-professions.com and Warcraft Wiki. Several dungeon drops are Classic-era until Forever's loot tables are confirmed.

## Reporting bugs
Waypath+ catches its own errors instead of interrupting you. Type `/wp errors` to see them in a window you can copy from, and post them with your race, class and level on the [issue tracker](https://github.com/nickflanders321-tech/RetGear/issues).

## Language
Quest, zone, profession and spell names are matched in English, so Waypath+ is made for English game clients (enUS/enGB). On other clients it says so once at login; route steps, quests and professions may not be recognized there.

## License and credits
Waypath+ is free software under the GNU General Public License v3 (see `LICENSE`).
- Quest, objective and spawn data: [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3.0), WoW Forever data merged by the Questie team.
- Quest tags and notes (elite, escort, timed, and "the sacks are objects you click") and hand-checked quest fixes (who can take a quest, what comes first, givers, turn-ins, objectives, quests not in the game): [Polestar forever-db](https://github.com/fitzforge/polestar/tree/main/forever-db) by the Polestar authors, its mechanic, step and corrections layers (CC BY 4.0). Its fixes cite their own sources, among them EG Link live client data by [Efficient Games](https://efficient.games) (CC BY 4.0).
- Where quests' events and places are done when no quest data says (fill the gourd at the waterfall, light the bonfires): [Polestar](https://github.com/fitzforge/polestar)'s guides by the Polestar authors (GPL-3.0).
- Item stats: [LibItemDB](https://www.curseforge.com/wow/addons/libitemdb) by Pimptasty (MIT, WoW Forever item data scanned from the game client: WoW Forever's own items and its changes to Classic ones) and [cMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0; also vendors and crafting recipes).
- Stat weights and each spec's best-in-slot gear sets: [wowsims/forever](https://github.com/wowsims/forever), the WoW Forever simulator by the wowsims team (MIT; live sims at [wowsims.com/forever](https://wowsims.com/forever)). Sim me's talent order is the simulator's, and its text is the format of wowsims' [exporter add-on](https://github.com/wowsims/exporter) (MIT).
- Fonts (SIL Open Font License, licences in `Media/Fonts`): Inter, Fraunces (Undercase Type), Cinzel, Marcellus.
- Guides and research: Icy Veins, Wowhead, Warcraft Tavern, Mobalytics, wow-professions.com, wowtbc.gg and Warcraft Wiki.

