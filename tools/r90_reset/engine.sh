#!/usr/bin/env bash
# Round 90 lane RESET engine test: the Nether reset on a test world, and its
# two half-failures. Seven boots of one isolated world through
# tools/luanti_headless.sh with the disposable probe
# tools/r90_reset/grug_probe_r90_reset (never shipped) and, in boots 1 and 2,
# two real network clients (tools/r43_it/client.py: "deep" and "surface").
# Between boots, with the server stopped, the platform's part on the world's
# SQLite map (the runner's backend; new format, columns x, y, z):
#   boot 1  fresh world (seed 42): band blocks and the probe's Nether state,
#           the two characters saved (deep in the band, surface above it)
#   op      DELETE FROM blocks WHERE y <= -313, grug_reset_nether = 1
#   boot 2  the reset: state cleared, deep sent home, surface catches up
#   op      grug_reset_nether = 2, nothing deleted (half-failure one)
#   boot 3  the game stops itself: [GRUG-SEVERE] "still there"
#   op      nothing (a plain restart without the repair)
#   boot 4  stops again, its clears run again
#   op      the delete, the setting kept at 2 (the repair)
#   boot 5  applies the reset and plays on
#   op      the delete, the setting kept at 2 (half-failure two)
#   boot 6  reported [GRUG-SEVERE] "not raised", plays on
#   op      grug_reset_nether = 3, nothing deleted (a raise-only repair)
#   boot 7  the game stops itself: [GRUG-SEVERE] "still there"
# The setting reaches the staged game as a disposable patch of its
# minetest.conf, never the repository's. Copies the logs and the probe's lines
# to OUT_DIR, removes the run directory and exits 0 only when every boot's
# probe reports "RESULT PASS", boots 3, 4, 6 and 7 carry their severe line,
# boots 3, 4 and 7 stopped themselves (the probe checks it) and
# stopped before their timeout, and the seed survived.
#
# Usage: tools/r90_reset/engine.sh OUT_DIR
#   Run it through the shared queue (one slot):
#   ~/projects/grudgelands-orchestration/r45/lua_run.sh r90-reset 1 tools/r90_reset/engine.sh OUT
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
out="${1:?usage: engine.sh OUT_DIR}"
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"
probe="$here/grug_probe_r90_reset"
root="$(mktemp -d /tmp/grudgelands-headless.XXXXXX)"
cleanup() {
	pkill -TERM -f "^luanti.bin --server --gameid grudgelands --world $root/" 2>/dev/null || true
	if [[ "$root" == /tmp/grudgelands-headless.?* && -d "$root" ]]; then rm -rf "$root"; fi
	# The runner keeps a stopped boot's small evidence there (boots 3, 4, 6, 7
	# log ERROR lines on purpose); OUT_DIR holds the same logs.
	local kept="/tmp/grudgelands-headless-failed/$(basename "$root")"
	if [[ -d "$kept" ]]; then rm -rf "$kept"; fi
}
trap cleanup EXIT
port="$(python3 -c 'import socket; s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"

# The staged game's minetest.conf with grug_reset_nether = $1, as a patch.
setting_patch() {
	local file="$out/minetest.conf.nether$1"
	{ cat "$repo/minetest.conf"; printf '\n# The platform raises this for a Nether reset.\ngrug_reset_nether = %s\n' "$1"; } >"$file"
	diff -u --label a/minetest.conf --label b/minetest.conf "$repo/minetest.conf" "$file" \
		>"$out/nether$1.patch" || true
	rm -f "$file"
	printf '%s' "$out/nether$1.patch"
}

# The platform's delete, on the stopped world.
delete_band() {
	python3 - "$root/world/map.sqlite" <<'PY' | tee -a "$out/ops.txt"
import sqlite3, sys
db = sqlite3.connect(sys.argv[1])
columns = [row[1] for row in db.execute("PRAGMA table_info(blocks)")]
if columns[:3] != ["x", "y", "z"]:
    sys.exit("map.sqlite has the columns %s, not the format x, y, z" % columns)
before = db.execute("SELECT COUNT(*) FROM blocks WHERE y <= -313").fetchone()[0]
total = db.execute("SELECT COUNT(*) FROM blocks").fetchone()[0]
db.execute("DELETE FROM blocks WHERE y <= -313")
db.commit()
after = db.execute("SELECT COUNT(*) FROM blocks").fetchone()[0]
print("delete: %d band blocks of %d, %d blocks left" % (before, total, after))
PY
}

# One boot: $1 number, $2 timeout, $3 the patch or "", $4 clients (1/0).
boot() {
	local n="$1" timeout_s="$2" patch="$3" clients="$4" log pid rc
	log="$root/server.log"; [[ $n -gt 1 ]] && log="$root/server.$n.log"
	set +e
	ROOT="$root" PROBE="$probe" PORT="$port" SEED=42 GAME_PATCH="$patch" \
		"$repo/tools/luanti_headless.sh" "$timeout_s" >"$out/boot$n.txt" 2>&1 &
	pid=$!
	set -e
	if [[ "$clients" == 1 ]]; then
		for _ in $(seq 1 120); do
			grep -q 'listening on' "$log" 2>/dev/null && break
			sleep 1
		done
		(cd "$repo/tools/r43_it" && python3 -B -c '
import sys, threading, client
port = int(sys.argv[1])
def one(name, stay):
    try:
        print(client.join(port, name, stay), flush=True)
    except Exception as err:
        print("%s: %s" % (name, err), flush=True)
threads = [threading.Thread(target=one, args=("deep", 14.0)),
           threading.Thread(target=one, args=("surface", 6.0))]
for t in threads: t.start()
for t in threads: t.join()
' "$port") >"$out/clients$n.txt" 2>&1 || true
	fi
	set +e
	wait "$pid"
	rc=$?
	set -e
	cp "$log" "$out/boot$n.log"
	grep -h '\[r90_reset_probe\]\|\[grug_core\] Nether reset\|\[grug_classes\] Nether reset\|GRUG-SEVERE' \
		"$out/boot$n.log" >"$out/probe$n.txt" || true
	echo "boot $n: runner status $rc" | tee -a "$out/ops.txt"
}

seed() { grep -h '^seed' "$root/world/map_meta.txt"; }

boot 1 260 "" 1
seed_before="$(seed)"
delete_band
boot 2 200 "$(setting_patch 1)" 1
echo "raise only: grug_reset_nether = 2" >>"$out/ops.txt"
boot 3 90 "$(setting_patch 2)" 0
echo "restart without the repair" >>"$out/ops.txt"
boot 4 90 "$(setting_patch 2)" 0
delete_band
boot 5 90 "$(setting_patch 2)" 0
delete_band
boot 6 90 "$(setting_patch 2)" 0
echo "raise only: grug_reset_nether = 3" >>"$out/ops.txt"
boot 7 90 "$(setting_patch 3)" 0
seed_after="$(seed)"

status=0
for n in 1 2 3 4 5 6 7; do
	grep -q 'RESULT PASS' "$out/probe$n.txt" || { echo "boot $n: no RESULT PASS"; status=1; }
done
for n in 3 4 7; do
	grep -q 'GRUG-SEVERE.*still there although grug_reset_nether was raised' "$out/probe$n.txt" ||
		{ echo "boot $n: no severe line"; status=1; }
done
grep -q 'GRUG-SEVERE.*deleted but grug_reset_nether was not raised' "$out/probe6.txt" ||
	{ echo "boot 6: no severe line"; status=1; }
for n in 1 2 5; do
	if grep -q 'GRUG-SEVERE' "$out/probe$n.txt"; then echo "boot $n: a severe line"; status=1; fi
done
[[ "$seed_before" == "$seed_after" ]] || { echo "the seed changed"; status=1; }
cat "$out/ops.txt"
cat "$out"/probe*.txt | grep -v ' ok   ' || true
echo "seed before: $seed_before / after: $seed_after"
if [[ $status -eq 0 ]]; then echo "r90 reset engine: PASS"; else echo "r90 reset engine: FAIL"; fi
exit $status
