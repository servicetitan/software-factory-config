# sf/vda

A virtual desktop for a Software Factory box. It is a Profiles v2 layer. You add it to a profile, and the box starts with
a desktop you can open in a browser tab.

- [What it is](#what-it-is)
- [Quick start](#quick-start)
- [Using the desktop](#using-the-desktop)
- [Configuration](#configuration)
- [Look and feel](#look-and-feel)
- [Performance](#performance)
- [Troubleshooting](#troubleshooting)
- [Development](#development)
- [Notes](#notes)
- [Third-party software and licences](#third-party-software-and-licences)
- [Credits](#credits)

## What it is

`sf/vda` installs a small, fast desktop and a few `box-*` commands. An agent or a person can see the screen, click, type
and take screenshots. The viewer listens on `0.0.0.0:6901` and is the box's **Desktop** site,
`https://desktop--<box>.<zone>/`: every profile that uses the layer gets it, with no line in the profile. There is no VNC
password: the site is behind Software Factory sign-in and the Site check, which admits only members of the box's Workspace
(only its owner for a private box). Set `BOX_DESKTOP_VIEWER_BIND=127.0.0.1` to keep the viewer on loopback.

What is inside:

| Piece | What it does |
|---|---|
| **KasmVNC** | The X server (display `:99`, 1920x1200) and the browser viewer, on `0.0.0.0:6901` (the box's Desktop site). |
| **Openbox** | The window manager, with the `MacLike` theme (traffic-light buttons on the left). |
| **tint2** | Two bars: a dock at the bottom centre, and a menu bar at the top with the focused app and the clock. |
| **picom** | Soft, centred window shadows and a glass dock. |
| **Google Chrome** (stable) | The browser, started with `box-chrome`. |
| **xterm, Mousepad** | A terminal (`box-terminal`) and a text editor. |
| **Wallpaper** | A dark, blurred photo (see [Credits](#credits)). |

What it is not:

- It has no iPhone or phone emulator.
- It is for Profiles v2 only. It does nothing for the older (v1) profiles.
- It is amd64 only (KasmVNC and Chrome). On arm64 the install step installs nothing.
- It is not password protected and not meant to be exposed outside the box.

## Screenshots

![The sf/vda desktop: wallpaper, menu bar and dock](docs/screenshots/desktop.png)

*The empty desktop: wallpaper, menu bar at the top, dock at the bottom.*

![Chrome on the desktop](docs/screenshots/chrome.png)

*Chrome, with the title bar and the tabs in one row.*

![The terminal window](docs/screenshots/terminal.png)

*The terminal (`box-terminal`), with the `MacLike` title bar.*

![A smaller Chrome window with its shadow](docs/screenshots/window-shadow.png)

*A smaller window, to show the soft picom shadow.*

All four are real 1920x1200 screenshots from a box, scaled down to 1600 px wide.

## Quick start

### 1. Add the layer to a profile

In the profile's `profile.yaml`, list the layer under `layers:` as `publisher/name:tag`. The short form is a plain string:

```yaml
schemaVersion: 1.0.0
kind: Profile
name: <publisher>/<your-profile>
description: A box with a desktop
base: sf/base:<tag>
layers:
  - sf/vda:<tag>
```

The long form is a mapping with `name:`. It also takes `with:` (values for the layer's inputs) and `enabled:` (a
condition). `sf/vda` declares no inputs, so it needs no `with:`.

```yaml
layers:
  - name: sf/vda:<tag>
    enabled: ${{ inputs.desktop }}     # optional: turn the layer on from a profile input
inputs:
  - name: desktop
    type: boolean
    default: "true"
    description: Start the virtual desktop
```

Profile inputs have a `name` (lowercase), a `type` (`string`, `number`, `boolean` or `choice`), and either a `default` or
`required: true`. A `choice` also lists its `options`.

### 2. Start a box and open the viewer

The layer's `desktop` entrypoint runs `box-desktop start`, waits until the desktop is ready, and then stays alive. So
the desktop is up when the box is. The box's sidebar lists a **Desktop** site. To check from inside the box:

```bash
box-desktop status
```

Then open the viewer (see [Open the viewer](#open-the-viewer)).

### Status

The layer is in this repo, and its CI is green. It is not yet published to the SF registry, so `sf/vda:<tag>` does not
resolve yet. The layer's tag is set at publish time, so `layer.yaml` has no `version:`:

```bash
sf publish -f vda/layer.yaml --tag <tag> --visibility public
```

The syntax above comes from the Profiles v2 manifest parser and the `sf publish` command in the `software-factory` repo.
It was not tested here against a live registry.

## Using the desktop

### `box-desktop`

```bash
box-desktop start          # start in the background and return at once; the log is /tmp/desktop/start.log
box-desktop wait [secs]    # block until every piece is up and the viewer answers (default 60 s); prints "ready"
box-desktop status         # one line per piece; exit code 1 if anything is down
box-desktop stop           # stop the desktop, and a start-up that is still running
box-desktop restart        # stop, then start
```

`status` looks like this when all is well:

```text
Xkasmvnc: up
picom: up
openbox: up
tint2: up
viewer: 0.0.0.0:6901
```

`start` does nothing if the desktop already runs. `wait` exits with code 1 if the desktop is not ready in time.

### Open the viewer

The layer declares the viewer as a box site (`sites:` in `layer.yaml`), so every box with the layer has a **Desktop** site
in its sidebar, at:

```text
https://desktop--<box-slug>.<zone>/?autoconnect=true&resize=scale
```

Open it signed in to Software Factory. The Site check admits members of the box's Workspace (only the owner for a private
box); anyone else gets the sign-in or refusal page, never the desktop. `autoconnect=true` connects at once, and
`resize=scale` fits the 1920x1200 screen to the tab (the screen size itself is fixed, `-AcceptSetDesktopSize=0`).

Click the desktop to give it the keyboard. `box-desktop` leaves Alt, Meta and Super on one keycode each: with the
default keymap's second Alt key, a Mac viewer's Option could leave Alt held on the server, so Space opened the window
menu and typing stopped reaching windows. If keys still stop, `box-desktop stop && box-desktop start` resets the server.

A profile or another layer that also declares a site named `desktop`, or port `6901`, is refused at publish, `sf build` and
box create, with an error naming both. Rename or drop the other site, or move the viewer with `BOX_DESKTOP_VIEWER_PORT`
(the site still points at 6901, so a profile doing that should not rely on the Desktop site).

Without the site (for example `BOX_DESKTOP_VIEWER_BIND=127.0.0.1`), forward the port instead:

```bash
kubectl -n <namespace> port-forward pod/<box-pod> 6901:6901
# then browse to http://127.0.0.1:6901/
```

Inside the box, you can open the same address in the desktop's own Chrome, but Chrome's policy blocks `127.0.0.1:6901`
and `localhost:6901`, so use your own browser outside the box.

### Other commands

| Command | What it does |
|---|---|
| `box-chrome [chrome args]` | Headed Chrome on the desktop. See below. |
| `box-terminal [xterm args]` | An xterm window (JetBrains Mono, dark warm colours). Opens inset at `80x40+60+75`; pass `-geometry 120x30+200+100` to change it. |
| `box-screenshot [path]` | Save the whole desktop as a PNG and print its path. Default: `/workspace/.desktop/shots/shot-<date>-<time>.png`. |
| `xin move\|click\|dclick\|drag\|type\|key\|scroll …` | Mouse and keyboard through XTEST. A coordinate with a decimal point is a fraction of the screen (`xin click 0.5 0.5` is the centre); a whole number is a pixel. |

`xin` forms: `xin move X Y`, `xin click X Y [button]`, `xin dclick X Y`, `xin drag X1 Y1 X2 Y2`, `xin type "text"`,
`xin key Return` (or `ctrl+l`), `xin scroll X Y up|down [n]`.

`box-active-app` and `box-round` are helpers that `box-desktop` starts; you do not run them yourself.

### `box-chrome`

```bash
box-chrome                       # a Chrome window
box-chrome https://example.com   # open a page
```

- It runs `/usr/bin/google-chrome-stable` with its own profile in `~/.desktop/chrome` (set `BOX_CHROME_PROFILE` to use
  another profile directory; a different directory gives a separate Chrome process).
- A window opens inset from the screen edges (6% each side, 70 px from the top), unless you pass your own
  `--window-size` or `--window-position`.
- It passes `--no-first-run --no-default-browser-check --disable-gpu --password-store=basic --hide-crash-restore-bubble`.
  There is no GPU, so rendering is in software.
- It clears a stale `SingletonLock` left by a previous pod, so Chrome starts after a box restart.
- It adds `--no-sandbox` only when Chrome cannot sandbox (see [Troubleshooting](#chrome-and---no-sandbox)).

To add an app to the dock, drop a `NN-name.desktop` file in `/opt/profile/desktop/apps.d/`. The icon must be exactly
48 px. The layer's own launchers (`10-terminal`, `20-browser`, `90-editor`) and yours are sorted together by file name, so
`50-myapp.desktop` lands between the browser and the editor.

## Configuration

All settings are environment variables. Set them where `box-desktop` runs (for example in the profile's environment).

### The desktop (`box-desktop`)

| Name | Default | Effect |
|---|---|---|
| `BOX_DESKTOP_DISPLAY_NUM` | `99` | X display number. The scripts export `DISPLAY=:<num>`. |
| `BOX_DESKTOP_GEOMETRY` | `1920x1200` | Screen size. A viewer cannot resize it (`-AcceptSetDesktopSize=0`). Also used by `box-screenshot` and `box-chrome`. |
| `BOX_DESKTOP_VIEWER_PORT` | `6901` | The viewer's port. The Desktop site points at 6901. |
| `BOX_DESKTOP_VIEWER_BIND` | `0.0.0.0` | The viewer's listen address. `127.0.0.1` keeps it on loopback (no Desktop site). |
| `BOX_DESKTOP_WALLPAPER` | `/usr/local/share/box-desktop/wallpaper.jpg` | The background image, scaled to fill the screen. `none` turns it off; a path uses another image. A missing file falls back to the colour. |
| `BOX_DESKTOP_BG` | `#1c1e24` | The plain background colour, used when there is no wallpaper. |
| `BOX_DESKTOP_COMPOSITOR` | `1` | `0` skips picom: no shadows, an opaque dock, about 10 MiB less memory. |
| `BOX_DESKTOP_GLX` | `0` | `1` keeps the X server's GLX extension. Off by default: it loads Mesa's software GL (about 45 MiB) and nothing here uses it. |
| `BOX_DESKTOP_PROFILE_DIR` | `/opt/profile/desktop` | Where the profile's extra dock launchers (`apps.d/`) are read from. |
| `BOX_DESKTOP_STATE` | `/tmp/desktop` | Logs and generated files (dock config, pid file). |
| `BOX_WORKSPACE` | `/workspace` | The workspace; `box-desktop` creates `.desktop/shots` in it. |

### Other scripts

| Name | Default | Used by | Effect |
|---|---|---|---|
| `BOX_CHROME_PROFILE` | `~/.desktop/chrome` | `box-chrome` | Chrome's user-data directory. |
| `BOX_TERMINAL_GEOMETRY` | `80x40+60+75` | `box-terminal` | xterm geometry, unless you pass `-geometry`. |
| `BOX_ROUND_RADIUS` | `10` | `box-round` | Window corner radius in pixels. |
| `BOX_ROUND_INTERVAL` | `0.5` | `box-round` | Seconds between looks at the window list. |
| `BOX_ACTIVE_APP_POLL` | `30` | `box-active-app` | Seconds the menu-bar helper waits for a change before it prints again. |
| `BOX_X11_DIR` | `/tmp/.X11-unix` | `box-active-app` | Directory of the X socket. |
| `XIN_DELAY` | `0.04` | `xin` | Seconds between typed characters. |
| `DISPLAY` | `:99` | `box-chrome`, `box-round`, `xin`, `box-active-app` | The X display. `box-screenshot` uses `:${BOX_DESKTOP_DISPLAY_NUM}`. |

### Build time (`desktop/install.sh`)

| Name | Default | Effect |
|---|---|---|
| `KASMVNC_VERSION` | `1.5.2` | KasmVNC release to install. |
| `KASMVNC_SHA256` | the pinned hash | Checksum of that release's `.deb`. Change it with the version. |
| `CHROME_VERSION` | empty (latest stable) | Pin an older Chrome that is still in Google's pool. |

### Test (`test/smoke.sh`)

| Name | Default | Effect |
|---|---|---|
| `MAX_VIEWER_S` | `3` | Most seconds until the viewer answers. |
| `MAX_PROCS_S` | `3` | Most seconds until every process is up. |
| `MAX_IDLE_CPU_PCT` | `3` | Most idle CPU, in % of one core. |

## Look and feel

The window dressing follows macOS.

![Chrome's traffic lights, zoomed 4x](docs/screenshots/traffic-lights.png)

*Chrome's red, yellow and green window buttons, in one row with the tabs (zoomed 4x).*

- **Chrome:** it draws its own title bar with the tabs in it, so the title bar and the tabs are **one row**. Its window
  buttons come from the `MacLike` GTK theme: red, yellow and green circles (`#ff5f57`, `#febc2e`, `#28c840`) on the left.
  `box-chrome` seeds `browser.custom_chrome_frame=true` and `extensions.theme.system_theme=1` into a **new** profile, and
  `/etc/gtk-3.0/settings.ini` and `gtk-4.0/settings.ini` set `gtk-decoration-layout=close,minimize,maximize:`.
- **Other windows (xterm, Mousepad…):** the `MacLike` Openbox theme gives a 28 px title bar, 12 px circles 20 px apart
  (centre to centre), and a centred title. The first circle is centred 14 px from the edge.
- **Rounded corners:** `box-round` gives each normal window a rounded shape (10 px). The dock, menu bar and menus are not
  rounded. A zoomed, full-width window stays square, as on macOS.
- **Shadows:** picom draws a soft shadow of 30 px, centred on the window (opacity 0.7). The dock and the menu bar have none.
- **Menu bar:** a thin, light strip across the top. The left shows the name of the focused app, the right the clock.
- **Fonts:** Inter for the interface, JetBrains Mono for monospace, with grayscale anti-aliasing.

**Known limit:** Openbox 3.6 draws title-bar buttons only from 1-bit XBM masks. So the circles in non-Chrome windows have no
darker rim and no anti-aliasing, and the first circle cannot be moved past 14 px from the edge without patching Openbox.
Chrome's own lights (12 px, with a darker rim, first one 20 px from the edge) do not have this limit.

## Performance

Median of 5 runs, one container per run, the same machine and the same pinned `ubuntu:24.04` (from the PR that added the layer):

| | Before (first port) | Bare KasmVNC + Openbox + tint2 | **sf/vda** |
|---|---|---|---|
| Viewer answers HTTP 200 | 31 ms | 32 ms | **25 ms** |
| Every desktop process up | never (a bug, below); 3.5 s in a spike | 61 ms | **153 ms** |
| Idle RAM (sum of PSS, all processes) | 141 MiB | 65 MiB | **112 MiB** |
| Idle CPU (6 s window, % of one core) | 100.2% | 0.17% | **0.50%** |

A later run with the macOS title-bar change: viewer up in 160 ms, idle RAM 106.1 MiB. The image is about 2 GB.

The "before" CPU was 100% because tint2 forks a helper that closes every file descriptor up to the process limit, about
10^9 in a container. `box-desktop` now starts tint2 with a soft limit of 1024.

**How to measure.** The smoke test prints the same numbers (see [Development](#development)):

```text
viewer_http200_ms=...
all_procs_up_ms=...
idle_cpu_pct=...
idle_ram_mib=...
```

By hand, in a running desktop: time `box-desktop start` until `curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:6901/`
prints `200`; sum the `Pss:` lines of `/proc/<pid>/smaps_rollup` over all processes for RAM; and read the CPU time
(fields 14 and 15 of `/proc/<pid>/stat`) twice, a few seconds apart, for idle CPU. `BOX_DESKTOP_COMPOSITOR=0` saves about
10 MiB, at the cost of shadows. These numbers come from one machine; CI runners are slower, so the test's limits are loose.

## Troubleshooting

### Logs

| File | What is in it |
|---|---|
| `/tmp/desktop/start.log` | The start-up sequence (`box-desktop start` prints this path). |
| `/tmp/desktop/xvnc.log` | The KasmVNC X server. |
| `/tmp/desktop/openbox.log`, `round.log`, `dock.log`, `menubar.log` | One file per piece. |
| `/tmp/desktop/compositor.log` | picom. |

`/tmp/desktop` is `BOX_DESKTOP_STATE`.

### The display did not start

`box-desktop: display did not start; see /tmp/desktop/xvnc.log`. `box-desktop` waits up to 30 s for the X server to answer,
and gives up sooner if its process dies. Read `xvnc.log`. After a container restart the old X socket and lock file are
removed for you on the next `start`.

### `box-desktop wait` times out

It needs Xkasmvnc, openbox, picom (unless `BOX_DESKTOP_COMPOSITOR=0`), two tint2 processes, and the viewer answering HTTP 200.
Run `box-desktop status` to see which is down, then read that piece's log.

### Chrome and `--no-sandbox`

`box-chrome` adds `--no-sandbox` only when Chrome cannot create its sandbox: when you run as root, or when user namespaces
are blocked (`unshare -U true` fails, as in plain docker or CI). In a box, as the box user, user namespaces work and Chrome
keeps its sandbox. The "unsupported command-line flag" bar that the flag would show is switched off by the managed policy
`CommandLineFlagSecurityWarningsEnabled=false`.

### Chrome ignores a change to its title bar or other first-run preferences

`box-chrome` writes its first-run preferences only when `~/.desktop/chrome/Default/Preferences` does not exist. An existing
Chrome profile keeps its old preferences. To get the defaults again, remove the profile (`rm -rf ~/.desktop/chrome`) or use a
new one with `BOX_CHROME_PROFILE`.

### Chrome will not start after a box restart

A restart leaves the old pod's lock in the profile. `box-chrome` removes `SingletonLock`, `SingletonSocket` and
`SingletonCookie` when no Chrome of this pod uses the profile, so just run it again.

### A page is blocked

Chrome's managed policy blocks cloud-metadata addresses, cluster-internal names and the viewer port (`URLBlocklist` in
`desktop/share/chrome-policy.json`).

## Development

### Run the smoke test locally

You need Docker. Build the test image from the repo root, then run the test as the `box` user. `--init` gives the container
a proper PID 1, so stopped processes are reaped:

```bash
docker build -f vda/test/Dockerfile -t sf-vda-test .
mkdir -m 777 out
docker run --rm --init -v "$PWD/out:/out" -v "$PWD/vda/test:/test:ro" sf-vda-test /test/smoke.sh /out
```

The first build downloads KasmVNC and Chrome, so it takes a few minutes. `out/` gets `results.txt`, `desktop.png`,
`chrome.png`, `processes.txt` and logs. The test prints `PASS` or `FAIL` for each check and ends with `SMOKE OK` (exit 0) or
`SMOKE FAILED` (exit 1). It checks:

- `box-round` keeps its request and reply pairing after an X error;
- a start that is stopped at once leaves nothing behind;
- the viewer answers HTTP 200 and every process comes up in time, and `box-desktop wait` and `status` succeed;
- the dock config is fresh and complete, and the display did not need a retry;
- idle CPU is under the limit; the desktop screenshot is not blank;
- the GTK and Openbox theme settings (decoration layout, traffic lights, geometry);
- Chrome opens a window with its own frame, and its screenshot is not blank;
- `stop` ends everything, and with `BOX_DESKTOP_COMPOSITOR=0` the desktop still starts and reports healthy.

The test image mirrors only what the layer relies on: the pinned `ubuntu:24.04`, a `box` user (uid 100), `/workspace` and
`/home/box`. The real `sf/base` image is not part of this repo. The Dockerfile runs the same steps as `layer.yaml` (`tools`,
`desktop`, `check`).

### CI

`.github/workflows/vda.yml` runs on pull requests and on pushes to `master` that touch `vda/**` or the workflow itself:

1. **Shell syntax:** `bash -n` on the shell scripts, `py_compile` on the Python ones.
2. **Build:** `docker build -f vda/test/Dockerfile`.
3. **Smoke test:** the same `docker run` as above, as the `box` user (the CI command has no `--init`).
4. **Upload:** `out/` is uploaded as the `vda-smoke` artifact, also when a step fails.

The repo has no separate markdown linter.

### Regenerate the wallpaper

`tools/wallpaper/make-wallpaper.mjs` makes `wallpaper.jpg` from the original photo. See `tools/wallpaper/README.md`. It
needs `playwright-core` and Google Chrome on the machine that runs it, not in the box.

## Notes

- Chrome's managed policy also turns off the sign-in button and prompts (`BrowserSignin=0`, `SyncDisabled`), promotions, the
  default-browser prompt and metrics reporting, so a demo shows no bubbles.
- picom's own corner rounding leaks X memory, so it is off; `box-round` shapes window frames instead.
- Nothing sleeps for a fixed time at start-up. Each piece waits for the signal it needs (the X server answering `xset q`,
  picom forking after it took the screen, Openbox announcing itself), and independent pieces start together. tint2 is the
  only piece that waits on the compositor, because it gets true transparency only if one already runs.

## Third-party software and licences

Nothing below is vendored in this repo; apt or the vendor's site provides it at build time.

| Item | Licence | How it gets in |
|---|---|---|
| KasmVNC 1.5.2 | GPL-2.0 | Release `.deb` from GitHub, sha256-checked |
| Google Chrome stable | Google Chrome Terms of Service (proprietary) | Google's apt index, sha256-checked |
| Openbox, tint2, picom, feh, xterm, Mousepad | GPL-2.0 / MIT / MPL-2.0 (picom), see each package | apt |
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
