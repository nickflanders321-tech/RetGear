"""A first scout sheet for every place (16 views round its landmark, or its middle) -> .cache/world/scout/<slug>.png"""
import json, os, sys, subprocess, math
from concurrent.futures import ThreadPoolExecutor
import scout
from PIL import Image
MOOD = {"Elwynn Forest": "gold", "Westfall": "gold", "Redridge Mountains": "gold", "Duskwood": "gloom", "Stranglethorn Vale": "jungle", "Un'Goro Crater": "jungle", "Dun Morogh": "snow", "Winterspring": "snow", "Alterac Mountains": "snow", "Alterac Valley": "snow",
 "Loch Modan": "gold", "Wetlands": "mist", "Swamp of Sorrows": "mist", "Dustwallow Marsh": "mist", "Hillsbrad Foothills": "dawn", "Arathi Highlands": "gold", "The Hinterlands": "day", "Western Plaguelands": "plague", "Eastern Plaguelands": "plague", "Tirisfal Glades": "gloom", "Silverpine Forest": "gloom",
 "Deadwind Pass": "gloom", "Blasted Lands": "ember", "Burning Steppes": "ember", "Searing Gorge": "ember", "Badlands": "desert", "Tanaris": "desert", "Durotar": "desert", "The Barrens": "gold", "Mulgore": "day", "Thousand Needles": "desert", "Stonetalon Mountains": "gold", "Desolace": "storm", "Feralas": "jungle",
 "Ashenvale": "elf", "Darkshore": "dusk", "Teldrassil": "elf", "Azshara": "dawn", "Felwood": "fel", "Moonglade": "night", "Silithus": "desert", "Zephras Isle": "day", "Riverglades": "mist", "Shen'dralas": "elf", "Mount Hyjal": "elf", "Darnassus": "elf", "Thunder Bluff": "day", "Stormwind City": "day", "Orgrimmar": "gold"}
def one(p):
    out = os.path.join(scout.C, "scout", p["slug"] + ".png")
    if os.path.exists(out) or "map" not in p: return
    w = (p.get("wmo") or [None])[0]; o = {"map": p["map"], "mood": MOOD.get(p["zone"], "gold"), "clear": 9, "yaws": 8}
    if w and 9 < w[0] < 260: d = math.hypot(*w[3]); o.update(at=w[2], dist=[round(max(38, d * 1.25)), round(max(80, d * 2.4))], pitch=[5, 13])
    else: o.update(at=p["at"][:2], dist=[60, 170], pitch=[5, 14])
    try: scout.main([p["name"], out, json.dumps(o)])
    except Exception as e: print(p["name"], repr(e)[:150], flush=True)
if __name__ == "__main__":
    os.makedirs(os.path.join(scout.C, "scout"), exist_ok=True); P = json.load(open(os.path.join(scout.C, "places.json")))
    P.sort(key=lambda p: (p.get("map", 9), p["zone"], p["name"]))
    if len(sys.argv) > 1: P = [p for p in P if p["name"] in sys.argv[1:]]
    with ThreadPoolExecutor(1) as ex: list(ex.map(one, P))
    print("done")
