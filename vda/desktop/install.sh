#!/usr/bin/env bash
# Installs the box desktop (the sf/vda layer's `desktop` step). Runs as root.
# Nothing starts by itself; the layer's `desktop` entrypoint (or `box-desktop start`) starts it.
# KasmVNC and Chrome are amd64 only: elsewhere this installs nothing.
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# KasmVNC: Kasm Technologies LLC, GPL-2.0. Downloaded here at build time, never vendored in this repo.
# Pinned by version and sha256.
KASMVNC_VERSION="${KASMVNC_VERSION:-1.5.2}"
KASMVNC_SHA256="${KASMVNC_SHA256:-89a5d1fbe9e032b122202be158a2b25f15c97e0a5b8dcf92a5e6835c7b7b2acd}"
# Google Chrome stable: Google (Chrome Linux Team). Always the current stable: the version and
# sha256 come from Google's own apt index (https), and the download is checked against it. Set
# CHROME_VERSION to build an older one that is still in the pool.
CHROME_REPO="https://dl.google.com/linux/chrome/deb"
CHROME_VERSION="${CHROME_VERSION:-}"

arch="$(dpkg --print-architecture)"
if [ "${arch}" != "amd64" ]; then
  echo "box desktop: not installed on ${arch} (KasmVNC and Chrome are amd64 only)" >&2
  exit 0
fi

# Ubuntu packages (Canonical archive). The list is short on purpose; every entry is an app the
# dock or the desktop needs. ffmpeg (box-screenshot) comes from the layer's own tools step.
# /etc/default/google-chrome stops the Chrome package adding Google's apt repository.
apt-get update
apt-get install -y --no-install-recommends \
  openbox tint2 picom feh xterm mousepad \
  adwaita-icon-theme hicolor-icon-theme fonts-dejavu-core fonts-inter fonts-jetbrains-mono \
  x11-xserver-utils x11-utils python3 ca-certificates curl
echo 'repo_add_once="false"' > /etc/default/google-chrome
curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 -o /tmp/kasmvnc.deb \
  "https://github.com/kasmtech/KasmVNC/releases/download/v${KASMVNC_VERSION}/kasmvncserver_ubuntu_noble_${KASMVNC_VERSION}_amd64.deb"
echo "${KASMVNC_SHA256}  /tmp/kasmvnc.deb" | sha256sum -c -
curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 "${CHROME_REPO}/dists/stable/main/binary-amd64/Packages" -o /tmp/chrome-packages
read -r chrome_version chrome_file chrome_sha256 < <(awk -v want="${CHROME_VERSION}" -v RS= -F'\n' '
  $1 == "Package: google-chrome-stable" {
    for (i = 2; i <= NF; i++) { split($i, kv, ": "); f[kv[1]] = kv[2] }
    if (want == "" || f["Version"] == want) { print f["Version"], f["Filename"], f["SHA256"]; exit }
  }' /tmp/chrome-packages)
[ -n "${chrome_sha256:-}" ] || { echo "box desktop: no google-chrome-stable ${CHROME_VERSION:-(latest)} in Google's index" >&2; exit 1; }
curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 -o /tmp/chrome.deb "${CHROME_REPO}/${chrome_file}"
echo "${chrome_sha256}  /tmp/chrome.deb" | sha256sum -c -
apt-get install -y --no-install-recommends /tmp/kasmvnc.deb /tmp/chrome.deb
rm -rf /var/lib/apt/lists/* /tmp/kasmvnc.deb /tmp/chrome.deb /tmp/chrome-packages

# Our files.
install -d /usr/local/share/box-desktop
cp -a "${SRC}/scripts/." /usr/local/bin/
cp -a "${SRC}/share/." /usr/local/share/box-desktop/
# MacLike theme (traffic-light buttons, light title bars) and the fontconfig defaults: grayscale
# anti-aliasing, Inter and JetBrains Mono as the sans and monospace fonts.
cp -a /usr/local/share/box-desktop/theme/MacLike /usr/share/themes/MacLike
rm -rf /usr/local/share/box-desktop/theme
rm -f /usr/local/share/box-desktop/icons/make-icons.py   # a dev tool, not part of the image
# GTK settings: traffic lights on the left (gtk-decoration-layout) and the MacLike GTK theme (which came
# with the theme folder above). Chrome, with its own title bar, takes its window buttons from it.
install -D -m 0644 /usr/local/share/box-desktop/gtk/settings.ini /etc/gtk-3.0/settings.ini
install -D -m 0644 /usr/local/share/box-desktop/gtk/settings.ini /etc/gtk-4.0/settings.ini
rm -rf /usr/local/share/box-desktop/gtk
# Chrome's managed policy: the browser refuses cloud metadata, cluster-internal names
# and the viewer port.
install -D -m 0644 /usr/local/share/box-desktop/chrome-policy.json /etc/opt/chrome/policies/managed/box-desktop.json
rm -f /usr/local/share/box-desktop/chrome-policy.json
mv /usr/local/share/box-desktop/fontconfig.conf /etc/fonts/conf.d/60-box-desktop.conf
chmod -R a+rX /usr/local/share/box-desktop /usr/share/themes/MacLike /etc/fonts/conf.d/60-box-desktop.conf
chmod 0755 /usr/local/bin/box-desktop /usr/local/bin/box-screenshot /usr/local/bin/box-chrome \
  /usr/local/bin/box-terminal /usr/local/bin/box-active-app /usr/local/bin/box-round /usr/local/bin/xin

# Check what we promised; fail the build if a default resolves wrongly.
fc-cache -f
sans="$(fc-match -f '%{family[0]}' sans-serif)"
mono="$(fc-match -f '%{family[0]}' monospace)"
rgba="$(fc-match -f '%{rgba}' Inter)"
echo "box desktop fonts: sans-serif=[${sans}] monospace=[${mono}] rgba=[${rgba}]"
# rgba 5 is fontconfig's FC_RGBA_NONE: no sub-pixel colour (1 would be RGB).
[ "${sans}" = "Inter" ] && [ "${mono}" = "JetBrains Mono" ] && [ "${rgba}" = "5" ]
grep -q '^gtk-decoration-layout=close,minimize,maximize:$' /etc/gtk-3.0/settings.ini && grep -q titlebutton /usr/share/themes/MacLike/gtk-3.0/gtk.css
test -x /usr/bin/Xkasmvnc && test -d /usr/share/kasmvnc/www && test -x /usr/bin/google-chrome-stable && test -x /usr/bin/picom
echo "box desktop: installed (KasmVNC ${KASMVNC_VERSION}, Chrome ${chrome_version})"
