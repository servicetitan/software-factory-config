#!/usr/bin/env python3
"""Print a bash script that does what a box does with a layer: export its env, run its steps in order.
Usage: run-layer.py LAYER.yaml HOME_DIR [key=value ...]
  HOME_DIR replaces /home/box (to try the layer outside a real box); key=value sets a layer input, like a profile's `with:`.
Fills `${{ inputs.NAME }}` (given value, else the default) and `${{ layer.path }}` (the layer's folder) the way the platform's
profile compiler does, so CI and local checks run the layer's own commands and can't drift from it."""
import os, re, shlex, sys
import yaml

path, home, given = sys.argv[1], sys.argv[2], dict(a.split("=", 1) for a in sys.argv[3:])
doc = yaml.safe_load(open(path))
layer_dir = os.environ.get("LAYER_PATH") or os.path.dirname(os.path.abspath(path))  # LAYER_PATH: where the layer is mounted where it runs
inputs = {i["name"]: i for i in doc.get("inputs") or []}
for name in inputs:  # sf publish refuses any other input name, so a layer CI passed would still fail to publish
    if not re.fullmatch(r"[a-z][a-z0-9_]*", name):
        sys.exit(f"input {name}: input names are lowercase letters, digits and _, starting with a letter (sf publish refuses others)")
for k in given:
    if k not in inputs:
        sys.exit(f"{k} is not an input of {doc['name']} ({', '.join(inputs) or 'it has none'})")
values = {}
for name, i in inputs.items():
    if name in given:
        values[name] = given[name]
    elif "default" in i:
        values[name] = str(i["default"])
    else:
        sys.exit(f"input {name} is required")

def fill(text):
    text = re.sub(r"\$\{\{\s*inputs\.(\w+)\s*\}\}", lambda m: values[m.group(1)], text)
    text = re.sub(r"\$\{\{\s*layer\.path\s*\}\}", layer_dir, text)
    if "${{" in text:
        sys.exit(f"unsupported expression in: {text}")
    return text

sub = lambda s: s.replace("/home/box", home)
print("set -euo pipefail")
print(f"export HOME={shlex.quote(home)}")
for k, v in (doc.get("env") or {}).items():
    print(f"export {k}={shlex.quote(sub(fill(str(v))))}")
for s in doc["steps"]:
    print(f"echo '=== step: {s['name']}'")
    print(f"bash -c {shlex.quote(fill(s['run']))} || exit 1")  # a failed step stops the run, even where `set -e` is off (in a && list)
