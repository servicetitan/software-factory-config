#!/usr/bin/env bash
# Smoke test for the sf/vda layer. Run inside a box (or the test image) as the box user, desktop not started:
#   smoke.sh [out-dir]          # out-dir gets the screenshots and results.txt (default /tmp/vda-smoke)
# Checks: the desktop starts; the viewer answers HTTP 200; every process is up; a screenshot is not blank;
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
procs_up() {
  pgrep -x Xkasmvnc >/dev/null && pgrep -x picom >/dev/null && pgrep -x openbox >/dev/null \
    && [ "$(pgrep -cx tint2)" -ge 2 ] && pgrep -f box-round >/dev/null && pgrep -f box-active-app >/dev/null
}
# CPU seconds (user+system) and PSS KiB over every process.
cpu_ticks() { cat /proc/[0-9]*/stat 2>/dev/null | sed 's/^.*) //' | awk '{s+=$12+$13} END{print s+0}'; }
pss_kib() { cat /proc/[0-9]*/smaps_rollup 2>/dev/null | awk '/^Pss:/{s+=$2} END{print s+0}'; }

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
box-desktop status >/dev/null; check box_desktop_status $?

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
sleep 3   # let the page paint
box-screenshot "${OUT}/chrome.png" >/dev/null 2>&1; check chrome_screenshot_taken $?
sp=$(spread "${OUT}/chrome.png" 2>/dev/null); sp="${sp:-0}"
say "chrome_luma_spread=${sp}"
[ "${sp}" -gt 100 ]; check chrome_screenshot_not_blank $? "luma spread ${sp}"

box-desktop stop; sleep 0.3
pgrep -x Xkasmvnc >/dev/null; [ $? -ne 0 ]; check stop $?
[ "${fail}" = 0 ] && say "SMOKE OK" || say "SMOKE FAILED"
exit "${fail}"
