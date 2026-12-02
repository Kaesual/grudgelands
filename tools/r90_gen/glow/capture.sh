#!/usr/bin/env bash
# Round 90 GEN2: screenshots of the glowing rock for the user's pick (the same three places,
# a large cavern, a way's mouth, a stairwell, without and with a torch, at one density a
# run), with the probe tools/r90_gen/glow/grug_probe_r90_glow. A copy of
# tools/r90_gen/capture.sh with its method and isolation: the server boots through
# tools/luanti_headless.sh with the disposable probe staged and a patch to the staged game
# only (the probe's settings, and the layout's `glow` default set to GLOW), ONE real Flatpak
# client connects on a private Xvfb display with its own fresh temp dir as
# LUANTI_USER_PATH and every XDG dir, under `timeout --kill-after`. The personal
# ~/.var/app/org.luanti.luanti is never touched and nothing is drawn on the user's desktop.
# The probe logs "SHOT <name>" when a view is ready; this script takes the screenshot and
# writes the name into <world>/r90gl_ack.
#
# Usage: XVFB=/path/to/Xvfb GLOW=<off|thin|middle|dense> [LIGHT=<1..14>] tools/r90_gen/glow/capture.sh OUT_DIR
#   LIGHT sets the glowing node's light (layout.lua N.GLOW_LIGHT) in the staged game only
#   (default: the shipped one).
#   WIDTH/HEIGHT (default 1280 x 720), SETTLE=<seconds> after each move (default 6),
#   SEED (default 12345), XVFB_DRIVERS=<Mesa DRI dir> (default /usr/lib64/dri).
#   Run it through the shared Lua queue (two slots: the server and the client).
# Writes OUT_DIR/<place>[_torch]_<GLOW>[_l<LIGHT>].png, OUT_DIR/probe_<GLOW>[_l<LIGHT>].txt and the logs.
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../../.." && pwd -P)"
out="${1:?usage: capture.sh OUT_DIR}"
xvfb="${XVFB:?set XVFB to an Xvfb binary}"
glow="${GLOW:?set GLOW to off, thin, middle or dense}"
case "$glow" in off|thin|middle|dense) ;; *) echo "GLOW must be off, thin, middle or dense" >&2; exit 2;; esac
width="${WIDTH:-1280}"; height="${HEIGHT:-720}"
settle="${SETTLE:-6}"
light="${LIGHT:-}"
[[ -z "$light" || "$light" =~ ^([1-9]|1[0-4])$ ]] || { echo "LIGHT must be 1 to 14" >&2; exit 2; }
suffix="_$glow${light:+_l$light}"; gui_scale=1
server_timeout=900; client_timeout=890
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"
root="$(mktemp -d /tmp/grudgelands-headless.r90gl-XXXXXX)"
cap="$(mktemp -d /tmp/grudgelands-capture.r90gl-XXXXXX)"
patchdir="$(mktemp -d /tmp/grudgelands-capture.r90gl-patch-XXXXXX)"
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
	grep -ah '\[r90gl\]\|GRUG-SEVERE\|ERROR' "$root/server.log" >"$out/probe$suffix.txt" 2>/dev/null || true
	rm -rf "$root" "$cap" "$patchdir"
}
trap cleanup EXIT

# The probe's settings and the density, as one patch to the staged game: no mob spawns
# in the pictures, the settle time, and layout.lua's `glow` default.
layout=mods/MAPGEN/grug_mapgen/nether/layout.lua
mkdir -p "$patchdir/a/$(dirname "$layout")" "$patchdir/b/$(dirname "$layout")"
cp "$repo/minetest.conf" "$patchdir/a/minetest.conf"
cp "$repo/minetest.conf" "$patchdir/b/minetest.conf"
cp "$repo/$layout" "$patchdir/a/$layout"
shipped_light="$(sed -n 's/^N.GLOW_LIGHT = \([0-9]*\)$/\1/p' "$repo/$layout")"
sed -e 's/^\tglow = "[a-z]*",$/\tglow = "'"$glow"'",/' \
	-e "s/^N.GLOW_LIGHT = [0-9]*$/N.GLOW_LIGHT = ${light:-$shipped_light}/" "$repo/$layout" >"$patchdir/b/$layout"
grep -q "^N.GLOW_LIGHT = ${light:-x}$" "$patchdir/b/$layout" || [[ -z "$light" ]] ||
	{ echo "the glow light was not found" >&2; exit 2; }
grep -q "^	glow = \"$glow\",$" "$patchdir/b/$layout" || { echo "the glow default was not found" >&2; exit 2; }
cat >>"$patchdir/b/minetest.conf" <<CONF

# Round 90 GEN2 glow capture probe
mobs_spawn = false
r90gl_auto = true
r90gl_settle = $settle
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

env ROOT="$root" PORT="$port" SEED="${SEED:-12345}" PROBE="$here/grug_probe_r90_glow" \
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
viewing_range = 60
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
taken=0
while kill -0 "$server_pid" 2>/dev/null; do
	mapfile -t shots < <(grep -ao '\[r90gl\] SHOT [A-Za-z0-9_]*' "$root/server.log" 2>/dev/null |
		awk '{print $3}')
	if [[ ${#shots[@]} -gt $taken ]]; then
		name="${shots[$taken]}"
		sleep 1
		import -display ":$display_no" -window root "$out/$name$suffix.png"
		echo "capture: $out/$name$suffix.png"
		echo "$name" >"$root/world/r90gl_ack"
		taken=$((taken + 1))
	fi
	grep -q '\[r90gl\] shutdown' "$root/server.log" 2>/dev/null && break
	sleep 0.5
done
echo "capture: $taken shots"
grep -ah '\[r90gl\] \(SHOT\|SCENARIO\|spots\)' "$root/server.log" || true
[[ $taken -gt 0 ]]
