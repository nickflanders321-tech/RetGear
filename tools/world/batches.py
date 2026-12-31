"""Splits the places into batches of neighbours -> .cache/world/batches/<n>.json. python3 tools/world/batches.py COUNT"""
import json, os, sys, scout
P = json.load(open(os.path.join(scout.C, "places.json"))); P.sort(key=lambda p: (p["zone"] if p["zone"] and not p["zone"].startswith(("Dungeon", "Raid")) else "~", p["name"]))
Z = {p["name"]: p for p in P if p["what"] == "Zone"}; n = int(sys.argv[1]); d = os.path.join(scout.C, "batches"); os.makedirs(d, exist_ok=True)
for i in range(n):
    b = P[len(P) * i // n: len(P) * (i + 1) // n]
    for p in b:
        if "map" not in p and p["zone"] in Z and "at" in Z[p["zone"]]: p["zone_at"] = [Z[p["zone"]]["map"], *Z[p["zone"]]["at"][:2]]
        p.pop("area", None)
    open(os.path.join(d, "%d.json" % (i + 1)), "w").write("[\n" + ",\n".join(json.dumps(p) for p in b) + "\n]\n"); print(i + 1, len(b), b[0]["zone"], "->", b[-1]["zone"])
