# tools/world: place card art from the game's own world

Every place card shows a picture of the real place: its terrain, buildings, trees and water, read from the local WoW Forever
install, lit like a loading screen and given a brush finish. Nothing read from the game is committed: only the scene specs
(`specs/<slug>.json`: where the camera stands and what the light does) and the finished pictures.

| File | What it does |
|---|---|
| `world.py` | Reads terrain (ADT), buildings (WMO), props (M2) and textures (BLP) through `tools/render/casc.py`. |
| `serve.py` | Hands that data, and render jobs, to the page. `python3 tools/world/serve.py` (port 8765). |
| `engine.html`, `engine.js` | The renderer (WebGL2). Open `http://127.0.0.1:8765/` in a headless Chrome on the GPU; it reloads itself when the file changes. |
| `index.py`, `places.py` | Where every named area and every place card is (run once, and after a game update). Tables (`Map`, `AreaTable`, `LiquidType`, `GroundEffectTexture`, `GroundEffectDoodad`) and `listfile.csv` (wowdev/wow-listfile) go in `tools/harness/.cache/world`. |
| `scout.py`, `prescout.py` | Many small views round a point on one sheet, to choose a camera from; prescout makes one for every place. |
| `near.py` | What stands near a point, by file name, with coordinates. |
| `place.py` | Draws specs: the wide picture and the tall one (Full art prints). `--sheet` shows them as the cards crop them. |
| `pack.py` | Packs the finished pictures into the add-on's atlases and writes ArcadePlaces.lua and ArcadePlacesTall.lua. |

## Choosing a view (the scouts' brief)

The bar is the game's dungeon loading screens: **one clear subject, a tight colour scheme, light on the subject, depth behind it.**
A player who has been there should name the place from the card, about 200 pixels wide.

For each place: look at its scout sheet (`tools/harness/.cache/world/scout/<slug>.png`), find out what it is known for (`near.py`;
a web search for its look if you don't know it), scout closer round that landmark, write `specs/<slug>.json`, draw it with
`place.py --draft --sheet`, look, and improve until it passes. Then draw it without `--draft` and look once more.

It passes when all of these are true:
1. The place's own landmark is the subject and can be read at card size. For open land: its typical shape (a mesa, a grove, a shore), not a bare slope.
2. Nothing blocks the view: no leaf, trunk, wall or hillside filling a corner by accident. A tree or rock at one edge as a frame is good.
3. Foreground, subject and distance are all there. The horizon is level, and usually above or below the middle.
4. The light shapes the subject (a lit side and a shaded side). Not flat, not black, not burnt out.
5. The colours are right for the zone, and differ from its neighbours' cards: vary the time of day, the angle and the distance.
6. No faults: a building cut open, a floating thing, a gap in the ground, a missing texture (plain white), the inside of a hill.
7. The tall picture works as well: its subject is in the upper half (the card's words cover the lower part, outlined on the sheet).

What failed on the first cards, so check for it before the first draft: one colour over everything (all orange, all green: give
the sky, shadows or water a second, cooler or warmer colour); surroundings near black; pale and washed out; an empty slope or
bare ground filling the front half; a roof or tower top cut off. The wide picture fills the card's window, which trims about 5% off
each side, and the cost gem and the print's name cover the top corners: keep the subject well inside. A green waterfall or other
glowing sheet that burns out: `addK` 0.25 dims it. A blank wall: the camera is inside a slope. A windmill or banner gone: `clear` dropped it, use 0. A lamp's `s`
is a glowing ball in open air: usually leave it out. Glows are wider in drafts than in the full picture.

## A spec

    {"name":"Goldshire", "map":0, "at":[-9455,42], "yaw":45, "pitch":5, "dist":62, "mood":"gold", "clear":8, "sunSide":118,
     "light":{"sunEl":32}, "focus":[0.45,0.55,0.5,0.5], "tall":{"yaw":50}, "note":"the Lion's Pride Inn from the crossroads"}

World coordinates: x north, y west, z up, yards. `map` 0 Eastern Kingdoms, 1 Kalimdor; others in the Map table.
- **Camera, orbiting:** `at` [x, y] (a height 6 above the ground) or [x, y, z]; `yaw` the side the camera stands on (0 north of it, 90 west, 180 south, 270 east), `pitch` how high (degrees; below 0 looks up), `dist`. It never goes under the ground (`minUp`, 2.2).
- **Camera, placed:** `eye` and `look`, each [x, y, z] or [x, y, {"up": h}] for h above the ground. Best for looking up at a tower or along a road.
- `fov` (42; 25-30 flattens and brings mountains close, 55-65 is wide and dramatic). `shift` [x, y] moves the picture without tilting the camera (y -0.2 puts the subject higher).
- `clear` drops trees within so many yards of the line to the subject; `clearTo` (0.8) how far along it. `hide` [file ids] removes models or buildings everywhere; (`{"wmo": id, "set": n}` for a building or a ship) `add` [{"m2":id,"at":[x,y,z],"yaw":0,"s":1}] stands one more prop. `grass` (1) ground plants.
- `mood`: gold day dawn dusk night storm mist gloom plague ember fel snow jungle elf desert. `light` changes any of its values: `sunEl` height, `sunAz` a fixed direction (or `sunSide`, outside `light`: degrees from where the camera looks; 0 ahead, a silhouette; 60-120 from the side, the best shape; 180 behind), `sun` `zen` `hor` `fogC` `fogS` `ambU` `ambD` colours "#rrggbb", `sunI` (about 3), `ambI` (0.6), `fog` (1; 0 none, 2 thick), `fogStart` (40), `fogEnd` (1500), `cloud` 0-1, `stars` 0-1, `aurora` 0-1, `night` 1, `lamp` lit windows and fires, `lampC`, `indoor` (1) light inside buildings and caves, `water` `shallow` colours, `wave`, `rays`, `bloom`, `sat`, `con`, `shadow` 0-1, `tintS` `tintH` shade and light tints.
- `exp` brightness (1), `focus` [x, y, size, strength]: the part of the picture held bright (0..1, y up), `lamps` [{"at":[x,y,z],"c":"#ffa44a","i":2,"r":25,"s":1.5}] extra lights (`s` a visible glow), `vig`, `paint` brush size (4.5), `far` view distance (2600; 5000 for vistas), `objects` how far off props are drawn (1300; 5500 for vistas), `near`.
- `tall`: anything to change for the tall picture.

Places with no ground of their own (a cave, a building, a dungeon): find the entrance or the building itself with `near.py` round
its zone's position, or stand inside it (`eye`/`look` with real heights, `indoor` 1.5-3, `lamps`).

The player may be in the game while scouts work: one render command at a time, no helper of your own over 200 MB, none that loads tiles or models itself, none in the background.
