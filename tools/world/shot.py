"""Renders scene specs. python3 tools/world/shot.py SPEC.json OUT.png  (SPEC may be '-' for stdin; a list renders each to OUT-<n>.png)"""
import sys, json, urllib.request, os
PORT = int(os.environ.get("WORLD_PORT", "8765"))
def render(spec, port=PORT):
    try: return urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:%d/render" % port, json.dumps(spec).encode()), timeout=420).read()
    except urllib.error.HTTPError as e: raise RuntimeError(e.read().decode()[:600])
if __name__ == "__main__":
    s = json.load(sys.stdin if sys.argv[1] == "-" else open(sys.argv[1])); out = sys.argv[2]
    for i, q in enumerate(s if isinstance(s, list) else [s]):
        p = out if not isinstance(s, list) else out.replace(".png", "-%d.png" % i); open(p, "wb").write(render(q)); print(p)
