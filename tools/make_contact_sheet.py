#!/usr/bin/env python3
"""Lay chosen tiles of an atlas out on one sheet, for review.

    make_contact_sheet.py PNG GLYPH_MAP OUT_PNG [--scale N] [--columns N]
                          [--match TEXT]... [--glyph N]...

Each --match adds the first glyph whose name contains TEXT (case ignored;
"=name" matches the whole name), each --glyph adds that glyph number, in the
order given.  Cells go on a dark checkerboard so transparent pixels show,
scaled up by N with nearest-neighbour sampling.  Writes nothing but OUT_PNG.
"""

import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pngio import Image, read_png, write_png  # noqa: E402


def pick(names, matches, glyphs):
    out = list(glyphs)
    lower = [n.lower() for n in names]
    for m in matches:
        m = m.lower()
        for g, n in enumerate(lower):
            if (n == m[1:]) if m.startswith("=") else (m in n):
                out.append(g)
                break
        else:
            print("no glyph matches %r" % m, file=sys.stderr)
    return out


def sheet(atlas, gmap, glyphs, scale, columns, gap=4):
    tile, cols = gmap["tile_size"], gmap["columns"]
    cells = gmap["cells"]
    rows = (len(glyphs) + columns - 1) // columns
    step = tile * scale + gap
    out = Image(columns * step + gap, rows * step + gap, (24, 22, 28, 255))
    for i, g in enumerate(glyphs):
        c = cells[g]
        sx, sy = (c % cols) * tile, (c // cols) * tile
        ox, oy = gap + (i % columns) * step, gap + (i // columns) * step
        for y in range(tile * scale):
            for x in range(tile * scale):
                checker = ((x // 8 + y // 8) % 2) * 10
                bg = (40 + checker, 38 + checker, 46 + checker)
                o = ((sy + y // scale) * atlas.width + sx + x // scale) * 4
                r, gg, b, a = atlas.data[o:o + 4]
                t = a / 255.0
                px = (int(r * t + bg[0] * (1 - t)), int(gg * t + bg[1] * (1 - t)),
                      int(b * t + bg[2] * (1 - t)), 255)
                out.set(ox + x, oy + y, px)
    return out


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("png")
    ap.add_argument("glyph_map")
    ap.add_argument("out")
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--columns", type=int, default=8)
    ap.add_argument("--match", action="append", default=[])
    ap.add_argument("--glyph", action="append", type=int, default=[])
    a = ap.parse_args(argv[1:])
    with open(a.glyph_map, encoding="utf-8") as fh:
        gmap = json.load(fh)
    glyphs = pick(gmap["names"], a.match, a.glyph)
    if not glyphs:
        print("nothing to show", file=sys.stderr)
        return 1
    write_png(a.out, sheet(read_png(a.png), gmap, glyphs, a.scale, a.columns))
    print("wrote %d tiles to %s" % (len(glyphs), a.out))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
