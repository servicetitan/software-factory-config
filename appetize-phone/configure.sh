#!/usr/bin/env bash
# Writes ~/.config/box-emulator/env from the layer's inputs. Refuses values that are not plain tokens, so nothing
# odd can reach the Chrome command line or the shell.
# Usage: configure.sh PUBLIC_KEY DEVICE OS_VERSION
set -euo pipefail
key="${1:-}"; device="${2:-}"; os="${3:-}"
[[ "${key}" =~ ^[A-Za-z0-9]{10,64}$ ]] || { echo "appetize-phone: public_key must be 10-64 letters and digits (the part after appetize.io/embed/)" >&2; exit 1; }
[[ "${device}" =~ ^[a-z0-9]{2,40}$ ]] || { echo "appetize-phone: device must be an Appetize device id such as iphone16pro" >&2; exit 1; }
[[ "${os}" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){0,2}$ ]] || { echo "appetize-phone: os_version must look like 26.0" >&2; exit 1; }
dir="${HOME}/.config/box-emulator"
mkdir -p "${dir}"
printf 'APPETIZE_PUBLIC_KEY=%s\nAPPETIZE_DEVICE=%s\nAPPETIZE_OS_VERSION=%s\n' "${key}" "${device}" "${os}" > "${dir}/env"
