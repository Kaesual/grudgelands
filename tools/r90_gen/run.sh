#!/usr/bin/env bash
# Round 90 lane GEN: one measuring boot with the probe grug_r90_gen_probe (staged by
# PROBE= into the launcher's throwaway game copy; nothing under mods/ changes). The boot
# goes through the shared measuring queue (engine_run.sh: at most two at once, one Lua
# slot each) and tools/luanti_headless.sh (isolated user path, timeout, cleanup). The
# probe shuts the server down itself when its measurement is done; the same probe on the
# unchanged base and on the branch gives the before/after pair.
#
# Usage: tools/r90_gen/run.sh OUT_DIR [LABEL]
#   SEED (default 12345), TIMEOUT (default 330 s), KEEP_WORLD=1 keeps the run directory
#   (path in OUT_DIR/headless.txt); default removes it. LAVA_LIGHT=1, TORCH=1 (below).
# Writes OUT_DIR/probe.txt (the probe's and the generator's lines), headless.txt.
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
out="${1:?usage: run.sh OUT_DIR [LABEL]}"
label="${2:-run}"
mkdir -p "$out"; out="$(cd "$out" && pwd -P)"
cd "$repo"
queue="$HOME/projects/grudgelands-orchestration/r45/engine_run.sh"
# LAVA_LIGHT=1: the probe overrides grug_nether:lava to paramtype "light" (lane
# HAZARD's node is not merged; the start stub's lava gives no light at generation).
probe_dir="$(mktemp -d /tmp/r90gen-probe.XXXXXX)"
trap 'rm -rf "$probe_dir"' EXIT
cp -a "$here/probe/grug_r90_gen_probe" "$probe_dir/"
# TORCH=1: the torch scenario instead of the measurement (the probe's header).
torch=false; [[ "${TORCH:-0}" == 1 ]] && torch=true
printf 'return {measure = %s, torch = %s, lava_light = %s}\n' \
	"$([[ $torch == true ]] && echo false || echo true)" "$torch" \
	"$([[ "${LAVA_LIGHT:-0}" == 1 ]] && echo true || echo false)" \
	>"$probe_dir/grug_r90_gen_probe/config.lua"
set +e
KEEP=1 PROBE="$probe_dir/grug_r90_gen_probe" SEED="${SEED:-12345}" \
	"$queue" "r90gen-$label" "${TIMEOUT:-330}" >"$out/headless.txt" 2>&1
rc=$?
set -e
root="$(sed -n 's/^kept: //p' "$out/headless.txt" | tail -1)"
if [[ -n "$root" && -d "$root" ]]; then
	grep -a '\[r90gen\]\|\[grug_nether\]\|GRUG-SEVERE\|ERROR' "$root/server.log" >"$out/probe.txt" || true
	if [[ "${KEEP_WORLD:-0}" != 1 ]]; then rm -rf "$root"; fi
fi
if pgrep -af '^luanti.bin --server' | grep -F "${root:-/nonexistent}"; then
	echo "WARNING: a server of this run is still running" >&2
fi
cat "$out/headless.txt"
exit $rc
