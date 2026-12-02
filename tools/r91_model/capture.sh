#!/usr/bin/env bash
# Isolated Round 91 client contact sheet. Run through the two-slot host queue.
# Round 91's studio uses the Xvfb executable selected by XVFB.
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
look2=0
dead_poses=false
if [[ "${1:-}" == "--look2" ]]; then
    look2=1
    shift
elif [[ "${1:-}" == "--dead-poses" ]]; then
    dead_poses=true
    shift
fi
out="${1:?usage: capture.sh [--look2|--dead-poses] OUT_DIR}"
xvfb="${XVFB:-/home/jan/.local/share/containers/storage/overlay/1d4f0809c435cbf07acbb7d8bf4ee0459a3d8cc4ad2d8f7905aec73063a2f5a1/diff/usr/bin/Xvfb}"
[[ -x "$xvfb" ]] || { echo "Set XVFB to the workstation Xvfb executable" >&2; exit 2; }
width="${WIDTH:-1280}"; height="${HEIGHT:-720}"
settle="${SETTLE:-0.8}"; suffix="${SUFFIX:-}"; seed="${SEED:-42}"
server_timeout=420; client_timeout=410
if (( look2 )); then
    # Allow for setup and both exposures of each paired shot.
    server_timeout=720; client_timeout=710
fi
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"

root="$(mktemp -d /tmp/grudgelands-headless.r91model-XXXXXX)"
cap="$(mktemp -d /tmp/grudgelands-capture.r91model-XXXXXX)"
patchdir="$(mktemp -d /tmp/grudgelands-capture.r91model-patch-XXXXXX)"
probedir="$(mktemp -d /tmp/grudgelands-capture.r91model-probe-XXXXXX)"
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
	grep -ah '\[r91_model\]' "$root/server.log" >"$out/probe$suffix.txt" 2>/dev/null || true
	rm -rf "$root" "$cap" "$patchdir" "$probedir"
}
trap cleanup EXIT

# The staged probe: a scratch copy with the studio marker.
probe="$probedir/grug_probe_r91_model"
cp -a "$here/grug_probe_r91_model" "$probe"
if (( look2 )); then
    python3 "$here/build.py" --stage-look2 "$probe"
fi
: >"$probe/capture_studio"
# The probe's settings, as a patch to the staged game's minetest.conf: no
# mob spawns, a stopped clock (the probe sets the time per shot) and the
# settle time.
mkdir -p "$patchdir/a" "$patchdir/b"
cp "$repo/minetest.conf" "$patchdir/a/minetest.conf"
cp "$repo/minetest.conf" "$patchdir/b/minetest.conf"
cat >>"$patchdir/b/minetest.conf" <<CONF

# Round 91 MODEL capture probe
mobs_spawn = false
time_speed = 0
r91model_settle = $settle
r91model_dead_poses = $dead_poses
CONF
(cd "$patchdir" && diff -u a/minetest.conf b/minetest.conf >"$patchdir/probe.patch") || true

# The Xvfb named in the brief is a Debian build: its GLX looks for the
# software DRI driver on Debian's multiarch path and silently runs without
# GLX on this Fedora host ("GLX is not supported" in the client). Pointing it
# at the host's Mesa drivers turns GLX (llvmpipe) on.
LIBGL_DRIVERS_PATH="${XVFB_DRIVERS:-/usr/lib64/dri}" \
	"$xvfb" ":$display_no" -screen 0 "${width}x${height}x24" -nolisten tcp \
	>"$cap/xvfb.log" 2>&1 &
xvfb_pid=$!
sleep 1

env ROOT="$root" PORT="$port" SEED="$seed" PROBE="$probe" \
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
viewing_range = 60
fps_max = 20
hud_scaling = 1
gui_scaling = 1
enable_dynamic_shadows = false
enable_bloom = false
enable_clouds = false
show_entity_selectionbox = true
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
		--name grugcap --config "$cap/client.conf" \
		--logfile "$cap/client.log" >"$cap/client.console.log" 2>&1 &
client_pid=$!

# Take every shot the probe announces, in order, until it shuts down.
taken=0
while kill -0 "$server_pid" 2>/dev/null; do
	mapfile -t shots < <(grep -ao '\[r91_model\] SHOT [A-Za-z0-9_]*' "$root/server.log" 2>/dev/null |
		awk '{print $3}')
	if [[ ${#shots[@]} -gt $taken ]]; then
		name="${shots[$taken]}"
		sleep 0.3
		import -display ":$display_no" -window root "$out/$name$suffix.png"
		echo "capture: $out/$name$suffix.png"
		echo "$name" >"$root/world/r91model_ack"
		taken=$((taken + 1))
	fi
	grep -q '\[r91_model\] shutdown' "$root/server.log" 2>/dev/null && break
	sleep 0.5
done
echo "capture: $taken shots"
grep -ah '\[r91_model\] \(character\|studio\|READY\|placed\|marker\)' "$root/server.log" || true
expected="$(sed -n 's/.*\[r91_model\] studio at .*[,] \([0-9][0-9]*\) shots.*/\1/p' "$root/server.log" | tail -1)"
[[ "$expected" == "$taken" && "$taken" -gt 0 ]]
grep -qF '[r91_model] shutdown' "$root/server.log"
if grep -iE '(error|warning).*(grug_mobs_nether_|grug_probe_r91_model|look2_step4_)|(grug_mobs_nether_|grug_probe_r91_model|look2_step4_).*(failed|invalid|missing)' "$root/server.log" "$cap/client.log"; then
    exit 1
fi
