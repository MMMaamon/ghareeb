"""In-memory checks only. No network socket is created or bound."""

from concurrent.futures import ThreadPoolExecutor
from contextlib import redirect_stdout
from io import BytesIO, StringIO
import json
from pathlib import Path
import re
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import live_pair as pair

INVITE, GUESS, REVEAL = "100234563", "101234564", "104234569"
CREATE = {"op": "create", "request": "a" * 32, "code": INVITE}


def join(pin, n=1):
    return {"op": "join", "request": f"{n:032x}", "pin": pin}


def wrong(pin):
    return "000000" if pin != "000000" else "999999"


class TrialTest(unittest.TestCase):
    def setUp(self):
        self.now = 0
        self.sessions = pair.Sessions(clock=lambda: self.now)
        self.run_op = self.sessions.execute
        self.created = self.run_op(CREATE)
        self.pin = self.created["pin"]
        self.host = self.created["token"]

    def send(self, op, token, **kwargs):
        return self.run_op(dict(op=op, token=token, **kwargs))

    def test_original_dart_catalog_and_checksum(self):
        path = Path(__file__).resolve().parents[1] / "lib/relay/codes.dart"
        wire = path.read_text(encoding="utf-8")
        self.assertEqual(tuple(re.findall(r"'([0-9]{10})'", wire)), pair.DAMM)
        self.assertEqual(len(re.findall(r"^  \('[a-z]+', \[", wire, re.M)), 14)
        self.assertEqual(pair.card(INVITE), (0, "23456", 0))
        self.assertEqual(pair.card("269999994"), (13, "99999", 0))
        self.assertEqual(pair.card("281999994"), (13, "99999", 12))
        for slot in range(14):
            for stage in range(13):
                body = f"{100 + slot * 13 + stage}00312"
                check = 0
                for digit in body:
                    check = int(pair.DAMM[check][int(digit)])
                self.assertEqual(pair.card(body + str(check)), (slot, "00312", stage))
                with self.assertRaises(ValueError):
                    pair.card(body + str((check + 1) % 10))

    def test_reveal_does_not_cross_before_explicit_consent(self):
        self.assertRegex(self.pin, r"^[0-9]{6}$")
        self.assertRegex(self.host, r"^[0-9a-f]{64}$")
        self.assertEqual(self.created, dict(state="waiting", token=self.host, pin=self.pin, seconds=300))
        self.assertEqual(self.run_op(CREATE), self.created)
        self.assertEqual(self.send("poll", self.host), dict(state="waiting", pin=self.pin, seconds=300))
        joined = self.run_op(join(self.pin))
        guest = joined["token"]
        self.assertNotEqual(guest, self.host)
        self.assertEqual(joined, dict(state="joined", token=guest, code=INVITE, seconds=300))
        self.assertEqual(self.run_op(join(self.pin)), joined)
        self.assertEqual(self.send("poll", self.host), dict(state="joined", seconds=300))
        self.assertEqual(self.send("poll", guest), dict(state="joined", seconds=300, code=INVITE))
        self.assertEqual(self.send("reveal", self.host, code=REVEAL, consent=True), {"error": "invalid"})
        for _ in range(2):
            self.assertEqual(self.send("guess", guest, code=GUESS), dict(state="guessed", seconds=300))
        self.assertEqual(self.send("poll", self.host), dict(state="guessed", seconds=300, code=GUESS))
        for consent in (False, 1, "yes", None):
            self.assertEqual(self.send("reveal", self.host, code=REVEAL, consent=consent), {"error": "invalid"})
            self.assertEqual(self.send("poll", guest), dict(state="guessed", seconds=300))
        for _ in range(2):
            self.assertEqual(self.send("reveal", self.host, code=REVEAL, consent=True),
                             dict(state="revealed", seconds=300))
        self.assertEqual(self.send("poll", guest), dict(state="revealed", code=REVEAL, seconds=300))
        self.assertEqual(self.send("poll", self.host), dict(state="revealed", seconds=300))
        self.assertEqual(self.send("reveal", self.host, code="106234560", consent=True), {"error": "invalid"})
        self.assertEqual(self.send("close", guest), {"state": "closed", "seconds": 0})
        self.assertEqual(self.send("poll", self.host), {"error": "gone"})
        self.assertIsNone(self.sessions.room)

    def test_ack_only_after_guest_download_and_never_with_metadata(self):
        guest = self.run_op(join(self.pin))["token"]
        invalid = {"error": "invalid"}
        self.assertEqual(self.send("ack", guest), invalid)
        self.send("guess", guest, code=GUESS)
        self.assertEqual(self.send("ack", guest), invalid)
        self.send("reveal", self.host, code=REVEAL, consent=True)
        self.assertEqual(self.send("ack", guest), invalid)
        self.assertEqual(self.send("poll", guest)["code"], REVEAL)
        self.assertEqual(self.send("ack", self.host), invalid)
        self.assertEqual(self.send("ack", guest, code=REVEAL), invalid)
        self.assertEqual(self.send("ack", guest, name="x"), invalid)
        self.assertEqual(self.send("poll", self.host), {"state": "revealed", "seconds": 300})
        for now in (1, 2):
            self.now = now
            receipt = {"state": "delivered", "seconds": 300 - now}
            self.assertEqual(self.send("ack", guest), receipt)
            self.assertEqual(self.send("poll", self.host), receipt)
            self.assertEqual(self.send("reveal", self.host, code=REVEAL, consent=True), receipt)
        self.send("close", self.host)
        self.assertFalse(self.sessions.receipts)
        self.assertEqual(self.send("ack", guest), {"error": "gone"})

    def test_guest_exit_receipt_survives_retries_but_contains_no_game_data(self):
        guest = self.run_op(join(self.pin))["token"]
        self.send("guess", guest, code=GUESS)
        self.send("reveal", self.host, code=REVEAL, consent=True)
        self.send("poll", guest)
        self.send("ack", guest)
        self.send("close", guest)
        self.assertIsNone(self.sessions.room)
        self.assertEqual(self.send("poll", guest), {"error": "gone"})
        self.assertEqual(self.send("ack", self.host), {"error": "gone"})
        for digest, deadline in self.sessions.receipts.items():
            self.assertIsInstance(digest, bytes)
            self.assertEqual(len(digest), 32)
            self.assertEqual(deadline, 300)
        self.now = 150
        second = self.run_op(dict(CREATE, request="b" * 32))
        self.assertEqual(second["state"], "waiting")
        self.assertEqual(self.send("poll", self.host), {"state": "delivered", "seconds": 150})
        self.now = 299.2
        self.assertEqual(self.send("poll", self.host), {"state": "delivered", "seconds": 1})
        self.now = 300
        self.assertEqual(self.send("poll", self.host), {"error": "gone"})
        self.assertFalse(self.sessions.receipts)
        self.assertEqual(self.send("poll", second["token"])["state"], "waiting")

    def test_ending_receipt_does_not_end_the_next_game(self):
        guest = self.run_op(join(self.pin))["token"]
        self.send("guess", guest, code=GUESS)
        self.send("reveal", self.host, code=REVEAL, consent=True)
        self.send("poll", guest)
        self.send("ack", guest)
        self.send("close", guest)
        second = self.run_op(dict(CREATE, request="b" * 32))
        self.assertEqual(self.send("close", self.host)["state"], "closed")
        self.assertEqual(self.send("poll", self.host), {"error": "gone"})
        self.assertEqual(self.send("poll", second["token"])["state"], "waiting")

    def test_role_round_and_guess_must_match(self):
        guest = self.run_op(join(self.pin))["token"]
        invalid = {"error": "invalid"}
        self.assertEqual(self.send("guess", self.host, code=GUESS), invalid)
        for code in [INVITE, REVEAL, "101234565", "101 234 564", "١٠١٢٣٤٥٦٤", 101234564, None]:
            self.assertEqual(self.send("guess", guest, code=code), invalid)
        self.assertEqual(self.send("guess", guest, code="102234561")["state"], "guessed")
        self.assertEqual(self.send("guess", guest, code=GUESS), invalid)
        self.assertEqual(self.send("reveal", guest, code=REVEAL, consent=True), invalid)
        self.assertEqual(self.send("reveal", self.host, code=REVEAL, consent=True), invalid)
        self.assertEqual(self.send("reveal", self.host, code="281999994", consent=True), invalid)
        self.assertEqual(self.send("poll", guest), dict(state="guessed", seconds=300))
        self.assertEqual(self.send("close", "c" * 64), {"error": "gone"})
        self.assertEqual(self.send("close", self.host)["state"], "closed")
        self.assertEqual(self.send("poll", guest), {"error": "gone"})

    def test_race_allows_only_one_guest(self):
        def attempt(i):
            return self.run_op(join(self.pin, i))
        with ThreadPoolExecutor(max_workers=4) as workers:
            results = list(workers.map(attempt, range(12)))
        self.assertEqual(sum("token" in response for response in results), 1)
        self.assertEqual(sum(response == {"error": "gone"} for response in results), 11)
        self.assertEqual(self.run_op(dict(CREATE, request="b" * 32)), {"error": "busy"})

    def test_five_wrong_entries_close_the_room(self):
        with patch.object(pair.secrets, "randbelow", return_value=7):
            other = pair.Sessions()
            created = other.execute(CREATE)
            self.assertEqual(created["pin"], "000007")
        for i in range(4):
            attempt = join(wrong(self.pin), i)
            self.assertEqual(self.run_op(attempt), {"error": "wrong"})
            self.assertEqual(self.run_op(attempt), {"error": "gone"})
        self.assertEqual(self.run_op(join(wrong(self.pin), 4)), {"error": "locked"})
        self.assertEqual(self.run_op(join(self.pin, 5)), {"error": "gone"})
        self.assertIsNone(self.sessions.room)

    def test_close_and_expiry_prevent_recreation_but_allow_immediate_new_game(self):
        self.now = 299.5
        self.assertEqual(self.run_op(CREATE)["seconds"], 1)
        self.now = 300
        self.assertTrue(self.sessions.running())
        self.assertIsNone(self.sessions.room)
        self.assertEqual(self.run_op(CREATE), {"error": "gone"})
        next_create = dict(CREATE, request="b" * 32)
        second = self.run_op(next_create)
        self.assertEqual(self.send("close", self.host), {"error": "gone"})
        self.assertEqual(self.send("close", second["token"]), {"state": "closed", "seconds": 0})
        self.assertEqual(self.run_op(next_create), {"error": "gone"})
        self.now = 1799
        self.assertEqual(self.run_op(dict(CREATE, request="d" * 32))["seconds"], 1)
        self.now = 1800
        self.assertFalse(self.sessions.running())
        self.assertIsNone(self.sessions.room)
        self.assertEqual(self.run_op(dict(CREATE, request="e" * 32)), {"error": "gone"})

    def test_invalid_shapes_fail_closed(self):
        for item in (None, [], {}, {"op": []}, dict(CREATE, note="private"), dict(CREATE, code=GUESS),
                     dict(CREATE, request="abc"), dict(CREATE, request="A" * 32),
                     join(123456), join(""), join("１２３４５６"), dict(join(self.pin), extra=42),
                     {"op": "poll", "token": True}, {"op": "reveal", "token": self.host, "code": REVEAL}):
            self.assertEqual(self.run_op(item), {"error": "invalid"})
        self.assertEqual(self.run_op(CREATE), self.created)


class Stream:
    """Exercise the actual HTTP handler using a byte stream, without binding."""
    def __init__(self, payload):
        self.payload = payload
        self.sent = BytesIO()

    def makefile(self, *_):
        return BytesIO(self.payload)

    def settimeout(self, _):
        pass

    def sendall(self, data):
        self.sent.write(data)


class HttpTest(unittest.TestCase):
    def setUp(self):
        folder = Path(__file__).resolve().parents[1] / "web"
        self.server = SimpleNamespace(files=pair.assets(folder), sessions=pair.Sessions(),
                                      address="192.168.1.123:56332")

    def send(self, method="POST", url=pair.ENDPOINT, body=None, headers=None, extra=""):
        body = json.dumps(CREATE).encode() if body is None else body
        base = {"Host": self.server.address, "Origin": "http://" + self.server.address,
                "Content-Type": "application/json; charset=UTF-8", "Content-Length": str(len(body))}
        base.update(headers or {})
        fields = "".join(f"{name}: {value}\r\n" for name, value in base.items() if value is not None)
        stream = Stream(f"{method} {url} HTTP/1.1\r\n{fields}{extra}\r\n".encode() + body)
        pair.Handler(stream, ("192.168.1.124", 9999), self.server)
        response, _, content = stream.sent.getvalue().partition(b"\r\n\r\n")
        return int(response.split()[1]), response, content

    def test_static_entry_is_guest_only(self):
        for path, expected in [("/", pair.ENTRY), ("/%69ndex.html", pair.ENTRY),
                               ("/index.html?guest=1", pair.ENTRY),
                               ("/?guest=1&lite=1&tag=x", pair.ENTRY + "&lite=1")]:
            status, headers, _ = self.send("GET", path)
            self.assertEqual(status, 302)
            self.assertIn(("Location: " + expected + "\r\n").encode(), headers + b"\r\n")
        status, headers, content = self.send("GET", pair.ENTRY)
        self.assertEqual(status, 200)
        self.assertIn(b"connect-src 'self'", headers)
        self.assertIn(b"<!DOCTYPE html>", content)
        self.assertIn(b'Referrer-Policy: same-origin', headers)
        self.assertIn(b'<meta name="referrer" content="same-origin">', content)
        self.assertNotIn(b'content="no-referrer"', content)
        self.assertEqual(self.send("HEAD", pair.ENTRY)[2], b"")
        self.assertEqual(self.send("GET", "/live_pair.py")[0], 404)
        self.assertEqual(self.send("GET", "/%2e%2e/tool/live_pair.py")[0], 404)
        self.assertEqual(self.send("GET", pair.ENDPOINT)[0], 404)
        self.assertEqual(self.send("GET", "/", headers={"Host": "wrong"})[0], 403)

    def test_two_clients_through_handler_without_opening_a_socket(self):
        def post(op, **fields):
            status, _, raw = self.send(body=json.dumps(dict(op=op, **fields)).encode())
            self.assertEqual(status, 200)
            return json.loads(raw)

        owner = post(**CREATE)
        guest = post(**join(owner["pin"]))
        self.assertEqual(guest["code"], INVITE)
        self.assertEqual(post("poll", token=owner["token"])["state"], "joined")
        post("guess", token=guest["token"], code=GUESS)
        self.assertEqual(post("poll", token=owner["token"])["code"], GUESS)
        self.assertNotIn("code", post("poll", token=guest["token"]))
        post("reveal", token=owner["token"], code=REVEAL, consent=True)
        self.assertEqual(post("poll", token=guest["token"])["code"], REVEAL)
        self.assertEqual(post("close", token=guest["token"]), {"state": "closed", "seconds": 0})
        status, _, raw = self.send(body=json.dumps(dict(op="poll", token=owner["token"])).encode())
        self.assertEqual((status, json.loads(raw)), (410, {"error": "gone"}))

    def test_success_and_boundaries(self):
        status, headers, body = self.send()
        self.assertEqual(status, 200)
        self.assertIn(b"Cache-Control: no-store", headers)
        self.assertIn(b"Content-Type: application/json", headers)
        self.assertNotIn(b"Access-Control-Allow-Origin", headers)
        self.assertEqual(json.loads(body)["state"], "waiting")
        for change in ({"Host": None}, {"Host": "localhost"}, {"Origin": None},
                       {"Origin": "http://other.test"}, {"Origin": "null"},
                       {"Content-Type": "text/plain"}, {"Transfer-Encoding": "chunked"},
                       {"Sec-Fetch-Site": "cross-site"}, {"Content-Length": "513"},
                       {"Content-Length": "200"}, {"Content-Length": "-1"}):
            self.assertGreaterEqual(self.send(headers=change)[0], 400)
        for extra in ("Host: other\r\n", "Content-Length: 1\r\n", "Origin: null\r\n"):
            self.assertGreaterEqual(self.send(extra=extra)[0], 400)
        self.assertEqual(self.send(url=pair.ENDPOINT + "?action=create")[0], 403)
        for payload in (b"{}", b"bad", b"\xff", b'{"op":"close","op":"join"}', b"x" * 513):
            self.assertEqual(self.send(body=payload)[0], 400)

    def test_private_address_and_confirmation_required(self):
        for ip in ("192.168.0.123", "10.22.2.2", "172.31.3.2", "172.16.3.1"):
            self.assertTrue(pair.private_ip(ip))
        for ip in ("0.0.0.0", "::", "127.0.0.1", "10.0.0.0", "172.32.1.1", "172.15.1.1",
                   "169.254.1.1", "100.64.1.2", "255.255.255.255", "example.org", "8.8.8.8"):
            self.assertFalse(pair.private_ip(ip))
        fake = {"/index.html": "file", "/main.dart.js": "file"}
        with patch.object(pair, "PairServer") as server, patch.object(pair, "assets", return_value=fake):
            with patch("builtins.input", side_effect=["192.168.1.123", "NO"]), redirect_stdout(StringIO()):
                pair.main()
            server.assert_not_called()


if __name__ == "__main__":
    unittest.main()
