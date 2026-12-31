"""World data and render jobs over http for the page that draws (engine.html, in a headless Chrome on the GPU).
    python3 tools/world/serve.py [port]      (shot.py starts it and the browser when they aren't running)"""
import sys, os, json, threading, time, queue
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
import world as W
HERE = os.path.dirname(os.path.abspath(__file__)); BIN = os.path.join(W.CACHE, "bin"); os.makedirs(BIN, exist_ok=True)
VER = "5"; REST = float(os.environ.get("REST", 0))
jobs = queue.Queue(); given = {}; done = {}; cv = threading.Condition(); seq = [0]; seen = [0.0]

def data(kind, args):
    key = os.path.join(BIN, "%s-%s-%s" % (("7" if args[0] == "1" else VER) if kind == "tile" else "4", kind, "_".join(args)))
    if os.path.exists(key): return open(key, "rb").read()
    a = [int(v) for v in args]
    m, r = W.tile(a[0], a[1], a[2], a[3] == 1) if kind == "tile" else getattr(W, kind)(a[0])
    b = W.pack(m, r)
    if kind != "tex":
        t = key + ".%d" % threading.get_ident(); open(t, "wb").write(b); os.replace(t, key)
    return b

class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def out(self, b, ct="application/octet-stream", code=200, stats=""):
        self.send_response(code); self.send_header("X-Stats", stats or ""); self.send_header("Content-Type", ct); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        p = self.path.split("?")[0].strip("/").split("/")
        try:
            if p[0] in ("", "engine.html"): return self.out(open(os.path.join(HERE, "engine.html"), "rb").read(), "text/html")
            if p[0] == "engine.js": return self.out(open(os.path.join(HERE, "engine.js"), "rb").read(), "text/javascript")
            if p[0] in ("tile", "wmo", "m2", "tex"): return self.out(data(p[0], p[1:]))
            if p[0] == "ver": return self.out(str(os.path.getmtime(os.path.join(HERE, "engine.js"))).encode(), "text/plain")
            if p[0] == "job":
                seen[0] = time.time(); me = p[1] if len(p) > 1 else ""
                with cv:      # a page asks only when it's idle: a job it was given and never answered goes back in the queue
                    for i, (jj, pg, t) in list(given.items()):
                        if pg == me or time.time() - t > 75: del given[i]; jj["_try"] = jj.get("_try", 0) + 1; jobs.put(jj) if jj["_try"] < 3 else done.__setitem__(i, ("text/plain", b"the page failed on it", "")); cv.notify_all()
                time.sleep(REST)      # someone is using this computer: a gap between pictures
                try: j = jobs.get(timeout=5)
                except queue.Empty: j = None
                if j:
                    with cv: given[j["_id"]] = (j, me, time.time())
                return self.out(json.dumps(j).encode(), "application/json")
            if p[0] == "ge":
                gd = {r["ID"]: int(r["ModelFileID"]) for r in W.table("GroundEffectDoodad")}
                return self.out(json.dumps({r["ID"]: [int(r["Density"]), [gd[r["DoodadID_%d" % i]] for i in range(4) if gd.get(r["DoodadID_%d" % i])]] for r in W.table("GroundEffectTexture")}).encode(), "application/json")
            if p[0] == "alive": return self.out(json.dumps({"page": time.time() - seen[0] < 60, "queued": jobs.qsize()}).encode())
        except (BrokenPipeError, ConnectionResetError): return
        except Exception as e:
            import traceback; traceback.print_exc(); return self.out(W.pack(None, {}))
        self.out(b"", code=404)
    def do_POST(self):
        p = self.path.strip("/").split("/"); b = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if p[0] == "render":
            with cv: seq[0] += 1; i = seq[0]
            j = json.loads(b); j["_id"] = i; jobs.put(j)
            with cv:
                cv.wait_for(lambda: i in done, timeout=400); r = done.pop(i, None)
            if r is None: return self.out(b"timed out", "text/plain", 504)
            return self.out(r[1], r[0], 200 if r[0] == "image/png" else 500, r[2])
        if p[0] == "result":
            with cv: given.pop(int(p[1]), None); done[int(p[1])] = (self.headers.get("Content-Type"), b, self.headers.get("X-Stats")); cv.notify_all()
            return self.out(b"ok")
        if p[0] == "log": print("page:", b.decode()[:2000], flush=True); return self.out(b"ok")
        self.out(b"", code=404)
if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    W.casc(); print("serving on", port, flush=True)
    s = ThreadingHTTPServer(("127.0.0.1", port), H); s.daemon_threads = True; s.serve_forever()
