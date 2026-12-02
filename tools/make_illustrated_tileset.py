#!/usr/bin/env python3
"""Generate the "illustrated" NetHack-Godot tileset.

    make_illustrated_tileset.py GLYPHS.tsv OUT_DIR

Same input and layout as make_tileset.py (32x32 cells, COLUMNS per row,
cell index == glyph index), written as

    OUT_DIR/tiles_illustrated.png
    OUT_DIR/glyph_map_illustrated.json

Creatures and items are painted figures - shaded, outlined shapes with a
gloss highlight - standing on the dungeon floor with a shadow under them, and
no letter anywhere in the cell.  Monster classes have their own body plans
(canine, feline, equine, rodent, lizard, bird, insect ...) and humanoids are
dressed by class and role (hats, hair, beards, weapons, shields, robes).
Terrain is full-bleed and textured (stone blocks, flagstones, water, lava ...).  Every pixel is computed here from geometric
shapes, gradients and a hash-based noise: no image is read, so the result is
original work (CC0, see godot/assets/LICENSES.md), and the same GLYPHS.tsv
always gives the same bytes.
"""

import math
import os
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_tileset import (  # noqa: E402
    BODY, CMAP, DETECTED, EXPLODE, INVISIBLE, MONSTER, NOTHING, OBJECT,
    PALETTE, PET, RIDDEN, STATUE, SWALLOW, TILE, UNEXPLORED, WALL_THEME,
    WARNING, ZAP, atlas_size, cell_origin, read_glyphs, write_map,
)
from pngio import Image, write_png  # noqa: E402

OUTLINE = (14, 10, 18)
WHITE = (255, 255, 255)
GOLD = (235, 190, 60)
SILVER = (200, 205, 215)
WOOD = (125, 80, 40)
SKIN = (225, 180, 140)
THEMES = ("mines", "gehennom", "knox", "sokoban")
FEET = (16, 29)   # where a figure stands in its 32px cell


# --- small maths helpers ---------------------------------------------------

def clamp(v):
    return 0.0 if v < 0 else (255.0 if v > 255 else v)


def mul(c, f):
    return (clamp(c[0] * f), clamp(c[1] * f), clamp(c[2] * f))


def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t,
            a[2] + (b[2] - a[2]) * t)


def lum(c):
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def visible(c):
    """Lift very dark colours so they read on the dark frame."""
    return mix(c, (150, 150, 170), 0.45) if lum(c) < 70 else c


def hash2(x, y, seed=0):
    """Deterministic noise in [0, 1)."""
    h = (x * 374761393 + y * 668265263 + seed * 2246822519) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65536.0


def name_hash(s):
    return zlib.crc32(s.encode("utf-8"))


def seg_dist(x, y, x0, y0, x1, y1):
    dx, dy = x1 - x0, y1 - y0
    ll = dx * dx + dy * dy
    t = 0.0 if ll == 0 else max(0.0, min(1.0, ((x - x0) * dx + (y - y0) * dy) / ll))
    return math.hypot(x - x0 - t * dx, y - y0 - t * dy)


def rrect_sdf(x, y, cx, cy, hx, hy, r):
    qx = abs(x - cx) - hx + r
    qy = abs(y - cy) - hy + r
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


# --- canvas -----------------------------------------------------------------

class Canvas:
    """A TILE x TILE straight-alpha float RGBA buffer (rgb 0..255, a 0..1)."""

    def __init__(self, fill=None):
        if fill is None:
            self.px = [[0.0, 0.0, 0.0, 0.0] for _ in range(TILE * TILE)]
        else:
            self.px = [[fill[0], fill[1], fill[2], 1.0] for _ in range(TILE * TILE)]

    def blank(self):
        """An empty canvas of the same kind, for a part drawn then layered."""
        return Canvas()

    def copy(self):
        c = Canvas.__new__(Canvas)
        c.px = [p[:] for p in self.px]
        return c

    def over(self, i, r, g, b, a):
        d = self.px[i]
        if a >= 0.999:
            d[0], d[1], d[2], d[3] = r, g, b, 1.0
            return
        da = d[3] * (1.0 - a)
        oa = a + da
        if oa <= 0:
            return
        d[0] = (r * a + d[0] * da) / oa
        d[1] = (g * a + d[1] * da) / oa
        d[2] = (b * a + d[2] * da) / oa
        d[3] = oa

    def paint(self, fn, box=None, ss=3):
        """Composite fn(x, y) -> rgb | (r, g, b, a) | None, supersampled."""
        if box is None:
            x0, y0, x1, y1 = 0, 0, TILE, TILE
        else:
            x0 = max(0, int(math.floor(box[0])))
            y0 = max(0, int(math.floor(box[1])))
            x1 = min(TILE, int(math.ceil(box[2])))
            y1 = min(TILE, int(math.ceil(box[3])))
        offs = [(k + 0.5) / ss for k in range(ss)]
        n = float(ss * ss)
        for py in range(y0, y1):
            for px in range(x0, x1):
                r = g = b = a = 0.0
                for oy in offs:
                    for ox in offs:
                        c = fn(px + ox, py + oy)
                        if c is None:
                            continue
                        ca = c[3] if len(c) > 3 else 1.0
                        r += c[0] * ca
                        g += c[1] * ca
                        b += c[2] * ca
                        a += ca
                if a > 0:
                    self.over(py * TILE + px, r / a, g / a, b / a, a / n)

    def layer(self, other, dx=0, dy=0):
        for y in range(TILE):
            sy = y - dy
            if not 0 <= sy < TILE:
                continue
            for x in range(TILE):
                sx = x - dx
                if 0 <= sx < TILE:
                    s = other.px[sy * TILE + sx]
                    if s[3] > 0:
                        self.over(y * TILE + x, s[0], s[1], s[2], s[3])

    def mapped(self, fn):
        """A copy with every pixel's rgb passed through fn."""
        c = self.copy()
        for p in c.px:
            if p[3] > 0:
                p[0], p[1], p[2] = fn((p[0], p[1], p[2]))
        return c

    def rotated(self):
        """A copy turned 90 degrees clockwise."""
        c = Canvas()
        for y in range(TILE):
            for x in range(TILE):
                c.px[y * TILE + x] = self.px[(TILE - 1 - x) * TILE + y][:]
        return c

    def to_bytes(self):
        out = bytearray(TILE * TILE * 4)
        for i, p in enumerate(self.px):
            o = i * 4
            out[o] = int(clamp(p[0]) + 0.5)
            out[o + 1] = int(clamp(p[1]) + 0.5)
            out[o + 2] = int(clamp(p[2]) + 0.5)
            out[o + 3] = int(max(0.0, min(1.0, p[3])) * 255 + 0.5)
        return bytes(out)


# --- shaded primitives ------------------------------------------------------

def ball(cv, cx, cy, rx, ry, color, outline=1.0, gloss=True, alpha=1.0):
    """A lit ellipse: light from the upper left, dark rim, gloss spot."""
    m = min(rx, ry)

    def fn(x, y):
        u = (x - cx) / rx
        v = (y - cy) / ry
        d = u * u + v * v
        if d > 1.0:
            return None
        if outline and (1.0 - math.sqrt(d)) * m < outline:
            return OUTLINE + (alpha,)
        c = mul(color, 1.18 - 0.5 * math.hypot(u + 0.35, v + 0.45))
        if gloss:
            h = (u + 0.38) ** 2 + (v + 0.48) ** 2
            if h < 0.06:
                c = mix(c, WHITE, 0.6 * (1.0 - h / 0.06))
        return c + (alpha,)

    cv.paint(fn, (cx - rx - 1, cy - ry - 1, cx + rx + 1, cy + ry + 1))


def rrect(cv, x0, y0, x1, y1, r, color, outline=1.0, alpha=1.0):
    cx, cy, hx, hy = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2

    def fn(x, y):
        s = rrect_sdf(x, y, cx, cy, hx, hy, r)
        if s > 0:
            return None
        if outline and s > -outline:
            return OUTLINE + (alpha,)
        t = (y - y0) / max(1.0, y1 - y0)
        return mul(color, 1.2 - 0.45 * t) + (alpha,)

    cv.paint(fn, (x0 - 1, y0 - 1, x1 + 1, y1 + 1))


def poly(cv, pts, color, outline=1.0, alpha=1.0):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    top, bottom = min(ys), max(ys)
    edges = list(zip(pts, pts[1:] + pts[:1]))

    def fn(x, y):
        inside = False
        for (ax, ay), (bx, by) in edges:
            if (ay > y) != (by > y) and x < ax + (bx - ax) * (y - ay) / (by - ay):
                inside = not inside
        if not inside:
            return None
        if outline:
            for (ax, ay), (bx, by) in edges:
                if seg_dist(x, y, ax, ay, bx, by) < outline:
                    return OUTLINE + (alpha,)
        t = (y - top) / max(1.0, bottom - top)
        return mul(color, 1.2 - 0.45 * t) + (alpha,)

    cv.paint(fn, (min(xs) - 1, top - 1, max(xs) + 1, bottom + 1))


def stroke(cv, x0, y0, x1, y1, w, color, outline=0.8, alpha=1.0):
    """A rounded tube from (x0, y0) to (x1, y1), w pixels thick."""
    hw = w / 2.0

    def fn(x, y):
        d = seg_dist(x, y, x0, y0, x1, y1)
        if d > hw:
            return None
        if outline and d > hw - outline:
            return OUTLINE + (alpha,)
        return mul(color, 1.15 - 0.45 * d / hw) + (alpha,)

    cv.paint(fn, (min(x0, x1) - hw - 1, min(y0, y1) - hw - 1,
                  max(x0, x1) + hw + 1, max(y0, y1) + hw + 1))


def ring(cv, cx, cy, r0, r1, color, alpha=1.0):
    def fn(x, y):
        d = math.hypot(x - cx, y - cy)
        if d < r0 or d > r1:
            return None
        if d < r0 + 0.8 or d > r1 - 0.8:
            return OUTLINE + (alpha,)
        f = 1.15 - 0.4 * ((y - cy) / r1 + 1.0) / 2.0
        return mul(color, f) + (alpha,)

    cv.paint(fn, (cx - r1 - 1, cy - r1 - 1, cx + r1 + 1, cy + r1 + 1))


def glow(cv, cx, cy, radius, color, strength=1.0, core=0.0):
    """An additive-looking soft light (alpha falls off with distance)."""
    def fn(x, y):
        d = math.hypot(x - cx, y - cy) / radius
        if d >= 1.0:
            return None
        a = strength * (1.0 - d) ** 1.6
        c = mix(color, WHITE, core * max(0.0, 1.0 - d * 2.5))
        return c + (min(1.0, a),)

    cv.paint(fn, (cx - radius, cy - radius, cx + radius, cy + radius), ss=1)


def eyes(cv, x0, x1, y, r=1.3, iris=(20, 10, 10)):
    for x in (x0, x1):
        ball(cv, x, y, r, r, (250, 245, 230), outline=0.5, gloss=False)
        ball(cv, x + 0.3, y + 0.2, r * 0.55, r * 0.55, iris, outline=0, gloss=False)


# --- frames and backgrounds -------------------------------------------------

def theme_of(name):
    for t in THEMES:
        if "(" + t + ")" in name:
            return t
    return ""


def noise_fill(cv, base, amount, seed, scale=1):
    for y in range(TILE):
        for x in range(TILE):
            n = hash2(x // scale, y // scale, seed) - 0.5
            p = cv.px[y * TILE + x]
            c = mul(base, 1.0 + amount * n)
            p[0], p[1], p[2], p[3] = c[0], c[1], c[2], 1.0


def stone_blocks(base, seed):
    cv = Canvas()
    for y in range(TILE):
        row = y // 8
        off = 8 if row % 2 else 0
        for x in range(TILE):
            bx = (x + off) // 16
            lx, ly = (x + off) % 16, y % 8
            f = 0.85 + 0.3 * hash2(bx, row, seed) + 0.12 * (hash2(x, y, seed + 1) - 0.5)
            if ly == 7 or lx == 15:
                f = 0.35
            elif ly == 0 or lx == 0:
                f *= 1.25
            elif ly == 6 or lx == 14:
                f *= 0.75
            c = mul(base, f)
            cv.px[y * TILE + x] = [c[0], c[1], c[2], 1.0]
    return cv


def flagstones(base, seed, size=16):
    cv = Canvas()
    for y in range(TILE):
        for x in range(TILE):
            bx, by = x // size, y // size
            lx, ly = x % size, y % size
            f = 0.88 + 0.18 * hash2(bx, by, seed) + 0.14 * (hash2(x, y, seed + 7) - 0.5)
            if lx == size - 1 or ly == size - 1:
                f = 0.5
            elif lx == 0 or ly == 0:
                f *= 1.12
            c = mul(base, f)
            cv.px[y * TILE + x] = [c[0], c[1], c[2], 1.0]
    return cv


FLOOR = (78, 74, 82)
THEME_FLOOR = {"": FLOOR, "mines": (96, 78, 58), "gehennom": (96, 52, 44),
               "knox": (88, 82, 70), "sokoban": (66, 78, 104)}


def floor(theme="", dark=False):
    cv = flagstones(THEME_FLOOR.get(theme, FLOOR), 11)
    if dark:
        cv = cv.mapped(lambda c: mul(c, 0.45))
    return cv


# --- creatures -------------------------------------------------------------

HAIR = (78, 50, 28)
BOOT = (62, 44, 32)
LEATHER = (100, 62, 32)
STEEL = (178, 185, 198)
BONE = (225, 218, 196)
GREENSKIN = (120, 150, 80)


def dome(cv, cx, cy, r, color, cut, outline=0.8):
    """The part of a disc above y = cut: a cap, helmet or hairline."""
    def fn(x, y):
        d = math.hypot(x - cx, y - cy)
        if d > r or y > cut:
            return None
        if outline and (r - d < outline or cut - y < outline):
            return OUTLINE
        return mul(color, 1.2 - 0.5 * (y - cy + r) / max(1.0, 2 * r))

    cv.paint(fn, (cx - r - 1, cy - r - 1, cx + r + 1, cut + 1))


def hood(cv, cx, cy, r, color):
    """A hood round the head, the face left open."""
    big = r + 1.5

    def fn(x, y):
        d = math.hypot(x - cx, y - cy)
        if d > big:
            return None
        u = (x - cx) / (r * 0.8)
        v = (y - cy - 0.9) / (r * 0.86)
        f = u * u + v * v
        if f < 1.0:
            return None
        if big - d < 0.8 or f < 1.28:
            return OUTLINE
        return mul(color, 1.15 - 0.45 * (y - cy + big) / (2 * big))

    cv.paint(fn, (cx - big - 1, cy - big - 1, cx + big + 1, cy + big + 1))


def hat(cv, kind, hx, hy, hr, c):
    if kind == "pointy":
        poly(cv, [(hx - hr * 1.25, hy - hr * 0.35), (hx + hr * 1.25, hy - hr * 0.35),
                  (hx + hr * 0.5, hy - hr * 1.6), (hx + hr * 0.9, hy - hr * 2.5)], c,
             outline=0.7)
        stroke(cv, hx - hr * 1.4, hy - hr * 0.35, hx + hr * 1.4, hy - hr * 0.35,
               1.6, mul(c, 0.8), outline=0.5)
    elif kind == "helm":
        dome(cv, hx, hy, hr + 0.7, c, hy - hr * 0.15)
        stroke(cv, hx, hy - hr * 0.2, hx, hy + hr * 0.35, 1.1, mul(c, 0.8), outline=0.4)
    elif kind == "horned":
        dome(cv, hx, hy, hr + 0.7, c, hy - hr * 0.15)
        for side in (-1, 1):
            poly(cv, [(hx + side * hr * 0.8, hy - hr * 0.55),
                      (hx + side * hr * 1.9, hy - hr * 1.0),
                      (hx + side * hr * 1.7, hy - hr * 2.0),
                      (hx + side * hr * 1.25, hy - hr * 0.95)], (240, 232, 210),
                 outline=0.5)
    elif kind == "hood":
        hood(cv, hx, hy, hr, c)
    elif kind == "fedora":
        ball(cv, hx, hy - hr * 0.45, hr * 1.65, hr * 0.32, mul(c, 0.85), outline=0.6,
             gloss=False)
        rrect(cv, hx - hr * 0.8, hy - hr * 1.5, hx + hr * 0.8, hy - hr * 0.4, 1.5, c,
              outline=0.6)
        stroke(cv, hx - hr * 0.8, hy - hr * 0.62, hx + hr * 0.8, hy - hr * 0.62, 0.9,
               (60, 35, 20), outline=0)
    elif kind == "crown":
        poly(cv, [(hx - hr * 0.9, hy - hr * 0.5), (hx - hr * 0.95, hy - hr * 1.5),
                  (hx - hr * 0.45, hy - hr * 1.0), (hx, hy - hr * 1.7),
                  (hx + hr * 0.45, hy - hr * 1.0), (hx + hr * 0.95, hy - hr * 1.5),
                  (hx + hr * 0.9, hy - hr * 0.5)], GOLD, outline=0.6)
        ball(cv, hx, hy - hr * 0.8, 0.9, 0.9, (220, 40, 60), outline=0, gloss=False)
    elif kind == "cap":
        dome(cv, hx, hy, hr + 0.5, c, hy - hr * 0.3)
        stroke(cv, hx - hr * 0.2, hy - hr * 0.35, hx + hr * 1.5, hy - hr * 0.25, 1.4,
               mul(c, 0.75), outline=0.5)
    elif kind == "police":
        rrect(cv, hx - hr * 1.0, hy - hr * 1.55, hx + hr * 1.0, hy - hr * 0.45, 1.2, c,
              outline=0.6)
        stroke(cv, hx - hr * 1.15, hy - hr * 0.45, hx + hr * 1.15, hy - hr * 0.45, 1.4,
               mul(c, 0.7), outline=0.5)
        ball(cv, hx, hy - hr * 1.0, 0.9, 0.9, GOLD, outline=0, gloss=False)
    elif kind == "topknot":
        ball(cv, hx, hy - hr * 1.15, 1.6, 1.4, c, outline=0.6, gloss=False)
    elif kind == "tophat":
        rrect(cv, hx - hr * 0.8, hy - hr * 1.9, hx + hr * 0.8, hy - hr * 0.45, 1.0, c,
              outline=0.6)
        stroke(cv, hx - hr * 1.3, hy - hr * 0.45, hx + hr * 1.3, hy - hr * 0.45, 1.4,
               mul(c, 0.8), outline=0.5)
        rrect(cv, hx - 1.2, hy - hr * 0.95, hx + 1.2, hy - hr * 0.6, 0.3, GOLD, outline=0.4)
    elif kind == "halo":
        ring(cv, hx, hy - hr * 1.45, 2.2, 3.6, GOLD)


def held(cv, kind, x, y, k, col=None):
    """A weapon or tool gripped by the hand at (x, y), drawn before the hand."""
    if kind == "sword":
        stroke(cv, x + 0.3, y - 1, x + 2.4 * k, y - 14 * k, 2.2 * k, STEEL, outline=0.6)
        stroke(cv, x - 2.3 * k, y - 1.6 * k, x + 2.6 * k, y - 0.8 * k, 1.5 * k, GOLD,
               outline=0.5)
    elif kind == "dagger":
        stroke(cv, x + 0.3, y - 1, x + 1.5 * k, y - 8 * k, 1.8 * k, STEEL, outline=0.5)
        stroke(cv, x - 1.6 * k, y - 1.4 * k, x + 2 * k, y - 0.9 * k, 1.2 * k, GOLD,
               outline=0.4)
    elif kind == "staff":
        stroke(cv, x + 0.6 * k, y + 7 * k, x - 0.4 * k, y - 15 * k, 1.8 * k, WOOD,
               outline=0.5)
        c = col or (150, 200, 255)
        glow(cv, x - 0.4 * k, y - 16 * k, 4 * k, c, 0.9, core=0.6)
        ball(cv, x - 0.4 * k, y - 16 * k, 1.6 * k, 1.6 * k, c, outline=0.5)
    elif kind == "axe":
        stroke(cv, x, y + 6 * k, x + 0.8 * k, y - 12 * k, 1.9 * k, WOOD, outline=0.5)
        poly(cv, [(x + 0.6 * k, y - 11.5 * k), (x + 5.5 * k, y - 14 * k),
                  (x + 6.2 * k, y - 6.5 * k), (x + 0.8 * k, y - 8 * k)], STEEL, outline=0.6)
    elif kind == "spear":
        stroke(cv, x, y + 7 * k, x, y - 15.5 * k, 1.5 * k, WOOD, outline=0.5)
        poly(cv, [(x - 1.7 * k, y - 15 * k), (x, y - 20.5 * k), (x + 1.7 * k, y - 15 * k)],
             STEEL, outline=0.5)
    elif kind == "club":
        stroke(cv, x, y + 1, x + 3 * k, y - 9 * k, 2.4 * k, WOOD, outline=0.6)
        ball(cv, x + 3.4 * k, y - 10 * k, 2.6 * k, 3 * k, mul(WOOD, 1.1), outline=0.7,
             gloss=False)
    elif kind == "mace":
        stroke(cv, x, y + 2, x + 2 * k, y - 9 * k, 1.6 * k, WOOD, outline=0.5)
        for a in range(0, 360, 60):
            r = math.radians(a)
            ball(cv, x + 2.2 * k + 3.4 * k * math.cos(r), y - 10.5 * k + 3.4 * k * math.sin(r),
                 0.9 * k, 0.9 * k, STEEL, outline=0.4, gloss=False)
        ball(cv, x + 2.2 * k, y - 10.5 * k, 2.8 * k, 2.8 * k, STEEL, outline=0.6)
    elif kind == "pick":
        stroke(cv, x, y + 5 * k, x + 1 * k, y - 11 * k, 1.8 * k, WOOD, outline=0.5)
        poly(cv, [(x - 4.5 * k, y - 9 * k), (x + 1 * k, y - 12.5 * k),
                  (x + 6.5 * k, y - 10 * k), (x + 1 * k, y - 10.5 * k)], STEEL, outline=0.5)
    elif kind == "bow":
        for i in range(6):
            a0 = -1.0 + i * 0.34
            a1 = a0 + 0.36
            stroke(cv, x - 4 * k + 8 * k * math.cos(a0), y - 6 * k + 8 * k * math.sin(a0),
                   x - 4 * k + 8 * k * math.cos(a1), y - 6 * k + 8 * k * math.sin(a1),
                   1.8 * k, WOOD, outline=0.5)
        stroke(cv, x - 4 * k + 8 * k * math.cos(-1.0), y - 6 * k + 8 * k * math.sin(-1.0),
               x - 4 * k + 8 * k * math.cos(1.04), y - 6 * k + 8 * k * math.sin(1.04),
               0.6, (235, 235, 225), outline=0)
    elif kind == "camera":
        rrect(cv, x - 2.5 * k, y - 3.5 * k, x + 3 * k, y + 0.5 * k, 0.8, (50, 50, 60),
              outline=0.6)
        ball(cv, x + 0.3 * k, y - 1.5 * k, 1.3 * k, 1.3 * k, (140, 170, 220), outline=0.4)
    elif kind == "trident":
        stroke(cv, x, y + 7 * k, x, y - 13 * k, 1.5 * k, WOOD, outline=0.5)
        stroke(cv, x - 2.5 * k, y - 13 * k, x + 2.5 * k, y - 13 * k, 1.2 * k, STEEL,
               outline=0.4)
        for dx in (-2.5, 0, 2.5):
            stroke(cv, x + dx * k, y - 13 * k, x + dx * k, y - 18 * k, 1.1 * k, STEEL,
                   outline=0.4)
    elif kind == "bag":
        ball(cv, x + 1 * k, y + 1.5 * k, 3 * k, 3.2 * k, (190, 160, 110), outline=0.6)


def humanoid(cv, cloth, s=1.0, bulky=False, skin=None, **o):
    """A front-facing figure.  `o` dresses it: hat/hatc, hair, longhair, beard,
    ears, tusks, horns, fangs, weapon/wcol, shield, robe, cape, wings, tail,
    reach, arms, legs, boots, belt, neck, claws, iris, mouth."""
    def P(x, y):
        return FEET[0] + (x - FEET[0]) * s, FEET[1] + (y - FEET[1]) * s

    w = 1.3 if bulky else 1.0
    skin = skin or SKIN
    legc = o.get("legs") or mul(cloth, 0.62)
    armc = o.get("arms") or mul(cloth, 0.85)
    hx, hy = P(16, 8.4)
    hr = 4.4 * s * (1.12 if bulky else 1.0)

    if o.get("wings"):
        wings(cv, o["wings"], P(16, 15.5)[1], 13.5 * s ** 0.5)
    if o.get("cape"):
        poly(cv, [P(16 - 4.8 * w, 12.5), P(16 + 4.8 * w, 12.5), P(16 + 8.3 * w, 28.2),
                  P(16 - 8.3 * w, 28.2)], o["cape"])
    if o.get("tail"):
        a, b, c = P(19, 24), P(25, 26.5), P(27.5, 21)
        tc = o["tail"]
        stroke(cv, a[0], a[1], b[0], b[1], 1.7 * s, tc, outline=0.5)
        stroke(cv, b[0], b[1], c[0], c[1], 1.5 * s, tc, outline=0.5)
        poly(cv, [(c[0] - 1.6 * s, c[1] + 0.6 * s), (c[0] + 0.6 * s, c[1] - 2.5 * s),
                  (c[0] + 1.8 * s, c[1] + 0.8 * s)], tc, outline=0.5)
    if o.get("longhair"):
        hc = o.get("hair") or HAIR
        poly(cv, [(hx - hr * 1.05, hy - hr * 0.2), (hx + hr * 1.05, hy - hr * 0.2),
                  (hx + hr * 1.25, hy + hr * 2.0), (hx - hr * 1.25, hy + hr * 2.0)], hc,
             outline=0.7)

    if o.get("robe"):
        rc = o.get("robec") or cloth
        for x in (14.2, 17.8):
            a = P(x, 27.5)
            ball(cv, a[0], a[1] + 0.6 * s, 1.9 * s, 1.3 * s, o.get("boots") or BOOT,
                 outline=0.6, gloss=False)
        poly(cv, [P(16 - 4.8 * w, 17), P(16 + 4.8 * w, 17), P(16 + 7.4 * w, 28),
                  P(16 - 7.4 * w, 28)], rc)
        stroke(cv, P(16, 20)[0], P(16, 20)[1], P(16, 27.5)[0], P(16, 27.5)[1], 0.8,
               mul(rc, 0.7), outline=0)
    else:
        for x0, x1 in ((13.6, 13.0), (18.4, 19.0)):
            a, b = P(16 + (x0 - 16) * w, 21), P(16 + (x1 - 16) * w, 27)
            stroke(cv, a[0], a[1], b[0], b[1], 3.6 * s * w, legc)
        boots = o.get("boots", BOOT)
        if boots:
            for x in (13.0, 19.0):
                bx = 16 + (x - 16) * w
                a, b = P(bx - 2.1 * w, 25.2), P(bx + 2.1 * w, 29)
                rrect(cv, a[0], a[1], b[0], b[1], 1.0 * s, boots, outline=0.8)

    poly(cv, [P(16 - 5.3 * w, 12.6), P(16 + 5.3 * w, 12.6), P(16 + 4.8 * w, 22.4),
              P(16 - 4.8 * w, 22.4)], cloth)
    if o.get("neck", True):
        poly(cv, [P(14.2, 12.7), P(17.8, 12.7), P(16, 15.4)], skin, outline=0.5)
    if o.get("belt", True):
        a, b = P(16 - 4.9 * w, 19.6), P(16 + 4.9 * w, 19.6)
        stroke(cv, a[0], a[1], b[0], b[1], 1.8 * s, LEATHER, outline=0.5)
        c = P(16, 19.6)
        rrect(cv, c[0] - 1.1 * s, c[1] - 1.1 * s, c[0] + 1.1 * s, c[1] + 1.1 * s, 0.4,
              GOLD, outline=0.4)

    if o.get("reach"):
        hands = (P(16 - 9.2 * w, 13), P(16 + 9.2 * w, 13))
    elif o.get("longarms"):
        hands = (P(16 - 8.2 * w, 24), P(16 + 8.2 * w, 24))
    else:
        hands = (P(16 - 7.6 * w, 21), P(16 + 7.6 * w, 21))
    for side, hp in ((-1, hands[0]), (1, hands[1])):
        sh = P(16 + side * 5.0 * w, 14.2)
        stroke(cv, sh[0], sh[1], hp[0], hp[1], 3.2 * s * w, armc)
    if o.get("weapon"):
        held(cv, o["weapon"], hands[1][0], hands[1][1], s, o.get("wcol"))
    for hp in hands:
        ball(cv, hp[0], hp[1], 1.8 * s * w ** 0.5, 1.8 * s * w ** 0.5,
             o.get("hands") or skin, outline=0.6, gloss=False)
        if o.get("claws"):
            for dx in (-1.2, 0, 1.2):
                stroke(cv, hp[0] + dx * s, hp[1] + 1.2 * s, hp[0] + dx * 1.3 * s,
                       hp[1] + 2.8 * s, 0.8, (240, 235, 220), outline=0)
    if o.get("shield"):
        x, y = hands[0]
        ball(cv, x + 0.4 * s, y - 2.5 * s, 3.6 * s, 4.6 * s, o["shield"])
        ball(cv, x + 0.4 * s, y - 2.5 * s, 1.2 * s, 1.2 * s, GOLD, outline=0.4)

    ears = o.get("ears")
    if ears:
        big = 1.0 if ears == "pointy" else 1.6
        for side in (-1, 1):
            poly(cv, [(hx + side * hr * 0.75, hy - hr * 0.35),
                      (hx + side * hr * (1.1 + 0.6 * big), hy - hr * (0.5 + 0.45 * big)),
                      (hx + side * hr * 0.8, hy + hr * 0.45)], skin, outline=0.6)
    ball(cv, hx, hy, hr, hr, skin)
    eyes(cv, hx - 1.75 * s, hx + 1.75 * s, hy + 0.1, 0.85 * s + 0.35,
         o.get("iris", (20, 10, 10)))
    if o.get("mouth", True):
        stroke(cv, hx - 1.1 * s, hy + hr * 0.55, hx + 1.1 * s, hy + hr * 0.55, 0.7,
               (80, 30, 30), outline=0)
    if o.get("tusks"):
        for side in (-1, 1):
            poly(cv, [(hx + side * 1.6 * s, hy + hr * 0.62), (hx + side * 1.9 * s,
                      hy + hr * 0.1), (hx + side * 0.9 * s, hy + hr * 0.6)],
                 (245, 240, 220), outline=0.3)
    if o.get("fangs"):
        for side in (-1, 1):
            poly(cv, [(hx + side * 0.5 * s, hy + hr * 0.5), (hx + side * 0.9 * s,
                      hy + hr * 0.9), (hx + side * 1.2 * s, hy + hr * 0.5)], WHITE,
                 outline=0)
    if o.get("beard"):
        bc = o["beard"]
        poly(cv, [(hx - hr * 0.95, hy + hr * 0.15), (hx - hr * 0.5, hy + hr * 0.75),
                  (hx + hr * 0.5, hy + hr * 0.75), (hx + hr * 0.95, hy + hr * 0.15),
                  (hx + hr * 0.6, hy + hr * 1.5), (hx, hy + hr * 2.1),
                  (hx - hr * 0.6, hy + hr * 1.5)], bc, outline=0.6)
    if o.get("hair"):
        dome(cv, hx, hy, hr + 0.45, o["hair"], hy - hr * 0.3)
    if o.get("horns"):
        mouth_horns(cv, (hx, hy, hr), o["horns"])
    if o.get("hat"):
        hat(cv, o["hat"], hx, hy, hr, o.get("hatc") or mul(cloth, 0.9))
    return (hx, hy, hr), P(16, 18)


def legs4(cv, xs, top, bottom, w, c):
    for i, x in enumerate(xs):
        far = i in (1, 3)
        stroke(cv, x, top, x - 0.4, bottom, w, mul(c, 0.72 if far else 0.9))
        ball(cv, x - 0.3, bottom, w * 0.6, w * 0.45, mul(c, 0.55), outline=0.5, gloss=False)


def canine(cv, col, n):
    legs4(cv, (10.5, 12.5, 19.5, 21.5), 19, 27.5, 2.8, col)
    stroke(cv, 8, 17, 4.5, 12, 3.0, col)
    stroke(cv, 4.5, 12, 3.5, 9.5, 2.2, mix(col, WHITE, 0.2))
    ball(cv, 15.5, 18.5, 8, 4.6, col)
    stroke(cv, 21, 16, 23.5, 12.5, 4.4, col)
    hx, hy = 24.2, 11.6
    for ex in (21.8, 24.2):
        poly(cv, [(ex, 9.6), (ex + 0.8, 4.6), (ex + 2.6, 8.8)], mul(col, 0.85), outline=0.6)
    ball(cv, hx, hy, 3.8, 3.4, col)
    ball(cv, 28, 13, 2.8, 1.7, mix(col, WHITE, 0.15), gloss=False)
    ball(cv, 30.2, 12.5, 1.0, 0.9, OUTLINE, outline=0, gloss=False)
    eyes(cv, 25.2, 25.2, 10.6, 0.95, iris=(150, 30, 20) if "hell" in n or "were" in n
         else (20, 10, 10))
    return (hx, hy, 3.8), (15.5, 18.5)


def feline(cv, col, n):
    big = has(n, "tiger", "jaguar", "panther", "lynx", "displacer", "large cat")
    legs4(cv, (10.5, 12.5, 19.5, 21.5), 20, 27.5, 2.6, col)
    for a, b in (((8, 19), (4.5, 16)), ((4.5, 16), (4, 11)), ((4, 11), (6, 8.5))):
        stroke(cv, a[0], a[1], b[0], b[1], 2.0, col)
    ball(cv, 15.5, 19.5, 7.8, 4.3, col)
    if "tiger" in n:
        for x in (12, 15, 18):
            stroke(cv, x, 16, x - 1, 21, 1.0, OUTLINE, outline=0)
    hx, hy = 23.5, 13
    for ex in (20.6, 24.4):
        poly(cv, [(ex, 10.5), (ex + 0.8 if ex < 22 else ex + 2.2, 6.2),
                  (ex + 2.6, 9.5)], mul(col, 0.85), outline=0.6)
    ball(cv, hx, hy, 4.2 if big else 3.9, 3.6, col)
    ball(cv, 25.3, 14.6, 1.6, 1.1, mix(col, WHITE, 0.3), outline=0, gloss=False)
    ball(cv, 25.6, 13.9, 0.7, 0.6, (220, 120, 130), outline=0, gloss=False)
    for dy in (-0.6, 0.6):
        stroke(cv, 26.5, 14.6 + dy, 30.5, 14.0 + dy * 2.5, 0.5, (235, 235, 230), outline=0)
    eyes(cv, 22, 25, 12.4, 0.95, iris=(40, 120, 40))
    return (hx, hy, 3.9), (15.5, 19.5)


def equine(cv, col, n):
    mane = mix(col, (60, 40, 25), 0.55) if lum(col) > 120 else mul(col, 0.55)
    stroke(cv, 5.5, 15, 3.5, 24, 2.6, mane)
    legs4(cv, (9.5, 11.5, 19, 21), 18, 28, 2.4, col)
    ball(cv, 14.5, 17, 8.4, 4.8, col)
    stroke(cv, 20, 15, 23.5, 8, 5.0, col)
    stroke(cv, 19.5, 13.5, 22.2, 6.6, 1.8, mane, outline=0.4)
    stroke(cv, 23.5, 6.5, 28.5, 10, 4.6, col)
    poly(cv, [(22.5, 5), (23, 1.8), (24.6, 4.6)], mul(col, 0.85), outline=0.6)
    ball(cv, 29.2, 10.6, 0.8, 0.6, OUTLINE, outline=0, gloss=False)
    eyes(cv, 24.6, 24.6, 6.8, 0.9)
    if "unicorn" in n or "ki-rin" in n:
        poly(cv, [(24.8, 4.4), (27.8, -0.2), (26.2, 5.0)], (250, 235, 160), outline=0.5)
    return (24.5, 7, 3), (14.5, 17)


def rodent(cv, col, n):
    tail = (230, 160, 160)
    for a, b in (((8.5, 23), (4, 25)), ((4, 25), (2, 21.5))):
        stroke(cv, a[0], a[1], b[0], b[1], 1.0, tail, outline=0.4)
    for x in (10.5, 18.5):
        stroke(cv, x, 24, x - 0.5, 27.5, 1.8, mul(col, 0.7))
    ball(cv, 14.5, 22, 7, 4.6, col)
    ball(cv, 21.5, 21, 3.8, 3.2, col)
    poly(cv, [(23, 19), (28, 22), (23.5, 23.6)], col, outline=0.7)
    ball(cv, 28, 21.9, 0.8, 0.7, (230, 130, 140), outline=0, gloss=False)
    ball(cv, 20.5, 17.6, 1.9, 1.9, mix(col, (230, 160, 160), 0.4), outline=0.6, gloss=False)
    eyes(cv, 23, 23, 20.2, 0.85, iris=(200, 20, 20) if "rabid" in n or "were" in n
         else (20, 10, 10))
    if has(n, "mole", "woodchuck"):
        poly(cv, [(18, 25), (19, 23), (20, 25)], WHITE, outline=0)
    return (21.5, 21, 3.4), (14.5, 22)


def large_beast(cv, col, n):
    trunk = has(n, "mumak", "mastodon")
    legs4(cv, (9, 11.5, 18.5, 21), 19, 28, 4.0, col)
    stroke(cv, 4.5, 16, 3.5, 22, 1.4, mul(col, 0.7))
    ball(cv, 14.5, 17, 10, 6.5, col)
    hx, hy = 23.5, 13.5
    if trunk:
        ball(cv, 21, 13, 3.6, 4.6, mul(col, 0.85), gloss=False)
        stroke(cv, 26, 15, 27.5, 21, 2.6, col)
        stroke(cv, 27.5, 21, 26.5, 25, 2.0, col)
    ball(cv, hx, hy, 4.6, 4.2, col)
    if trunk:
        for dx in (0, 1.5):
            stroke(cv, 25 + dx, 16.5, 29 + dx, 18.5, 1.4, (245, 240, 220), outline=0.4)
    elif has(n, "titanothere", "baluchitherium"):
        poly(cv, [(26, 11), (29.5, 7), (28, 12.5)], BONE, outline=0.5)
    else:
        for side in (-1, 1):
            poly(cv, [(hx + side * 2, hy - 3), (hx + side * 4.5, hy - 6.5),
                      (hx + side * 3.2, hy - 2.2)], BONE, outline=0.5)
    eyes(cv, 22.5, 25.5, 12.5, 1.0)
    return (hx, hy, 4.6), (14.5, 17)


def lizard(cv, col, n):
    long = has(n, "crocodile", "alligator")
    for a, b in (((9, 22), (4, 24)), ((4, 24), (1, 22))):
        stroke(cv, a[0], a[1], b[0], b[1], 2.6, col)
    for x0, x1 in ((11, 9), (13, 14), (18, 16), (20, 21.5)):
        stroke(cv, x0, 22.5, x1, 27, 1.8, mul(col, 0.75))
    ball(cv, 15, 22, 6.8, 3.2, col)
    for x in (12, 15, 18):
        ball(cv, x, 21, 0.9, 0.7, mul(col, 0.65), outline=0, gloss=False)
    if long:
        stroke(cv, 22, 21, 30.5, 22, 3.0, col)
        for x in (24, 26.5, 29):
            poly(cv, [(x, 22.4), (x + 0.6, 24), (x + 1.2, 22.4)], WHITE, outline=0)
    ball(cv, 23, 20.5, 3.4, 2.6, col)
    eyes(cv, 23.5, 23.5, 19.4, 0.9, iris=(160, 120, 0))
    return (23, 20.5, 3.4), (15, 22)


def bird(cv, col, n):
    if has(n, "cockatrice", "chickatrice", "pyrolisk"):
        small = "chick" in n
        k = 0.8 if small else 1.0
        for x in (14, 17):
            stroke(cv, x, 22, x, 27.5, 1.0, (230, 180, 40), outline=0.4)
        poly(cv, [(10, 18), (4, 10), (6, 16), (3, 15), (9, 21)], mul(col, 0.8), outline=0.6)
        ball(cv, 15.5, 19, 6.8 * k, 5.4 * k, col)
        ball(cv, 14.5, 19.5, 3.8 * k, 2.6 * k, mul(col, 0.8), gloss=False)
        stroke(cv, 19, 16, 21, 12, 3.2 * k, col)
        hx, hy = 21.5, 11
        ball(cv, hx, hy, 3.3 * k, 3.1 * k, col)
        poly(cv, [(hx - 1.5, hy - 2.6 * k), (hx - 0.6, hy - 4.6 * k), (hx + 0.4, hy - 3.2 * k),
                  (hx + 1.4, hy - 4.8 * k), (hx + 1.8, hy - 2.4 * k)], (220, 40, 40), outline=0.5)
        poly(cv, [(hx + 2.6, hy - 0.8), (hx + 5.6, hy + 0.4), (hx + 2.6, hy + 1.4)],
             (240, 190, 40), outline=0.5)
        ball(cv, hx + 2, hy + 2.6, 0.9, 1.3, (220, 40, 40), outline=0.3, gloss=False)
        eyes(cv, hx + 0.6, hx + 0.6, hy - 0.6, 0.9)
        return (hx, hy, 3.2), (15.5, 19)
    batlike = "bat" in n
    wc = mul(col, 0.8)
    if batlike:
        for side in (-1, 1):
            poly(cv, [(16 + side * 2, 13), (16 + side * 14, 9), (16 + side * 13, 15),
                      (16 + side * 10.5, 13.5), (16 + side * 9, 18), (16 + side * 6.5, 16),
                      (16 + side * 4.5, 19)], wc)
            stroke(cv, 16 + side * 2, 13.5, 16 + side * 14, 9.2, 0.8, mul(col, 0.55), outline=0)
    else:
        wings(cv, col, 15)
    ball(cv, 16, 17, 4.0, 5.6, col)
    hx, hy = 16, 10.8
    if batlike:
        for side in (-1, 1):
            poly(cv, [(hx + side * 1.2, hy - 2.4), (hx + side * 2.6, hy - 5.6),
                      (hx + side * 3.4, hy - 1.4)], col, outline=0.6)
    ball(cv, hx, hy, 3.6, 3.3, col)
    if batlike:
        for side in (-1, 1):
            poly(cv, [(hx + side * 0.4, hy + 1.6), (hx + side * 0.9, hy + 3.2),
                      (hx + side * 1.4, hy + 1.6)], WHITE, outline=0)
        eyes(cv, 14.6, 17.4, 10, 0.9, iris=(200, 20, 20))
    else:
        poly(cv, [(15, 11.5), (17, 11.5), (16, 15)], (230, 170, 40), outline=0.5)
        eyes(cv, 14.4, 17.6, 9.8, 0.9)
    return (hx, hy, 3.6), (16, 17)


def insect(cv, col, n, spider=False):
    legc = mul(col, 0.55)
    if spider or "centipede" in n or "scorpion" in n:
        if "scorpion" in n:
            for a, b in (((10, 20), (5, 16)), ((5, 16), (6, 9)), ((6, 9), (10, 8))):
                stroke(cv, a[0], a[1], b[0], b[1], 2.2, col)
            poly(cv, [(10, 7), (13, 8.5), (10.5, 10)], (230, 220, 200), outline=0.4)
            for side in (-1, 1):
                stroke(cv, 22, 19 + side * 2, 27, 16 + side * 5, 1.8, col)
                ball(cv, 27.5, 16 + side * 5, 2.0, 1.4, col, outline=0.5, gloss=False)
        for i, dy in enumerate((-4, -1.5, 1.5, 4)):
            for side in (-1, 1):
                ex = 16 + side * (11 - abs(dy) * 0.3)
                stroke(cv, 16, 19 + dy * 0.5, 16 + side * 7, 15 + dy, 1.8, legc)
                stroke(cv, 16 + side * 7, 15 + dy, ex, 22 + dy * 1.2, 1.6, legc)
        ball(cv, 16, 21, 7, 6, col)
        ball(cv, 14, 19, 2.2, 1.6, mul(col, 1.3), outline=0, gloss=False)
        ball(cv, 16, 13, 4, 3.5, mul(col, 0.9))
        for dx in (-2.2, -0.8, 0.8, 2.2):
            ball(cv, 16 + dx, 12.2 + abs(dx) * 0.2, 0.7, 0.7, (230, 30, 30), outline=0.3,
                 gloss=False)
        return (16, 13, 4), (16, 21)
    for x in (12, 16, 20):
        stroke(cv, x, 19, x - 3, 26, 1.6, legc)
        stroke(cv, x, 19, x + 2, 26, 1.6, legc)
    if has(n, "bee", "wasp", "yellow jacket"):
        for side in (-1, 1):
            ball(cv, 15 + side * 3, 11, 3.0, 4.4, (225, 235, 255), outline=0.6, alpha=0.75)
    ball(cv, 8.5, 19, 4.5, 4, col)
    if has(n, "bee"):
        for x in (7, 10):
            stroke(cv, x, 15.6, x, 22.4, 1.2, OUTLINE, outline=0)
    ball(cv, 15.5, 18.5, 3.5, 3, col)
    ball(cv, 22.5, 16.5, 4, 3.8, col)
    stroke(cv, 24, 13.5, 27, 7, 1.2, legc, outline=0)
    stroke(cv, 22, 13.5, 21, 7, 1.2, legc, outline=0)
    ball(cv, 27, 7, 0.9, 0.9, legc, outline=0, gloss=False)
    ball(cv, 21, 7, 0.9, 0.9, legc, outline=0, gloss=False)
    for side in (-1, 1):
        stroke(cv, 25.5, 18.5, 27.5, 19.5 + side * 1.2, 0.9, mul(col, 0.5), outline=0)
    eyes(cv, 22, 25, 16, 0.9)
    return (22.5, 16.5, 4), (15.5, 18.5)


def grid_bug(cv, col):
    for x0, y0, x1, y1 in ((10, 16, 22, 16), (16, 10, 16, 22)):
        stroke(cv, x0, y0, x1, y1, 1.0, mul(col, 0.6), outline=0)
    for x, y in ((10, 16), (22, 16), (16, 10), (16, 22)):
        ball(cv, x, y, 1.2, 1.2, mul(col, 0.6), outline=0.4, gloss=False)
    ball(cv, 16, 16, 5.5, 4.5, col)
    eyes(cv, 14.2, 17.8, 14.8, 1.0, iris=(220, 30, 30))
    return (16, 15, 4.5), (16, 16)


def blob(cv, col, alpha=1.0, n=""):
    ball(cv, 16, 20, 10.5, 8, col, alpha=alpha)
    ball(cv, 12, 23, 3, 2, mul(col, 1.15), outline=0, gloss=False, alpha=alpha * 0.6)
    for x, y, r in ((20, 23, 1.2), (22.5, 19, 0.9), (10, 18, 0.8)):
        ball(cv, x, y, r, r, mix(col, WHITE, 0.4), outline=0.3, gloss=False, alpha=alpha)
    eyes(cv, 13, 19, 17, 1.6)
    stroke(cv, 14, 22, 18, 22, 0.8, mul(col, 0.4), outline=0, alpha=alpha)
    if "cube" in n:
        rrect(cv, 6, 8, 26, 29, 2, col, alpha=0.45)
    return (16, 15, 6), (16, 20)


def fungus(cv, col, n):
    if "lichen" in n:
        for x, y, r in ((10, 23, 5), (19, 24, 6), (15, 18, 5.5), (22, 18, 4)):
            ball(cv, x, y, r, r * 0.75, col)
        for x, y in ((11, 21), (18, 22), (15, 16)):
            ball(cv, x, y, 1.2, 1.0, mul(col, 1.3), outline=0, gloss=False)
        return (15, 18, 5), (16, 21)
    rrect(cv, 13, 15, 19, 27, 2, (220, 210, 190))
    ball(cv, 16, 14, 11, 7, col)
    for x, y in ((11, 12), (17, 10), (21, 14)):
        ball(cv, x, y, 1.6, 1.3, (245, 240, 225), outline=0, gloss=False)
    if "shrieker" in n or "violet" in n:
        eyes(cv, 14, 18, 21, 1.0)
        ball(cv, 16, 24, 1.5, 1.2, (60, 20, 20), outline=0.4, gloss=False)
    return (16, 11, 7), (16, 18)


def floating_eye(cv, col, n):
    if has(n, "sphere", "spore"):
        if "spore" in n:
            ball(cv, 16, 16, 10, 10, (150, 150, 150))
            for a in range(0, 360, 45):
                r = math.radians(a)
                ball(cv, 16 + 9 * math.cos(r), 16 + 9 * math.sin(r), 1.4, 1.4,
                     (110, 110, 110), outline=0.4, gloss=False)
        else:
            glow(cv, 16, 16, 14, col, 0.8, core=0.4)
            ball(cv, 16, 16, 9, 9, mix(col, WHITE, 0.25))
        eyes(cv, 13, 19, 15, 1.4)
        return (16, 12, 6), (16, 16)
    ball(cv, 16, 16, 11, 11, (245, 245, 240))
    for a in (0.3, 2.1, 3.9, 5.2):
        stroke(cv, 16 + 7 * math.cos(a), 16 + 7 * math.sin(a), 16 + 10 * math.cos(a + 0.2),
               16 + 10 * math.sin(a + 0.2), 0.6, (220, 90, 90), outline=0)
    ball(cv, 16.5, 16.5, 6, 6, col, gloss=False)
    ball(cv, 16.5, 16.5, 2.6, 2.6, (10, 10, 14), outline=0, gloss=False)
    ball(cv, 13.5, 13.5, 1.6, 1.6, WHITE, outline=0, gloss=False)
    return (16, 9, 5), (16, 16)


def vortex(cv, col):
    for k in range(3):
        r = 11 - k * 3.5
        for i in range(10):
            a0 = i * 0.7 + k * 1.3
            a1 = a0 + 0.55
            stroke(cv, 16 + r * math.cos(a0), 16 + r * 0.7 * math.sin(a0),
                   16 + (r - 1.2) * math.cos(a1), 16 + (r - 1.2) * 0.7 * math.sin(a1),
                   2.2, mix(col, WHITE, 0.15 * k), outline=0.5)
    glow(cv, 16, 16, 7, mix(col, WHITE, 0.5), 0.8, core=0.6)
    return (16, 10, 5), (16, 16)


def serpent(cv, col, human=False, n=""):
    pts = [(5 + t * 3.1, 21 + 3.5 * math.sin(t * 1.05)) for t in range(7)]
    stroke(cv, 2.5, 19, pts[0][0], pts[0][1], 1.8, col)
    for i, (x, y) in enumerate(pts):
        r = 2.6 + i * 0.2
        ball(cv, x, y, r, r, col if i % 2 else mul(col, 0.85), gloss=False)
        ball(cv, x, y + r * 0.5, r * 0.6, r * 0.35, mix(col, (240, 230, 180), 0.5),
             outline=0, gloss=False)
    hx, hy = 25, 12.5
    stroke(cv, pts[-1][0], pts[-1][1], hx, hy + 2, 4.5, col)
    if human:
        ball(cv, hx, hy, 4.4, 4.4, mix(col, SKIN, 0.6))
        dome(cv, hx, hy, 4.8, mul(col, 0.6), hy - 1.4)
        eyes(cv, hx - 1.7, hx + 1.7, hy, 1.0)
        return (hx, hy, 4.4), (16, 21)
    if "cobra" in n:
        ball(cv, hx - 0.5, hy + 1.5, 4.5, 5, mul(col, 0.85), gloss=False)
    ball(cv, hx, hy, 4.4, 3.4, col)
    stroke(cv, hx + 3.5, hy + 1.5, hx + 6, hy + 2.5, 0.9, (220, 30, 40), outline=0)
    stroke(cv, hx + 6, hy + 2.5, hx + 6.8, hy + 1.6, 0.7, (220, 30, 40), outline=0)
    stroke(cv, hx + 6, hy + 2.5, hx + 6.8, hy + 3.4, 0.7, (220, 30, 40), outline=0)
    eyes(cv, hx - 1.2, hx + 1.6, hy - 0.8, 0.9, iris=(180, 120, 0))
    return (hx, hy, 4.4), (16, 21)


def worm(cv, col, n):
    for i in range(6):
        x = 6 + i * 3.6
        y = 22 - math.sin(i * 0.8) * 3
        ball(cv, x, y, 3.4, 3.4, col if i % 2 else mul(col, 0.85), gloss=False)
    hx, hy = 26, 16
    ball(cv, hx, hy, 4.6, 4.6, col)
    ball(cv, hx + 1.2, hy + 1, 2.6, 2.6, (60, 15, 20), outline=0.5, gloss=False)
    for a in range(0, 360, 60):
        r = math.radians(a)
        poly(cv, [(hx + 1.2 + 2.5 * math.cos(r - 0.3), hy + 1 + 2.5 * math.sin(r - 0.3)),
                  (hx + 1.2 + 1.2 * math.cos(r), hy + 1 + 1.2 * math.sin(r)),
                  (hx + 1.2 + 2.5 * math.cos(r + 0.3), hy + 1 + 2.5 * math.sin(r + 0.3))],
             WHITE, outline=0)
    return (hx, hy, 4.6), (16, 21)


def wings(cv, col, cy=15, span=13, alpha=0.95):
    wc = mul(col, 0.8)
    for side in (-1, 1):
        pts = [(16 + side * 1, cy), (16 + side * span, cy - 7),
               (16 + side * (span - 2), cy + 2), (16 + side * (span - 5), cy + 0.5),
               (16 + side * 3, cy + 5)]
        poly(cv, pts, wc, alpha=alpha)
        for k in (0.45, 0.7):
            stroke(cv, 16 + side * 2, cy + 1, 16 + side * span * k + side * 1,
                   cy - 7 * k + 1.5, 0.6, mul(col, 0.55), outline=0, alpha=alpha)


def dragon(cv, col, n):
    wings(cv, col, 12, 15)
    legs4(cv, (10, 12.5, 19.5, 22), 19, 27.5, 3.4, col)
    stroke(cv, 7.5, 18, 3, 22, 3.4, col)
    poly(cv, [(3.5, 20), (0.5, 24.5), (4.5, 24)], mul(col, 0.7), outline=0.5)
    ball(cv, 16, 18.5, 8.6, 5.4, col)
    ball(cv, 16, 21, 5.5, 2.5, mix(col, (240, 220, 160), 0.45), outline=0, gloss=False)
    for x in (10, 13, 16, 19):
        poly(cv, [(x - 1.2, 13.6), (x, 11.2), (x + 1.2, 13.6)], mul(col, 0.7), outline=0.4)
    stroke(cv, 22, 16, 24.5, 11.5, 4.2, col)
    hx, hy = 25.5, 10
    for side in (-1, 1):
        poly(cv, [(hx - 1 + side, 7.5), (hx - 2.5 + side * 1.5, 3.5), (hx + side, 7)],
             BONE, outline=0.5)
    ball(cv, hx, hy, 3.8, 3.2, col)
    stroke(cv, hx + 2, hy + 0.8, hx + 5.5, hy + 1.4, 3.0, col)
    ball(cv, hx + 5.4, hy + 0.6, 0.6, 0.5, OUTLINE, outline=0, gloss=False)
    eyes(cv, hx, hx, hy - 1, 1.0, iris=(220, 160, 0))
    if "baby" not in n:
        glow(cv, 30, 11.5, 3.5, (255, 200, 80), 0.6)
    return (hx, hy, 3.8), (16, 18.5)


def ghost(cv, col, dark=False):
    c = (60, 60, 80) if dark else mix(col, (235, 240, 255), 0.6)
    pts = [(9, 27), (9, 13), (12, 6.5), (16, 5), (20, 6.5), (23, 13), (23, 27),
           (20.5, 24), (18, 27), (16, 24), (14, 27), (11.5, 24)]
    poly(cv, pts, c, alpha=0.82)
    if dark:
        for x in (13, 19):
            glow(cv, x, 13, 2.6, (255, 60, 60), 1.0, core=0.4)
        for side in (-1, 1):
            stroke(cv, 16 + side * 6, 15, 16 + side * 10, 21, 2.4, c, alpha=0.82)
            ball(cv, 16 + side * 10.4, 21.6, 1.4, 1.4, (200, 200, 210), outline=0.4,
                 gloss=False)
    else:
        for x in (13, 19):
            ball(cv, x, 13, 1.6, 2.2, (20, 20, 30), outline=0, gloss=False)
        ball(cv, 16, 18, 1.4, 1.8, (20, 20, 30), outline=0, gloss=False)
    return (16, 9, 5), (16, 17)


def golem(cv, col, n):
    legc = mul(col, 0.7)
    rrect(cv, 10, 21, 15, 28, 1.5, legc)
    rrect(cv, 17, 21, 22, 28, 1.5, legc)
    rrect(cv, 5, 12, 10, 22, 1.5, mul(col, 0.85))
    rrect(cv, 22, 12, 27, 22, 1.5, mul(col, 0.85))
    rrect(cv, 9, 11, 23, 23, 2, col)
    for (x0, y0, x1, y1) in ((11, 14, 14, 17), (18, 18, 21, 15), (12, 20, 20, 20)):
        stroke(cv, x0, y0, x1, y1, 0.8, mul(col, 0.55), outline=0)
    rrect(cv, 11.5, 3, 20.5, 11, 2, col)
    eyes(cv, 14, 18, 7, 1.0, iris=(220, 120, 0))
    stroke(cv, 14.5, 9.4, 17.5, 9.4, 0.7, mul(col, 0.4), outline=0)
    return (16, 7, 4.5), (16, 17)


def light(cv, col):
    for i in range(8):
        a = i * math.pi / 4
        stroke(cv, 16 + 5 * math.cos(a), 16 + 5 * math.sin(a),
               16 + 13 * math.cos(a), 16 + 13 * math.sin(a), 1.6,
               mix(col, WHITE, 0.4), outline=0)
    glow(cv, 16, 16, 14, col, 0.9, core=0.5)
    ball(cv, 16, 16, 5.5, 5.5, mix(col, WHITE, 0.5))
    return (16, 11, 5), (16, 16)


def piercer(cv, col):
    poly(cv, [(16, 28), (9, 7), (23, 7)], col)
    for y in (12, 17, 22):
        stroke(cv, 16 - (28 - y) * 0.3, y, 16 + (28 - y) * 0.3, y, 0.7, mul(col, 0.6),
               outline=0)
    eyes(cv, 14, 18, 10, 1.1)
    return (16, 9, 5), (16, 15)


def chest(cv, col):
    rrect(cv, 6, 14, 26, 27, 2, col)
    rrect(cv, 6, 8, 26, 15, 3, mul(col, 1.1))
    for x in (9, 23):
        stroke(cv, x, 9, x, 26, 1.4, (90, 90, 100), outline=0.4)
    rrect(cv, 14.5, 12.5, 17.5, 17.5, 1, GOLD, outline=0.6)
    return (16, 11, 5), (16, 18)


def mimic(cv, col):
    h = chest(cv, col)
    for x in range(8, 25, 3):
        poly(cv, [(x, 15), (x + 1.5, 18), (x + 3, 15)], WHITE, outline=0.3)
    eyes(cv, 11, 21, 11, 1.4, iris=(200, 30, 30))
    return h


def fish(cv, col, n):
    if "jellyfish" in n:
        ball(cv, 16, 12, 9, 7, col, alpha=0.8)
        for x in (10, 13, 16, 19, 22):
            stroke(cv, x, 16, x + math.sin(x) * 1.5, 27, 1.0, mix(col, WHITE, 0.3),
                   outline=0, alpha=0.8)
        return (16, 10, 5), (16, 14)
    poly(cv, [(4, 12), (9, 18), (4, 24)], mul(col, 0.8))
    ball(cv, 17, 18, 10, 6.5, col)
    poly(cv, [(14, 12), (19, 6), (21, 13)], mul(col, 0.8), outline=0.7)
    for x in (15, 18):
        stroke(cv, x, 15, x - 1, 21, 0.8, mul(col, 0.6), outline=0)
    eyes(cv, 22, 22, 16.5, 1.3)
    for x in (23, 25):
        poly(cv, [(x, 20), (x + 0.8, 21.8), (x + 1.6, 20)], WHITE, outline=0)
    return (22, 16, 4), (17, 18)


def centaur(cv, cloth, n):
    body = (150, 105, 60)
    stroke(cv, 5, 17, 3.5, 25, 2.4, mul(body, 0.55))
    legs4(cv, (7.5, 9.5, 17, 19), 20, 28, 2.4, body)
    ball(cv, 13, 19, 8, 4.4, body)
    sub = cv.blank()
    h = humanoid(sub, cloth, 0.72, belt=False, weapon="bow" if "forest" in n else "spear",
                 hair=HAIR, boots=None)
    cv.layer(sub, 4, -6)
    head = h[0]
    return (head[0] + 4, head[1] - 6, head[2]), (13, 19)


def skeleton(cv, col):
    b = BONE
    for x0, x1 in ((14, 13), (18, 19)):
        stroke(cv, x0, 21, x1, 28, 1.6, b, outline=0.5)
    for side in (-1, 1):
        stroke(cv, 16 + side * 4.5, 13.5, 16 + side * 7, 21, 1.5, b, outline=0.5)
    stroke(cv, 16, 13, 16, 21, 1.6, b, outline=0.5)
    for y in (14.5, 16.5, 18.5):
        stroke(cv, 12, y, 20, y, 1.2, b, outline=0.4)
    ball(cv, 16, 21.5, 3.6, 1.8, b, outline=0.6, gloss=False)
    ball(cv, 16, 8.5, 4.4, 4.6, b)
    for x in (14.2, 17.8):
        ball(cv, x, 8.6, 1.2, 1.4, (20, 15, 15), outline=0, gloss=False)
    for x in (14.6, 15.8, 17.0):
        stroke(cv, x, 11.6, x, 12.6, 0.6, (60, 50, 40), outline=0)
    return (16, 8.5, 4.4), (16, 17)


def two_headed(cv, cloth, skin):
    sub = cv.blank()
    humanoid(sub, cloth, 1.08, True, skin, weapon="club", boots=None, tusks=True)
    cv.layer(sub)
    for hx in (12, 20):
        ball(cv, hx, 8, 3.8, 3.8, skin)
        eyes(cv, hx - 1.4, hx + 1.4, 8, 0.8)
        stroke(cv, hx - 1, 10, hx + 1, 10, 0.7, (80, 30, 30), outline=0)
    return (16, 8, 4), (16, 18)


def mouth_horns(cv, head, col):
    hx, hy, hr = head
    for side in (-1, 1):
        poly(cv, [(hx + side * hr * 0.4, hy - hr * 0.6),
                  (hx + side * hr * 1.3, hy - hr * 1.9),
                  (hx + side * hr * 0.95, hy - hr * 0.3)], col, outline=0.6)


# (name fragment, clothing colour, gear) for the player roles and the named
# humans; the first fragment found in the lower-cased monster name wins.
PEOPLE = (
    ("archeologist", (150, 115, 65), dict(hat="fedora", hatc=(120, 85, 45), weapon="pick")),
    ("barbarian", (120, 78, 40), dict(hair=(150, 90, 40), arms=SKIN, weapon="axe",
                                      neck=False)),
    ("cave", (140, 100, 60), dict(hair=HAIR, longhair=True, weapon="club", boots=None,
                                  neck=False, beard=HAIR)),
    ("healer", (238, 238, 232), dict(robe=True, hair=HAIR, weapon="staff",
                                     wcol=(80, 210, 90), belt=False)),
    ("knight", STEEL, dict(hat="helm", hatc=STEEL, weapon="sword", shield=(60, 90, 200),
                           arms=mul(STEEL, 0.85))),
    ("monk", (230, 150, 40), dict(robe=True, belt=True)),
    ("high priest", (235, 230, 215), dict(robe=True, weapon="mace", hat="crown")),
    ("priest", (85, 85, 105), dict(robe=True, weapon="mace", hair=HAIR)),
    ("ranger", (70, 115, 55), dict(hat="hood", hatc=(60, 95, 45), weapon="bow")),
    ("rogue", (75, 66, 80), dict(hat="hood", hatc=(58, 50, 64), weapon="dagger")),
    ("samurai", (195, 45, 45), dict(hair=(30, 25, 25), hat="topknot", hatc=(30, 25, 25),
                                    weapon="sword")),
    ("tourist", (240, 115, 175), dict(hat="cap", hatc=(235, 215, 140), weapon="camera")),
    ("valkyrie", (120, 135, 175), dict(hair=(235, 205, 110), longhair=True, hat="horned",
                                       hatc=STEEL, weapon="sword", shield=(160, 160, 172))),
    ("wizard of yendor", (90, 30, 120), dict(robe=True, hat="pointy", hatc=(90, 30, 120),
                                             weapon="staff", wcol=(240, 80, 80),
                                             beard=(225, 225, 230), cape=(30, 20, 40))),
    ("wizard", (70, 60, 175), dict(robe=True, hat="pointy", hatc=(70, 60, 175),
                                   weapon="staff", beard=(225, 225, 230))),
    ("shopkeeper", (175, 135, 70), dict(hair=HAIR, beard=HAIR, weapon="bag")),
    ("watch", (60, 80, 150), dict(hat="helm", hatc=STEEL, weapon="spear")),
    ("guard", (60, 80, 150), dict(hat="helm", hatc=STEEL, weapon="spear", shield=STEEL)),
    ("soldier", (90, 110, 60), dict(hat="helm", hatc=(110, 120, 80), weapon="spear")),
    ("sergeant", (90, 110, 60), dict(hat="helm", hatc=(110, 120, 80), weapon="sword")),
    ("lieutenant", (90, 110, 60), dict(hat="cap", hatc=(90, 110, 60), weapon="sword")),
    ("captain", (90, 110, 60), dict(hat="cap", hatc=(90, 110, 60), weapon="sword",
                                    cape=(150, 30, 30))),
    ("nurse", (240, 240, 240), dict(hat="cap", hatc=WHITE, hair=HAIR, longhair=True)),
    ("oracle", (80, 110, 220), dict(robe=True, hat="hood", hatc=(70, 95, 200))),
    ("medusa", (60, 140, 70), dict(hair=(70, 170, 70), longhair=True, iris=(220, 200, 0))),
    ("croesus", (190, 50, 60), dict(robe=True, hat="crown", beard=(210, 210, 210))),
    ("elvenking", (60, 120, 70), dict(ears="pointy", hair=(230, 220, 160), longhair=True,
                                      hat="crown", weapon="sword", cape=(40, 80, 50))),
    ("elf", (70, 130, 70), dict(ears="pointy", hair=(230, 220, 160), longhair=True,
                                weapon="bow")),
)


def dressed(letter, col, n):
    """(cloth, scale, bulky, skin, gear) for a humanoid monster class."""
    if letter == "@":
        for frag, cloth, gear in PEOPLE:
            if frag in n:
                return cloth, 1.0, False, None, gear
        gear = dict(hair=HAIR)
        if "were" in n:
            gear.update(hair=(110, 80, 50), claws=True)
        return col, 1.0, False, None, gear
    if letter == "G":
        hatc = col
        gear = dict(hat="crown" if "king" in n else "pointy", hatc=hatc,
                    beard=(235, 235, 230), weapon="staff" if "wizard" in n else None)
        return (125, 95, 60), 0.76, False, None, gear
    if letter == "h":
        if "dwarf" in n:
            gear = dict(hat="crown" if "king" in n else "helm", hatc=STEEL,
                        beard=(170, 80, 40), weapon="pick" if n == "dwarf" else "axe")
            return col, 0.82, True, None, gear
        if "hobbit" in n:
            return col, 0.72, False, None, dict(hair=(110, 70, 35), boots=None, weapon="dagger")
        if "flayer" in n:
            return col, 1.0, False, mix(col, (200, 150, 220), 0.5), dict(
                robe=True, beard=mix(col, (200, 150, 220), 0.3), mouth=False,
                iris=(240, 240, 255))
        if "bugbear" in n:
            return col, 0.95, True, mix(col, (160, 110, 60), 0.5), dict(
                ears="big", weapon="club", boots=None, tusks=True)
        return col, 0.8, False, None, dict(hair=HAIR)
    if letter == "k":
        skin = mix(col, (190, 110, 80), 0.5)
        return (110, 80, 50), 0.75, False, skin, dict(
            ears="big", weapon="staff" if "shaman" in n else "spear",
            hat="crown" if "lord" in n else None, iris=(220, 180, 0), boots=None)
    if letter == "o":
        skin = GREENSKIN if lum(col) > 60 else (100, 120, 70)
        weapon = "staff" if "shaman" in n else ("sword", "club", "axe")[name_hash(n) % 3]
        hat = "helm" if has(n, "mordor", "uruk", "captain") else None
        return col, 0.9, False, skin, dict(tusks=True, ears="pointy", weapon=weapon,
                                           hat=hat, hatc=(90, 90, 100), iris=(200, 30, 20))
    if letter == "O":
        skin = mix(col, SKIN, 0.4)
        return (110, 80, 50), 1.08, True, skin, dict(
            tusks=True, weapon="club", boots=None, hat="crown" if "king" in n else None,
            hair=(60, 40, 25))
    if letter == "T":
        return mul(col, 0.8), 1.08, True, col, dict(
            arms=col, legs=mul(col, 0.85), longarms=True, claws=True, tusks=True,
            hair=(40, 40, 35), boots=None, belt=False, neck=False, iris=(220, 200, 0))
    if letter == "H":
        if "minotaur" in n:
            return (120, 80, 45), 1.1, True, (130, 85, 50), dict(
                horns=BONE, weapon="axe", boots=None, iris=(200, 30, 20))
        return col, 1.12, True, None, dict(beard=(110, 80, 50), hair=(110, 80, 50),
                                           weapon="club", boots=None)
    if letter == "Z":
        skin = (150, 175, 120)
        if "ghoul" in n:
            skin = (150, 150, 130)
        return mix(col, (100, 90, 80), 0.6), 0.95, False, skin, dict(
            reach=True, iris=(200, 30, 20), hair=(50, 50, 40), belt=False)
    if letter == "M":
        c = (215, 205, 175)
        return c, 0.95, False, c, dict(belt=False, neck=False, mouth=False,
                                       iris=(240, 200, 60), boots=c)
    if letter == "V":
        return (40, 30, 45), 1.0, False, (232, 225, 232), dict(
            cape=(150, 20, 30), fangs=True, hair=(25, 20, 25), iris=(220, 30, 30),
            hat="crown" if "vlad" in n else None)
    if letter == "L":
        return col, 1.0, False, BONE, dict(robe=True, mouth=False, iris=(255, 60, 60),
                                            hat="crown" if "lich" != n else None,
                                            weapon="staff", wcol=(160, 255, 160))
    if letter == "n":
        return col, 0.9, False, None, dict(hair=mix(col, (230, 200, 120), 0.4),
                                           longhair=True, boots=None, belt=False)
    if letter == "l":
        return (40, 150, 60), 0.7, False, None, dict(hat="tophat", hatc=(40, 140, 60),
                                                     beard=(220, 110, 40))
    if letter == "K":
        return (40, 60, 160), 0.95, False, None, dict(hat="police", hatc=(40, 50, 130),
                                                      weapon="club")
    if letter == "Q":
        return (240, 240, 240), 0.9, False, None, dict(robe=True, hair=HAIR,
                                                       iris=(40, 90, 200))
    if letter == "&":
        if has(n, "death", "famine", "pestilence"):
            return (40, 35, 45), 1.0, False, BONE, dict(robe=True, hat="hood",
                                                       hatc=(30, 25, 35), mouth=False,
                                                       iris=(255, 60, 60), weapon="staff")
        if "mail daemon" in n:
            return (60, 80, 160), 1.0, False, col, dict(hat="cap", hatc=(60, 80, 160),
                                                         weapon="bag", horns=BONE)
        winged = has(n, "vrock", "balrog", "erinys", "pit fiend", "nalfeshnee", "hezrou",
                     "demogorgon", "baalzebub", "asmodeus")
        return mul(col, 0.7), 1.05, has(n, "balrog", "hezrou", "nalfeshnee"), col, dict(
            horns=BONE, tail=mul(col, 0.8), claws=True, boots=None, belt=False,
            wings=mul(col, 0.8) if winged else None, iris=(255, 200, 0))
    if letter == "i":
        gear = dict(horns=BONE, tail=mul(col, 0.8), boots=None, belt=False, claws=True)
        if has(n, "homunculus", "quasit", "imp"):
            gear["wings"] = mul(col, 0.8)
        if "tengu" in n:
            gear = dict(boots=None, belt=False, iris=(255, 200, 0))
        return mul(col, 0.8), 0.68, False, col, gear
    if letter == "A":
        return (240, 240, 250), 1.0, False, None, dict(
            robe=True, wings=(240, 240, 255), hat="halo", hair=(240, 210, 120),
            weapon="sword")
    if letter == "Y":
        fur = col
        gear = dict(arms=fur, legs=fur, longarms=True, boots=None, belt=False, neck=False,
                    hair=mul(fur, 0.75), claws="owlbear" in n or "yeti" in n)
        return fur, 0.95, True, mix(fur, SKIN, 0.35), gear
    if letter == "U":
        return col, 1.05, True, mul(col, 1.1), dict(
            tusks=True, claws=True, boots=None, belt=False, neck=False, iris=(255, 220, 0))
    if letter == "z":
        return col, 1.05, True, col, dict(claws=True, tusks=True, boots=None, belt=False)
    if letter == "g":
        if "gargoyle" in n:
            return (130, 130, 140), 0.95, True, (150, 150, 160), dict(
                horns=BONE, claws=True, wings=(120, 120, 130) if "winged" in n else None,
                boots=None, belt=False, iris=(220, 30, 30))
        return col, 0.7, False, col, dict(ears="big", wings=mul(col, 0.8), boots=None,
                                          belt=False, iris=(220, 30, 30), claws=True)
    if letter == "C":
        return col, 1.0, False, None, dict()
    return col, 1.0, False, None, dict()


HUMANOID = set("@GhkoOTHZMVLnlKQ&iAYUzgC")


def creature(cv, letter, col, name):
    """Paint the monster for class `letter`; returns (head, body) anchors."""
    n = name.lower()
    if letter == "Z" and "skeleton" in n:
        return skeleton(cv, col)
    if letter == "H" and "ettin" in n:
        return two_headed(cv, col, mix(col, SKIN, 0.5))
    if letter == "C":
        return centaur(cv, col, n)
    if letter == "A" and "couatl" in n:
        wings(cv, (240, 240, 255), 12, 13)
        return serpent(cv, col, n=n)
    if letter == "A" and "ki-rin" in n:
        return equine(cv, col, n)
    if letter == "Y" and "owlbear" in n:
        h = humanoid(cv, *dressed(letter, col, n)[:4], **dressed(letter, col, n)[4])
        hx, hy, hr = h[0]
        poly(cv, [(hx - 1.2, hy + 0.8), (hx + 1.2, hy + 0.8), (hx, hy + 3)], (230, 190, 60),
             outline=0.5)
        return h
    if letter in HUMANOID:
        cloth, s, bulky, skin, gear = dressed(letter, col, n)
        return humanoid(cv, cloth, s, bulky, skin, **gear)
    if letter == "d":
        return canine(cv, col, n)
    if letter == "f":
        return feline(cv, col, n)
    if letter == "u":
        return equine(cv, col, n)
    if letter == "r":
        return rodent(cv, col, n)
    if letter == "q":
        return large_beast(cv, col, n)
    if letter == ":":
        return lizard(cv, col, n)
    if letter in ("c", "B"):
        return bird(cv, col, n)
    if letter in ("D", "J"):
        return dragon(cv, col, n)
    if letter == "x":
        return grid_bug(cv, col) if "grid" in n else insect(cv, col, n)
    if letter == "a":
        return insect(cv, col, n)
    if letter == "s":
        return insect(cv, col, n, spider=True)
    if letter == "R":
        h = large_beast(cv, col, "rust")
        stroke(cv, 25, 10, 29, 3, 0.9, mul(col, 0.6), outline=0)
        stroke(cv, 23, 10, 22, 3, 0.9, mul(col, 0.6), outline=0)
        return h
    if letter == "S":
        return serpent(cv, col, n=n)
    if letter == "w":
        return worm(cv, col, n)
    if letter == "~":
        return serpent(cv, col, n=n)
    if letter == "N":
        return serpent(cv, col, human=True)
    if letter == ";":
        return fish(cv, col, n)
    if letter == "F":
        return fungus(cv, col, n)
    if letter == "e":
        return floating_eye(cv, col, n)
    if letter == "v":
        return vortex(cv, col)
    if letter == "y":
        return light(cv, col)
    if letter == "p":
        return piercer(cv, col)
    if letter == "'":
        return golem(cv, col, n)
    if letter in (" ", "W"):
        return ghost(cv, col, dark=letter == "W")
    if letter in ("m", "]"):
        return mimic(cv, mix(col, WOOD, 0.5))
    if letter == "j":
        return blob(cv, col, alpha=0.75, n=n)
    return blob(cv, col, n=n)


_sprites = {}


def monster_sprite(letter, color, name):
    """Cached creature sprite (transparent background)."""
    key = (letter, color, name)
    if key in _sprites:
        return _sprites[key]
    cv = Canvas()
    col = visible(PALETTE[color % 16])
    creature(cv, letter, col, name)
    _sprites[key] = cv
    return cv


def heart(cv):
    ball(cv, 5, 6, 2.4, 2.4, (240, 60, 100), outline=0.6, gloss=False)
    ball(cv, 9, 6, 2.4, 2.4, (240, 60, 100), outline=0.6, gloss=False)
    poly(cv, [(2.8, 7), (11.2, 7), (7, 11.5)], (240, 60, 100), outline=0)
    ball(cv, 4.5, 5.5, 0.9, 0.9, (255, 200, 210), outline=0, gloss=False)


def saddle(cv):
    poly(cv, [(10, 14), (22, 14), (21, 19), (11, 19)], (140, 80, 35), outline=0.7)
    stroke(cv, 16, 19, 16, 25, 1.0, (60, 40, 20), outline=0)
    rrect(cv, 14.5, 24, 17.5, 26.5, 1, SILVER, outline=0.5)


def pile_marker(cv):
    for k in range(3):
        rrect(cv, 24, 2.5 + k * 2.6, 30, 4.8 + k * 2.6, 1, (235, 225, 200), outline=0.5)


def shadow(cv, cx=16, cy=28.5, rx=10, ry=2.6):
    """A soft dark ellipse on the ground under a figure."""
    def fn(x, y):
        u, v = (x - cx) / rx, (y - cy) / ry
        d = u * u + v * v
        if d >= 1.0:
            return None
        return (0, 0, 0, 0.45 * (1.0 - d))

    cv.paint(fn, (cx - rx, cy - ry, cx + rx, cy + ry), ss=2)


def detected_rim(cv):
    """A cyan glow round the cell edge: the monster is sensed, not seen."""
    def fn(x, y):
        e = min(x, y, TILE - x, TILE - y)
        if e > 3.5:
            return None
        return (80, 230, 255, 0.95 * (1.0 - e / 3.5) ** 1.3)

    cv.paint(fn, ss=1)


def ground(theme=""):
    """The floor every creature and item stands on."""
    cv = floor(theme).copy()
    return cv


# --- objects ---------------------------------------------------------------

OBJ_GLOW = {
    "!": (150, 60, 220), "?": (230, 130, 40), "+": (130, 60, 220),
    "/": (140, 70, 230), "=": (60, 120, 240), '"': (230, 140, 40),
    ")": (220, 120, 40), "[": (60, 110, 230), "%": (60, 170, 70),
    "(": (220, 130, 40), "*": (60, 130, 250), "$": (240, 190, 40),
    "`": (120, 120, 130), "0": (120, 120, 130), "_": (120, 120, 140),
    ".": (60, 180, 80),
}


def has(n, *words):
    return any(w in n for w in words)


def weapon(cv, col, n):
    metal = mix(SILVER, col, 0.35)
    if has(n, "bow") and not has(n, "crossbow bolt"):
        for i in range(8):
            a0 = -1.2 + i * 0.3
            a1 = a0 + 0.3
            stroke(cv, 10 + 12 * math.cos(a0), 16 + 12 * math.sin(a0),
                   10 + 12 * math.cos(a1), 16 + 12 * math.sin(a1), 2.6, WOOD)
        stroke(cv, 13.5, 4.5, 13.5, 27.5, 0.7, (230, 230, 220), outline=0)
        return
    if has(n, "arrow", "dart", "bolt", "ya", "shuriken"):
        if has(n, "shuriken"):
            poly(cv, [(16, 5), (19, 13), (27, 16), (19, 19), (16, 27), (13, 19),
                      (5, 16), (13, 13)], metal)
            ball(cv, 16, 16, 2, 2, OUTLINE, outline=0, gloss=False)
            return
        stroke(cv, 7, 25, 23, 9, 1.8, WOOD)
        poly(cv, [(26, 6), (20, 9.5), (22.5, 12)], metal, outline=0.6)
        poly(cv, [(7, 25), (4, 24), (6, 21), (9, 23)], (220, 60, 60), outline=0.5)
        return
    if has(n, "axe"):
        stroke(cv, 9, 27, 20, 6, 2.6, WOOD)
        poly(cv, [(16, 8), (25, 6), (27, 14), (22, 17), (18, 14)], metal)
        return
    if has(n, "spear", "lance", "pike", "halberd", "glaive", "trident", "fork",
           "guisarme", "bardiche", "voulge", "partisan", "ranseur", "spetum",
           "bec de", "lucern", "naginata", "polearm", "javelin"):
        stroke(cv, 6, 27, 22, 10, 2.2, WOOD)
        poly(cv, [(27, 4), (20, 9), (23, 12)], metal, outline=0.6)
        return
    if has(n, "mace", "club", "hammer", "flail", "morning star", "staff",
           "quarterstaff", "aklys", "whip", "rubber hose", "cudgel"):
        stroke(cv, 8, 27, 18, 12, 2.6, WOOD)
        ball(cv, 20.5, 9.5, 5, 5, metal)
        for a in range(0, 360, 60):
            r = math.radians(a)
            ball(cv, 20.5 + 5.2 * math.cos(r), 9.5 + 5.2 * math.sin(r), 1.2, 1.2,
                 metal, outline=0.5, gloss=False)
        return
    if has(n, "sling", "boomerang", "chakram"):
        poly(cv, [(6, 22), (16, 8), (26, 22), (22, 23), (16, 14), (10, 23)], WOOD)
        return
    short = has(n, "dagger", "knife", "stiletto", "athame", "scalpel", "crysknife")
    tip = (23, 8) if short else (26, 5)
    poly(cv, [(10.5, 19.5), (tip[0] - 1.5, tip[1] - 0.5), tip,
              (tip[0] + 0.5, tip[1] + 1.5), (12.5, 21.5)], metal, outline=0.8)
    stroke(cv, 8, 17, 15, 24, 2.2, GOLD)
    stroke(cv, 10.5, 21.5, 6.5, 25.5, 2.4, WOOD)
    ball(cv, 5.5, 26.5, 1.8, 1.8, GOLD, outline=0.6, gloss=False)


def armour(cv, col, n):
    c = mix(col, SILVER, 0.2)
    if has(n, "helm", "hat", "cap", "fedora", "cornuthaum", "dunce", "kabuto", "visor"):
        if has(n, "cornuthaum", "dunce"):
            poly(cv, [(16, 3), (24, 25), (8, 25)], c)
            return
        ball(cv, 16, 18, 10, 9, c)
        rrect(cv, 4, 18, 28, 23, 2, mul(c, 0.85))
        return
    if has(n, "boots", "shoes"):
        poly(cv, [(8, 6), (16, 6), (16, 20), (26, 21), (26, 27), (8, 27)], c)
        return
    if has(n, "glove", "gauntlet"):
        poly(cv, [(9, 27), (9, 12), (11, 6), (13, 12), (14, 5), (16, 12), (17, 5),
                  (19, 12), (20, 7), (22, 13), (25, 14), (22, 27)], c)
        return
    if has(n, "shield"):
        poly(cv, [(6, 6), (26, 6), (25, 17), (16, 28), (7, 17)], c)
        poly(cv, [(13, 10), (19, 10), (18.5, 17), (16, 21), (13.5, 17)],
             mix(c, GOLD, 0.6), outline=0.6)
        return
    if has(n, "cloak", "robe", "mantle", "apron", "tunic", "coat"):
        poly(cv, [(12, 5), (20, 5), (26, 27), (16, 25), (6, 27)], c)
        ball(cv, 16, 6.5, 2, 2, GOLD, outline=0.6, gloss=False)
        return
    if has(n, "shirt"):
        poly(cv, [(10, 6), (22, 6), (28, 12), (24, 15), (23, 27), (9, 27), (8, 15),
                  (4, 12)], c)
        return
    poly(cv, [(9, 6), (13, 6), (16, 9), (19, 6), (23, 6), (27, 11), (24, 14),
              (24, 27), (8, 27), (8, 14), (5, 11)], c)
    stroke(cv, 16, 11, 16, 24, 1.0, mul(c, 0.7), outline=0)
    stroke(cv, 10, 19, 22, 19, 1.0, mul(c, 0.7), outline=0)


def tool(cv, col, n):
    if has(n, "chest", "box", "icebox"):
        chest(cv, mix(col, WOOD, 0.5))
        return
    if has(n, "candle"):
        rrect(cv, 13, 12, 19, 27, 1.5, mix(col, (240, 235, 210), 0.6))
        glow(cv, 16, 8, 6, (255, 180, 60), 0.9, core=0.6)
        poly(cv, [(16, 4), (18, 9), (16, 11), (14, 9)], (255, 220, 120), outline=0)
        return
    if has(n, "lamp", "lantern"):
        glow(cv, 16, 16, 12, (255, 190, 80), 0.6, core=0.3)
        ball(cv, 16, 19, 8, 6, mix(col, GOLD, 0.5))
        stroke(cv, 23, 19, 27, 15, 2.2, mix(col, GOLD, 0.5))
        poly(cv, [(16, 9), (18, 14), (14, 14)], (255, 220, 120), outline=0)
        return
    if has(n, "key", "lock pick", "credit card"):
        ring(cv, 10, 11, 2.5, 5.5, GOLD)
        stroke(cv, 14, 15, 25, 26, 2.4, GOLD)
        stroke(cv, 22, 23, 25, 20, 2.0, GOLD)
        return
    if has(n, "pick-axe", "mattock"):
        stroke(cv, 8, 27, 20, 9, 2.4, WOOD)
        poly(cv, [(8, 7), (20, 7), (28, 13), (19, 10), (10, 10)], SILVER)
        return
    if has(n, "horn", "whistle", "flute", "bugle", "harp", "drum"):
        poly(cv, [(5, 12), (24, 8), (27, 4), (28, 16), (24, 13), (6, 16)],
             mix(col, GOLD, 0.5))
        return
    if has(n, "mirror", "crystal ball", "lenses", "blindfold", "towel"):
        ball(cv, 16, 14, 8, 8, mix(col, (180, 220, 255), 0.6))
        stroke(cv, 16, 22, 16, 28, 3, WOOD)
        return
    poly(cv, [(10, 11), (22, 11), (27, 26), (5, 26)], mix(col, (150, 110, 70), 0.6))
    stroke(cv, 11, 10, 21, 10, 2.6, mix(col, (150, 110, 70), 0.4))
    stroke(cv, 13, 8, 19, 8, 1.4, (200, 170, 90), outline=0.4)


def food(cv, col, n):
    if has(n, "egg"):
        ball(cv, 16, 17, 7, 9, (245, 238, 220))
        return
    if has(n, "apple", "orange", "melon", "pear", "banana", "carrot", "lichen",
           "kelp", "eucalyptus", "slime mold", "fruit"):
        ball(cv, 16, 18, 9, 8.5, col)
        stroke(cv, 16, 10, 17, 5, 1.6, WOOD)
        poly(cv, [(17, 7), (24, 4), (21, 9)], (60, 170, 60), outline=0.6)
        return
    if has(n, "tin"):
        rrect(cv, 8, 9, 24, 26, 3, SILVER)
        rrect(cv, 8, 13, 24, 21, 1, mix(col, (200, 60, 60), 0.5), outline=0.5)
        return
    if has(n, "ration", "wafer", "pancake", "cake", "cookie", "candy", "cream pie"):
        rrect(cv, 6, 11, 26, 24, 3, mix(col, (200, 160, 100), 0.5))
        stroke(cv, 8, 17.5, 24, 17.5, 1.0, (120, 80, 40), outline=0)
        return
    stroke(cv, 18, 18, 26, 26, 3.2, (240, 235, 220))
    ball(cv, 26.5, 25.5, 2.3, 2.3, (240, 235, 220), gloss=False)
    ball(cv, 13.5, 13.5, 8, 7, mix(col, (170, 80, 50), 0.5))


def gem(cv, col, n):
    if has(n, "rock", "stone", "flint", "loadstone", "touchstone") or lum(col) < 80:
        grey = mix(col, (140, 135, 130), 0.6)
        poly(cv, [(8, 14), (14, 8), (22, 9), (26, 16), (23, 25), (12, 26), (6, 21)], grey)
        stroke(cv, 13, 15, 18, 20, 0.8, mul(grey, 0.6), outline=0)
        return
    c = visible(col)
    poly(cv, [(9, 12), (13, 7), (19, 7), (23, 12), (16, 27)], c)
    poly(cv, [(9, 12), (23, 12), (16, 27)], mul(c, 0.8), outline=0.6)
    poly(cv, [(13, 7), (16, 12), (19, 7)], mix(c, WHITE, 0.4), outline=0.5)
    glow(cv, 12, 9, 3.5, WHITE, 0.7)


def potion(cv, col):
    rrect(cv, 13.5, 3.5, 18.5, 7, 1, WOOD, outline=0.6)
    rrect(cv, 13, 6.5, 19, 13, 1.5, (190, 210, 230), outline=0.8, alpha=0.9)
    ball(cv, 16, 19.5, 8.5, 8.5, (190, 210, 230), alpha=0.9)
    liquid = visible(col)

    def fn(x, y):
        if y < 16.5:
            return None
        d = math.hypot(x - 16, y - 19.5)
        if d > 7.2:
            return None
        f = 1.15 - 0.4 * (y - 16.5) / 10
        return mul(liquid, f) + (0.95,)

    cv.paint(fn, (8, 16, 24, 28))
    glow(cv, 12.5, 16.5, 2.5, WHITE, 0.9)


def scroll(cv, col):
    paper = (228, 210, 165)
    rrect(cv, 8, 8, 24, 25, 1, paper)
    stroke(cv, 6.5, 8, 25.5, 8, 4.2, mul(paper, 0.9))
    stroke(cv, 6.5, 25, 25.5, 25, 4.2, mul(paper, 0.85))
    for y in (13, 16, 19):
        stroke(cv, 11, y, 21 - (y % 3), y, 0.9, (110, 85, 60), outline=0)
    ball(cv, 20, 21.5, 2.5, 2.5, mix(visible(col), (200, 40, 40), 0.5), outline=0.6)


def spellbook(cv, col):
    c = visible(col)
    rrect(cv, 9, 6, 26, 27, 1.5, (235, 230, 210))
    rrect(cv, 6, 5, 23, 27, 2, c)
    stroke(cv, 8.5, 6, 8.5, 26, 1.4, mul(c, 0.6), outline=0)
    ball(cv, 15, 15, 3.5, 3.5, GOLD, outline=0.6)


def wand(cv, col):
    stroke(cv, 8, 25, 22, 9, 3.2, mix(visible(col), WOOD, 0.4))
    glow(cv, 23, 8, 6, mix(visible(col), WHITE, 0.5), 0.9, core=0.7)
    for x, y in ((26, 12), (19, 5), (27, 5)):
        ball(cv, x, y, 0.9, 0.9, WHITE, outline=0, gloss=False)


def ring_icon(cv, col):
    ring(cv, 16, 19, 5, 8.5, GOLD)
    gemc = visible(col)
    ball(cv, 16, 10, 3.6, 3.2, gemc)


def amulet(cv, col):
    for (x0, y0, x1, y1) in ((9, 5, 16, 17), (23, 5, 16, 17)):
        for k in range(6):
            t0, t1 = k / 6.0, (k + 0.6) / 6.0
            stroke(cv, x0 + (x1 - x0) * t0, y0 + (y1 - y0) * t0,
                   x0 + (x1 - x0) * t1, y0 + (y1 - y0) * t1, 1.4, GOLD, outline=0.4)
    ball(cv, 16, 21.5, 5.5, 5.5, GOLD)
    ball(cv, 16, 21.5, 3, 3, visible(col))


def coins(cv):
    for x, y in ((11, 22), (21, 23), (16, 19), (12, 15), (20, 14), (16, 10)):
        ball(cv, x, y, 5, 3, GOLD)
        stroke(cv, x - 2, y, x + 2, y, 0.8, mul(GOLD, 0.7), outline=0)


def boulder(cv, col):
    c = mix(col, (130, 125, 120), 0.7)
    ball(cv, 16, 17, 12, 11, c)
    for (x0, y0, x1, y1) in ((10, 12, 14, 18), (18, 20, 23, 23), (19, 9, 21, 13)):
        stroke(cv, x0, y0, x1, y1, 0.9, mul(c, 0.55), outline=0)


def chain(cv, col):
    c = mix(col, (150, 150, 160), 0.6)
    for k in range(4):
        ring(cv, 7 + k * 6, 16 + (2 if k % 2 else -2), 1.6, 3.6, c)


def object_icon(cv, ch, col, n):
    if ch == "!":
        potion(cv, col)
    elif ch == "?":
        scroll(cv, col)
    elif ch == "+":
        spellbook(cv, col)
    elif ch == "/":
        wand(cv, col)
    elif ch == "=":
        ring_icon(cv, col)
    elif ch == '"':
        amulet(cv, col)
    elif ch == ")":
        weapon(cv, col, n)
    elif ch == "[":
        armour(cv, col, n)
    elif ch == "%":
        food(cv, col, n)
    elif ch == "(":
        tool(cv, col, n)
    elif ch == "*":
        gem(cv, col, n)
    elif ch == "$":
        coins(cv)
    elif ch in ("`", "0"):
        if has(n, "heavy iron ball"):
            ball(cv, 16, 17, 10, 10, (60, 62, 70))
        else:
            boulder(cv, col)
    elif ch == "_":
        chain(cv, col)
    elif ch == ".":
        ball(cv, 16, 18, 9, 6, visible(col), alpha=0.85)
    else:
        ball(cv, 16, 17, 8, 8, visible(col))


# --- terrain ----------------------------------------------------------------

def stairs(cv, up):
    for k in range(4):
        y0 = 6 + k * 5
        x0 = 6 + (3 - k if up else k) * 2
        rrect(cv, x0, y0, 32 - x0, y0 + 5, 1, mul((150, 145, 140), 0.75 + 0.1 * k),
              outline=0.7)
    poly(cv, [(16, 1.5 if up else 30.5), (11, 6 if up else 26), (21, 6 if up else 26)],
         (250, 220, 90), outline=0.6)


def ladder(cv, up):
    for x in (10, 22):
        stroke(cv, x, 3, x, 29, 2.4, WOOD)
    for y in range(6, 29, 5):
        stroke(cv, 10, y, 22, y, 1.8, mul(WOOD, 1.2))
    poly(cv, [(26, 3 if up else 29), (23, 8 if up else 24), (29, 8 if up else 24)],
         (250, 220, 90), outline=0.6)


TRAP_COLOR = (200, 60, 60)


def trap_icon(cv, sym, col):
    s = sym
    if "pit" in s or "hole" in s or "trap_door" in s:
        ball(cv, 16, 17, 11, 8, (12, 10, 14), gloss=False)
        if "spiked" in s:
            for x in (11, 15, 19, 23):
                poly(cv, [(x - 1.5, 21), (x, 14), (x + 1.5, 21)], SILVER, outline=0.4)
        return
    if "web" in s:
        for a in range(0, 180, 30):
            r = math.radians(a)
            stroke(cv, 16 - 13 * math.cos(r), 16 - 13 * math.sin(r),
                   16 + 13 * math.cos(r), 16 + 13 * math.sin(r), 0.8,
                   (225, 225, 235), outline=0)
        for rr in (4, 8, 12):
            ring(cv, 16, 16, rr - 0.4, rr + 0.4, (225, 225, 235), alpha=0.8)
        return
    if "bear" in s:
        ring(cv, 16, 17, 6, 10, (140, 140, 150))
        for a in range(0, 360, 40):
            r = math.radians(a)
            poly(cv, [(16 + 6 * math.cos(r - 0.15), 17 + 6 * math.sin(r - 0.15)),
                      (16 + 3 * math.cos(r), 17 + 3 * math.sin(r)),
                      (16 + 6 * math.cos(r + 0.15), 17 + 6 * math.sin(r + 0.15))],
                 SILVER, outline=0.3)
        return
    if "land_mine" in s:
        ball(cv, 16, 18, 8, 5, (70, 72, 60))
        glow(cv, 16, 15, 4, (255, 40, 40), 1.0, core=0.5)
        return
    if "teleport" in s or "portal" in s or "magic" in s or "polymorph" in s:
        for k in range(3):
            ring(cv, 16, 16, 3 + k * 3.5, 4.5 + k * 3.5,
                 mix(visible(col), WHITE, 0.2 * k), alpha=0.9)
        glow(cv, 16, 16, 12, visible(col), 0.5)
        return
    if "fire" in s:
        glow(cv, 16, 18, 12, (255, 120, 20), 0.8)
        poly(cv, [(16, 5), (22, 17), (19, 26), (13, 26), (10, 17)], (255, 160, 40),
             outline=0.6)
        poly(cv, [(16, 13), (19, 20), (16, 25), (13, 20)], (255, 235, 140), outline=0)
        return
    if "gas" in s or "rust" in s:
        c = (170, 90, 210) if "gas" in s else (190, 100, 40)
        for x, y, r in ((11, 18, 5), (20, 17, 6), (16, 12, 5)):
            ball(cv, x, y, r, r * 0.8, c, outline=0.6, alpha=0.85)
        return
    if "rock" in s or "boulder" in s:
        boulder(cv, (130, 125, 120))
        return
    if "squeaky" in s:
        rrect(cv, 4, 12, 28, 20, 1, WOOD)
        return
    if "arrow" in s or "dart" in s:
        stroke(cv, 7, 25, 23, 9, 1.8, WOOD)
        poly(cv, [(26, 6), (20, 9.5), (22.5, 12)], SILVER, outline=0.6)
        return
    if "statue" in s:
        rrect(cv, 11, 6, 21, 26, 3, (160, 160, 168))
        return
    if "vibrating" in s:
        glow(cv, 16, 16, 13, (200, 80, 255), 0.9, core=0.5)
        rrect(cv, 11, 11, 21, 21, 1, (220, 160, 255))
        return
    poly(cv, [(16, 6), (26, 16), (16, 26), (6, 16)], visible(col) if col else TRAP_COLOR)


def water(base, seed, crest):
    cv = Canvas()
    for y in range(TILE):
        for x in range(TILE):
            w = math.sin((x + 2.5 * math.sin(y * 0.45)) * 0.4 + y * 0.9 + seed)
            f = 0.85 + 0.12 * w + 0.08 * (hash2(x, y, seed) - 0.5)
            c = mul(base, f)
            if w > 0.93:
                c = mix(c, crest, 0.6)
            cv.px[y * TILE + x] = [c[0], c[1], c[2], 1.0]
    return cv


def terrain(row):
    """Full-bleed terrain tiles for the CMAP category."""
    sym = row["symname"]
    name = row["name"].lower()
    theme = theme_of(name)
    col = PALETTE[int(row["color"]) % 16]
    s = sym[2:] if sym.startswith("S_") else sym
    if s == "stone":
        cv = Canvas((0, 0, 0))
        noise_fill(cv, (26, 24, 30), 0.5, 3, 2)
        return cv
    if s.endswith("wall") or s in ("tlcorn", "trcorn", "blcorn", "brcorn", "crwall",
                                   "tuwall", "tdwall", "tlwall", "trwall"):
        base = WALL_THEME.get(theme, WALL_THEME[""])
        return stone_blocks(mix(base, (130, 125, 120), 0.3), 5)
    if s in ("room", "darkroom", "engroom"):
        cv = floor(theme, dark=s == "darkroom")
        if s == "engroom":
            for y in (12, 16, 20):
                stroke(cv, 9, y, 23, y, 0.8, (40, 36, 44), outline=0)
        return cv
    if s in ("corr", "litcorr", "engrcorr"):
        cv = Canvas((0, 0, 0))
        noise_fill(cv, (70, 66, 62) if s == "litcorr" else (48, 46, 46), 0.6, 17, 2)
        return cv
    if s in ("ndoor",):
        cv = floor(theme)
        rrect(cv, 0, 0, 4, 32, 0, WOOD, outline=0.6)
        rrect(cv, 28, 0, 32, 32, 0, WOOD, outline=0.6)
        return cv
    if s in ("vodoor", "hodoor"):
        cv = floor(theme)
        if s == "vodoor":
            rrect(cv, 0, 2, 32, 8, 1, WOOD)
        else:
            rrect(cv, 2, 0, 8, 32, 1, WOOD)
        return cv
    if s in ("vcdoor", "hcdoor"):
        cv = Canvas((60, 40, 22))
        for x in range(0, 32, 8):
            rrect(cv, x, 0, x + 8, 32, 1, mul(WOOD, 0.9 + 0.08 * (x % 16 == 0)),
                  outline=0.7)
        for y in (7, 24):
            stroke(cv, 0, y, 32, y, 2.2, (90, 90, 100))
        ball(cv, 24, 16, 1.8, 1.8, GOLD, outline=0.5)
        return cv
    if s in ("vodbridge", "hodbridge"):
        cv = Canvas((60, 40, 22))
        for y in range(0, 32, 6):
            rrect(cv, 0, y, 32, y + 6, 1, WOOD, outline=0.6)
        return cv
    if s in ("vcdbridge", "hcdbridge"):
        cv = water((30, 60, 130), 2, (150, 190, 240))
        rrect(cv, 0, 12, 32, 20, 0, (60, 40, 22))
        return cv
    if s in ("upstair", "dnstair", "brupstair", "brdnstair"):
        cv = floor(theme)
        stairs(cv, "up" in s)
        return cv
    if s in ("upladder", "dnladder", "brupladder", "brdnladder"):
        cv = floor(theme)
        ladder(cv, "up" in s)
        return cv
    if s == "altar":
        cv = floor(theme)
        glow(cv, 16, 16, 15, visible(col), 0.7)
        rrect(cv, 5, 12, 27, 26, 2, (180, 175, 170))
        rrect(cv, 3, 9, 29, 13, 1, (215, 210, 200))
        ball(cv, 16, 18, 3, 3, visible(col))
        return cv
    if s == "grave":
        cv = Canvas((0, 0, 0))
        noise_fill(cv, (55, 75, 45), 0.5, 21, 2)
        poly(cv, [(9, 28), (9, 11), (12, 6), (20, 6), (23, 11), (23, 28)], (150, 150, 155))
        stroke(cv, 16, 10, 16, 20, 1.2, (80, 80, 90), outline=0)
        stroke(cv, 12.5, 13.5, 19.5, 13.5, 1.2, (80, 80, 90), outline=0)
        return cv
    if s == "throne":
        cv = floor(theme)
        rrect(cv, 9, 3, 23, 22, 3, mix(GOLD, (200, 40, 40), 0.25))
        rrect(cv, 6, 17, 26, 28, 2, GOLD)
        ball(cv, 16, 9, 2.5, 2.5, (220, 40, 60))
        return cv
    if s == "sink":
        cv = floor(theme)
        ball(cv, 16, 18, 11, 8, (200, 205, 215))
        ball(cv, 16, 18, 7, 4.5, (90, 100, 120), outline=0.6, gloss=False)
        stroke(cv, 16, 4, 16, 11, 2.2, SILVER)
        return cv
    if s == "fountain":
        cv = floor(theme)
        ball(cv, 16, 20, 12, 8, (170, 170, 180))
        ball(cv, 16, 20, 9, 5.5, (60, 120, 220), outline=0.6)
        stroke(cv, 16, 6, 16, 18, 2, (190, 220, 255), outline=0)
        glow(cv, 16, 7, 5, (200, 230, 255), 0.8)
        return cv
    if s in ("pool", "water"):
        return water((30, 70, 170) if s == "pool" else (24, 50, 140), 1, (170, 210, 255))
    if s == "lava":
        cv = Canvas()
        for y in range(TILE):
            for x in range(TILE):
                w = math.sin(x * 0.5 + 2 * math.sin(y * 0.4)) * math.cos(y * 0.35 - x * 0.1)
                f = 0.75 + 0.35 * w + 0.15 * (hash2(x, y, 9) - 0.5)
                c = mix((150, 30, 5), (255, 200, 60), max(0.0, min(1.0, f - 0.4)))
                cv.px[y * TILE + x] = [c[0], c[1], c[2], 1.0]
        return cv
    if s == "lavawall":
        cv = stone_blocks((150, 50, 15), 13)
        return cv
    if s == "ice":
        cv = Canvas((0, 0, 0))
        noise_fill(cv, (170, 210, 230), 0.15, 4, 3)
        for (x0, y0, x1, y1) in ((3, 8, 14, 3), (12, 26, 28, 15), (20, 6, 29, 2)):
            stroke(cv, x0, y0, x1, y1, 1.0, (245, 250, 255), outline=0)
        return cv
    if s == "tree":
        cv = Canvas((0, 0, 0))
        noise_fill(cv, (40, 80, 35), 0.5, 6, 2)
        rrect(cv, 14, 18, 18, 29, 1, WOOD)
        ball(cv, 16, 13, 11, 10, (50, 140, 55))
        ball(cv, 12, 11, 3, 3, (80, 180, 80), outline=0, gloss=False)
        return cv
    if s == "bars":
        cv = floor(theme, dark=True)
        for x in (5, 11, 16, 21, 27):
            stroke(cv, x, 0, x, 32, 2.6, (130, 135, 150))
        stroke(cv, 0, 6, 32, 6, 2.2, (110, 115, 130))
        stroke(cv, 0, 26, 32, 26, 2.2, (110, 115, 130))
        return cv
    if s in ("air", "cloud", "poisoncloud"):
        base = {"air": (110, 160, 230), "cloud": (110, 115, 130),
                "poisoncloud": (90, 140, 60)}[s]
        cv = Canvas(base)
        for x, y, r in ((9, 12, 7), (21, 10, 8), (15, 22, 9), (27, 24, 6)):
            ball(cv, x, y, r, r * 0.75, mix(base, WHITE, 0.45), outline=0, alpha=0.8)
        return cv
    if s.endswith("_trap") or s in ("web", "hole", "trap_door", "magic_portal",
                                    "vibrating_square", "level_teleporter",
                                    "teleportation_trap", "pit", "spiked_pit"):
        cv = floor(theme)
        trap_icon(cv, s, col)
        return cv
    # beams, sparkles and other effect symbols drawn on the map: transparent
    cv = Canvas()
    effect(cv, s, col)
    return cv


# --- effects ---------------------------------------------------------------

BEAM_DIRS = {"vbeam": (0, 1), "hbeam": (1, 0), "lslant": (1, 1), "rslant": (1, -1)}
POS = {"tl": (-1, -1), "tc": (0, -1), "tr": (1, -1), "ml": (-1, 0), "mc": (0, 0),
       "mr": (1, 0), "bl": (-1, 1), "bc": (0, 1), "br": (1, 1)}


def beam(cv, d, col):
    dx, dy = d
    ln = math.hypot(dx, dy)
    nx, ny = -dy / ln, dx / ln
    c = visible(col)

    def fn(x, y):
        dist = abs((x - 16) * nx + (y - 16) * ny)
        if dist > 7:
            return None
        a = math.exp(-dist * dist / 6.0)
        return mix(c, WHITE, max(0.0, 1.0 - dist / 1.8)) + (a,)

    cv.paint(fn, ss=2)


def effect(cv, s, col):
    c = visible(col)
    if s in BEAM_DIRS:
        beam(cv, BEAM_DIRS[s], col)
    elif s in ("digbeam", "flashbeam"):
        glow(cv, 16, 16, 15, c, 1.0, core=0.7)
    elif s.startswith("boom"):
        ball(cv, 16, 16, 9, 5, mix(WOOD, c, 0.3))
    elif s.startswith("ss"):
        for k, (x, y) in enumerate(((10, 10), (22, 12), (16, 22))):
            glow(cv, x, y, 6 - k, c, 1.0, core=0.8)
    elif s == "goodpos":
        ring(cv, 16, 16, 9, 11, (90, 230, 120), alpha=0.9)
    elif s == "hcdbridge" or s == "vcdbridge":
        pass
    else:
        glow(cv, 16, 16, 12, c, 0.6)
        sparkle(cv, 16, 16, 7, mix(c, WHITE, 0.4))


def sparkle(cv, cx, cy, r, c):
    """A four-pointed star."""
    poly(cv, [(cx, cy - r), (cx + r * 0.25, cy - r * 0.25), (cx + r, cy),
              (cx + r * 0.25, cy + r * 0.25), (cx, cy + r), (cx - r * 0.25, cy + r * 0.25),
              (cx - r, cy), (cx - r * 0.25, cy - r * 0.25)], c, outline=0.6)


def explosion(row):
    s = row["symname"]
    pos = POS.get(s.rsplit("_", 1)[-1], (0, 0))
    col = visible(PALETTE[int(row["color"]) % 16])
    cx, cy = 16 - pos[0] * 32, 16 - pos[1] * 32
    cv = Canvas()

    def fn(x, y):
        d = math.hypot(x - cx, y - cy) / 44.0
        if d >= 1.0:
            return None
        n = hash2(int(x) // 3, int(y) // 3, 31) - 0.5
        t = max(0.0, min(1.0, d + 0.18 * n))
        c = mix(mix(WHITE, col, min(1.0, t * 2.2)), mul(col, 0.4), max(0.0, t * 1.6 - 0.6))
        return c + (min(1.0, (1.0 - t) * 1.8),)

    cv.paint(fn, ss=1)
    return cv


def swallow(row):
    s = row["symname"]
    pos = POS.get(s.rsplit("_", 1)[-1], (0, 0))
    col = visible(PALETTE[int(row["color"]) % 16])
    cx, cy = 16 - pos[0] * 32, 16 - pos[1] * 32
    cv = Canvas()
    for y in range(TILE):
        for x in range(TILE):
            d = math.hypot(x - cx, y - cy)
            rib = 0.5 + 0.5 * math.sin(d * 0.55)
            f = 0.35 + 0.45 * rib + 0.1 * (hash2(x, y, 23) - 0.5)
            c = mul(col, f)
            cv.px[y * TILE + x] = [c[0], c[1], c[2], 1.0]
    return cv


def warning(row):
    col = visible(PALETTE[int(row["color"]) % 16])
    cv = Canvas()
    level = int(row["symname"][-1]) if row["symname"][-1:].isdigit() else 0
    glow(cv, 16, 14, 9 + level, col, 0.9, core=0.3)
    ball(cv, 16, 14, 4 + level * 0.6, 4 + level * 0.6, mul(col, 0.9))
    for k in range(level + 1):
        x = 16 + (k - level / 2.0) * 4.2
        ball(cv, x, 27, 1.5, 1.5, mix(col, WHITE, 0.3), outline=0.5, gloss=False)
    return cv


def invisible():
    cv = Canvas()

    def fn(x, y):
        d = math.hypot(x - 16, y - 16)
        if abs(d - 11) > 1.0:
            return None
        a = math.atan2(y - 16, x - 16)
        if math.sin(a * 8) < 0:
            return None
        return (200, 205, 230, 0.8)

    cv.paint(fn)
    glow(cv, 16, 16, 10, (160, 170, 210), 0.35)
    for x in (12.5, 19.5):
        ball(cv, x, 15, 1.6, 2.2, (230, 235, 255), outline=0.5, gloss=False, alpha=0.85)
    return cv


# --- glyph cells -------------------------------------------------------------

def monster_letter(row):
    ch = int(row["ttychar"]) & 0xFF
    return chr(ch) if 32 <= ch <= 126 else "?"


def dead_name(name, prefix, suffix):
    n = name.replace(" (pile)", "")
    if prefix and n.startswith(prefix):
        n = n[len(prefix):]
    if suffix and n.endswith(suffix):
        n = n[: -len(suffix)]
    return n


class Painter:
    def __init__(self, rows):
        # monster name -> (class letter, colour), for corpses and statues
        self.monsters = {}
        for r in rows:
            if int(r["category"]) == MONSTER:
                self.monsters.setdefault(r["name"], (monster_letter(r), int(r["color"])))
        self.cache = {}

    def cell(self, row):
        cat = int(row["category"])
        name = row["name"]
        pile = "(pile)" in name
        color = int(row["color"])
        if cat in (MONSTER, PET, DETECTED, RIDDEN):
            base = dead_name(name, {PET: "tame ", DETECTED: "detected ",
                                    RIDDEN: "ridden "}.get(cat, ""), "")
            key = ("mon", cat, monster_letter(row), color, base)
            return self._cached(key, lambda: self._monster(row, cat, base))
        if cat == BODY:
            base = dead_name(name, "", " corpse")
            letter, mcol = self.monsters.get(base, ("?", color))
            key = ("body", letter, color, base, pile)
            return self._cached(key, lambda: self._body(letter, color, base, pile))
        if cat == STATUE:
            base = dead_name(name, "statue of ", "")
            letter, mcol = self.monsters.get(base, ("?", 7))
            key = ("statue", letter, base, pile)
            return self._cached(key, lambda: self._statue(letter, mcol, base, pile))
        if cat == OBJECT:
            ch = chr(int(row["ttychar"]) & 0xFF)
            key = ("obj", ch, color, dead_name(name, "", ""), pile)
            return self._cached(key, lambda: self._object(ch, color, name, pile))
        if cat == CMAP:
            key = ("cmap", row["symname"], color, theme_of(name.lower()))
            return self._cached(key, lambda: terrain(row))
        if cat == ZAP:
            key = ("zap", row["symname"], color)
            return self._cached(key, lambda: self._zap(row))
        if cat == EXPLODE:
            key = ("expl", row["symname"], color)
            return self._cached(key, lambda: explosion(row))
        if cat == SWALLOW:
            key = ("swal", row["symname"], color)
            return self._cached(key, lambda: swallow(row))
        if cat == WARNING:
            key = ("warn", row["ttychar"], color)
            return self._cached(key, lambda: warning(row))
        if cat == INVISIBLE:
            return self._cached(("invis",), invisible)
        return self._cached(("black",), lambda: Canvas((0, 0, 0)))

    def _cached(self, key, make):
        if key not in self.cache:
            self.cache[key] = make().to_bytes()
        return self.cache[key]

    def _monster(self, row, cat, base):
        letter = monster_letter(row)
        color = int(row["color"])
        col = visible(PALETTE[color % 16])
        cv = ground()
        shadow(cv)
        cv.layer(monster_sprite(letter, color, base))
        if cat == RIDDEN:
            saddle(cv)
        if cat == PET:
            heart(cv)
        if cat == DETECTED:
            detected_rim(cv)
        return cv

    def _body(self, letter, color, base, pile):
        cv = ground()
        ball(cv, 16, 25, 12, 3.5, (120, 15, 20), outline=0, gloss=False, alpha=0.85)
        sprite = monster_sprite(letter, color, base).rotated()
        cv.layer(sprite.mapped(lambda c: mix(mul(c, 0.7), (110, 90, 80), 0.35)), 0, 3)
        if pile:
            pile_marker(cv)
        return cv

    def _statue(self, letter, mcol, base, pile):
        cv = ground()
        shadow(cv, cy=29)
        stone = (170, 170, 178)
        sprite = monster_sprite(letter, mcol, base).mapped(
            lambda c: mul(stone, 0.35 + 0.8 * lum(c) / 255.0))
        cv.layer(sprite, 0, -2)
        rrect(cv, 6, 26, 26, 30.5, 1, (140, 140, 150), outline=0.7)
        if pile:
            pile_marker(cv)
        return cv

    def _object(self, ch, color, name, pile):
        col = PALETTE[color % 16]
        cv = ground()
        glow(cv, 16, 17, 14, OBJ_GLOW.get(ch, (100, 100, 120)), 0.35)
        shadow(cv, cy=27, rx=9, ry=2.4)
        object_icon(cv, ch, col, name.lower())
        if pile:
            pile_marker(cv)
        return cv

    def _zap(self, row):
        s = row["symname"][2:]
        cv = Canvas()
        beam(cv, BEAM_DIRS.get(s, (1, 0)), PALETTE[int(row["color"]) % 16])
        return cv


def build(rows):
    w, h = atlas_size(len(rows))
    img = Image(w, h)
    painter = Painter(rows)
    stride = TILE * 4
    for r in rows:
        x, y = cell_origin(int(r["glyph"]))
        data = painter.cell(r)
        for ty in range(TILE):
            o = ((y + ty) * w + x) * 4
            img.data[o : o + stride] = data[ty * stride : (ty + 1) * stride]
    return img


def main(argv):
    if len(argv) != 3:
        print(__doc__)
        return 2
    rows = read_glyphs(argv[1])
    os.makedirs(argv[2], exist_ok=True)
    img = build(rows)
    write_png(os.path.join(argv[2], "tiles_illustrated.png"), img)
    write_map(os.path.join(argv[2], "glyph_map_illustrated.json"), rows, "illustrated")
    print("wrote %d illustrated tiles (%dx%d) to %s" % (len(rows), img.width, img.height,
                                                        argv[2]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
