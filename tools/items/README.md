# Item card art

The pictures on item cards: each item's own 3D model, read from the local game install and drawn offline.

    python3 tools/items/list.py   <classic.sql> <wago .csv.gz dir> <wago .csv dir> items.json    # which items have a model
    python3 tools/items/draw.py   items.json [part/parts] [item id ...]                          # draws them (run parts side by side)
    python3 tools/items/draw.py   creatures                                                      # creatures the client leaves blank
    python3 tools/items/wear.py   <cards.tsv> [part/parts] [item id ...]                         # armour, robes, boots, cloaks: on a dark stand
    python3 tools/items/jewel.py  [part/parts] [item id ...]                                     # rings, necklaces, gems; anything else in a glass case
    python3 tools/items/pack.py   items.json                                                     # Media/Arcade/ItemsN.blp, ArcadeItems.lua
    python3 tools/items/homes.py  <the same files as tools/arcade/homes.py>                      # ArcadeItemHomes.lua: the place behind each item, and its slot

Run from the repo root in WSL. Pictures are kept in tools/harness/.cache/items (git-ignored). The first step's `wago .csv.gz` tables are on the `data/wago` branch.
Rings and necklaces are described in jewel.py's SPEC, by name: metal, stone and shape, after the item's icon.
An item with no picture shows its icon; one with no home shows the soft backdrop made from its icon.
