# software-factory-config

Shared Software Factory Profiles v2 layers (VDA, harnesses, docker…), published to the SF registry as `sf/<layer>`. Open to contributions.

## Layers

| Layer | What it is |
|---|---|
| [`sf/vda`](vda/README.md) | A virtual desktop: KasmVNC viewer, Openbox, dock and menu bar, Google Chrome, `box-*` commands. See [`vda/README.md`](vda/README.md) for how to use it, configure it and test it. |

## Contributing

Each layer is a folder with a `layer.yaml`, its files, a README and a smoke test. CI (`.github/workflows/`) builds the layer on
the same pinned Ubuntu `sf/base` starts from and runs the smoke test. Keep the repo public-safe: no internal hostnames,
registries, tokens or customer data, and no files whose licence does not allow public redistribution.
