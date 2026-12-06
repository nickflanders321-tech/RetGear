# tools/perf: what costs time, and text that leaves its box

Three reports made with the offline harness (`tools/harness`), for finding what makes the add-on slow or its pages
untidy before a player does. None of them is part of `tools/test.sh`: they take a few minutes and give numbers to
read, not a pass or a fail.

```sh
sh tools/perf/run.sh scene OUT.txt [LEVEL]
sh tools/perf/run.sh load OUT.txt
sh tools/perf/run.sh overflow OUT.txt [LEVEL] [CLASS] [TEXT SIZE] [RACE]
```

From Windows: `wsl -d Ubuntu --cd /mnt/c/Users/<you>/RetGear -- sh tools/perf/run.sh scene /mnt/c/Users/<you>/perf.txt`.

## scene: who costs time and garbage

`scene.lua` levels a character with the route bot (level 24 by default: quests in the log, gear, flight paths), then
plays a set of scenes at 60 frames a second and adds up, for everything the game calls in the add-on (an event
handler, a timer, a frame's `OnUpdate`), its own milliseconds, calls and kilobytes allocated per second:

- standing still, and walking, with the tracker up;
- a fight (auras, health, cooldowns, target changes, XP: ten of each a second);
- killing and looting (quest log, bag, loot and money events twice a second);
- a cold refresh: something changed (`RG.Touch`) and the tracker is drawn again, once a second, so the scene's
  ms/s is what one refresh costs when nothing kept is of use to it (a quest taken or handed in, a level, and every
  ten seconds whatever happened);
- chat and add-on traffic, and item data arriving;
- the main window open on each of its five sections, idle, and drawn again twice a second.

The bot's levelling takes minutes (level 40: four), so it is done once: the game is saved there
(`~/.cache/waypath-perf-state`, the character's saved variables and the simulated world) and every later run starts
from it and takes half a minute. `PERF_FRESH=1` levels the character again: after a change to the route, or to what
the add-on saves.

How to read it:

- The times are the harness's, in plain Lua 5.1 on your machine: compare one run with another, not with the game.
  The fake game's own work is in them (measuring text in `look.lua` is a large part of drawing a page).
- Every call costs about 0.4 KB and a microsecond in the harness itself. A handler at "60 calls/s, 23 KB/s" does
  nothing: that is the harness's floor.
- A scene's first line is its total. Kill-and-loot is the one to watch: it is what a player does most.

Options, as environment variables:

| | |
|---|---|
| `PERF_SAMPLE=1` | also a sampling profile of each scene: the functions the time goes to (their own time, and with what they call), as `File.lua:line` of the function's first line. Its first line says how much of the scene is the fake game's own Lua (every global the add-on reads goes through it, and its quest log and bags are searched, not looked up): the game doesn't have that part |
| `PERF_SAMPLE=2` | the same, with the fake game's functions named instead of counted to the add-on function that called them: what a number would be without the harness |
| `PERF_CALLS=1` | every function on `RG` counted and timed per scene (slower: the times include the counting) |
| `PERF_ONLY=looting` | only the scenes with this in their name |
| `PERF_RACE`, `PERF_CLASS` | another character (default Orc Mage) |

Measure before and after a change with nothing else running, and with the same options: sampling and counting each
slow the run down. A sample is taken every 1000 instructions, and a scene that repeats can fall in step with that:
a function's share moves by a point or two from one run to the next, so read the big rows, not the small ones.

## load: each file's cost at login

`load.lua` loads the add-on as the harness does and writes each file's load time and the memory it keeps (after a
full collection), then what the login events and the first seconds cost. Negative memory is a file that frees what
an earlier one loaded (`Profile.lua` drops the other classes' gear lists).

## overflow: text outside its box

`overflow.lua` opens the tracker in every view at three widths, every page of the main window at its smallest, its
usual and a large size, every settings category, the gear pages (Current Gear with each kind of slot and a dungeon in
its panel and on a 2nd spec, Gear Sets with a set of your own, its name being typed and Change item), and the copy box, and
lists every piece of text that:

- `WINDOW`: reaches outside the window it belongs to;
- `BOX-W`, `BOX-H`: reaches outside the button or card it's written on;
- `OVERLAP`: lies over another piece of text on the same frame;
- `ACROSS`: lies over the text of another frame in the same window (a card beside it, the next column).

Text is measured with the game's fonts (`tools/harness/.cache/fontmetrics.lua`, which `tools/render/fonts.py`
writes; without it an average width is used and the report is rougher). `TEXT SIZE` is the main window's text size
setting (1.0 to 1.7, 1.2 by default): run it at 1.0 and 1.7 too, and with another class or two, a level 60 among
them. Each finding names where the frame was made (`UI.lua:251`) and the text.

The report's last line is the total: 0 when nothing leaves its box. Two things are meant and not counted: text that
hangs off another frame than the one it's made on (the tracker's count at its right edge, made on the "Selected
Zone" box's button), and a frame drawn well above another on purpose (the tracker's "more below · scroll" bar over
its last row).

## stutter: the hitches players feel, from the game

`stutter.py` reads two saved-variables files after a play session (both are written on `/reload` or logout):

```sh
python3 tools/perf/stutter.py "<WoW>/_forever_/WTF/Account/<ACCOUNT>/SavedVariables"
```

- `StutterAlert.lua`: StutterAlert, another author's add-on, saves every frame of 50 ms or more with the add-on the
  game's profiler (`C_AddOnProfiler`) charged it to, the events on that frame and the window clicked just before.
- `Waypath.lua`: every call through `RG.PerfWrap` (Core.lua) that took `RG.PERF_SLOW_MS` (20 ms) or more is kept in
  `WaypathDB.perfSlow`, the last 60, at any time, not only while `/wp perf` measures.

Each stutter charged to Waypath+ is shown with the Waypath+ calls of the same second. A stutter's events are only
what the game sent on that frame: a timer is no event, so a tracker redraw 0.4 s after a quest log update shows up
under whatever other add-on's message came in on that frame. A stutter with no Waypath+ call beside it ran in
something `RG.PerfWrap` doesn't cover yet: wrap it. `/wp perf` in the game shows the same list, and the profiler's
count of Waypath+ frames over 50, 100 and 500 ms since login.
