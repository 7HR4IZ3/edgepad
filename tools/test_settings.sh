#!/bin/sh
# Tests the settings window off screen, and that edgepad accepts what it saves. Leaves your settings alone.
# The pictures it takes go to the folder given as $1, if any.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
cp -r settings "$work/"
export XDG_CONFIG_HOME="$work/config"
build/edgepad describe > "$work/settings/tests/describe.json"
status=0
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner \
    -input "$work/settings/tests/tst_settings.qml" > "$work/out" 2>&1 || status=$?
grep -v 'TOML:' "$work/out"
if [ $# -gt 0 ]; then cp "$work"/settings/tests/shot-*.png "$1/"; fi
[ "$status" = 0 ] || exit "$status"
python3 -I - "$work/out" > "$work/new.toml" <<'PY'
import re, sys, urllib.parse
print(urllib.parse.unquote(re.search(r"TOML:(\S+)", open(sys.argv[1]).read())[1]))
PY
build/edgepad save < "$work/new.toml"
build/edgepad describe | python3 -I -c '
import json, sys
c = json.load(sys.stdin)["config"]
assert c["hud"] == "off" and c["accent"] == "#95d5a7" and c["bottom"] == {"slider": "tracks", "step_mm": 25}, c
assert c["left"]["up"] == "echo up" and c["shape"][0]["shape"] == "v", c
assert c["button"][1]["run"] == "notify-send \"hi\" \x27a\\b\x27", c
print("saved settings: ok")'
