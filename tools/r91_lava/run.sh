#!/usr/bin/env bash
# Round 91 lane LAVA: the demonic lava's engine run (disposable; nothing here
# ships). Two boots on one world, each through the measuring queue
# (~/projects/grudgelands-orchestration/r45/engine_run.sh, which runs
# tools/luanti_headless.sh) with the probe grug_probe_r91_lava staged (PROBE=)
# and its scenario as a GAME_PATCH to the staged game's minetest.conf; the
# personal ~/.var/app/org.luanti.luanti is never touched.
#   boot a: the stand-in arena, the height grid, the idle step, the path, three
#           flows, the writer at the cap, a full drain, the restore after an
#           unload, then a shutdown with lava lying (the live set is lost)
#   boot b: the restore after the restart (the sweep at the first activation)
# Usage (from the worktree root): tools/r91_lava/run.sh OUT_DIR
# Writes OUT_DIR/probe_a.txt, probe_b.txt (the probe's lines) and the
# launcher's summaries; removes its run directory at the end.
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
out="${1:?usage: run.sh OUT_DIR}"
mkdir -p "$out"; out="$(cd "$out" && pwd -P)"
queue=/home/jan/projects/grudgelands-orchestration/r45/engine_run.sh
cd "$repo"

root="$(mktemp -d /tmp/grudgelands-headless.r91lava-XXXXXX)"
patchdir="$(mktemp -d /tmp/grudgelands-capture.r91lava-patch-XXXXXX)"
cleanup() {
	pgrep -fa "^luanti.bin --server --gameid grudgelands --world $root/" || true
	rm -rf "$root" "$patchdir"
}
trap cleanup EXIT

for boot in a b; do
	rm -rf "$patchdir/a" "$patchdir/b"
	mkdir -p "$patchdir/a" "$patchdir/b"
	cp "$repo/minetest.conf" "$patchdir/a/minetest.conf"
	cp "$repo/minetest.conf" "$patchdir/b/minetest.conf"
	cat >>"$patchdir/b/minetest.conf" <<CONF

# Round 91 LAVA probe (staged game only)
r91lava_scenario = $boot
mobs_spawn = false
CONF
	(cd "$patchdir" && diff -u a/minetest.conf b/minetest.conf >"$patchdir/probe.patch") || true
	t=300; [[ "$boot" == b ]] && t=150
	set +e
	ROOT="$root" PROBE="$here/grug_probe_r91_lava" GAME_PATCH="$patchdir/probe.patch" \
		SEED="${SEED:-42}" "$queue" "r91lava-$boot" "$t" >"$out/headless_$boot.txt" 2>&1
	set -e
	log="$(ls -t "$root"/server*.log | grep -v console | head -1)"
	grep -a '\[r91lava\]\|GRUG-SEVERE\|ERROR' "$log" >"$out/probe_$boot.txt" 2>/dev/null || true
	tail -n 3 "$out/headless_$boot.txt"
done
grep -ah ' FAIL \|SCENARIO ERROR' "$out"/probe_*.txt || echo "run: no FAIL line"
