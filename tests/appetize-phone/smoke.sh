#!/usr/bin/env bash
# Smoke test for sf/appetize-phone. Run as the box user in the sf/vda test image, after the layer was applied
# (tests/appetize-phone/run-layer.py). Starts the desktop, opens the phone window, checks the Chrome window and its URL.
#   smoke.sh KEY DEVICE OS [out-dir]
set -uo pipefail
KEY="$1"; DEVICE="$2"; OS="$3"; OUT="${4:-/tmp/appetize-smoke}"
export DISPLAY="${DISPLAY:-:99}"
mkdir -p "${OUT}"; fail=0
check() { if [ "$2" = 0 ]; then echo "PASS $1"; else echo "FAIL $1 ${3:-}"; fail=1; fi; }

command -v box-emulator >/dev/null; check command_on_path $?
box-emulator status >/dev/null 2>&1; [ $? = 1 ]; check status_closed_before_open $?
box-emulator open 2>/dev/null; [ $? = 1 ]; check open_needs_desktop $?

box-desktop start >/dev/null && box-desktop wait 60 >/dev/null; check desktop_up $?
box-emulator open; check open $?
box-emulator status; check status_open $?
box-emulator open | grep -q 'already open'; check open_twice_is_noop $?
cmdline="$(tr '\0' ' ' < <(cat /proc/$(pgrep -f -- '--app=https://appetize.io' | head -1)/cmdline) 2>/dev/null)"
case "${cmdline}" in *"appetize.io/embed/${KEY}?device=${DEVICE}&osVersion=${OS}"*) r=0;; *) r=1;; esac
check url_from_inputs $r "${cmdline}"
sleep 5
box-screenshot "${OUT}/phone.png" >/dev/null; check screenshot $?
[ "$(stat -c %s "${OUT}/phone.png" 2>/dev/null || echo 0)" -gt 20000 ]; check screenshot_not_blank $?
box-emulator close >/dev/null; check close $?
box-emulator status >/dev/null 2>&1; [ $? = 1 ]; check status_closed_after_close $?
box-desktop stop >/dev/null 2>&1

# configure.sh refuses odd values
for bad in "a b" "short" 'x;rm -rf ~xxxxxxxxxx'; do
  bash "${LAYER_DIR:-/opt/sf/layers/sf/appetize-phone}/configure.sh" "${bad}" iphone16pro 26.0 >/dev/null 2>&1; [ $? != 0 ]; check "refuses_key_[${bad}]" $?
done
bash "${LAYER_DIR:-/opt/sf/layers/sf/appetize-phone}/configure.sh" "${KEY}" 'a;b' 26.0 >/dev/null 2>&1; [ $? != 0 ]; check refuses_device $?
bash "${LAYER_DIR:-/opt/sf/layers/sf/appetize-phone}/configure.sh" "${KEY}" iphone16pro '26.0;x' >/dev/null 2>&1; [ $? != 0 ]; check refuses_os $?
[ "${fail}" = 0 ] && echo "SMOKE OK" || { echo "SMOKE FAILED"; exit 1; }
