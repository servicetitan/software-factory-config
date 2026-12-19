#!/usr/bin/env bash
# Installs the .NET SDK into $HOME/.dotnet (Linux x64). Usage: install.sh <version>
#   version: an exact SDK version (8.0.428) or a channel (8.0, 10.0), which means that channel's latest SDK.
# The tarball's sha512 comes from Microsoft's release metadata for the channel, never from the caller; a version that
# is not listed there, or a download that does not match, fails the step.
set -euo pipefail

want="${1:-}"
if ! [[ "$want" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; then
  echo "dotnet-sdk: version '$want' is not an exact version (8.0.428) or a channel (8.0)" >&2
  exit 1
fi
channel="${want%.*}"
[[ "$want" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || channel="$want"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
meta="https://builds.dotnet.microsoft.com/dotnet/release-metadata/${channel}/releases.json"
curl -fsSL --retry 5 -o "$tmp/releases.json" "$meta" || { echo "dotnet-sdk: no release metadata for channel $channel ($meta)" >&2; exit 1; }

if [[ "$want" == "$channel" ]]; then
  v="$(sed -n 's/^ *"latest-sdk": *"\([^"]*\)".*/\1/p' "$tmp/releases.json" | head -n1)"
  [ -n "$v" ] || { echo "dotnet-sdk: no latest-sdk in $meta" >&2; exit 1; }
else
  v="$want"
fi

# The linux-x64 SDK tarball entry for $v: its "url" line is followed by its "hash" line.
read -r url hash < <(awk -v v="$v" '
  /"url":/ && index($0, "/dotnet-sdk-" v "-linux-x64.tar.gz\"") { gsub(/.*"url": *"|",? *$/, ""); u=$0; want=1; next }
  want && /"hash":/ { gsub(/.*"hash": *"|",? *$/, ""); print u, $0; exit }
' "$tmp/releases.json") || true
if [ -z "${url:-}" ] || [ -z "${hash:-}" ]; then
  echo "dotnet-sdk: SDK $v (linux-x64) is not listed in $meta" >&2
  exit 1
fi
case "$url" in https://builds.dotnet.microsoft.com/dotnet/Sdk/*) ;; *) echo "dotnet-sdk: unexpected download URL $url" >&2; exit 1;; esac
[[ "$hash" =~ ^[0-9a-f]{128}$ ]] || { echo "dotnet-sdk: metadata hash for $v is not a sha512" >&2; exit 1; }

echo "dotnet-sdk: installing $v from $url"
curl -fsSL --retry 5 -o "$tmp/sdk.tar.gz" "$url"
echo "$hash  $tmp/sdk.tar.gz" | sha512sum -c -
rm -rf "$HOME/.dotnet"
mkdir -p "$HOME/.dotnet"
tar -xzf "$tmp/sdk.tar.gz" -C "$HOME/.dotnet"
got="$("$HOME/.dotnet/dotnet" --version)"
[ "$got" = "$v" ] || { echo "dotnet-sdk: installed $got, expected $v" >&2; exit 1; }
echo "dotnet-sdk: $got"
