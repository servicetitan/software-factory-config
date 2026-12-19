#!/usr/bin/env python3
"""Print a bash script that does what a box does with a layer: export its env, run its steps in order.
Usage: run-layer.py ../layer.yaml [HOME_DIR]     (HOME_DIR replaces /home/box, to try the layer outside a real box)
CI and local checks run the layer's own commands from layer.yaml this way, so the test can't drift from the layer."""
import shlex, sys
import yaml

doc = yaml.safe_load(open(sys.argv[1]))
home = sys.argv[2] if len(sys.argv) > 2 else "/home/box"
sub = lambda s: s.replace("/home/box", home)
print("set -euo pipefail")
print(f"export HOME={shlex.quote(home)}")
for k, v in (doc.get("env") or {}).items():
    print(f"export {k}={shlex.quote(sub(str(v)))}")
for s in doc["steps"]:
    print(f"echo '=== step: {s['name']}'")
    print(f"bash -c {shlex.quote(s['run'])} || exit 1")  # a failed step stops the run, even where `set -e` is off (in a && list)
