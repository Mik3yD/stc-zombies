"""Community kill counter backend for STC Zombies (story 004).

A tiny HTTP server, Python standard library only. Every game reports its kills here at game
over; the lower level unlocks for everyone when the total reaches the game's unlock_total
(data/kill_counter.json).

    python tools/kill_counter_server.py                      # serve on 127.0.0.1:8787
    python tools/kill_counter_server.py --host 0.0.0.0       # reachable from other machines
    python tools/kill_counter_server.py --set-total 999990   # set the stored total, then exit

API (JSON):
    GET  /total  -> {"total": n}
    POST /kills  <- {"runs": [{"kills": k, "round": r}, ...]}   (at most MAX_RUNS_PER_POST runs)
                 -> {"total": n, "accepted": a, "rejected": j}
       A run is rejected (not counted) when its kills could not have happened by its round:
       see max_kills_for_round. Rejected runs are dropped, not retried.

The total is stored in a JSON file (default tools/kill_counter_total.json, next to this script).
No secrets or credentials are used or stored.

Hosting (TD-004): tools/Dockerfile and tools/fly.toml run this on Fly.io with the total on a
persistent volume (/data). The listen port and store path can also come from the PORT and
KILL_COUNTER_STORE environment variables. Each client address may POST at most
POST_LIMIT times per POST_WINDOW seconds (behind Fly's proxy the address is the Fly-Client-IP
header); this slows down scripted spam, it does not make the counter cheat-proof.
"""

import argparse
import json
import os
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MAX_ROUND = 1000
MAX_RUNS_PER_POST = 50
MAX_BODY_BYTES = 16 * 1024
# A horde round (story 003) adds 2x the round's zombies, so a round holds at most 3x its count.
ROUND_MULTIPLIER = 3
# A real run takes minutes and is reported once, so a handful of reports per window is plenty.
POST_LIMIT = 6
POST_WINDOW = 600.0

_lock = threading.Lock()
_store_path = ""
_recent_posts: dict = {}  # client address -> [timestamps of recent POSTs]


def allow_post(client: str) -> bool:
    """True if this client may POST now (at most POST_LIMIT per POST_WINDOW seconds)."""
    now = time.monotonic()
    with _lock:
        times = [t for t in _recent_posts.get(client, []) if now - t < POST_WINDOW]
        if len(times) >= POST_LIMIT:
            _recent_posts[client] = times
            return False
        times.append(now)
        _recent_posts[client] = times
        if len(_recent_posts) > 10000:  # forget idle clients so memory stays small
            for k in [k for k, v in _recent_posts.items() if not v or now - v[-1] >= POST_WINDOW]:
                del _recent_posts[k]
        return True


def zombie_count_for(r: int) -> int:
    """Zombies in round r; must match zombie_count_for in scripts/game.gd."""
    return {1: 6, 2: 8, 3: 13, 4: 18}.get(r, min(24 + (r - 5) * 4, 150))


def max_kills_for_round(r: int) -> int:
    """Most kills a run that ended in round r could have: every round full, every round a horde,
    plus one boss per round. Deliberately generous: it only stops obviously faked reports."""
    return sum(zombie_count_for(i) * ROUND_MULTIPLIER + 1 for i in range(1, r + 1))


def valid_run(run) -> bool:
    if not isinstance(run, dict):
        return False
    kills, rnd = run.get("kills"), run.get("round")
    if type(kills) is not int or type(rnd) is not int:
        return False
    if not 1 <= rnd <= MAX_ROUND or kills < 0:
        return False
    return kills <= max_kills_for_round(rnd)


def read_total() -> int:
    try:
        with open(_store_path, encoding="utf-8") as f:
            return int(json.load(f).get("total", 0))
    except (OSError, ValueError, AttributeError):
        return 0


def write_total(total: int) -> None:
    tmp = _store_path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump({"total": total}, f)
    os.replace(tmp, _store_path)  # atomic: a crash never leaves a half-written file


class Handler(BaseHTTPRequestHandler):
    def _send(self, code: int, body: dict) -> None:
        data = json.dumps(body).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self) -> None:
        if self.path != "/total":
            self._send(404, {"error": "not found"})
            return
        with _lock:
            self._send(200, {"total": read_total()})

    def do_POST(self) -> None:
        if self.path != "/kills":
            self._send(404, {"error": "not found"})
            return
        client = self.headers.get("Fly-Client-IP") or self.client_address[0]
        if not allow_post(client):
            self._send(429, {"error": "too many reports, try again later"})
            return
        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0 or length > MAX_BODY_BYTES:
            self._send(400, {"error": "bad length"})
            return
        try:
            body = json.loads(self.rfile.read(length))
            runs = body["runs"]
            if not isinstance(runs, list) or len(runs) > MAX_RUNS_PER_POST:
                raise ValueError
        except (ValueError, KeyError, TypeError):
            self._send(400, {"error": "expected {\"runs\": [{\"kills\": k, \"round\": r}]}"})
            return
        good = [r for r in runs if valid_run(r)]
        with _lock:
            total = read_total() + sum(r["kills"] for r in good)
            write_total(total)
        self._send(200, {"total": total, "accepted": len(good), "rejected": len(runs) - len(good)})

    def log_message(self, fmt, *args) -> None:
        print("%s %s" % (self.address_string(), fmt % args))


def main() -> None:
    global _store_path
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=int(os.environ.get("PORT", 8787)))
    ap.add_argument("--store", default=os.environ.get("KILL_COUNTER_STORE") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "kill_counter_total.json"))
    ap.add_argument("--set-total", type=int, help="set the stored total and exit (for testing)")
    args = ap.parse_args()
    _store_path = args.store
    if args.set_total is not None:
        write_total(max(args.set_total, 0))
        print("total set to %d in %s" % (read_total(), _store_path))
        return
    print("kill counter on http://%s:%d  (total %d, store %s)" % (args.host, args.port, read_total(), _store_path))
    ThreadingHTTPServer((args.host, args.port), Handler).serve_forever()


if __name__ == "__main__":
    main()
