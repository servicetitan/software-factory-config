#!/usr/bin/env bash
# Smoke test for the sf/dotnet-sdk layer. Run as the box user after the layer's steps: smoke.sh <major: 8|10> [workdir]
# Checks the SDK version is <major>.0.x, telemetry is off, and a new console project restores from nuget.org, builds and runs.
set -uo pipefail
MAJOR="${1:?usage: smoke.sh 8|10 [workdir]}"
W="${2:-$(mktemp -d)}"
fail=0
check() { if [ "$2" = 0 ]; then echo "PASS $1 $3"; else echo "FAIL $1 $3"; fail=1; fi; }
v="$(dotnet --version)"; echo "dotnet --version: $v"
case "$v" in "${MAJOR}.0."*) check version 0 "$v";; *) check version 1 "$v";; esac
[ "${DOTNET_CLI_TELEMETRY_OPTOUT:-}" = 1 ] && [ "${DOTNET_NOLOGO:-}" = 1 ]; check env $? "telemetry opt-out, nologo"
[ "$(command -v dotnet)" = "${DOTNET_ROOT}/dotnet" ]; check path $? "$(command -v dotnet)"
rm -rf "$W/hello"
dotnet new console -o "$W/hello" --no-restore >/dev/null; check new $? ""
dotnet build "$W/hello"; check build $? ""
out="$(dotnet "$W/hello/bin/Debug/net${MAJOR}.0/hello.dll")"; [ "$out" = "Hello, World!" ]; check run $? "$out"
dotnet build-server shutdown >/dev/null 2>&1 || true
exit $fail
