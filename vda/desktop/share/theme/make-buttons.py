#!/usr/bin/env python3
"""Regenerate the traffic-light masks for the MacLike Openbox theme.

Openbox draws a button as a 1-bit XBM mask in a per-button colour (themerc), so each
button is the same filled circle and only the colour differs. Run from this directory:

    python3 make-buttons.py

It writes MacLike/openbox-3/{close,iconify,max,max_toggled}.xbm.
"""
import pathlib

SIZE = 14  # the button box Openbox allots (font height - 2); the circle is 12 px, flush right in it
DIA = 12   # macOS traffic light diameter
OFFX, OFFY = 2, 1  # right-aligned, so with the 6 px edge gap the first centre is 14 px in and spacing is 20 px
out = pathlib.Path(__file__).parent / "MacLike" / "openbox-3"
out.mkdir(parents=True, exist_ok=True)

c = (DIA - 1) / 2
r = DIA / 2 - 0.2
rows = []
for y in range(SIZE):
    bits = 0
    for x in range(SIZE):
        if (x - OFFX - c) ** 2 + (y - OFFY - c) ** 2 <= r * r:
            bits |= 1 << x  # XBM is least-significant-bit first
    rows.append(bits)

per_row = (SIZE + 7) // 8
data = []
for bits in rows:
    for b in range(per_row):
        data.append((bits >> (8 * b)) & 0xFF)

for name in ("close", "iconify", "max", "max_toggled"):
    body = ", ".join(f"0x{v:02x}" for v in data)
    (out / f"{name}.xbm").write_text(
        f"#define {name}_width {SIZE}\n#define {name}_height {SIZE}\n"
        f"static unsigned char {name}_bits[] = {{\n  {body} }};\n"
    )
print("wrote", ", ".join(sorted(p.name for p in out.glob("*.xbm"))))
