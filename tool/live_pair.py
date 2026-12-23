"""Optional Ghareeb paired trial. Run beside web/ on a trusted Wi-Fi only.

macOS: python3 live_pair.py
Windows: py -3 live_pair.py
Python 3.9+ standard library. No discovery, durable storage or external services.
The ordinary offline viewer does not import this module.
"""
import hashlib
import json
import math
import re
import secrets
import sys
import time
from dataclasses import dataclass
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from ipaddress import IPv4Address, IPv4Network
from pathlib import Path
from shutil import copyfileobj
from socketserver import TCPServer
from threading import Lock
from typing import Optional
from urllib.parse import unquote

PORT = 56332
ENTRY = "/?pair=1&guest=1"
ENDPOINT = "/pair/session"
PRIVATE = tuple(IPv4Network(net) for net in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"))
TYPES = {
    ".html": "text/html; charset=utf-8", ".js": "text/javascript",
    ".wasm": "application/wasm", ".json": "application/json", ".ttf": "font/ttf",
    ".otf": "font/otf", ".png": "image/png", ".jpg": "image/jpeg",
    ".webp": "image/webp", ".css": "text/css", ".svg": "image/svg+xml",
}
CSP = ("default-src 'self'; connect-src 'self' blob: data:; "
       "script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval' blob:; "
       "img-src 'self' data: blob:; style-src 'self' 'unsafe-inline'; "
       "font-src 'self' data: blob:; worker-src 'self' blob:; object-src 'none'; "
       "frame-ancestors 'none'; base-uri 'self'; form-action 'none'")

# These fields intentionally match the complete wire contract, so private
# text, notes or profile details are never accepted as part of a game.
FIELDS = {
    "create": {"op", "request", "code"},
    "join": {"op", "request", "pin"},
    "poll": {"op", "token"},
    "guess": {"op", "token", "code"},
    "reveal": {"op", "token", "code", "consent"},
    "ack": {"op", "token"},
    "close": {"op", "token"},
}
ERRORS = {"invalid": 400, "gone": 410, "busy": 409, "wrong": 403, "locked": 429}
# Damm checksum, slot and stage order shared with lib/relay/codes.dart.
DAMM = ("0317598642", "7092154863", "4206871359", "1750983426", "6123045978",
        "3674209581", "5869720134", "8945362017", "9438617205", "2581436790")


def private_ip(text):
    try:
        addr = IPv4Address(text)
    except ValueError:
        return False
    return str(addr) == text and any(net.network_address < addr < net.broadcast_address
                                     for net in PRIVATE)


def card(code):
    """Return (scenario slot, round, stage) for a canonical wire code."""
    if not isinstance(code, str) or not re.fullmatch(r"[0-9]{9}", code):
        raise ValueError
    check = 0
    for digit in code:
        check = int(DAMM[check][int(digit)])
    slot, stage = divmod(int(code[:3]) - 100, 13)
    if check or not 0 <= slot < 14:
        raise ValueError
    return slot, code[3:8], stage


def valid_request(data):
    if not isinstance(data, dict):
        return False
    op = data.get("op")
    if not isinstance(op, str) or data.keys() != FIELDS.get(op):
        return False
    if op == "reveal" and data["consent"] is not True:
        return False
    patterns = {"request": r"[a-f0-9]{32}", "token": r"[a-f0-9]{64}", "pin": r"[0-9]{6}"}
    for field, pattern in patterns.items():
        if field in data and not (isinstance(data[field], str) and re.fullmatch(pattern, data[field])):
            return False
    if "code" in data:
        try:
            stage = card(data["code"])[2]
        except ValueError:
            return False
        return op == ("create" if stage == 0 else "guess" if stage <= 3 else "reveal")
    return True


@dataclass(repr=False)
class Room:
    deadline: float
    invite: str
    host_request: bytes
    host: str
    pin: str
    guest_request: Optional[bytes] = None
    guest: Optional[str] = None
    guess: Optional[str] = None
    result: Optional[str] = None
    misses: int = 0
    offered: bool = False
    delivered: bool = False

    def view(self, host, now, include_token=False):
        reply = {"seconds": math.ceil(self.deadline - now)}
        if include_token:
            reply["token"] = self.host if host else self.guest
        if self.result:
            reply["state"] = "delivered" if host and self.delivered else "revealed"
            if not host:
                self.offered = True
                reply["code"] = self.result
        elif self.guess:
            reply["state"] = "guessed"
            if host:
                reply["code"] = self.guess
        elif self.guest:
            reply["state"] = "joined"
            if not host:
                reply["code"] = self.invite
        else:
            reply.update(state="waiting", pin=self.pin)
        return reply


class Sessions:
    """One room shared by the two screens. All transitions are atomic."""

    def __init__(self, clock=time.monotonic):
        self.clock = clock
        self.stop_at = clock() + 1800
        self.room = None
        self.lock = Lock()
        # Digests reject delayed retries without keeping the original requests.
        self.spent = set()
        # A guest can close between the ack and the host's next poll. Retain
        # only a hash of the host token and the original deadline in this case.
        self.receipts = {}

    def _expire(self, now):
        if self.room and now >= self.room.deadline:
            self.room = None
        for key, deadline in list(self.receipts.items()):
            if now >= deadline:
                del self.receipts[key]

    def running(self):
        with self.lock:
            now = self.clock()
            self._expire(now)
            return now < self.stop_at

    def execute(self, data):
        if not valid_request(data):
            return {"error": "invalid"}
        with self.lock:
            now = self.clock()
            self._expire(now)
            if now >= self.stop_at:
                return {"error": "gone"}
            op = data["op"]
            room = self.room
            if op in ("create", "join"):
                digest = hashlib.sha256(data["request"].encode("ascii")).digest()
                if room and op == "create" and digest == room.host_request and data["code"] == room.invite:
                    return room.view(True, now, True)
                if room and op == "join" and digest == room.guest_request and data["pin"] == room.pin:
                    return room.view(False, now, True)
                if digest in self.spent:
                    return {"error": "gone"}
                if len(self.spent) >= 4096:
                    return {"error": "locked"}
                if op == "create":
                    if room:
                        return {"error": "busy"}
                    self.spent.add(digest)
                    self.room = Room(min(now + 300, self.stop_at), data["code"], digest,
                                     secrets.token_hex(32), f"{secrets.randbelow(1000000):06d}")
                    return self.room.view(True, now, True)
                if not room or room.guest:
                    return {"error": "gone"}
                self.spent.add(digest)
                if not secrets.compare_digest(room.pin, data["pin"]):
                    room.misses += 1
                    if room.misses >= 5:
                        self.room = None
                        return {"error": "locked"}
                    return {"error": "wrong"}
                room.guest_request = digest
                room.guest = secrets.token_hex(32)
                return room.view(False, now, True)

            if self.receipts and op in ("poll", "close"):
                key = hashlib.sha256(data["token"].encode("ascii")).digest()
                if key in self.receipts:
                    if op == "close":
                        del self.receipts[key]
                        return {"state": "closed", "seconds": 0}
                    return {"state": "delivered", "seconds": math.ceil(self.receipts[key] - now)}
            if not room:
                return {"error": "gone"}
            host = secrets.compare_digest(room.host, data["token"])
            if not host and not (room.guest and secrets.compare_digest(room.guest, data["token"])):
                return {"error": "gone"}
            if op == "ack":
                if host or not room.result or not room.offered:
                    return {"error": "invalid"}
                room.delivered = True
                return {"state": "delivered", "seconds": math.ceil(room.deadline - now)}
            if op == "close":
                if not host and room.delivered:
                    key = hashlib.sha256(room.host.encode("ascii")).digest()
                    self.receipts[key] = room.deadline
                self.room = None
                return {"state": "closed", "seconds": 0}
            if op in ("guess", "reveal"):
                code = data["code"]
                slot, tag, stage = card(code)
                if (slot, tag) != card(room.invite)[:2]:
                    return {"error": "invalid"}
                if op == "guess":
                    if host or room.guess not in (None, code):
                        return {"error": "invalid"}
                    room.guess = code
                else:
                    if not host or not room.guess or room.result not in (None, code):
                        return {"error": "invalid"}
                    if (stage - 4) // 3 != card(room.guess)[2] - 1:
                        return {"error": "invalid"}
                    room.result = code
            return room.view(host, now)


def strict_object(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError
    return obj


def assets(web):
    if web.is_symlink():
        raise ValueError
    return {"/" + path.relative_to(web).as_posix(): path
            for path in web.rglob("*") if path.is_file() and not path.is_symlink()
            and web in path.resolve().parents and not any(
                part.startswith(".") for part in path.relative_to(web).parts)}


class Handler(BaseHTTPRequestHandler):
    timeout = 6

    def log_message(self, *args):
        pass

    def _headers(self, status, length, content_type, location=None):
        self.send_response_only(status)
        self.send_header("Content-Length", str(length))
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Security-Policy", CSP)
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "same-origin")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        if location is not None:
            self.send_header("Location", location)
        self.end_headers()

    def _json(self, obj, status=None):
        content = json.dumps(obj, separators=(",", ":")).encode("ascii")
        self._headers(status or ERRORS.get(obj.get("error"), 200), len(content), "application/json")
        if self.command != "HEAD":
            self.wfile.write(content)

    def _valid_host(self):
        return self.headers.get_all("Host") == [self.server.address]

    def do_POST(self):
        if (not self._valid_host() or self.path != ENDPOINT
                or self.headers.get_all("Origin") != ["http://" + self.server.address]
                or self.headers.get("Sec-Fetch-Site", "same-origin") != "same-origin"):
            return self._json({"error": "invalid"}, 403)
        sizes = self.headers.get_all("Content-Length", [])
        types = self.headers.get_all("Content-Type", [])
        if (len(types) != 1 or not re.fullmatch(
                r'application/json(?:\s*;\s*charset=(?:utf-8|"utf-8"))?', types[0], re.I)
                or len(sizes) != 1 or not re.fullmatch(r"[1-9][0-9]{0,2}", sizes[0])
                or int(sizes[0]) > 512 or "Transfer-Encoding" in self.headers
                or "Content-Encoding" in self.headers):
            return self._json({"error": "invalid"})
        size = int(sizes[0])
        raw = self.rfile.read(size)
        try:
            if len(raw) != size:
                raise ValueError
            data = json.loads(raw.decode("utf-8"), object_pairs_hook=strict_object)
        except ValueError:
            return self._json({"error": "invalid"})
        self._json(self.server.sessions.execute(data))

    def do_GET(self):
        if not self._valid_host():
            return self._json({"error": "invalid"}, 403)
        raw, _, query = self.path.partition("?")
        path = unquote(raw)
        if path in ("/", "/index.html"):
            canonical = ENTRY + ("&lite=1" if "lite=1" in query.split("&") else "")
            if self.path != canonical:
                return self._headers(302, 0, "text/plain", canonical)
            path = "/index.html"
        file = self.server.files.get(path)
        if file is None or not file.is_file() or file.is_symlink():
            return self._json({"error": "invalid"}, 404)
        if file == self.server.files["/index.html"]:
            # Some browsers send Origin: null for same-origin POSTs under
            # no-referrer. Adapt this launcher's page only. No external
            # referrers or query secrets, and keep validating Origin exactly.
            content = file.read_bytes().replace(
                b'<meta name="referrer" content="no-referrer">',
                b'<meta name="referrer" content="same-origin">')
            self._headers(200, len(content), TYPES[".html"])
            if self.command != "HEAD":
                self.wfile.write(content)
            return
        with file.open("rb") as source:
            self._headers(200, file.stat().st_size, TYPES.get(file.suffix, "application/octet-stream"))
            if self.command != "HEAD":
                copyfileobj(source, self.wfile)

    do_HEAD = do_GET


class PairServer(ThreadingHTTPServer):
    def server_bind(self):
        # HTTPServer's default calls socket.getfqdn. No reverse DNS here.
        TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address

    def verify_request(self, request, client_address):
        return private_ip(client_address[0])

    def handle_error(self, request, client_address):
        # Never print addresses or request details, including on disconnect.
        pass


def main():
    web = Path(__file__).resolve().parent / "web"
    files = assets(web)
    if "/index.html" not in files or "/main.dart.js" not in files:
        sys.exit("Extract the full Ghareeb-Local folder before running.")
    print("Ghareeb | Two devices on trusted private Wi-Fi only.")
    print("This serves the app and temporary game over unencrypted HTTP.")
    print("Other devices on this Wi-Fi can access the app. Never share over the Internet.")
    ip = input("This computer's private IPv4 address: ").strip()
    if not private_ip(ip):
        sys.exit("Expected a private Wi-Fi IPv4 address (10.x, 172.16-31.x or 192.168.x).")
    if input(f"Start at {ip}:{PORT} for up to 30 minutes? Type YES: ").strip() != "YES":
        return
    try:
        server = PairServer((ip, PORT), Handler)
    except OSError:
        sys.exit("Could not start. Check the Wi-Fi address and close any previous session.")
    with server:
        server.address = f"{ip}:{PORT}"
        server.files = files
        server.sessions = Sessions()
        server.timeout = 0.5
        print(f"On both devices open http://{server.address}{ENTRY}")
        print("One 5-minute game at a time. Press Ctrl+C here to stop.", flush=True)
        while server.sessions.running():
            server.handle_request()


if __name__ == "__main__":
    try:
        main()
    except (EOFError, KeyboardInterrupt):
        pass
