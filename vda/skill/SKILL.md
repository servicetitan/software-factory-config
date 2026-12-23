---
name: vda-desktop
description: Use the box's virtual desktop (sf/vda) for anything graphical. Pick this whenever a task involves a GUI, a real browser (Chrome), opening a web page and looking at it, taking a screenshot, recording the screen, clicking or typing in an app, a terminal window, or saving visual evidence (a screenshot or video) that something works.
---

# The box desktop (sf/vda)

This box has a real desktop: an X display `:99` (1920x1200), Openbox, a dock, headed Google Chrome and an xterm. You
see it through screenshots and drive it with `xin` (mouse and keyboard). The commands below are on `PATH`.

| Command | What it does |
|---|---|
| `box-desktop start\|wait\|status\|stop\|restart` | Run the desktop. |
| `box-screenshot [path]` | Save the whole screen as a PNG and print its path. |
| `box-chrome [url]` | Headed Chrome on the desktop. Runs in the foreground until the window closes. |
| `box-terminal` | An xterm window on the desktop. |
| `xin move\|click\|dclick\|drag\|type\|key\|scroll ...` | Mouse and keyboard. |
| `ffmpeg` | Screen recording (`-f x11grab`). |

Every command needs `DISPLAY=:99`. It is already set in the box environment; if a command says it cannot open the
display, run `export DISPLAY=:99`.

## 1. Make sure the desktop is up

```bash
box-desktop status || { box-desktop start && box-desktop wait 60 && box-desktop status; }
```

`status` prints `Xkasmvnc`, `picom`, `openbox`, `tint2` as `up`, and exits 1 if anything is down. `box-desktop wait`
prints `ready`. Logs are in `/tmp/desktop/` (`start.log`, `xvnc.log`).

## 2. Open a page in Chrome

`box-chrome` does not return while Chrome runs. Start it detached, then give it a few seconds to draw:

```bash
nohup box-chrome https://example.com >/tmp/chrome.log 2>&1 </dev/null &
sleep 6
```

A second `box-chrome <url>` hands the URL to the Chrome that already runs. `pgrep -f user-data-dir=` shows whether Chrome runs.
Leave Chrome open when you are done; it is cheap. If it exits at once, read `/tmp/chrome.log`.

## 3. Take a screenshot, and look at it

```bash
box-screenshot /tmp/shot.png        # prints /tmp/shot.png
```

With no path it saves to `/workspace/.desktop/shots/shot-<date>-<time>.png`. It is the whole desktop (1920x1200), not one
window. Read the PNG with your image-reading tool to see it. Do not hand a screenshot in as evidence until you have looked
at it: it must show the page, not a black screen or a blank window.

## 4. Mouse and keyboard

```bash
xin click 960 600            # pixel on the 1920x1200 screen
xin click 0.5 0.5            # a number with a decimal point is a fraction of the screen
xin dclick X Y | xin drag X1 Y1 X2 Y2 | xin scroll X Y down 5
xin key ctrl+l               # focus Chrome's address bar
xin type "example.com"
xin key Return
```

Take a screenshot after each step to check what happened. Do not maximise windows: they open inset on purpose. Keys: `Return`, `Tab`, `Escape`, `BackSpace`, `Delete`, arrows,
`Page_Up`/`Page_Down`, `Home`/`End`, `space`, and chords such as `ctrl+l`, `ctrl+t`, `alt+Tab`.

## 5. A terminal window

```bash
nohup box-terminal >/dev/null 2>&1 </dev/null &
```

To change its size or place: `box-terminal -geometry 120x30+200+100`. Click into it, then `xin type "ls"` and `xin key Return`.

## 6. Record the screen

```bash
ffmpeg -y -loglevel error -nostdin -f x11grab -framerate 15 -video_size 1920x1200 -i :99 \
  -t 10 -c:v libx264 -preset veryfast -pix_fmt yuv420p /tmp/screen.mp4
```

`-t 10` is the length in seconds. To record while you work, run it in the background with a long `-t`, do the steps, then
stop it with `kill -INT <pid>` so the file is finished properly:

```bash
nohup ffmpeg -y -loglevel error -nostdin -f x11grab -framerate 15 -video_size 1920x1200 -i :99 \
  -c:v libx264 -preset veryfast -pix_fmt yuv420p /tmp/screen.mp4 >/tmp/rec.log 2>&1 </dev/null &
echo $! > /tmp/rec.pid
# ... do the steps ...
kill -INT "$(cat /tmp/rec.pid)"; sleep 2
```

## Where files go

Files land where you put them. `box-screenshot` with no argument uses `/workspace/.desktop/shots/`. Chrome's profile is
`~/.desktop/chrome`. Save evidence under `/tmp` or the workspace, and tell the user the path.

## When it fails

| Symptom | Fix |
|---|---|
| `box-desktop status` exits 1, or `cannot open display` / `unable to open display ":99"` | `box-desktop start && box-desktop wait 60`. Read `/tmp/desktop/start.log` and `/tmp/desktop/xvnc.log` if it still fails. |
| A command says `DISPLAY` is not set | `export DISPLAY=:99`. |
| The screenshot shows only the wallpaper | Chrome has not drawn yet or did not start. Wait 5 s and screenshot again. Check `/tmp/chrome.log`. |
| The screenshot is entirely black | The desktop is not running: `box-desktop restart && box-desktop wait 60`. Do not grab a window or the KasmVNC page instead; always use `box-screenshot`. |
| `box-chrome` hangs your command | It runs until closed. Always start it with `nohup ... </dev/null &`. |
| Chrome will not start after a restart | Run `box-chrome` again; it clears the stale lock itself. |
| A page is blocked (`ERR_BLOCKED_BY_ADMINISTRATOR`) | Chrome's policy blocks cloud-metadata addresses, cluster-internal names and `127.0.0.1:6901`. Use another URL. |
| Typed text goes nowhere | Click the target first (`xin click X Y`), take a screenshot to confirm focus, then `xin type`. |

The viewer (KasmVNC) on port 6901 is the box's **Desktop** site (`https://desktop--<box-slug>.<zone>/?autoconnect=true&resize=scale`): the user watches and uses the same screen there, signed in to Software Factory. You do not need it; use `box-screenshot` and `xin`.
