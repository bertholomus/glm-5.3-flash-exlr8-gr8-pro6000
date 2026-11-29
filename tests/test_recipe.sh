#!/usr/bin/env bash
# Static checks: compose renders, knobs.sh resolves every TUNE, pins agree across files.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "FAIL: $*" >&2; exit 1; }
cp .env.example /tmp/recipe-test.env
for t in speed quality max-quality; do
  v=$(env -i TUNE=$t bash -c '. ./knobs.sh >/dev/null; echo "$VARIANT"')
  case "$t:$v" in speed:bit201|quality:k3|max-quality:k4) echo "ok TUNE=$t -> $v";; *) fail "TUNE=$t -> '$v'";; esac
done
v=$(env -i bash -c '. ./knobs.sh >/dev/null; echo "$VARIANT"'); [ "$v" = bit201 ] || fail "default TUNE -> '$v' (want bit201)"
grep -q '^TUNE=speed$' .env.example || fail ".env.example default is not TUNE=speed"
img=$(grep -oE 'ghcr.io/[a-z0-9/._-]+@sha256:[0-9a-f]{64}' compose.yaml | head -1); [ -n "$img" ] || fail "compose.yaml image not digest-pinned"
python3 - "$img" <<'PY' || fail "kindling.json engine image != compose.yaml"
import json,sys
d=json.load(open("kindling.json")); e=d["engine"]
assert f'{e["image"]}@{e["image_digest"]}' == sys.argv[1] or e["image"] == sys.argv[1], (e, sys.argv[1])
PY
m=$(grep -oE '^MODEL=.*@[0-9a-f]{40}$' .env.example | sed 's/.*@//'); python3 -c "import json,sys;assert json.load(open('kindling.json'))['weights_commit']=='$m'" || fail "weights pin mismatch"
grep -q '6cc6c481eee930a5139619ed919f78726371adbc' .env.example || fail "drafter not pinned to the Apache-2.0 commit"
! grep -rIl -E '/home/|/tank/|192\.168\.|frankennas|home-one' --exclude-dir=.git --exclude=test_recipe.sh . || fail "private path or host name in tree"
echo "ALL PASS"
