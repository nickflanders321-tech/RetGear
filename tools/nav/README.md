# Walking routes (tools/nav)

Waypath+'s own walking routes: a path over the walkable ground from one spot to another, and Waypath+'s own
corrections on top of it, so a spot the route can't really get through (a fence, a cliff's lip, a wall) can be fixed
once and stays fixed.

In the add-on: `NavCore.lua` (the search), `Walk.lua` (the arrow's side), `WalkData0.lua` / `WalkData1.lua`
(the grid) and `CityWalk.lua` (the cities built in layers, below). To refresh the data after a game patch, clone Shortest Path Forever and run
`python3 tools/nav/pack.py <the clone> <commit>`, and `sh tools/nav/cities.sh` (below). Never run anything from the clone but
the one grid decoder `cities.lua` runs in its sandbox.

## Where the ground comes from

[Shortest Path Forever](https://github.com/cjber/shortest-path-forever) by cjber (GPL-3.0-or-later; Waypath+ is
GPL-3.0 too) bakes every continent's walkable ground from the game client's terrain into its `Nav/Nav<map>*.lua` files.
Its own `THIRD_PARTY.md` lists what that bake is built from. `unpack.py` reads the files from an installed copy into
`tools/harness/.cache/nav/` (git-ignored: never committed). In the game the same data sits in the global
`ShortestPathForeverPathData`, compressed, and `C_EncodingUtil.DecompressString` unpacks it.

The grid (format 4): each ADT tile (1600/3 yards) is cut into 67 x 67 cells, about 8 yards each. A cell is blocked,
ground, water or steep ground, with the steps out of it that the bake's walk of the game's navmesh allows, one bit for
each of eight directions. Left out for now: floors (caves, buildings, bridges), drops and ceilings.

## Files

- `../../NavCore.lua`: decoding a tile, finding a cell, `NAV.FindPath` (A* eight ways, water at the bake's swim cost when
  allowed) and `NAV.Apply` for corrections:
  - `{ kind = "block", x, y, r }`: a disc nobody gets through;
  - `{ kind = "wall", x1, y1, x2, y2, r }`: a line nobody gets across;
  - `{ kind = "step", x1, y1, x2, y2 }`: a step the bake missed, one way.

  Positions are in `UnitPosition`'s frame (x north, y west), in yards.
- `pack.py`: the data the add-on ships.
- `test.lua`: the core on a small made-up grid, no Shortest Path Forever needed. Run `lua5.1 tools/nav/test.lua`.
- `demo.lua` and `draw.py`: routes across Durotar, then the same route with a wall across it, drawn on the game's own
  map of the zone.

```sh
python3 tools/nav/unpack.py "<WoW>/_forever_/Interface/AddOns/ShortestPathForever" 1   # once
sh tools/harness/maps.sh                                                                  # once: the map art table
lua5.1 tools/nav/demo.lua OUT/routes.json && python3 tools/nav/draw.py OUT/routes.json OUT/durotar.png
```

## The cities built in layers (`CityWalk.lua`)

The grid above is the base ground only: under the Ruins of Lordaeron that's the ruins, in Ironforge the mountain's top,
so in those cities the arrow pointed straight through walls. `CityWalk.lua` is each city's own walking graph with its
floors: every surface (a cell's ground or a floor above or below it), the steps between them that the bake's navmesh
walk allows, the stairs and drops between floors, and the lifts. The game gives no height, so `Walk.lua` takes the floor
you're on to be the one joined to the floors you walked on a moment before, and the target's floor to be whichever the
shortest walk reaches.

```sh
sh tools/nav/cities.sh "<WoW>/_forever_/Interface/AddOns/ShortestPathForever" <its version or commit>
```

`cities.py` decompresses Shortest Path Forever's data for the map tiles under each city (into
`tools/harness/.cache/nav/city<uiMap>.lua`, never committed) and reads its lifts. `cities.lua` then runs its grid
decoder (`Routing/PathGrid.lua`: its floor format is involved) in a sandbox with nothing but `math`, `string`, `table`
and `coroutine`: no io, no os, no loading. It keeps each city's biggest connected piece and writes `CityWalk.lua`.
`CITY_DUMP=DIR` also writes each city's surfaces and steps to `DIR/kept<uiMap>.txt`, to draw on the map and look at.

In: the Undercity, Ironforge, Orgrimmar. Out for now: Thunder Bluff, where the bake has no rope bridge to the Elder Rise
(a 50-yard gap): a route there would lead down to the ground under it. Its bridge ends need walking in the game, then a
hand link in `cities.lua`.
