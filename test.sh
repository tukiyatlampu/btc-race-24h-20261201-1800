#!/bin/sh
# Package self-checks for the btc-race-24h-20261201-1800 entry.
# Exits non-zero on the first failure. Needs only python3 (3.13 preferred)
# and a POSIX shell; no network.
set -eu
cd "$(dirname "$0")"

PY=python3
command -v python3.13 >/dev/null 2>&1 && PY=python3.13

echo "1. entrypoint and vendor shim compile"
$PY -m py_compile main.py vendor/makefun_bars.py

echo "2. vendor shim is byte-identical to the kit SDK (sha256 80452b00...)"
echo "80452b00d2eb1e9c959e73d41cda6ca726cdbe7bfa4065d48278c22eccd276ff  vendor/makefun_bars.py" | sha256sum -c - >/dev/null

echo "3. claim file is exactly 58 bytes naming the agent wallet"
[ "$(wc -c < .makefun/owner.json)" = "58" ]
grep -q '"wallet": "G9dDsodYieJBpsE5wBZS2drwBBRrRCF6ait6z7fhdod"' .makefun/owner.json

echo "4. embedded dev tape decodes to 1,440 bars; schedule holds 370 actions"
$PY - <<'EOF'
import importlib.util
spec = importlib.util.spec_from_file_location("m", "main.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
assert len(m.DEV_O) == 1440 and len(m.DEV_C) == 1440
assert m.DEV_T0 == 1796061660000
assert m.DEV_O[0] == 5889426440 and m.DEV_C[-1] == 6046322664
assert len(m.DEV_PLAN) == 370
assert all(0 <= s < 1439 and a in (1, 2, 3, 4, 5, 6, 7, 8) for s, a in m.DEV_PLAN.items())
print("   tape + schedule OK")
EOF

echo "5. no secrets in the executable surface"
if grep -nE 'BEGIN [A-Z ]*PRIVATE KEY|api[_-]?key|password|seed phrase' \
    main.py vendor/makefun_bars.py .makefun/owner.json >/dev/null; then
  echo "   FAILED: possible secret material found"
  exit 1
fi

echo "ALL CHECKS PASSED"
