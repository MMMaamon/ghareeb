"""Describe a staged release for a Cloudflare Worker with static assets.

python3 tool/stage_cloudflare.py /path/to/release output.json

Reads dist/client, dist/server/index.js and drizzle. The result holds no
secret: the upload manifest, the response headers, the Worker and the ordered
D1 statements. Files are served without running the Worker, so the headers
that edge/index.js adds elsewhere are declared here.
"""
from base64 import b64encode
from hashlib import sha256
import json
from pathlib import Path

PAGE = {
    'Content-Security-Policy': "frame-ancestors 'self'; object-src 'none'; base-uri 'self'; form-action 'self'",
    'Permissions-Policy': 'camera=(), microphone=(), geolocation=(), payment=(), usb=()',
}
EVERY = {
    'Referrer-Policy': 'no-referrer',
    'Strict-Transport-Security': 'max-age=31536000',
    'X-Content-Type-Options': 'nosniff',
}


def digest(path: Path) -> str:
    # The form Cloudflare documents for direct uploads.
    return sha256(b64encode(path.read_bytes()) + path.suffix[1:].encode()).hexdigest()[:32]


def describe(release: Path) -> dict:
    client = release / 'dist/client'
    number = json.loads((client / 'version.json').read_text())['build_number']
    files = sorted(p for p in client.rglob('*') if p.is_file())
    if not (client / 'index.html').is_file() or not files:
        raise ValueError('Expected a staged client')
    rules = {
        '/*': EVERY,
        '/': PAGE,
        # A release never changes the files under its own number.
        f'/ghareeb-{int(number):03d}/*': {'Cache-Control': 'public, max-age=31536000, immutable'},
        '/gh-worker-73.js': {'Service-Worker-Allowed': '/'},
    }
    headers = '\n'.join(
        '\n'.join([path, *(f'  {name}: {value}' for name, value in values.items())])
        for path, values in rules.items()) + '\n'
    statements = [
        part.strip()
        for path in sorted((release / 'drizzle').glob('*.sql'))
        for part in path.read_text(encoding='utf-8').split('--> statement-breakpoint')
        if part.strip()]
    return {
        'manifest': {'/' + p.relative_to(client).as_posix(): {'hash': digest(p), 'size': p.stat().st_size} for p in files},
        'headers': headers,
        'sql': statements,
        'worker': (release / 'dist/server/index.js').read_text(encoding='utf-8'),
    }


if __name__ == '__main__':
    import sys
    Path(sys.argv[2]).write_text(json.dumps(describe(Path(sys.argv[1])), ensure_ascii=False), encoding='utf-8')
