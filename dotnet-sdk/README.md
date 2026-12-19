# sf/dotnet-sdk

The .NET SDK for a Software Factory box (Profiles v2 layer, Linux x64). One layer name, two tags, each published from its own
folder: `sf/dotnet-sdk:8` (`8/`) and `sf/dotnet-sdk:10` (`10/`). Public nuget.org only: no private feed, no key.

| Tag | SDK | Runtime | Support |
|---|---|---|---|
| `8` | 8.0.428 | 8.0.34 | **End of support since 2026-11-10** (the last 8.0 SDK). Kept for projects not yet moved. |
| `10` | 10.0.405 | 10.0.16 | LTS, supported until 2028-11-14. |

## What you get

- The SDK installed in the box user's home: `/home/box/.dotnet`. Steps run as the box user, so no root and no apt.
- Pinned: the exact tarball version, with its **sha512** checked (the value in Microsoft's release metadata:
  [8.0](https://builds.dotnet.microsoft.com/dotnet/release-metadata/8.0/releases.json),
  [10.0](https://builds.dotnet.microsoft.com/dotnet/release-metadata/10.0/releases.json)).
- Env: `DOTNET_ROOT`, `PATH` (`~/.dotnet` and `~/.dotnet/tools` first), `DOTNET_CLI_TELEMETRY_OPTOUT=1`, `DOTNET_NOLOGO=1`,
  `DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1`.
- About 580 MB on disk and about 10 s to install on a box.
- The base image needs `libicu` (Ubuntu 24.04: `libicu74`) unless you set `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1`.

Use one tag per profile: both install into `~/.dotnet`.

## Use it in a profile

```yaml
layers:
  - sf/base:latest        # or whichever base your profile uses
  - sf/dotnet-sdk:10      # or :8
```

To move to a newer patch, edit `V` and `SHA` (the only two places) in `<major>/layer.yaml` and publish under a new tag.

## Publish (maintainers)

```bash
sf publish -f dotnet-sdk/8/layer.yaml  --tag 8  --visibility public
sf publish -f dotnet-sdk/10/layer.yaml --tag 10 --visibility public
```

`sf publish` takes no version in the manifest: the tag is the version. Publishing identical files under the same tag changes
nothing; changed files need a new tag.

## Test

`test/run-layer.py` turns a `layer.yaml` into a script (its env, then its steps), so the test runs the layer's own commands.
`test/smoke.sh <major>` then checks `dotnet --version` is `<major>.0.x`, telemetry is off, and `dotnet new console` +
`dotnet build` + `dotnet run` work. CI does it for both layers in a container built like `sf/base` (ubuntu:24.04, `box` user,
uid 100). By hand, on any Linux x64 box with python3-yaml:

```bash
python3 dotnet-sdk/test/run-layer.py dotnet-sdk/10/layer.yaml "$HOME/layer-home" > /tmp/apply.sh
bash -c '. /tmp/apply.sh && dotnet-sdk/test/smoke.sh 10 /tmp/w'   # the layer's env and steps, then the smoke test
```
