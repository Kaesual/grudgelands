#!/usr/bin/env bash
# Round 91 lane DEATH: one real client through the Nether creatures' deaths, the
# Cradleback's clutch from a melee spot and a Worm Nest over three minutes, through the
# probe tools/r91_death/grug_probe_r91_death (its parts: deaths, brood, clutch, sacstates,
# sac; PASS / FAIL lines and the "trace" of every death). A copy of
# tools/r91_miniboss/capture.sh with its method and isolation: the server boots through
# tools/luanti_headless.sh with the disposable probe staged, ONE real Flatpak client
# connects on a private Xvfb display with its own fresh temp dir as LUANTI_USER_PATH and
# every XDG dir, under `timeout --kill-after`. The personal ~/.var/app/org.luanti.luanti is
# never touched and nothing is drawn on the user's desktop.
#   "SHOT <name>": the script takes <name>.png and writes the name into <world>/r91death_ack.
#   "TIMED <name> <o1,o2,...>": the script writes the name into <world>/r91death_go (the
#   probe acts on its next step: a kill), takes <name>_<i>.png <o_i> seconds after that
#   (OUT_DIR/timed.txt: when each was taken), then writes the ack.
#
# Usage: XVFB=/path/to/Xvfb tools/r91_death/capture.sh OUT_DIR
#   WIDTH/HEIGHT (default 1280 x 720), SETTLE=<seconds> (default 3), SEED (default 12345),
#   ONLY=<parts>, XVFB_DRIVERS=<Mesa DRI dir> (default /usr/lib64/dri),
#   TIMEOUT=<seconds> the server's whole life (default 600).
#   Run it through the shared Lua queue (two slots: the server and the client).
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
out="${1:?usage: capture.sh OUT_DIR}"
xvfb="${XVFB:?set XVFB to an Xvfb binary}"
width="${WIDTH:-1280}"; height="${HEIGHT:-720}"
settle="${SETTLE:-3}"
server_timeout="${TIMEOUT:-600}"; client_timeout=$((server_timeout - 10))
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"

root="$(mktemp -d /tmp/grudgelands-headless.r91death-XXXXXX)"
cap="$(mktemp -d /tmp/grudgelands-capture.r91death-XXXXXX)"
patchdir="$(mktemp -d /tmp/grudgelands-capture.r91death-patch-XXXXXX)"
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
	cp "$root/server.log" "$out/server.log" 2>/dev/null || true
	cp "$cap/client.log" "$out/client.log" 2>/dev/null || true
	cp "$cap/headless.txt" "$out/headless.txt" 2>/dev/null || true
	grep -ah '\[r91death\]\|GRUG-SEVERE\|ERROR' "$root/server.log" >"$out/probe.txt" 2>/dev/null || true
	rm -rf "$root" "$cap" "$patchdir"
}
trap cleanup EXIT

mkdir -p "$patchdir/a" "$patchdir/b"
cp "$repo/minetest.conf" "$patchdir/a/minetest.conf"
cp "$repo/minetest.conf" "$patchdir/b/minetest.conf"
cat >>"$patchdir/b/minetest.conf" <<CONF

# Round 91 DEATH capture probe
mobs_spawn = false
r91death_auto = true
r91death_settle = $settle
r91death_only = ${ONLY:-}
CONF
(cd "$patchdir" && diff -u a/minetest.conf b/minetest.conf >"$patchdir/probe.patch") || true

# (the Debian Xvfb's GLX finds the host's Mesa drivers only through this path)
LIBGL_DRIVERS_PATH="${XVFB_DRIVERS:-/usr/lib64/dri}" \
	"$xvfb" ":$display_no" -screen 0 "${width}x${height}x24" -nolisten tcp \
	>"$cap/xvfb.log" 2>&1 &
xvfb_pid=$!
sleep 1

env ROOT="$root" PORT="$port" SEED="${SEED:-12345}" PROBE="$here/grug_probe_r91_death" \
	GAME_PATCH="$patchdir/probe.patch" \
	"$repo/tools/luanti_headless.sh" "$server_timeout" >"$cap/headless.txt" 2>&1 &
server_pid=$!

for _ in $(seq 1 "$server_timeout"); do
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

secs() { date +%s.%N; }
# seconds to sleep until t0 + offset (0 when past)
until_at() { awk -v a="$1" -v o="$2" -v n="$(secs)" 'BEGIN { d = a + o - n; if (d > 0) printf "%.3f", d; else print 0 }'; }

: >"$out/timed.txt"
handled=0
taken=0
while kill -0 "$server_pid" 2>/dev/null; do
	mapfile -t lines < <(grep -ao '\[r91death\] \(SHOT\|TIMED\) [A-Za-z0-9_]*\( [0-9.,]*\)\?' "$root/server.log" \
		2>/dev/null || true)
	while [[ ${#lines[@]} -gt $handled ]]; do
		read -r _ kind name offsets <<<"${lines[$handled]}"
		if [[ $kind == SHOT ]]; then
			sleep 0.3
			import -display ":$display_no" -window root "$out/$name.png"
			taken=$((taken + 1))
		else
			echo "$name" >"$root/world/r91death_go"
			t0="$(secs)"
			IFS=, read -ra offs <<<"$offsets"
			i=0
			for o in "${offs[@]}"; do
				sleep "$(until_at "$t0" "$o")"
				at="$(awk -v a="$t0" -v n="$(secs)" 'BEGIN { printf "%.2f", n - a }')"
				import -display ":$display_no" -window root "$out/${name}_$i.png"
				echo "${name}_$i wanted $o taken $at" >>"$out/timed.txt"
				i=$((i + 1))
				taken=$((taken + 1))
			done
		fi
		echo "$name" >"$root/world/r91death_ack"
		handled=$((handled + 1))
	done
	grep -q '\[r91death\] shutdown' "$root/server.log" 2>/dev/null && break
	sleep 0.1
done
echo "capture: $taken shots"
grep -ah '\[r91death\] \(PASS\|FAIL\|SHOT\|TIMED\|SCENARIO\|trace\|sac\|brood\|clutch\|deaths\|her hit\|stats\)' \
	"$root/server.log" || true
[[ $taken -gt 0 ]]
