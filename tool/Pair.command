#!/bin/sh
# Optional two-device session. live_pair.py prompts for the address and consent.
fail() {
    printf '%s\n' "$1" >&2
    if [ -t 0 ]; then
        printf 'Press Return to close. ' >&2
        read -r ignored
    fi
    exit 1
}

CDPATH='' cd -P "$(dirname "$0")" || fail 'Open Pair.command in the extracted Ghareeb-Local folder.'
if [ ! -f live_pair.py ] || [ ! -f web/index.html ] || [ ! -f web/main.dart.js ]; then
    fail 'Extract the complete Ghareeb-Local.zip folder, then open Pair.command inside it.'
fi

for name in python3 python; do
    runner=$(command -v "$name") || continue
    # Avoid triggering a developer-tools download from the macOS system stub.
    if [ -x /usr/bin/xcode-select ] && [ "${runner%/*}" = /usr/bin ]; then
        /usr/bin/xcode-select -p >/dev/null 2>&1 || continue
    fi
    if "$runner" -I -B -S -c 'import sys; sys.exit(sys.version_info < (3, 9))' >/dev/null 2>&1; then
        printf '%s\n' 'See Live.html for instructions. Find your IPv4 address in Wi-Fi settings.'
        exec "$runner" -I -B -S ./live_pair.py
    fi
done

fail 'Python 3.9 or later is required. Open Live.html for help. With Python available, run python3 live_pair.py from this folder.'
