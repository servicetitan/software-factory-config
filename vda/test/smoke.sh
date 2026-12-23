#!/usr/bin/env bash
# Smoke test for the sf/vda layer. Run inside a box (or the test image) as the box user, desktop not started:
#   smoke.sh [out-dir]          # out-dir gets the screenshots and results.txt (default /tmp/vda-smoke)
# Checks: the desktop starts; the viewer answers HTTP 200, listens on 0.0.0.0 (the box's desktop site) and on loopback
# only with BOX_DESKTOP_VIEWER_BIND=127.0.0.1; keys sent through the viewer reach an xterm,
# a click on a dock launcher opens it, and no key stays held; every process is up; a screenshot is not blank;
# Chrome opens a window; idle CPU and idle RAM are measured and CPU stays under a threshold; start time too.
# Thresholds (env, CI runners are slower than a box): MAX_VIEWER_S, MAX_PROCS_S, MAX_IDLE_CPU_PCT.
# Prints one `key=value` line per measurement; exit 1 if any check fails.
set -uo pipefail

OUT="${1:-/tmp/vda-smoke}"
MAX_VIEWER_S="${MAX_VIEWER_S:-3}"
MAX_PROCS_S="${MAX_PROCS_S:-3}"
MAX_IDLE_CPU_PCT="${MAX_IDLE_CPU_PCT:-3}"
PORT="${BOX_DESKTOP_VIEWER_PORT:-6901}"
export DISPLAY="${DISPLAY:-:99}"
mkdir -p "${OUT}"
fail=0
: > "${OUT}/results.txt"
say() { echo "$*" | tee -a "${OUT}/results.txt"; }
check() { # name ok(0/1) detail
  if [ "$2" = 0 ]; then say "PASS ${1} ${3:-}"; else say "FAIL ${1} ${3:-}"; fail=1; fi
}
now_ms() { echo $(( $(date +%s%N) / 1000000 )); }
http() { curl -s -o /dev/null -m 2 -w '%{http_code}' "http://127.0.0.1:${PORT}/" || true; }
# Whether something listens on <hex addr>:PORT (LISTEN), from /proc/net/tcp: e.g. 00000000 is 0.0.0.0, 0100007F 127.0.0.1.
listens_on() { awk -v want="$(printf '%s:%04X' "$1" "${PORT}")" '$4 == "0A" && $2 == want {f=1} END{exit !f}' /proc/net/tcp; }
# The first non-loopback IPv4 address of this host (the pod IP in a box), empty if none.
pod_ip() { hostname -I 2>/dev/null | tr ' ' '\n' | grep -E '^[0-9.]+$' | grep -v '^127\.' | head -1; }
procs_up() {
  pgrep -x Xkasmvnc >/dev/null && pgrep -x picom >/dev/null && pgrep -x openbox >/dev/null \
    && [ "$(pgrep -cx tint2)" -ge 2 ] && pgrep -f box-round >/dev/null && pgrep -f box-active-app >/dev/null
}
# CPU seconds (user+system) and PSS KiB over every process.
cpu_ticks() { cat /proc/[0-9]*/stat 2>/dev/null | sed 's/^.*) //' | awk '{s+=$12+$13} END{print s+0}'; }
pss_kib() { cat /proc/[0-9]*/smaps_rollup 2>/dev/null | awk '/^Pss:/{s+=$2} END{print s+0}'; }

# --- box-round keeps its request/reply pairing when an earlier request errored (no X needed) -------------------------
# A SetShape on a window that closed makes the server queue a BadWindow error that has no reply to wait for. The
# next request's reply must still be read as its own, not the error taken for it.
python3 -I - "$(command -v box-round)" <<'PY'
import socket, struct, sys
src = open(sys.argv[1]).read().rsplit("sys.exit(main())", 1)[0]
ns = {}; exec(compile(src, "box-round", "exec"), ns)
a, b = socket.socketpair()
x = object.__new__(ns["X"]); x.s = a; x.seq = 0
x._send(b"\0" * 8); x._send(b"\0" * 8)     # request 1 (no reply: it will error), request 2 (wants a reply)
err = struct.pack("<BBHIHBB", 0, 3, 1, 0, 0, 0, 0).ljust(32, b"\0")             # BadWindow for request 1
rep = struct.pack("<BBHI", 1, 0, 2, 0).ljust(32, b"\0")                          # reply of request 2
b.sendall(err + rep)
r = x._reply()
assert r is not None and r[0][0] == 1, "stale error was taken for the reply"
x._send(b"\0" * 8)                                                              # request 3 errors: None
b.sendall(struct.pack("<BBHI", 0, 3, 3, 0).ljust(32, b"\0"))
assert x._reply() is None, "own error not reported"
PY
check box_round_error_pairing $?

# --- a start that is stopped at once leaves nothing behind ------------------------------------------------------------
# (stop must end the start-up too, or openbox, picom and tint2 appear after it returned)
mkdir -p /tmp/desktop; echo STALE > /tmp/desktop/tint2rc   # a stale dock rc of an earlier run
box-desktop start >/dev/null; box-desktop stop; sleep 2
! pgrep -x 'Xkasmvnc|openbox|picom|tint2' >/dev/null; check stop_during_start $?
echo STALE > /tmp/desktop/tint2rc

# --- start, and time it -------------------------------------------------------------------------------------------
t0=$(now_ms)
box-desktop start >/dev/null
viewer_ms=""; procs_ms=""
while :; do
  t=$(( $(now_ms) - t0 ))
  [ -z "${viewer_ms}" ] && [ "$(http)" = 200 ] && viewer_ms=$t
  [ -z "${procs_ms}" ] && procs_up && procs_ms=$t
  [ -n "${viewer_ms}" ] && [ -n "${procs_ms}" ] && break
  [ "$t" -gt 30000 ] && break
  sleep 0.02
done
say "viewer_http200_ms=${viewer_ms:-timeout}"
say "all_procs_up_ms=${procs_ms:-timeout}"
[ -n "${viewer_ms}" ] && [ "${viewer_ms}" -le $(( MAX_VIEWER_S * 1000 )) ]; check viewer_http200 $? "${viewer_ms:-timeout}ms (max ${MAX_VIEWER_S}s)"
[ -n "${procs_ms}" ] && [ "${procs_ms}" -le $(( MAX_PROCS_S * 1000 )) ]; check procs_up $? "${procs_ms:-timeout}ms (max ${MAX_PROCS_S}s)"
box-desktop wait 30 >/dev/null; check box_desktop_wait $?
# The box's "desktop" site reaches the viewer on the pod address, so it listens on every interface by default.
listens_on 00000000; check viewer_listens_all_interfaces $? "0.0.0.0:${PORT}"
ip="$(pod_ip)"
if [ -n "${ip}" ]; then
  code="$(curl -s -o /dev/null -m 2 -w '%{http_code}' "http://${ip}:${PORT}/" || true)"
  [ "${code}" = 200 ]; check viewer_http200_on_pod_ip $? "http://${ip}:${PORT}/ -> ${code}"
fi
# The stale dock rc planted before the start was replaced, and the new one is complete (no .new left behind).
! grep -q STALE /tmp/desktop/tint2rc && grep -q '^launcher_item_app' /tmp/desktop/tint2rc && [ ! -e /tmp/desktop/tint2rc.new ]; check dock_rc_fresh $?
! grep -q 'did not start' /tmp/desktop/start.log; check display_wait $?
box-desktop status >/dev/null; check box_desktop_status $?

# --- keys from the viewer reach a window, and no key stays held ---------------------------------------------------
# Each modifier keysym is on one keycode only (a second one is what made Alt stick from a Mac viewer).
km="$(xmodmap -pke)"
for sym in Alt_L Meta_L Super_L; do
  n=$(grep -cw "${sym}" <<<"${km}")
  [ "${n}" = 1 ]; check "one_keycode_${sym}" $? "${n} keycodes"
done
KEYS="$(dirname "$0")/vnc-keys.py"
# Shift+Alt, then Alt again, as keysyms only: this sequence used to leave keycode 204 (Alt) held.
r="$(python3 -I "${KEYS}" "${PORT}" d:ffe1 d:ffe9 u:ffe1 d:ffe9 u:ffe9 2>&1)"; check no_stuck_alt $? "${r}"
# Typed through the viewer into a focused xterm, the command runs.
rm -f "${OUT}/keys.txt"
xterm -T vda-keys -geometry 80x10+200+200 & xterm_pid=$!
xwin=1
for _ in $(seq 1 100); do
  tree="$(xwininfo -root -tree 2>/dev/null || true)"
  if grep -q '"vda-keys"' <<<"${tree}"; then xwin=0; break; fi
  sleep 0.1
done
sleep 1   # openbox focuses the new window
r="$(python3 -I "${KEYS}" "${PORT}" "t:echo KEYS_OK_\$((6*7)) > ${OUT}/keys.txt\\n" 2>&1)"; held=$?
for _ in $(seq 1 30); do [ -s "${OUT}/keys.txt" ] && break; sleep 0.1; done
[ "${xwin}" = 0 ] && [ "${held}" = 0 ] && [ "$(cat "${OUT}/keys.txt" 2>/dev/null)" = KEYS_OK_42 ]
check keys_reach_xterm $? "${r}; got '$(cat "${OUT}/keys.txt" 2>/dev/null)'"
kill "${xterm_pid}" 2>/dev/null; wait "${xterm_pid}" 2>/dev/null
# A click through the viewer on the dock's last launcher (the editor) opens it.
geo="$(xwininfo -root -tree | awk '/"tint2"/ && $(NF-1) ~ /^[0-9]+x72/ {print $(NF-1), $NF}')"   # 224x72+0+0 +848+1114
read -r dw dx dy <<<"$(sed -E 's/^([0-9]+)x[0-9]+\S* \+([0-9]+)\+([0-9]+)$/\1 \2 \3/' <<<"${geo}")"
pkill -x mousepad 2>/dev/null
r="$(python3 -I "${KEYS}" "${PORT}" "c:$(( dx + dw - 50 )),$(( dy + 36 ))" 2>&1)"; held=$?
ed=1
for _ in $(seq 1 100); do pgrep -x mousepad >/dev/null && { ed=0; break; }; sleep 0.1; done
[ "${held}" = 0 ]; check launcher_click_opens_editor $(( ed | $? )) "dock '${geo}'; ${r}"
pkill -x mousepad 2>/dev/null

# --- idle CPU and RAM (after things settle) ----------------------------------------------------------------------
sleep 3
hz=$(getconf CLK_TCK); a=$(cpu_ticks); sleep 5; b=$(cpu_ticks)
cpu_pct=$(awk -v d=$((b - a)) -v hz="$hz" 'BEGIN{printf "%.2f", d / hz / 5 * 100}')
ram_mib=$(( $(pss_kib) / 1024 ))
say "idle_cpu_pct=${cpu_pct}"
say "idle_ram_mib=${ram_mib}"
awk -v c="$cpu_pct" -v m="$MAX_IDLE_CPU_PCT" 'BEGIN{exit !(c < m)}'; check idle_cpu $? "${cpu_pct}% of one core (max ${MAX_IDLE_CPU_PCT}%)"
ps -eo pid,pcpu,rss,args --sort=-rss | head -12 > "${OUT}/processes.txt"

# --- the picture is not blank -------------------------------------------------------------------------------------
box-screenshot "${OUT}/desktop.png" >/dev/null 2>&1; check screenshot_taken $? 
spread() { # luma max-min of a PNG, 0..255
  ffmpeg -nostdin -loglevel error -i "$1" -vf signalstats,metadata=print:file=- -f null - 2>/dev/null \
    | awk -F= '/YMIN=/{mn=$2} /YMAX=/{mx=$2} END{print mx-mn}'
}
sp=$(spread "${OUT}/desktop.png" 2>/dev/null); sp="${sp:-0}"
say "desktop_luma_spread=${sp}"
[ "${sp}" -gt 100 ]; check screenshot_not_blank $? "luma spread ${sp} (the menu bar and dock must show)"

# --- window decoration settings ---------------------------------------------------------------------------------------
# Traffic lights on the left for GTK apps, the GTK theme that draws them, and the Openbox theme geometry
# (12 px circles in 14 px buttons: 20 px centre to centre; 28 px title bar).
grep -qx 'gtk-decoration-layout=close,minimize,maximize:' /etc/gtk-3.0/settings.ini \
  && grep -qx 'gtk-decoration-layout=close,minimize,maximize:' /etc/gtk-4.0/settings.ini \
  && grep -qx 'gtk-theme-name=MacLike' /etc/gtk-3.0/settings.ini; check gtk_decoration_layout $?
grep -q 'button.titlebutton.close' /usr/share/themes/MacLike/gtk-3.0/gtk.css \
  && grep -q '#ff5f57' /usr/share/themes/MacLike/gtk-3.0/gtk.css; check gtk_theme_traffic_lights $?
grep -qx 'padding.width: 5' /usr/share/themes/MacLike/openbox-3/themerc \
  && grep -qx 'padding.height: 6' /usr/share/themes/MacLike/openbox-3/themerc \
  && grep -q '#define close_width 14' /usr/share/themes/MacLike/openbox-3/close.xbm; check openbox_light_geometry $?

# --- Chrome opens ---------------------------------------------------------------------------------------------------
page="${OUT}/page.html"
printf '<!doctype html><title>sf/vda smoke</title><body style="font:32px sans-serif;margin:40px"><h1>sf/vda smoke test</h1><p>Chrome is running on the box desktop.</p>' > "${page}"
( box-chrome "file://${page}" >"${OUT}/chrome.log" 2>&1 & )
win=1
for _ in $(seq 1 200); do
  tree="$(xwininfo -root -tree 2>/dev/null || true)"   # not piped to grep -q: pipefail + SIGPIPE
  if grep -qi 'google-chrome' <<<"${tree}"; then win=0; break; fi
  sleep 0.1
done
check chrome_window $win
# The Claude Code skill the layer installs for the box user (who runs Claude): readable, with its frontmatter.
head -2 "${HOME}/.claude/skills/vda-desktop/SKILL.md" 2>/dev/null | grep -qx 'name: vda-desktop'; check skill_installed $?
# Chrome has its own title bar (tabs in it) and takes the buttons from the GTK theme.
grep -q '"custom_chrome_frame":true' "${HOME}/.desktop/chrome/Default/Preferences" 2>/dev/null \
  && grep -q '"system_theme":1' "${HOME}/.desktop/chrome/Default/Preferences" 2>/dev/null; check chrome_own_frame_prefs $?
sleep 3   # let the page paint
box-screenshot "${OUT}/chrome.png" >/dev/null 2>&1; check chrome_screenshot_taken $?
sp=$(spread "${OUT}/chrome.png" 2>/dev/null); sp="${sp:-0}"
say "chrome_luma_spread=${sp}"
[ "${sp}" -gt 100 ]; check chrome_screenshot_not_blank $? "luma spread ${sp}"

box-desktop stop; sleep 0.3
pgrep -x Xkasmvnc >/dev/null; [ $? -ne 0 ]; check stop $?

# --- without the compositor, status is still healthy ----------------------------------------------------------------
BOX_DESKTOP_COMPOSITOR=0 box-desktop start >/dev/null
BOX_DESKTOP_COMPOSITOR=0 box-desktop wait 30 >/dev/null; check nocompositor_wait $?
BOX_DESKTOP_COMPOSITOR=0 box-desktop status >/dev/null; check nocompositor_status $?
box-desktop stop; sleep 0.3
# --- BOX_DESKTOP_VIEWER_BIND=127.0.0.1 keeps the viewer on loopback ---------------------------------------------------
BOX_DESKTOP_VIEWER_BIND=127.0.0.1 box-desktop start >/dev/null
BOX_DESKTOP_VIEWER_BIND=127.0.0.1 box-desktop wait 30 >/dev/null; check loopback_wait $?
listens_on 0100007F && ! listens_on 00000000; check loopback_only $? "127.0.0.1:${PORT}, not 0.0.0.0"
box-desktop stop; sleep 0.3
[ "${fail}" = 0 ] && say "SMOKE OK" || say "SMOKE FAILED"
exit "${fail}"
