#!/usr/bin/env bash
# Round 90 lane ENTRY: the rift portal's placement search on the rift site of
# each given world seed, one short headless boot per seed without a client
# (tools/luanti_headless.sh with the disposable probe grug_probe_r90_entry_site).
# Writes OUT_DIR/<seed>.log (the probe's lines) and prints each RESULT line.
# Run it through the shared queue (one slot: the boots run one after another).
#
# Usage: tools/r90_entry/sites.sh OUT_DIR SEED...
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
out="${1:?usage: sites.sh OUT_DIR SEED...}"; shift
mkdir -p "$out"
for seed in "$@"; do
	root="$(mktemp -d /tmp/grudgelands-headless.r90site-XXXXXX)"
	env ROOT="$root" SEED="$seed" PROBE="$here/grug_probe_r90_entry_site" \
		"$repo/tools/luanti_headless.sh" 300 >"$out/$seed.headless.txt" 2>&1 || true
	grep -a '\[r90site\]\|GRUG-SEVERE\|ERROR' "$root/server.log" >"$out/$seed.log" 2>/dev/null || true
	rm -rf "$root"
	grep -a 'RESULT' "$out/$seed.log" | sed "s/^/seed $seed: /" || echo "seed $seed: no result"
done
