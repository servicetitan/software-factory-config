# sf/vda

A virtual desktop for a Software Factory box (Profiles v2 layer, v2 only). The viewer is KasmVNC, in a browser tab, on
`127.0.0.1:6901`. Nothing listens on any other interface.

## What you get

- **KasmVNC** (display `:99`, 1920x1200, no password, loopback only) and **Openbox** with a light, macOS-like theme
  (traffic-light buttons on the left).
- A dock (tint2, bottom centre) and a menu bar with the focused app and the clock (tint2, top).
- picom for soft window shadows, and rounded window corners (`box-round`).
- Google Chrome (stable, installed from Google's apt index, checked by sha256), xterm and Mousepad.
- A dark, blurred photo as the wallpaper (see Credits). `BOX_DESKTOP_WALLPAPER=none` turns it off, or give a path to another
  image; `BOX_DESKTOP_BG` is the plain colour used then.

It starts in about a second and idles at about 0% CPU.

## Use it in a profile

Name the layer in the profile's `layers:` list (it is published as `sf/vda`):

```yaml
layers:
  - sf/vda:0.1.0
```

The layer's `desktop` entrypoint starts the desktop when the box starts. Open the viewer from the box's own browser or
through your tunnel to `127.0.0.1:6901`.

Extra dock launchers: drop `NN-name.desktop` files in `/opt/profile/desktop/apps.d/` (icons exactly 48 px). Launchers from
the layer and from the profile are sorted together by file name.

## Commands

| Command | What it does |
|---|---|
| `box-desktop start \| wait [secs] \| status \| stop \| restart` | Run the desktop. `start` returns at once; `wait` returns when every piece is up and the viewer answers. |
| `box-screenshot [path]` | Save the whole desktop as a PNG, print its path. |
| `box-chrome [chrome args]` | Headed Chrome on the desktop, own profile in `~/.desktop/chrome`. Adds `--no-sandbox` only where Chrome cannot sandbox (root, or user namespaces blocked, e.g. plain docker). |
| `box-terminal [xterm args]` | A terminal window. |
| `xin move\|click\|dclick\|drag\|type\|key\|scroll …` | Mouse and keyboard through XTEST. A coordinate with a decimal point is a fraction of the screen. |

Settings (environment): `BOX_DESKTOP_DISPLAY_NUM` (99), `BOX_DESKTOP_GEOMETRY` (1920x1200), `BOX_DESKTOP_VIEWER_PORT` (6901),
`BOX_DESKTOP_WALLPAPER` (the bundled image; `none` or a path), `BOX_DESKTOP_BG` (`#1c1e24`, used without an image), `BOX_DESKTOP_PROFILE_DIR` (`/opt/profile/desktop`), `BOX_DESKTOP_COMPOSITOR=0` (no picom: no shadows,
opaque dock, about 10 MiB less), `BOX_DESKTOP_GLX=1` (keep the X server's GLX extension; off by default because it loads Mesa's
software GL, about 45 MiB, which nothing here uses).

## How it starts fast

No fixed sleeps. Each piece waits for the signal it needs (the X server answering `xset q`; picom forking after it took
the screen), and everything independent starts together. The dock and menu bar (tint2) are the only pieces that wait on
the compositor, because tint2 gets true transparency only if one already runs.

## Notes

- amd64 only (KasmVNC and Chrome). On arm64 the install step does nothing.
- Chrome's managed policy blocks cloud-metadata addresses, cluster-internal names and the viewer port.
  It also turns off the sign-in button and prompts (`BrowserSignin=0`, `SyncDisabled`), promotions, the default-browser
  prompt and metrics reporting, so a demo shows no bubbles. It sets `CommandLineFlagSecurityWarningsEnabled=false`, so the "unsupported command-line flag" bar never
  shows when `--no-sandbox` is in use. In a box, user namespaces work and Chrome keeps its sandbox.
- picom's own corner rounding leaks X memory, so it is off; `box-round` shapes window frames instead.
- tint2 forks its menu-bar helper and that child closes every file descriptor up to `RLIMIT_NOFILE`. A container's limit is
  about 10^9, which pinned a CPU core. `box-desktop` starts tint2 with a soft limit of 1024.

## Tests

`test/smoke.sh` starts the desktop and checks: viewer HTTP 200, every process up, a screenshot that is not blank, a Chrome
window, idle CPU under a threshold, start time under a threshold. CI (`.github/workflows/vda.yml`) builds `test/Dockerfile`
(the layer's steps on the pinned `ubuntu:24.04`) and runs it as the `box` user, uploading the screenshots.

## Third-party software and licences

Nothing below is vendored in this repo; apt or the vendor's site provides it at build time.

| Item | Licence | How it gets in |
|---|---|---|
| KasmVNC 1.5.2 | GPL-2.0 | Release `.deb` from GitHub, sha256-checked |
| Google Chrome stable | Google Chrome Terms of Service (proprietary) | Google's apt index, sha256-checked |
| Openbox, tint2, picom, xterm, Mousepad | GPL-2.0 / MIT / MPL-2.0 (picom), see each package | apt |
| Inter, JetBrains Mono fonts | SIL OFL 1.1 | apt (`fonts-inter`, `fonts-jetbrains-mono`) |
| DejaVu fonts | Bitstream Vera / public-domain licence | apt |
| Adwaita and hicolor icon themes | LGPL-3.0 / CC-BY-SA-3.0 and GPL-2.0 | apt |
| Wallpaper `wallpaper.jpg` (photo by Dirk Lach, edited) | Unsplash License | Bundled in this repo, 175 KB |
| ffmpeg | LGPL-2.1+ / GPL-2.0+ (Ubuntu build) | apt |

Files in this folder are original to this repo: the scripts, the MacLike Openbox theme (traffic-light masks from
`share/theme/make-buttons.py`), the dock icons (drawn by `share/icons/make-icons.py`), the tint2 and picom configs and the
fontconfig file. `share/openbox/rc.xml` started from Openbox's stock `rc.xml` (GPL-2.0) and is distributed under the same
terms. The wallpaper is described under Credits.

## Credits

Wallpaper: photo by Dirk Lach, https://unsplash.com/photos/RYGq_PGtPPk, [Unsplash License](https://unsplash.com/license)
(free to use; not an Unsplash+ photo). Edited (blur, darkened, cropped 16:9, grain): see `tools/wallpaper/`.

## Window decoration (macOS look)

Chrome draws its own title bar with the tabs in it (one row) and takes its window buttons from the
MacLike GTK theme: `browser.custom_chrome_frame=true` and `extensions.theme.system_theme=1` are seeded
into a new Chrome profile by `box-chrome`; `/etc/gtk-3.0/settings.ini` (and `gtk-4.0`) put the buttons
on the left (`gtk-decoration-layout=close,minimize,maximize:`). Chrome's lights are 12 px with a darker
rim, 20 px centre to centre, the first one 20 px from the window edge.
Other windows use the MacLike Openbox theme: 28 px title bar, 12 px circles, 20 px centre to centre,
first circle centred 14 px from the edge. Openbox 3.6 draws buttons only from 1-bit XBM masks
(`%s.xbm`, `%s_hover.xbm`, ... in libobrender), so those circles have no rim and no anti-aliasing,
and the first centre cannot go past 14 px without patching Openbox.
