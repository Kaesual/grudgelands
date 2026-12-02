#!/usr/bin/env bash
# Round 91 lane BOSS: Yokehorn's fight on the real arena with two real clients, with the probe
# tools/r91_boss/grug_probe_r91_boss (PASS / FAIL lines, measurements, shots). The method and
# isolation of tools/r91_altar/capture.sh: the server boots through tools/luanti_headless.sh
# with the disposable probe staged; TWO real Flatpak clients (grugcap1 on the plateau,
# grugcap2 on the beach), each on a private Xvfb display with its own fresh temp dir as
# LUANTI_USER_PATH and every XDG dir, under `timeout --kill-after`, each with the client mod
# tools/r91_boss/bossscan (the design's 4.6 scan: what each client receives). The personal
# ~/.var/app/org.luanti.luanti is never touched and nothing is drawn on the user's desktop.
# The probe logs "SHOT <client> <name>" (taken from that client's display) and "shutdown" at
# the end of a boot; boot 1 runs the fight with the shipped node, boot 2 (same world, ROOT=)
# the lit variant. OCCLUSION=off adds server_side_occlusion_culling = false (the cause's check).
#
# Usage: XVFB=/path/to/Xvfb tools/r91_boss/capture.sh OUT_DIR
#   WIDTH/HEIGHT (default 1024 x 600), SETTLE=<seconds> before a shot (default 1.5),
#   SEED (default 12345), XVFB_DRIVERS=<Mesa DRI dir> (default /usr/lib64/dri),
#   TIMEOUT=<seconds> a boot's whole life (default 420), BOOTS=1 for the first boot only.
#   Run it through the shared Lua queue (three slots: the server and two clients).
# Writes OUT_DIR/<shot>.png, OUT_DIR/probe.txt, OUT_DIR/scan-<client>-<boot>.txt and the logs.
set -euo pipefail
export LC_ALL=C
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo="$(cd "$here/../.." && pwd -P)"
out="${1:?usage: capture.sh OUT_DIR}"
xvfb="${XVFB:?set XVFB to an Xvfb binary}"
width="${WIDTH:-1024}"; height="${HEIGHT:-600}"
settle="${SETTLE:-1.5}"
server_timeout="${TIMEOUT:-420}"; client_timeout=$((server_timeout - 10))
boots="${BOOTS:-2}"
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"

root="$(mktemp -d /tmp/grudgelands-headless.r91bo-XXXXXX)"
cap="$(mktemp -d /tmp/grudgelands-capture.r91bo-XXXXXX)"
patchdir="$(mktemp -d /tmp/grudgelands-capture.r91bo-patch-XXXXXX)"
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
		grep -a '\[r91bc\]' "$cap/$name/client.log" >"$out/scan-$name-$boot_no.txt" 2>/dev/null || true
		: >"$cap/$name/client.log" 2>/dev/null || true
	done
	cp "$cap/headless.txt" "$out/headless$boot_no.txt" 2>/dev/null || true
	grep -ah '\[r91bo\]\|GRUG-SEVERE\|ERROR' "$log" | grep -av '\[r91bo\] W ' >>"$out/probe.txt" 2>/dev/null || true
	grep -ah '\[r91bo\] W ' "$log" >"$out/writes-$boot_no.txt" 2>/dev/null || true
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

# Round 91 BOSS probe
mobs_spawn = false
r91bo_auto = true
r91bo_settle = $settle
csm_restriction_flags = 0
csm_restriction_noderange = 0
CONF
if [[ "${OCCLUSION:-on}" == off ]]; then
	printf 'server_side_occlusion_culling = false\n' >>"$patchdir/b/minetest.conf"
fi
(cd "$patchdir" && diff -u a/minetest.conf b/minetest.conf >"$patchdir/probe.patch") || true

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
	mkdir -p "$dir/user/clientmods/bossscan" "$dir/xdg/cache" "$dir/xdg/data" "$dir/xdg/config"
	sed "s/@HALL@/$hall/" "$here/bossscan/init.lua.in" >"$dir/user/clientmods/bossscan/init.lua"
	printf 'name = bossscan\n' >"$dir/user/clientmods/bossscan/mod.conf"
	printf 'load_mod_bossscan = true\n' >"$dir/user/clientmods/mods.conf"
	cat >"$dir/client.conf" <<CONF
screen_w = $width
screen_h = $height
fullscreen = false
enable_sound = false
enable_client_modding = true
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
	log="$root/server.log"; local index=2
	while [[ -e "$log" ]]; do log="$root/server.$index.log"; index=$((index + 1)); done
	env ROOT="$root" PORT="$port" SEED="${SEED:-12345}" PROBE="$here/grug_probe_r91_boss" \
		GAME_PATCH="$patchdir/probe.patch" \
		"$repo/tools/luanti_headless.sh" "$server_timeout" >"$cap/headless.txt" 2>&1 &
	server_pid=$!
	for _ in $(seq 1 "$server_timeout"); do
		grep -q 'listening on' "$log" 2>/dev/null && break
		sleep 1
	done
	hall="$(grep -ao '\[r91bo\] HALL [-0-9 ]*' "$log" | head -1 | awk '{print $3", "$4", "$5", "$6", "$7}')"
	[[ -n "$hall" ]] || hall="0, 0, 0, 1, 0"
	echo "boot $boot_no: hall $hall"
	start_client grugcap1
	start_client grugcap2
	local taken=0
	while kill -0 "$server_pid" 2>/dev/null; do
		mapfile -t shots < <(grep -ao '\[r91bo\] SHOT [a-z0-9]* [A-Za-z0-9_]*' "$log" 2>/dev/null | awk '{print $3" "$4}')
		if [[ ${#shots[@]} -gt $taken ]]; then
			read -r who name <<<"${shots[$taken]}"
			sleep 0.3
			import -display ":${display[$who]}" -window root "$out/$name.png"
			echo "capture: $out/$name.png"
			echo "$name" >"$root/world/r91bo_ack"
			taken=$((taken + 1))
		fi
		grep -q '\[r91bo\] shutdown' "$log" 2>/dev/null && break
		sleep 0.5
	done
	for _ in $(seq 1 60); do kill -0 "$server_pid" 2>/dev/null || break; sleep 1; done
	stop_client grugcap1
	stop_client grugcap2
	stop_server
	save_logs
	saved=1
	echo "boot $boot_no: $taken shots"
}

run_boot
if [[ "$boots" -ge 2 && -f "$root/world/r91bo_phase" ]]; then run_boot; fi
grep -ah '\[r91bo\] \(PASS\|FAIL\|SHOT\|STEPS\|LIGHT\|light\|phase\|the\|SCENARIO\)' "$out/probe.txt" || true
python3 "$here/analyze.py" "$out" || true
! grep -q '\[r91bo\] FAIL\|SCENARIO ERROR' "$out/probe.txt"
