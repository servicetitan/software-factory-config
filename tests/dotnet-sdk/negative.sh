#!/usr/bin/env bash
# The install must fail hard, and leave nothing behind, for a version Microsoft does not list or a malformed one.
# Run as the box user with HOME set to a scratch directory: negative.sh <install.sh>
set -uo pipefail
inst="$1"; fail=0
for bad in 8.0.999 99.0 "8.0.428; id" "" latest; do
  if bash "$inst" "$bad" >/tmp/neg.out 2>&1; then echo "FAIL accepted '$bad'"; fail=1; else echo "PASS refused '$bad': $(tail -n1 /tmp/neg.out)"; fi
done
[ ! -e "$HOME/.dotnet" ] && echo "PASS nothing installed" || { echo "FAIL ~/.dotnet exists"; fail=1; }
exit $fail
