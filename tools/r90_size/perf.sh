#!/usr/bin/env bash
# Round 90 SIZE part B: the performance report's engine runs. One boot with a fresh world
# and ONE real client taken through the phases of the probe
# tools/r90_size/grug_probe_r90_size_perf (an ordinary deep cave, the Nether's largest
# cavern, a spiral ramp walked down, a Nether chunk column generated), then a second boot
# of the same world alone (a later start: the proofs' stored result). tools/r90_gen/
# capture.sh's method and isolation: the server boots through tools/luanti_headless.sh
# with the disposable probe staged, the Flatpak client connects on a private Xvfb display
# with its own fresh temp dir as LUANTI_USER_PATH and every XDG dir, under
# `timeout --kill-after`; the personal ~/.var/app/org.luanti.luanti is never touched.
# The client logs its profiler every 2 s (frames counted and the mean frame update).
#
# Usage: XVFB=/path/to/Xvfb tools/r90_size/perf.sh OUT_DIR
#   SHOTS=1 also takes three views for the page after the measured phases;
#   GAME_REPO=<checkout> boots another tree's game (the size before, for comparison) with
#   this probe; SEED (default 12345); WIDTH/HEIGHT (1280 x 720); XVFB_DRIVERS.
#   Run it through the shared Lua queue (two slots: the server and the client).
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "${GAME_REPO:-$here/../..}" && pwd -P)"
out="${1:?usage: perf.sh OUT_DIR}"
xvfb="${XVFB:?set XVFB to an Xvfb binary}"
width="${WIDTH:-1280}"; height="${HEIGHT:-720}"
server_timeout=420; client_timeout=410
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"

root="$(mktemp -d /tmp/grudgelands-headless.r90sz-XXXXXX)"
cap="$(mktemp -d /tmp/grudgelands-capture.r90sz-XXXXXX)"
patchdir="$(mktemp -d /tmp/grudgelands-capture.r90sz-patch-XXXXXX)"
display_no=$((90 + RANDOM % 900))
while [[ -e "/tmp/.X11-unix/X$display_no" || -e "/tmp/.X$display_no-lock" ]]; do
	display_no=$((display_no + 1))
done
port=$((30000 + (RANDOM * 32768 + RANDOM) % 10000))
xvfb_pid=""; server_pid=""; client_pid=""

cleanup() {
	pkill -TERM -f "luanti.bin --go .*--logfile $cap/" 2>/dev/null || true
	pkill -TERM -f "^luanti.bin --server --gameid grudgelands --world $root/" 2>/dev/null || true
	sleep 1
	pkill -KILL -f "luanti.bin --go .*--logfile $cap/" 2>/dev/null || true
	pkill -KILL -f "^luanti.bin --server --gameid grudgelands --world $root/" 2>/dev/null || true
	[[ -n "$client_pid" ]] && wait "$client_pid" 2>/dev/null || true
	[[ -n "$server_pid" ]] && wait "$server_pid" 2>/dev/null || true
	[[ -n "$xvfb_pid" ]] && kill "$xvfb_pid" 2>/dev/null || true
	[[ -n "$xvfb_pid" ]] && wait "$xvfb_pid" 2>/dev/null || true
	cp "$cap/client.log" "$out/client.log" 2>/dev/null || true
	cp "$cap/headless.txt" "$out/headless.txt" 2>/dev/null || true
	cp "$cap/headless2.txt" "$out/headless2.txt" 2>/dev/null || true
	rm -rf "$root" "$cap" "$patchdir"
}
trap cleanup EXIT

patch_with() {
	mkdir -p "$patchdir/a" "$patchdir/b"
	cp "$repo/minetest.conf" "$patchdir/a/minetest.conf"
	cp "$repo/minetest.conf" "$patchdir/b/minetest.conf"
	printf '\n# Round 90 SIZE perf probe\nmobs_spawn = false\n%s\n' "$1" >>"$patchdir/b/minetest.conf"
	(cd "$patchdir" && diff -u a/minetest.conf b/minetest.conf >"$patchdir/$2") || true
}
patch_with "r90sz_auto = true
r90sz_shots = ${SHOTS:+true}" probe.patch
patch_with "r90sz_quit = true" quit.patch

LIBGL_DRIVERS_PATH="${XVFB_DRIVERS:-/usr/lib64/dri}" \
	"$xvfb" ":$display_no" -screen 0 "${width}x${height}x24" -nolisten tcp \
	>"$cap/xvfb.log" 2>&1 &
xvfb_pid=$!
sleep 1

t_boot=$(date +%s.%N)
env ROOT="$root" PORT="$port" SEED="${SEED:-12345}" PROBE="$here/grug_probe_r90_size_perf" \
	GAME_PATCH="$patchdir/probe.patch" \
	"$repo/tools/luanti_headless.sh" "$server_timeout" >"$cap/headless.txt" 2>&1 &
server_pid=$!
for _ in $(seq 1 400); do
	grep -q 'listening on' "$root/server.log" 2>/dev/null && break
	sleep 1
done
t_listen=$(date +%s.%N)
echo "perf: first start to listening $(echo "$t_listen - $t_boot" | bc) s (1 s steps)"

mkdir -p "$cap/user" "$cap/xdg/cache" "$cap/xdg/data" "$cap/xdg/config"
cat >"$cap/client.conf" <<CONF
screen_w = $width
screen_h = $height
fullscreen = false
enable_sound = false
viewing_range = 100
fps_max = 60
enable_dynamic_shadows = false
enable_bloom = false
profiler_print_interval = 2
debug_log_level = info
CONF
timeout --kill-after=5 "$client_timeout" \
	env -u WAYLAND_DISPLAY DISPLAY=":$display_no" \
	flatpak run --command=luanti --socket=x11 --nosocket=wayland \
		--filesystem="$cap" \
		--env=DISPLAY=":$display_no" \
		--env=SDL_VIDEODRIVER=x11 \
		--env=__GLX_VENDOR_LIBRARY_NAME=mesa \
		--env=LIBGL_ALWAYS_SOFTWARE=1 \
		--env=LUANTI_USER_PATH="$cap/user" \
		--env=XDG_CACHE_HOME="$cap/xdg/cache" \
		--env=XDG_DATA_HOME="$cap/xdg/data" \
		--env=XDG_CONFIG_HOME="$cap/xdg/config" \
		--env=LC_ALL=C \
		org.luanti.luanti --go --address 127.0.0.1 --port "$port" \
		--name grugperf --config "$cap/client.conf" \
		--logfile "$cap/client.log" >"$cap/client.console.log" 2>&1 &
client_pid=$!

# take every shot the probe announces (SHOTS=1), until it shuts down
taken=0
while kill -0 "$server_pid" 2>/dev/null; do
	mapfile -t shots < <(grep -ao '\[r90sz\] SHOT [A-Za-z0-9_]*' "$root/server.log" 2>/dev/null |
		awk '{print $3}')
	if [[ ${#shots[@]} -gt $taken ]]; then
		name="${shots[$taken]}"
		sleep 1
		import -display ":$display_no" -window root "$out/$name.png"
		echo "$name" >"$root/world/r90sz_ack"
		taken=$((taken + 1))
	fi
	grep -q '\[r90sz\] shutdown' "$root/server.log" 2>/dev/null && break
	sleep 0.5
done
sleep 3
pkill -TERM -f "luanti.bin --go .*--logfile $cap/" 2>/dev/null || true
wait "$server_pid" 2>/dev/null || true
cp "$root/server.log" "$out/server.log" 2>/dev/null || true
# the second start of the same world, alone
env ROOT="$root" PORT="$port" PROBE="$here/grug_probe_r90_size_perf" \
	GAME_PATCH="$patchdir/quit.patch" \
	"$repo/tools/luanti_headless.sh" 240 >"$cap/headless2.txt" 2>&1 || true
cp "$root/server.2.log" "$out/server2.log" 2>/dev/null || true
grep -ah '\[r90sz\]\|\[grug_nether\] level\|walk grid of floor\|\[grug_mobs\] nether:\|GRUG-SEVERE\|ERROR' \
	"$out/server.log" >"$out/probe.txt" 2>/dev/null || true
echo "---- second start" >>"$out/probe.txt"
grep -ah '\[r90sz\]\|\[grug_nether\] level\|walk grid of floor\|\[grug_mobs\] nether:\|GRUG-SEVERE\|ERROR' \
	"$out/server2.log" >>"$out/probe.txt" 2>/dev/null || true
cat "$out/probe.txt"
