# sf/dotnet-sdk

The .NET SDK for a Software Factory box (Profiles v2 layer, Linux x64). **One layer; the SDK version is an input.** Public
nuget.org only: no private feed, no key.

## Use it in a profile

```yaml
layers:
  - name: sf/dotnet-sdk:1
    with:
      version: "10.0"      # a channel: its latest SDK. Or an exact SDK: 8.0.428
```

| Input | Type | Default | Values |
|---|---|---|---|
| `version` | string | `10.0` (the latest 10.0 SDK, LTS) | an exact SDK version (`8.0.428`, `10.0.405`) or a channel (`8.0`, `10.0`: that channel's latest SDK) |

Pin an exact version for repeatable boxes; a channel moves when Microsoft ships a patch. Only the `<major>.<minor>` and
`<major>.<minor>.<patch>` shapes are accepted (`latest`, `10`, or anything with other characters is refused).

**.NET 8 reached end of support on 2026-11-10** (8.0.428 is the last 8.0 SDK). It still installs, for projects not yet moved.
.NET 10 is LTS, supported until 2028-11-14.

## What it does

- Installs the SDK in the box user's home, `/home/box/.dotnet` (steps run as the box user: no root, no apt). Use one version per
  box: a second `sf/dotnet-sdk` would install over the first.
- **Integrity.** `install.sh` reads Microsoft's official release metadata for the channel
  (`https://builds.dotnet.microsoft.com/dotnet/release-metadata/<channel>/releases.json`), finds the linux-x64 SDK tarball and
  its **sha512** there, downloads it from `builds.dotnet.microsoft.com` only, and checks the sha512. It fails the step, and
  installs nothing, if the version is malformed, the channel or version is not in the metadata, the hash is not a sha512, the
  download does not match, or the installed `dotnet --version` is not the version asked for.
- Env: `DOTNET_ROOT`, `PATH` (`~/.dotnet` and `~/.dotnet/tools` first), `DOTNET_CLI_TELEMETRY_OPTOUT=1`, `DOTNET_NOLOGO=1`,
  `DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1`, and `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1` (sf/base has no libicu, and a step can't
  install it), with `DOTNET_SYSTEM_GLOBALIZATION_PREDEFINED_CULTURES_ONLY=false` so `dotnet new` doesn't print dozens of "Locale ... does not match any known cultures" warnings.
- About 580 MB on disk, about 10 s to install on a box.

## Checkpoints

Layer inputs are part of the layer's checkpoint key: each `version` value gets its own checkpoint, and so does every layer
listed after this one. Changing the version in a profile reruns this layer's install (and later layers' steps) once. A channel
such as `10.0` is the *input value*, so it does not change the key when Microsoft ships a new patch: a box restored from a
checkpoint keeps the SDK it was built with. Use an exact version to get a new checkpoint on purpose.

## Publish (maintainers)

```bash
sf publish -f dotnet-sdk/layer.yaml --tag 1 --visibility public
```

The manifest has no version: the tag is the version. Publishing identical files under the same tag changes nothing; changed
files need a new tag (`latest` moves). The folder is the recipe: `layer.yaml`, `install.sh` and this README.

## Test

`tests/dotnet-sdk/run-layer.py` fills the layer's inputs and `${{ layer.path }}` and prints a script of its env and steps, so the
test runs the layer's own commands. `smoke.sh <major>` checks `dotnet --version` is `<major>.0.x`, telemetry is off, and
`dotnet new console` + `dotnet build` + `dotnet run` work. `negative.sh` checks that an unlisted or malformed version fails and
leaves nothing installed. CI runs the smoke for `8.0`, `10.0` and `8.0.428` in a container built like sf/base (ubuntu:24.04,
`box` user uid 100, no libicu, no python). By hand, on any Linux x64 machine with python3-yaml:

```bash
LAYER_PATH="$PWD/dotnet-sdk" python3 tests/dotnet-sdk/run-layer.py dotnet-sdk/layer.yaml "$HOME/layer-home" version=8.0 > /tmp/apply.sh
bash -c '. /tmp/apply.sh && tests/dotnet-sdk/smoke.sh 8 /tmp/w'
```
