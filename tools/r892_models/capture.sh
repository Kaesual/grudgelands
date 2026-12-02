#!/usr/bin/env bash
# Round 89.2 lane MODELS: the three boss bodies in the real client
# (tools/r892_models/grug_probe_r892_models: SHOT, BODY and RESULT lines in
# probe.txt). A copy of tools/r89_halls/capture.sh, its method and isolation:
# the server boots through tools/luanti_headless.sh with the disposable probe
# staged, ONE real Flatpak client connects on a private Xvfb display with its
# own fresh temp dir as LUANTI_USER_PATH and every XDG dir, under
# `timeout --kill-after`.
#
# Usage: XVFB=/path/to/Xvfb tools/r892_models/capture.sh OUT_DIR
#   MODE=load (the load proof: the draft's Seam Mantle, staged from
#   tools/boss_draft/models into the probe, on a throwaway entity) or
#   MODE=proof (default: the game's bodies from grug_mobs.boss_bodies on
#   registered mobs in the three boss rooms),
#   GUI_SCALE (default 1), WIDTH/HEIGHT (default 1600 x 900), SUFFIX=<text>
#   appended to every file name, SETTLE=<seconds> before each shot (default
#   4), SEED=<world seed> (default the production seed),
#   XVFB_DRIVERS=<Mesa DRI dir for Xvfb's GLX> (default /usr/lib64/dri).
#   Run it through the shared Lua queue (one boot). Only the probe's places
#   are generated, and the server generates at most 8 blocks round the camera.
# Writes OUT_DIR/<shot><suffix>.png, OUT_DIR/probe<suffix>.txt and the logs.
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
out="${1:?usage: capture.sh OUT_DIR}"
xvfb="${XVFB:?set XVFB to an Xvfb binary}"
width="${WIDTH:-1600}"; height="${HEIGHT:-900}"
settle="${SETTLE:-4}"
suffix="${SUFFIX:-}"; gui_scale="${GUI_SCALE:-1}"
mode="${MODE:-proof}"
server_timeout=900; client_timeout=890
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"

root="$(mktemp -d /tmp/grudgelands-headless.r892models-XXXXXX)"
cap="$(mktemp -d /tmp/grudgelands-capture.r892models-XXXXXX)"
patchdir="$(mktemp -d /tmp/grudgelands-capture.r892models-patch-XXXXXX)"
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
	grep -ah '\[r892models\]' "$root/server.log" >"$out/probe$suffix.txt" 2>/dev/null || true
	rm -rf "$root" "$cap" "$patchdir"
}
trap cleanup EXIT

# The probe's settings, as a patch to the staged game's minetest.conf: no
# mob spawns in the pictures, the settle time, a bounded generation radius.
mkdir -p "$patchdir/a" "$patchdir/b"
cp "$repo/minetest.conf" "$patchdir/a/minetest.conf"
cp "$repo/minetest.conf" "$patchdir/b/minetest.conf"
cat >>"$patchdir/b/minetest.conf" <<CONF

# Round 89.2 MODELS capture probe
mobs_spawn = false
max_block_generate_distance = 8
r892models_settle = $settle
r892models_mode = $mode
CONF
(cd "$patchdir" && diff -u a/minetest.conf b/minetest.conf >"$patchdir/probe.patch") || true

# The probe, staged in the scratch dir: the load proof carries the draft's
# file and atlas under the probe's own names.
probe="$patchdir/grug_probe_r892_models"
cp -a "$here/grug_probe_r892_models" "$probe"
if [[ "$mode" == load ]]; then
	mkdir -p "$probe/models" "$probe/textures"
	cp "$repo/tools/boss_draft/models/mantle.b3d" "$probe/models/grug_probe_r892_models_mantle.b3d"
	cp "$repo/tools/boss_draft/models/materials.png" "$probe/textures/grug_probe_r892_models_materials.png"
fi

# The Xvfb named in the brief is a Debian build: its GLX looks for the
# software DRI driver on Debian's multiarch path and silently runs without
# GLX on this Fedora host ("GLX is not supported" in the client). Pointing it
# at the host's Mesa drivers turns GLX (llvmpipe) on.
LIBGL_DRIVERS_PATH="${XVFB_DRIVERS:-/usr/lib64/dri}" \
	"$xvfb" ":$display_no" -screen 0 "${width}x${height}x24" -nolisten tcp \
	>"$cap/xvfb.log" 2>&1 &
xvfb_pid=$!
sleep 1

env ROOT="$root" PORT="$port" SEED="${SEED:-3684797457838814663}" PROBE="$probe" \
	GAME_PATCH="$patchdir/probe.patch" \
	"$repo/tools/luanti_headless.sh" "$server_timeout" >"$cap/headless.txt" 2>&1 &
server_pid=$!

for _ in $(seq 1 120); do
	grep -q 'listening on' "$root/server.log" 2>/dev/null && break
	sleep 1
done

mkdir -p "$cap/user" "$cap/xdg/cache" "$cap/xdg/data" "$cap/xdg/config"
cat >"$cap/client.conf" <<CONF
screen_w = $width
screen_h = $height
fullscreen = false
enable_sound = false
viewing_range = 200
fps_max = 20
hud_scaling = $gui_scale
gui_scaling = $gui_scale
enable_dynamic_shadows = false
enable_bloom = false
# the engine's default is false (builtin/settingtypes.txt): the proof draws the boxes
show_entity_selectionbox = true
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
taken=0
while kill -0 "$server_pid" 2>/dev/null; do
	mapfile -t shots < <(grep -ao '\[r892models\] SHOT [A-Za-z0-9_]*' "$root/server.log" 2>/dev/null |
		awk '{print $3}')
	if [[ ${#shots[@]} -gt $taken ]]; then
		name="${shots[$taken]}"
		sleep 1
		import -display ":$display_no" -window root "$out/$name$suffix.png"
		echo "capture: $out/$name$suffix.png"
		echo "$name" >"$root/world/r892models_ack"
		taken=$((taken + 1))
	fi
	grep -q '\[r892models\] shutdown' "$root/server.log" 2>/dev/null && break
	sleep 0.5
done
echo "capture: $taken shots"
grep -ah '\[r892models\] \(BODY\|LOAD\|RESULT\)' "$root/server.log" || true
[[ $taken -gt 0 ]]
