#!/usr/bin/env bash
# Run from the repository root in a clean checkout. Builds and stages only.
# bash tool/build_cloudflare.sh D1_DATABASE_ID EXPECTED_WORKER_SHA256 [--stage-only]
# --stage-only uses the existing production build/web for local verification.
set -euo pipefail
if [[ $# -lt 2 || $# -gt 3 || ! $1 =~ ^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$ ||
      ! $2 =~ ^[0-9a-f]{64}$ || ( $# -eq 3 && $3 != --stage-only ) ]]; then
  echo 'Expected D1 database UUID, Worker SHA-256 and optional --stage-only' >&2
  exit 2
fi
for target in dist wrangler.json .gh-release; do
  if [[ -e $target || -L $target ]]; then
    echo "Already exists: $target. Use a clean checkout." >&2
    exit 1
  fi
done

host=ghareeb.momomaabosh-a81.workers.dev
if [[ $# == 2 ]]; then
  sdk=$(mktemp -d)
  trap 'rm -rf -- "$sdk"' EXIT
  git clone -q -b 3.38.5 --depth 1 https://github.com/flutter/flutter.git "$sdk"
  test "$(git -C "$sdk" rev-parse HEAD)" = f6ff1529fd6d8af5f706051d9251ac9231c83407
  export PATH="$sdk/bin:$PATH" CI=true FLUTTER_SUPPRESS_ANALYTICS=true
  flutter pub get --enforce-lockfile
  flutter build web --release --no-wasm-dry-run --no-web-resources-cdn \
    --pwa-strategy=none --no-pub --dart-define=GHAREEB_DEMO=true \
    --dart-define=GHAREEB_HOST="$host"
fi

python3 tool/stage_site.py build/web dist/client --origin "https://$host/"
python3 tool/build_worker.py .gh-release
mv .gh-release/dist/server dist/server
echo "$2  dist/server/index.js" | sha256sum -c -
python3 - "$1" <<'PY'
import json
from pathlib import Path
import sys
from tool.stage_cloudflare import describe

Path("dist/client/_headers").write_text(describe(Path("."))["headers"])
config = {
    "name": "ghareeb",
    "main": "dist/server/index.js",
    "compatibility_date": "2026-12-01",
    "workers_dev": True,
    "preview_urls": False,
    "keep_vars": True,
    "assets": {"directory": "./dist/client", "binding": "ASSETS", "run_worker_first": False},
    "d1_databases": [{"binding": "DB", "database_name": "ghareeb-db", "database_id": sys.argv[1]}],
}
with Path("wrangler.json").open("x") as out:
    json.dump(config, out, separators=(",", ":"))
PY
