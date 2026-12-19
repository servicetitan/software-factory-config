#!/usr/bin/env python3
"""Draw the dock's macOS-style app icons: squircle tiles, soft gradients, one glyph each.

Needs Pillow on the machine that runs it (not in the box image). Run from this directory:

    python3 make-icons.py

It writes terminal.png and editor.png (256x256) plus 48 px copies. The browser icon is Chrome's
own logo, installed with the package, so it is not drawn here. The phone icons belong to the
emulator add-on: see box/desktop-addons/emulator/share/icons/make-icons.py.
"""
import math
import pathlib
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = pathlib.Path(__file__).parent
S = 4          # draw at 4x, then shrink, for smooth edges
N = 256 * S


def squircle_mask(size, n=5.0, inset=0.04):
    """A superellipse, the shape macOS app icons are cut to (rounder than a rounded rect)."""
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    c = size / 2
    r = size / 2 * (1 - inset * 2)
    pts = []
    for i in range(1440):
        t = 2 * math.pi * i / 1440
        ct, st = math.cos(t), math.sin(t)
        x = r * math.copysign(abs(ct) ** (2 / n), ct)
        y = r * math.copysign(abs(st) ** (2 / n), st)
        pts.append((c + x, c + y))
    d.polygon(pts, fill=255)
    return m


def vertical_gradient(size, top, bottom):
    g = Image.new("RGB", (1, size))
    for y in range(size):
        t = y / (size - 1)
        g.putpixel((0, y), tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return g.resize((size, size))


def tile(top, bottom):
    """Gradient squircle with a faint top highlight and edge, plus a soft shadow underneath."""
    mask = squircle_mask(N)
    base = vertical_gradient(N, top, bottom).convert("RGBA")
    base.putalpha(mask)

    gloss = Image.new("RGBA", (N, N), (255, 255, 255, 0))
    gd = ImageDraw.Draw(gloss)
    gd.ellipse((-N * 0.15, -N * 0.62, N * 1.15, N * 0.42), fill=(255, 255, 255, 34))
    gloss.putalpha(Image.composite(gloss.getchannel("A"), Image.new("L", (N, N), 0), mask))
    base = Image.alpha_composite(base, gloss)

    # A 1-pixel light rim just inside the edge.
    rim = ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(2 * S + 1)))
    edge = Image.new("RGBA", (N, N), (255, 255, 255, 0))
    edge.putalpha(rim.point(lambda v: int(v * 0.2)))

    # A soft shadow, nudged down.
    shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    shadow.putalpha(mask.filter(ImageFilter.GaussianBlur(5 * S)).point(lambda v: int(v * 0.45)))
    shadow = shadow.transform(shadow.size, Image.AFFINE, (1, 0, 0, 0, 1, -6 * S))

    out = Image.alpha_composite(shadow, base)
    return Image.alpha_composite(out, edge)


DOCK = 48  # the size the dock shows them at (tint2rc launcher_icon_size)


def finish(img, name, out=None):
    """Write the 256px master and a copy rendered at the exact dock size.

    tint2 resamples any icon whose size differs from launcher_icon_size, and that softens
    it. Shrinking from the 1024px drawing here with Lanczos is sharper, so the dock gets
    an icon that is already the right size and is not resampled at all.
    """
    out = out or OUT
    img.resize((256, 256), Image.LANCZOS).save(out / name)
    dock_name = name.replace(".png", f"-{DOCK}.png")
    img.resize((DOCK, DOCK), Image.LANCZOS).save(out / dock_name)
    print("wrote", name, dock_name)


def terminal():
    img = tile((70, 70, 74), (22, 22, 24))
    d = ImageDraw.Draw(img)
    w = 34 * S
    # ">" prompt chevron
    x0, y0 = 60 * S, 88 * S
    d.line([(x0, y0), (x0 + 46 * S, y0 + 36 * S), (x0, y0 + 72 * S)], fill=(242, 242, 244, 255), width=w, joint="curve")
    for cx, cy in ((x0, y0), (x0 + 46 * S, y0 + 36 * S), (x0, y0 + 72 * S)):
        d.ellipse((cx - w / 2, cy - w / 2, cx + w / 2, cy + w / 2), fill=(242, 242, 244, 255))
    # "_" cursor
    d.rounded_rectangle((122 * S, 150 * S, 190 * S, 150 * S + w), radius=w / 2, fill=(242, 242, 244, 255))
    finish(img, "terminal.png")


def editor():
    img = tile((255, 255, 255), (226, 226, 230))
    d = ImageDraw.Draw(img)
    line = (186, 186, 194, 255)
    h = 15 * S
    # a short heading line in the accent colour, then body lines
    d.rounded_rectangle((52 * S, 62 * S, 120 * S, 62 * S + h), radius=h / 2, fill=(255, 149, 0, 255))
    for i, right in enumerate((204, 196, 204, 168)):
        y = (92 + i * 28) * S
        d.rounded_rectangle((52 * S, y, right * S, y + h), radius=h / 2, fill=line)
    # a pencil across the bottom-right corner
    pencil = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pencil)
    L, W = 118 * S, 26 * S
    cx, cy = 176 * S, 178 * S
    body = [(-L / 2, -W / 2), (L / 2 - 26 * S, -W / 2), (L / 2, 0), (L / 2 - 26 * S, W / 2), (-L / 2, W / 2)]
    pd.polygon([(cx + x, cy + y) for x, y in body], fill=(255, 204, 0, 255))
    pd.polygon([(cx + L / 2 - 26 * S, cy - W / 2), (cx + L / 2, cy), (cx + L / 2 - 26 * S, cy + W / 2)], fill=(238, 205, 160, 255))
    pd.polygon([(cx + L / 2 - 8 * S, cy - 4 * S), (cx + L / 2, cy), (cx + L / 2 - 8 * S, cy + 4 * S)], fill=(60, 60, 64, 255))
    pd.rectangle((cx - L / 2, cy - W / 2, cx - L / 2 + 16 * S, cy + W / 2), fill=(255, 107, 129, 255))
    pencil = pencil.rotate(-38, resample=Image.BICUBIC, center=(cx, cy))
    img = Image.alpha_composite(img, pencil)
    finish(img, "editor.png")


if __name__ == "__main__":
    terminal()
    editor()
