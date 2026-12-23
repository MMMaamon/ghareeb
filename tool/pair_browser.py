"""Pipe-only transport for pair_browser.cjs. Never bind a socket."""
import base64
import json
import sys
from io import BytesIO
from pathlib import Path
from types import SimpleNamespace

import live_pair as pair
from test_live_pair import Stream


def request(server, event):
    method = event['method']
    if method not in ('GET', 'POST'):
        raise ValueError
    headers = event['headers']
    body = event['body'].encode('ascii')
    # Chromium adds Host and Content-Length after Playwright interception.
    # Forward Origin/Content-Type from Chromium without modifying them.
    fields = {'host': server.address, 'content-length': str(len(body))}
    for field in ('origin', 'content-type', 'sec-fetch-site'):
        if field in headers:
            fields[field] = headers[field]
    head = ''.join(f'{key}: {value}\r\n' for key, value in fields.items())
    wire = f"{method} {event['path']} HTTP/1.1\r\n{head}\r\n"
    stream = Stream(wire.encode('ascii') + body)
    pair.Handler(stream, ('192.168.1.124', 9999), server)
    head, _, payload = stream.sent.getvalue().partition(b'\r\n\r\n')
    status, *headers = head.decode('ascii').split('\r\n')
    return {'status': int(status.split()[1]),
            'headers': dict(line.split(': ', 1) for line in headers),
            'body': base64.b64encode(payload).decode('ascii')}


def verify_qr(server, event):
    """Compare the actual rendered symbol with independent QR encodings."""
    from PIL import Image
    from reportlab.graphics.barcode import qrencoder
    image = Image.open(BytesIO(base64.b64decode(event['png']))).convert('L')
    expected = 'http://' + server.address + '/'
    symbol = qrencoder.QRCode(3, qrencoder.QRErrorCorrectLevel.Q)
    symbol.addData(qrencoder.QR8bitByte(expected))
    # Version 3 uses 29x29 modules plus a four-module border on every side.
    n = 29 + 8
    scale = min(image.size) // n
    if scale < 2:
        return False
    x = (image.width - scale * n) // 2 + scale // 2
    y = (image.height - scale * n) // 2 + scale // 2
    matrix = [[image.getpixel((x + c * scale, y + r * scale)) < 128
               for c in range(n)] for r in range(n)]
    for mask in range(8):
        symbol.makeImpl(False, mask)
        if all(matrix[r][c] == (4 <= r < n - 4 and 4 <= c < n - 4 and
                                bool(symbol.modules[r - 4][c - 4]))
               for r in range(n) for c in range(n)):
            return True
    return False


def main():
    directory = Path(sys.argv[1]).resolve()
    # Never execute source extracted from a test ZIP.
    if (directory / 'live_pair.py').read_bytes() != Path(pair.__file__).read_bytes():
        sys.exit('Use a package built from this live_pair.py.')
    server = SimpleNamespace(address='192.168.1.123:56332',
                             sessions=pair.Sessions(), files=pair.assets(directory / 'web'))
    for line in sys.stdin:
        event = json.loads(line)
        reply = verify_qr(server, event) if 'png' in event else request(server, event)
        print(json.dumps(reply, separators=(',', ':')), flush=True)


if __name__ == '__main__':
    main()
