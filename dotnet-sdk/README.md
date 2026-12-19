# sf/dotnet-sdk

The .NET 8 SDK for a Software Factory box (Profiles v2 layer, Linux x64). Public nuget.org only: no private feed, no key.

## What you get

- .NET SDK **8.0.428** (runtime 8.0.34), installed in the box user's home: `/home/box/.dotnet`. Steps run as the box user, so
  no root and no apt.
- Pinned: the exact tarball version, with its **sha512** checked (the value in Microsoft's
  [8.0 release metadata](https://builds.dotnet.microsoft.com/dotnet/release-metadata/8.0/releases.json)).
- Env: `DOTNET_ROOT`, `PATH` (`~/.dotnet` and `~/.dotnet/tools` first), `DOTNET_CLI_TELEMETRY_OPTOUT=1`, `DOTNET_NOLOGO=1`,
  `DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1`.
- About 580 MB on disk, about 10 s to install on a box.
- The base image needs `libicu` (Ubuntu 24.04: `libicu74`) unless you set `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1`.

.NET 8 reached end of support on 2026-11-10; the layer stays on 8.0.x (the last 8.0 SDK). Bump `V` and `SHA` in `layer.yaml`
and publish under a new tag to move to a newer patch.

## Use it in a profile

```yaml
layers:
  - sf/base:latest        # or whichever base your profile uses
  - sf/dotnet-sdk:8
```

## Publish (maintainers)

```bash
sf publish -f dotnet-sdk/layer.yaml --tag 8 --visibility public
```

`sf publish` takes no version in the manifest: the tag is the version. Publishing identical files under the same tag changes
nothing; changed files need a new tag.

## Test

`dotnet-sdk/test/run-layer.py` turns `layer.yaml` into a script (its env, then its steps), so the test runs the layer's own
commands. `test/smoke.sh` then checks `dotnet --version` is 8.0.x, telemetry is off, and `dotnet new console` + `dotnet build`
+ `dotnet run` work. CI does it in a container built like `sf/base` (ubuntu:24.04, `box` user, uid 100). To run it by hand in
any Linux x64 box with python3-yaml:

```bash
python3 dotnet-sdk/test/run-layer.py dotnet-sdk/layer.yaml "$HOME/layer-home" > /tmp/apply.sh && bash /tmp/apply.sh
eval "$(sed -n 2,7p /tmp/apply.sh)" && dotnet-sdk/test/smoke.sh /tmp/w   # same env as the layer
```
