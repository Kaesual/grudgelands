#!/usr/bin/env bash
# Round 91 VENT: a buried worm's rim as one real client sees it (the user's re-test of
# 2026-12-02: "the spikes stick out of the ground"; the probe tools/r91_vent/grug_probe_r91_vent:
# a Worm Nest's own worm, one risen from a sac, a field worm, each from four nodes at eye height
# and from above, in the game's light and brightened; then the nest's worm waking, rising,
# sinking and its rim back as a burst of frames). A copy of tools/r91_nest/capture.sh with its
# method and isolation: the server boots through tools/luanti_headless.sh with the disposable
# probe staged and a patch to the staged game's settings only, ONE real Flatpak client
# connects on a private Xvfb display with its own fresh temp dir as LUANTI_USER_PATH and every
# XDG dir, under `timeout --kill-after`. The personal ~/.var/app/org.luanti.luanti is never
# touched and nothing is drawn on the user's desktop. The probe logs "SHOT <name>" when a view
# is ready; this script takes the screenshot and writes the name into <world>/r91vent_ack. For
# "BURST <name>" it writes "<name>:start", shoots BURST_SECONDS of frames <name>_NN.png and
# then writes the name.
#
# Usage: XVFB=/path/to/Xvfb tools/r91_vent/capture.sh OUT_DIR
#   WIDTH/HEIGHT (default 1280 x 720), SETTLE=<seconds> (default 8), SEED (default 12345),
#   BURST_SECONDS (default 4), XVFB_DRIVERS=<Mesa DRI dir> (default /usr/lib64/dri).
#   Run it through the shared Lua queue (two slots: the server and the client).
# Writes OUT_DIR/<shot>.png, OUT_DIR/probe.txt and the logs.
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
out="${1:?usage: capture.sh OUT_DIR}"
xvfb="${XVFB:?set XVFB to an Xvfb binary}"
width="${WIDTH:-1280}"; height="${HEIGHT:-720}"
settle="${SETTLE:-8}"
burst="${BURST_SECONDS:-4}"
suffix=""; gui_scale=1
server_timeout=1500; client_timeout=1490
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"
root="$(mktemp -d /tmp/grudgelands-headless.r91vent-XXXXXX)"
cap="$(mktemp -d /tmp/grudgelands-capture.r91vent-XXXXXX)"
patchdir="$(mktemp -d /tmp/grudgelands-capture.r91vent-patch-XXXXXX)"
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
	cp "$root/server.log" "$out/server$suffix.log" 2>/dev/null || true
	cp "$cap/client.log" "$out/client$suffix.log" 2>/dev/null || true
	cp "$cap/headless.txt" "$out/headless$suffix.txt" 2>/dev/null || true
	grep -ah '\[r91vent\]\|GRUG-SEVERE\|ERROR' "$root/server.log" >"$out/probe$suffix.txt" 2>/dev/null || true
	rm -rf "$root" "$cap" "$patchdir"
}
trap cleanup EXIT

# The probe's settings, as one patch to the staged game: no mob spawns in the pictures, the
# settle time.
mkdir -p "$patchdir/a" "$patchdir/b"
cp "$repo/minetest.conf" "$patchdir/a/minetest.conf"
cp "$repo/minetest.conf" "$patchdir/b/minetest.conf"
cat >>"$patchdir/b/minetest.conf" <<CONF

# Round 91 VENT capture probe
mobs_spawn = false
r91vent_auto = true
r91vent_settle = $settle
CONF
(cd "$patchdir" && diff -ruN a b >"$patchdir/probe.patch") || true

# The Xvfb named in the brief is a Debian build: its GLX looks for the
# software DRI driver on Debian's multiarch path and silently runs without
# GLX on this Fedora host ("GLX is not supported" in the client). Pointing it
# at the host's Mesa drivers turns GLX (llvmpipe) on.
LIBGL_DRIVERS_PATH="${XVFB_DRIVERS:-/usr/lib64/dri}" \
	"$xvfb" ":$display_no" -screen 0 "${width}x${height}x24" -nolisten tcp \
	>"$cap/xvfb.log" 2>&1 &
xvfb_pid=$!
sleep 1

env ROOT="$root" PORT="$port" SEED="${SEED:-12345}" PROBE="$here/grug_probe_r91_vent" \
	GAME_PATCH="$patchdir/probe.patch" \
	"$repo/tools/luanti_headless.sh" "$server_timeout" >"$cap/headless.txt" 2>&1 &
server_pid=$!

for _ in $(seq 1 540); do
	grep -q 'listening on' "$root/server.log" 2>/dev/null && break
	sleep 1
done

mkdir -p "$cap/user" "$cap/xdg/cache" "$cap/xdg/data" "$cap/xdg/config"
cat >"$cap/client.conf" <<CONF
screen_w = $width
screen_h = $height
fullscreen = false
enable_sound = false
viewing_range = 100
fps_max = 20
hud_scaling = $gui_scale
gui_scaling = $gui_scale
enable_dynamic_shadows = false
enable_bloom = false
node_highlighting = none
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
		--name grugcap --config "$cap/client.conf" \
		--logfile "$cap/client.log" >"$cap/client.console.log" 2>&1 &
client_pid=$!

# Take every shot the probe announces, in order, until it shuts down.
taken=0; bursts=0
while kill -0 "$server_pid" 2>/dev/null; do
	mapfile -t shots < <(grep -ao '\[r91vent\] SHOT [A-Za-z0-9_]*' "$root/server.log" 2>/dev/null |
		awk '{print $3}')
	if [[ ${#shots[@]} -gt $taken ]]; then
		name="${shots[$taken]}"
		sleep 1
		import -display ":$display_no" -window root "$out/$name$suffix.png"
		echo "capture: $out/$name$suffix.png"
		echo "$name" >"$root/world/r91vent_ack"
		taken=$((taken + 1))
	fi
	mapfile -t burst_names < <(grep -ao '\[r91vent\] BURST [A-Za-z0-9_]*' "$root/server.log" 2>/dev/null |
		awk '{print $3}')
	if [[ ${#burst_names[@]} -gt $bursts ]]; then
		name="${burst_names[$bursts]}"
		echo "$name:start" >"$root/world/r91vent_ack"
		end=$(( $(date +%s%N) + burst * 1000000000 ))
		k=0
		while [[ $(date +%s%N) -lt $end ]]; do
			printf -v frame '%s_%02d' "$name" "$k"
			import -display ":$display_no" -window root "$out/$frame$suffix.png"
			echo "$frame $(date +%s.%N)" >>"$out/$name.times"
			k=$((k + 1))
		done
		echo "capture: burst $name, $k frames"
		echo "$name" >"$root/world/r91vent_ack"
		bursts=$((bursts + 1))
	fi
	grep -q '\[r91vent\] shutdown' "$root/server.log" 2>/dev/null && break
	sleep 0.5
done
echo "capture: $taken shots, $bursts bursts"
grep -ah '\[r91vent\]' "$root/server.log" | grep -v ' SHOT ' || true
[[ $taken -gt 0 ]]
