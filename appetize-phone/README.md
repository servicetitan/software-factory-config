# sf/appetize-phone

An iPhone window on the box desktop. A Profiles v2 layer that adds one command, `box-emulator`, which opens a headed Chrome
window showing the [Appetize](https://appetize.io) cloud phone stream of a **public share link**. It is for evidence videos:
record the desktop while the phone runs.

It has no API token, no login, no proxy and no secrets. The phone shows the app behind the share link and nothing else.

## Use it in a profile

It needs `sf/vda` (the desktop and `box-chrome`) listed **before** it.

```yaml
layers:
  - sf/vda:<tag>
  - name: sf/appetize-phone:<tag>
    with:
      public_key: <the part after appetize.io/embed/>   # required
      # device: iphone16pro      # default
      # os_version: "26.0"       # default
```

| Input | Type | Default | Meaning |
|---|---|---|---|
| `public_key` | string, **required** | none | The Appetize public key: the last part of the share link `appetize.io/embed/<public_key>`. A public link, not a secret. 10-64 letters and digits. |
| `device` | string | `iphone16pro` | Appetize device id. Lowercase letters and digits. |
| `os_version` | string | `26.0` | iOS version of that device (`26.0`, `18.4`). |

The inputs are checked when the layer is applied; a value that is not a plain token fails the step.

## The command

```bash
box-emulator open      # open the window (does nothing if it is open already)
box-emulator close     # close it
box-emulator status    # "open (iphone16pro, iOS 26.0)" or "closed"; exit code 1 when closed
```

`open` needs the desktop to be running (`box-desktop status`). It starts `box-chrome` in app mode, with its own Chrome
profile (`~/.desktop/emulator-ios`), on the right side of the screen, 980 px tall and as wide as an iPhone 16 Pro screen. The
page is `https://appetize.io/embed/<public_key>?device=<device>&osVersion=<os_version>&scale=auto&autoplay=true&centered=both&toolbar=false`.
The stream takes a few seconds to start. Chrome decodes it in software, so give the box a CPU share (about one core).

Optional environment variables for `open`: `BOX_EMULATOR_HEIGHT` (window height, default 980), `BOX_EMULATOR_SIZE`
(`WIDTH,HEIGHT`), `BOX_EMULATOR_POS` (`X,Y`), `BOX_EMULATOR_PROFILE` (Chrome profile directory).

## What it does

- Copies `box-emulator` to `~/.local/bin` and puts that directory first on `PATH`.
- Writes the three inputs to `~/.config/box-emulator/env`, which the command reads.
- Needs the box to reach `appetize.io` over the network.

## Not included

The Appetize API token, the automated login, the Appetize network proxy (the phone cannot reach services inside the box) and
the Mac proxy. Those are separate gaps in Profiles v2. The v1 profile's version of `box-emulator` also drove the phone through
the `appetize` CLI; this one only shows a public stream.

## Publish (maintainers)

```bash
sf publish -f appetize-phone/layer.yaml --tag <tag> --visibility public
```

## Test

`tests/appetize-phone/smoke.sh` runs in the `sf/vda` test image after `run-layer.py` applied this layer's own steps: the
command is on `PATH`, `open` fails without a desktop, then with a desktop it opens the Chrome window with the URL built from
the inputs, `status` and `close` agree, a screenshot is taken, and odd input values are refused. CI
(`.github/workflows/appetize-phone.yml`) also checks that `public_key` is required. It does not check the live stream: that
needs the network and an Appetize session.
