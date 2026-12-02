#!/usr/bin/env bash
# Round 91 lane ALTAR: the Tithe Altar's arena with two real clients and a restart, with the
# probe tools/r91_altar/grug_probe_r91_altar (PASS / FAIL lines, two screenshots). The method
# and isolation of tools/r91_cast/capture.sh: the server boots through tools/luanti_headless.sh
# with the disposable probe staged; TWO real Flatpak clients (grugcap1, grugcap2) connect, each
# on a private Xvfb display of its own with its own fresh temp dir as LUANTI_USER_PATH and every
# XDG dir, under `timeout --kill-after`. The personal ~/.var/app/org.luanti.luanti is never
# touched and nothing is drawn on the user's desktop. The probe logs "SHOT <name>" (taken from
# grugcap1's display), "KICK <name>" (this script stops that client: a logout) and
# "JOIN <name>" (starts it again: a rejoin), and "shutdown" at the end of a boot; boot 1 ends
# in the middle of a fight, and a second boot on the same world (ROOT=) checks the refund, the
# queued reward and the swept lava at the joins.
#
# Usage: XVFB=/path/to/Xvfb tools/r91_altar/capture.sh OUT_DIR
#   WIDTH/HEIGHT (default 1024 x 600), SETTLE=<seconds> before a shot (default 4),
#   SEED (default 12345), XVFB_DRIVERS=<Mesa DRI dir> (default /usr/lib64/dri),
#   TIMEOUT=<seconds> a boot's whole life (default 600).
#   Run it through the shared Lua queue (three slots: the server and two clients).
# Writes OUT_DIR/<shot>.png, OUT_DIR/probe.txt and the logs.
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
out="${1:?usage: capture.sh OUT_DIR}"
xvfb="${XVFB:?set XVFB to an Xvfb binary}"
width="${WIDTH:-1024}"; height="${HEIGHT:-600}"
settle="${SETTLE:-4}"
server_timeout="${TIMEOUT:-600}"; client_timeout=$((server_timeout - 10))
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"

root="$(mktemp -d /tmp/grudgelands-headless.r91al-XXXXXX)"
cap="$(mktemp -d /tmp/grudgelands-capture.r91al-XXXXXX)"
patchdir="$(mktemp -d /tmp/grudgelands-capture.r91al-patch-XXXXXX)"
xvfb_pids=(); server_pid=""
declare -A client_pid=()
declare -A display=()

free_display() {
	local n=$((90 + RANDOM % 900))
	while [[ -e "/tmp/.X11-unix/X$n" || -e "/tmp/.X$n-lock" ]]; do n=$((n + 1)); done
	echo "$n"
}

stop_client() {
	local name="$1"
	pkill -TERM -f "luanti.bin --go .*--logfile $cap/$name/" 2>/dev/null || true
	sleep 2
	pkill -KILL -f "luanti.bin --go .*--logfile $cap/$name/" 2>/dev/null || true
	[[ -n "${client_pid[$name]:-}" ]] && wait "${client_pid[$name]}" 2>/dev/null || true
	client_pid[$name]=""
}

stop_server() {
	pkill -TERM -f "^luanti.bin --server --gameid grudgelands --world $root/" 2>/dev/null || true
	sleep 1
	pkill -KILL -f "^luanti.bin --server --gameid grudgelands --world $root/" 2>/dev/null || true
	[[ -n "$server_pid" ]] && wait "$server_pid" 2>/dev/null || true
	server_pid=""
}

saved=0
boot_no=0
log="$root/server.log"
save_logs() {
	cp "$log" "$out/server$boot_no.log" 2>/dev/null || true
	for name in grugcap1 grugcap2; do
		cp "$cap/$name/client.log" "$out/client-$name-$boot_no.log" 2>/dev/null || true
	done
	cp "$cap/headless.txt" "$out/headless$boot_no.txt" 2>/dev/null || true
	grep -ah '\[r91al\]\|GRUG-SEVERE\|ERROR' "$log" >>"$out/probe.txt" 2>/dev/null || true
}

cleanup() {
	stop_client grugcap1
	stop_client grugcap2
	stop_server
	for pid in "${xvfb_pids[@]}"; do kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; done
	[[ $saved -eq 1 ]] || save_logs
	rm -rf "$root" "$cap" "$patchdir"
}
trap cleanup EXIT

mkdir -p "$patchdir/a" "$patchdir/b"
cp "$repo/minetest.conf" "$patchdir/a/minetest.conf"
cp "$repo/minetest.conf" "$patchdir/b/minetest.conf"
cat >>"$patchdir/b/minetest.conf" <<CONF

# Round 91 ALTAR probe
mobs_spawn = false
r91al_auto = true
r91al_settle = $settle
CONF
(cd "$patchdir" && diff -u a/minetest.conf b/minetest.conf >"$patchdir/probe.patch") || true

# Two displays (the Debian Xvfb needs the host's Mesa drivers for GLX).
for name in grugcap1 grugcap2; do
	n="$(free_display)"
	LIBGL_DRIVERS_PATH="${XVFB_DRIVERS:-/usr/lib64/dri}" \
		"$xvfb" ":$n" -screen 0 "${width}x${height}x24" -nolisten tcp >"$cap/xvfb-$name.log" 2>&1 &
	xvfb_pids+=($!)
	display[$name]="$n"
	sleep 1
done

start_client() {
	local name="$1" dir="$cap/$1"
	mkdir -p "$dir/user" "$dir/xdg/cache" "$dir/xdg/data" "$dir/xdg/config"
	cat >"$dir/client.conf" <<CONF
screen_w = $width
screen_h = $height
fullscreen = false
enable_sound = false
viewing_range = 60
fps_max = 15
enable_dynamic_shadows = false
enable_bloom = false
CONF
	timeout --kill-after=5 "$client_timeout" \
		env -u WAYLAND_DISPLAY DISPLAY=":${display[$name]}" \
		flatpak run --command=luanti --socket=x11 --nosocket=wayland \
			--filesystem="$cap" \
			--env=DISPLAY=":${display[$name]}" \
			--env=SDL_VIDEODRIVER=x11 \
			--env=__GLX_VENDOR_LIBRARY_NAME=mesa \
			--env=LIBGL_ALWAYS_SOFTWARE=1 \
			--env=LUANTI_USER_PATH="$dir/user" \
			--env=XDG_CACHE_HOME="$dir/xdg/cache" \
			--env=XDG_DATA_HOME="$dir/xdg/data" \
			--env=XDG_CONFIG_HOME="$dir/xdg/config" \
			--env=LC_ALL=C \
			org.luanti.luanti --go --address 127.0.0.1 --port "$port" \
			--name "$name" --config "$dir/client.conf" \
			--logfile "$dir/client.log" >"$dir/client.console.log" 2>&1 &
	client_pid[$name]=$!
}

run_boot() {
	boot_no=$((boot_no + 1))
	saved=0
	port=$((30000 + (RANDOM * 32768 + RANDOM) % 10000))
	# the launcher's log of this boot: a re-used ROOT keeps the earlier ones
	log="$root/server.log"; local index=2
	while [[ -e "$log" ]]; do log="$root/server.$index.log"; index=$((index + 1)); done
	env ROOT="$root" PORT="$port" SEED="${SEED:-12345}" PROBE="$here/grug_probe_r91_altar" \
		GAME_PATCH="$patchdir/probe.patch" \
		"$repo/tools/luanti_headless.sh" "$server_timeout" >"$cap/headless.txt" 2>&1 &
	server_pid=$!
	for _ in $(seq 1 "$server_timeout"); do
		grep -q 'listening on' "$log" 2>/dev/null && break
		sleep 1
	done
	start_client grugcap1
	start_client grugcap2
	local taken=0 kicks=0 joins=0
	while kill -0 "$server_pid" 2>/dev/null; do
		mapfile -t shots < <(grep -ao '\[r91al\] SHOT [A-Za-z0-9_]*' "$log" 2>/dev/null | awk '{print $3}')
		if [[ ${#shots[@]} -gt $taken ]]; then
			name="${shots[$taken]}"
			sleep 0.3
			import -display ":${display[grugcap1]}" -window root "$out/$name.png"
			echo "capture: $out/$name.png"
			echo "$name" >"$root/world/r91al_ack"
			taken=$((taken + 1))
		fi
		mapfile -t kick < <(grep -ao '\[r91al\] KICK [A-Za-z0-9_]*' "$log" 2>/dev/null | awk '{print $3}')
		if [[ ${#kick[@]} -gt $kicks ]]; then
			stop_client "${kick[$kicks]}"
			kicks=$((kicks + 1))
		fi
		mapfile -t join < <(grep -ao '\[r91al\] JOIN [A-Za-z0-9_]*' "$log" 2>/dev/null | awk '{print $3}')
		if [[ ${#join[@]} -gt $joins ]]; then
			start_client "${join[$joins]}"
			joins=$((joins + 1))
		fi
		grep -q '\[r91al\] shutdown' "$log" 2>/dev/null && break
		sleep 0.5
	done
	# the server's own shutdown (it saves the map), then the clients
	for _ in $(seq 1 60); do kill -0 "$server_pid" 2>/dev/null || break; sleep 1; done
	stop_client grugcap1
	stop_client grugcap2
	stop_server
	save_logs
	saved=1
	echo "boot $boot_no: $taken shots"
}

run_boot
[[ -f "$root/world/r91al_phase" ]] && run_boot
grep -ah '\[r91al\] \(PASS\|FAIL\|SHOT\|KICK\|JOIN\|light\|emerged\|phase\|the\|SCENARIO\)' "$out/probe.txt" || true
! grep -q '\[r91al\] FAIL\|SCENARIO ERROR' "$out/probe.txt"
