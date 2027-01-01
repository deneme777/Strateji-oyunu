#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Bati Cephesi bayraklari -> assets/icons/flag_fra.png, flag_ger.png (gen_icons.py ile ayni stil)."""
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "icons"
S, F = 256, 64
DARK = (24, 20, 12, 255)
def flag(cols, vertical):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rectangle([28, 20, 48, 236], fill=DARK)
    x0, y0, x1, y1 = 48, 40, 232, 176
    n = len(cols)
    for i, c in enumerate(cols):
        if vertical:
            w = (x1 - x0) / n; d.rectangle([x0 + i * w, y0, x0 + (i + 1) * w, y1], fill=c)
        else:
            h = (y1 - y0) / n; d.rectangle([x0, y0 + i * h, x1, y0 + (i + 1) * h], fill=c)
    d.rectangle([x0, y0, x1, y1], outline=DARK, width=6)
    return im
for name, im in (("flag_fra", flag([(40, 80, 190), (240, 240, 240), (200, 40, 40)], True)),
                 ("flag_ger", flag([(30, 30, 30), (235, 235, 235), (190, 30, 30)], False))):
    im.resize((F, F), Image.LANCZOS).save(OUT / (name + ".png")); print("icon:", name)
