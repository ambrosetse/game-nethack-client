#!/usr/bin/env python3
"""Generate the isometric NetHack-Godot tileset.

    make_isometric_tileset.py GLYPHS.tsv OUT_DIR

Same input as make_tileset.py, written as an atlas of COLUMNS cells per row
holding each distinct tile once (the glyph map's cells[glyph] says which) in

    OUT_DIR/tiles_isometric.png
    OUT_DIR/glyph_map_isometric.json

Every cell is CELL x CELL pixels and holds one map square seen from the
south-east and above in a 2:1 isometric projection.  The square's floor is a
diamond FOOT_W x FOOT_H whose top corner is at (CELL / 2, CELL - FOOT_H) and
whose centre is ANCHOR; map x runs down-right and map y down-left on screen,
so a renderer puts glyph (x, y) at screen (x - y, x + y) * (FOOT_W / 2,
FOOT_H / 2) - ANCHOR and draws in order of x + y.  The glyph map records
these numbers.

Floors, corridors, water and traps lie on the diamond; walls, doors, stairs,
altars and the like are lit blocks raised on it (walls WALL_H high), and
creatures, the hero and items stand upright on it with a shadow under them.
The figures are the illustrated set's (make_illustrated_tileset.py), redrawn
at ISO_SCALE through an affine transform rather than scaled up, so they stay
sharp; corpses are the same figures laid flat on the floor.  No cell has a
letter in it.

Every pixel is computed here from shapes, gradients and a hash-based noise:
no image is read, so the result is original work (CC0, see
assets/LICENSES.md), and the same GLYPHS.tsv always gives the same bytes.
"""

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_illustrated_tileset as il  # noqa: E402
from make_illustrated_tileset import (  # noqa: E402
    GOLD, OUTLINE, SILVER, WHITE, WOOD, ball, clamp, glow, hash2, lum, mix, mul,
    poly, ring, rrect, stroke, theme_of, visible,
)
from make_tileset import (  # noqa: E402
    BODY, CMAP, COLUMNS, DETECTED, EXPLODE, INVISIBLE, MONSTER, OBJECT, PALETTE, PET,
    RIDDEN, STATUE, SWALLOW, WALL_THEME, WARNING, ZAP, read_glyphs,
)
from pngio import Image, write_png  # noqa: E402

CELL = 64
FOOT_W, FOOT_H = 64, 32
TOP = (CELL // 2, CELL - FOOT_H)            # the diamond's back corner
ANCHOR = (CELL // 2, CELL - FOOT_H // 2)     # the diamond's centre
WALL_H = 32
ISO_SCALE = 1.5                              # figure size against the 32px set
UNIT = math.hypot(FOOT_W / 2, FOOT_H / 2)    # on-screen length of one map step

# Affine transforms (a, b, c, d, tx, ty): device = (a x + b y + tx, c x + d y + ty).
IDENT = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
# An illustrated figure standing on ANCHOR.
STAND = (ISO_SCALE, 0.0, 0.0, ISO_SCALE,
         ANCHOR[0] - il.FEET[0] * ISO_SCALE, ANCHOR[1] - il.FEET[1] * ISO_SCALE)
# A 32px flat tile laid on the diamond: (0, 0) at the back corner, (32, 32) at
# the front one.
FLAT = (FOOT_W / 64.0, -FOOT_W / 64.0, FOOT_H / 64.0, FOOT_H / 64.0,
        float(TOP[0]), float(TOP[1]))


def shifted(xf, dx, dy):
    a, b, c, d, tx, ty = xf
    return (a, b, c, d, tx + dx, ty + dy)


def scaled_about(xf, k, cx=16.0, cy=16.0):
    """xf applied after scaling the 32px space by k about (cx, cy)."""
    a, b, c, d, tx, ty = xf
    ox, oy = cx * (1 - k), cy * (1 - k)
    return (a * k, b * k, c * k, d * k, a * ox + b * oy + tx, c * ox + d * oy + ty)


def upright(k=1.0, foot=(16.0, 28.0), at=ANCHOR):
    """A 32px drawing scaled by k with its point `foot` on `at`."""
    return (k, 0.0, 0.0, k, at[0] - foot[0] * k, at[1] - foot[1] * k)


# --- canvas -----------------------------------------------------------------

class IsoCanvas:
    """A CELL x CELL straight-alpha RGBA buffer drawn through an affine
    transform, so the illustrated set's primitives (which work in 32px tile
    coordinates) paint at any size, standing or laid flat."""

    def __init__(self, fill=None, xf=IDENT, px=None):
        if px is not None:
            self.px = px
        elif fill is None:
            self.px = [[0.0, 0.0, 0.0, 0.0] for _ in range(CELL * CELL)]
        else:
            self.px = [[fill[0], fill[1], fill[2], 1.0] for _ in range(CELL * CELL)]
        self.xf = xf
        a, b, c, d, tx, ty = xf
        det = a * d - b * c
        self.inv = (d / det, -b / det, -c / det, a / det, tx, ty)

    def view(self, xf):
        """The same pixels seen through another transform."""
        return IsoCanvas(xf=xf, px=self.px)

    def blank(self):
        return IsoCanvas(xf=self.xf)

    def copy(self):
        return IsoCanvas(xf=self.xf, px=[p[:] for p in self.px])

    over = il.Canvas.over

    def device_box(self, box):
        if box is None:
            return 0, 0, CELL, CELL
        a, b, c, d, tx, ty = self.xf
        xs, ys = [], []
        for x in (box[0], box[2]):
            for y in (box[1], box[3]):
                xs.append(a * x + b * y + tx)
                ys.append(c * x + d * y + ty)
        return (max(0, int(math.floor(min(xs)))), max(0, int(math.floor(min(ys)))),
                min(CELL, int(math.ceil(max(xs)))), min(CELL, int(math.ceil(max(ys)))))

    def paint(self, fn, box=None, ss=3):
        """Composite fn(x, y) -> rgb | rgba | None, with (x, y) in the
        transform's own coordinates, supersampled per device pixel."""
        x0, y0, x1, y1 = self.device_box(box)
        ia, ib, ic, id_, tx, ty = self.inv
        offs = [(k + 0.5) / ss for k in range(ss)]
        n = float(ss * ss)
        for py in range(y0, y1):
            for px in range(x0, x1):
                r = g = b = a = 0.0
                for oy in offs:
                    ey = py + oy - ty
                    for ox in offs:
                        ex = px + ox - tx
                        c = fn(ia * ex + ib * ey, ic * ex + id_ * ey)
                        if c is None:
                            continue
                        ca = c[3] if len(c) > 3 else 1.0
                        r += c[0] * ca
                        g += c[1] * ca
                        b += c[2] * ca
                        a += ca
                if a > 0:
                    self.over(py * CELL + px, r / a, g / a, b / a, a / n)

    def layer(self, other, dx=0, dy=0):
        """Composite `other` over this, moved (dx, dy) in this transform's units."""
        a, b, c, d, _, _ = self.xf
        sx = int(round(a * dx + b * dy))
        sy = int(round(c * dx + d * dy))
        for y in range(CELL):
            oy = y - sy
            if not 0 <= oy < CELL:
                continue
            for x in range(CELL):
                ox = x - sx
                if 0 <= ox < CELL:
                    s = other.px[oy * CELL + ox]
                    if s[3] > 0:
                        self.over(y * CELL + x, s[0], s[1], s[2], s[3])

    def mapped(self, fn):
        c = self.copy()
        for p in c.px:
            if p[3] > 0:
                p[0], p[1], p[2] = fn((p[0], p[1], p[2]))
        return c

    def to_bytes(self):
        out = bytearray(CELL * CELL * 4)
        for i, p in enumerate(self.px):
            o = i * 4
            out[o] = int(clamp(p[0]) + 0.5)
            out[o + 1] = int(clamp(p[1]) + 0.5)
            out[o + 2] = int(clamp(p[2]) + 0.5)
            out[o + 3] = int(max(0.0, min(1.0, p[3])) * 255 + 0.5)
        return bytes(out)


# --- blocks -----------------------------------------------------------------
#
# A block is an axis-aligned box in map-square space: u (map x, 0..1), v (map
# y, 0..1) and h (pixels up from the floor; negative is below it).  Seen from
# the south-east only its top, south (+v) and east (+u) faces can show, and
# the visible face of a pixel's ray is found exactly, so blocks occlude each
# other correctly in any arrangement.

LIGHT = {"top": 1.1, "south": 0.84, "east": 0.6}


def screen(u, v, h=0.0):
    return (TOP[0] + (u - v) * FOOT_W / 2.0, TOP[1] + (u + v) * FOOT_H / 2.0 - h)


def blocks(cv, boxes, ss=3):
    """Paint boxes (u0, u1, v0, v1, h0, h1, shader); shader(face, u, v, h)
    returns rgb or rgba before lighting."""
    hw, hh = FOOT_W / 2.0, FOOT_H / 2.0
    lo_y = min(screen(b[0], b[2], b[5])[1] for b in boxes)
    hi_y = max(screen(b[1], b[3], b[4])[1] for b in boxes)
    lo_x = min(screen(b[0], b[3])[0] for b in boxes)
    hi_x = max(screen(b[1], b[2])[0] for b in boxes)

    def fn(x, y):
        d = (x - TOP[0]) / hw
        yp = (y - TOP[1]) / hh
        best, face, shader = None, None, None
        for u0, u1, v0, v1, h0, h1, sh in boxes:
            su0, su1 = 2 * u0 - d, 2 * u1 - d
            sv0, sv1 = 2 * v0 + d, 2 * v1 + d
            sh0, sh1 = yp + h0 / hh, yp + h1 / hh
            hi = min(su1, sv1, sh1)
            if hi < max(su0, sv0, sh0) or (best is not None and hi <= best):
                continue
            best, shader = hi, sh
            face = "top" if hi == sh1 else ("east" if hi == su1 else "south")
        if best is None:
            return None
        u, v = (best + d) / 2.0, (best - d) / 2.0
        h = (best - yp) * hh
        c = shader(face, u, v, h)
        if c is None:
            return None
        f = LIGHT[face]
        lit = mul(c[:3], f)
        return lit + tuple(c[3:])

    cv.view(IDENT).paint(fn, (lo_x - 1, lo_y - 1, hi_x + 1, hi_y + 1), ss=ss)


def face_coord(face, u, v, h):
    """(along, up) in pixels on a face, for brick and plank patterns."""
    if face == "east":
        return v * UNIT, h
    if face == "south":
        return u * UNIT, h
    return u * UNIT, v * UNIT


def brick_shader(base, seed=5, course=8.0, length=16.0, cap=None):
    def sh(face, u, v, h):
        a, b = face_coord(face, u, v, h)
        if face == "top":
            c = cap or mix(base, WHITE, 0.12)
            n = 0.92 + 0.12 * hash2(int(a // 6), int(b // 6), seed)
            return mul(c, n)
        row = int(math.floor(b / course))
        off = length / 2 if row % 2 else 0.0
        col = int(math.floor((a + off) / length))
        lb = b - row * course
        la = (a + off) - col * length
        if lb < 1.0 or la < 1.0:
            return mul(base, 0.45)
        f = 0.82 + 0.3 * hash2(col, row, seed) + 0.1 * (hash2(int(a * 2), int(b * 2), seed + 1) - 0.5)
        if lb > course - 1.6:
            f *= 0.82
        return mul(base, f)
    return sh


def plank_shader(base, across=False, bands=(), seed=3):
    """Wood: planks whose seams run up a side face, or along the top."""
    def sh(face, u, v, h):
        a, b = face_coord(face, u, v, h)
        if face == "top":
            k = b if across else a
            lk = k % 6.0
            f = 0.9 + 0.15 * hash2(int(k // 6), 0, seed)
            return mul(base, 0.55 if lk < 0.8 else f)
        for y in bands:
            if abs(b - y) < 1.2:
                return (95, 95, 108)
        la = a % 6.0
        f = 0.88 + 0.18 * hash2(int(a // 6), 1, seed) + 0.06 * (hash2(0, int(b), seed) - 0.5)
        return mul(base, 0.5 if la < 0.8 else f)
    return sh


def flat_shader(color):
    def sh(face, u, v, h):
        return color
    return sh


def depth_shader(inner, dark=40.0):
    """Darken a shader with depth below the floor."""
    def sh(face, u, v, h):
        c = inner(face, u, v, h)
        if c is None or h >= 0:
            return c
        f = max(0.15, 1.0 + h / dark)
        return mul(c[:3], f) + tuple(c[3:])
    return sh


# --- floors -----------------------------------------------------------------

FLOOR = il.FLOOR
THEME_FLOOR = il.THEME_FLOOR


def flagstone_shader(base, seed=11, n=2):
    def sh(face, u, v, h):
        fu, fv = u * n, v * n
        bu, bv = int(math.floor(fu)), int(math.floor(fv))
        lu, lv = fu - bu, fv - bv
        f = 0.88 + 0.18 * hash2(bu, bv, seed) + 0.12 * (
            hash2(int(u * 40), int(v * 40), seed + 7) - 0.5)
        if lu < 0.035 or lv < 0.035:
            f = 0.55
        elif lu > 0.95 or lv > 0.95:
            f *= 0.82
        return mul(base, f)
    return sh


def noise_shader(base, amount, seed, grain=24):
    def sh(face, u, v, h):
        return mul(base, 1.0 + amount * (hash2(int(u * grain), int(v * grain), seed) - 0.5))
    return sh


def floor_tile(cv, shader):
    """The floor diamond, lit like the top of a block."""
    blocks(cv, [(0.0, 1.0, 0.0, 1.0, 0.0, 0.0, shader)])


def floor_of(theme="", dark=False):
    base = THEME_FLOOR.get(theme, FLOOR)
    if dark:
        base = mul(base, 0.5)
    return flagstone_shader(base)


def ground(theme=""):
    cv = IsoCanvas()
    floor_tile(cv, floor_of(theme))
    return cv


def hole(depth, inner, rim, u0=0.16, u1=0.84, v0=0.16, v1=0.84):
    """Four floor slabs round an opening, plus the opening's bottom.  The
    slabs' outer faces are left out: they would hang below the diamond."""
    inside = depth_shader(rim)

    def sh(face, u, v, h):
        if (face == "south" and v > 0.999) or (face == "east" and u > 0.999):
            return None
        return inside(face, u, v, h)

    return [
        (0.0, u0, 0.0, 1.0, -depth, 0.0, sh),
        (u1, 1.0, 0.0, 1.0, -depth, 0.0, sh),
        (u0, u1, 0.0, v0, -depth, 0.0, sh),
        (u0, u1, v1, 1.0, -depth, 0.0, sh),
        (u0, u1, v0, v1, -depth, -depth, depth_shader(inner)),
    ]


def shadow(cv, cx=ANCHOR[0], cy=ANCHOR[1], rx=15.0, ry=6.5, strength=0.45):
    def fn(x, y):
        a, b = (x - cx) / rx, (y - cy) / ry
        q = a * a + b * b
        if q >= 1.0:
            return None
        return (0, 0, 0, strength * (1.0 - q))

    cv.view(IDENT).paint(fn, (cx - rx, cy - ry, cx + rx, cy + ry), ss=2)


def diamond_edge(x, y):
    """Distance in pixels from (x, y) inside the floor diamond to its edge
    (negative outside)."""
    u = abs(x - ANCHOR[0]) / (FOOT_W / 2.0) + abs(y - ANCHOR[1]) / (FOOT_H / 2.0)
    return (1.0 - u) * FOOT_H / 2.0


def diamond_glow(cv, color, width=4.0, strength=0.95):
    def fn(x, y):
        e = diamond_edge(x, y)
        if e < 0 or e > width:
            return None
        return color + (strength * (1.0 - e / width) ** 1.3,)

    cv.view(IDENT).paint(fn, (0, TOP[1], CELL, CELL), ss=2)


# --- walls and doors ----------------------------------------------------------

T0, T1 = 0.32, 0.68   # a wall's thickness across its square

# Which way each wall piece reaches: north (v = 0), south, west (u = 0), east.
WALL_ARMS = {
    "vwall": "NS", "hwall": "WE",
    "tlcorn": "ES", "trcorn": "WS", "blcorn": "NE", "brcorn": "NW",
    "crwall": "NSWE", "tuwall": "NWE", "tdwall": "SWE",
    "tlwall": "NSW", "trwall": "NSE",
}

ARM_BOX = {
    "N": (T0, T1, 0.0, T0), "S": (T0, T1, T1, 1.0),
    "W": (0.0, T0, T0, T1), "E": (T1, 1.0, T0, T1),
}


def wall_colour(theme):
    return mix(WALL_THEME.get(theme, WALL_THEME[""]), (130, 125, 120), 0.3)


def rock_shader():
    return noise_shader((34, 32, 38), 0.6, 3)


def wall_cell(arms, shader, height=WALL_H):
    cv = IsoCanvas()
    boxes = [(0.0, 1.0, 0.0, 1.0, 0.0, 0.0, rock_shader()),
             (T0, T1, T0, T1, 0.0, height, shader)]
    for a in arms:
        u0, u1, v0, v1 = ARM_BOX[a]
        boxes.append((u0, u1, v0, v1, 0.0, height, shader))
    blocks(cv, boxes)
    return cv


def door_frame(along_v, stone, top=WALL_H, lintel=24.0):
    """Two posts and a lintel across the square; along_v is a door in a wall
    that runs north-south."""
    def box(a0, a1, h0, h1):
        if along_v:
            return (T0, T1, a0, a1, h0, h1, stone)
        return (a0, a1, T0, T1, h0, h1, stone)
    return [box(0.0, 0.14, 0.0, top), box(0.86, 1.0, 0.0, top),
            box(0.14, 0.86, lintel, top)]


def door_cell(s, theme):
    cv = IsoCanvas()
    stone = brick_shader(wall_colour(theme))
    along_v = s[0] == "v"
    boxes = [(0.0, 1.0, 0.0, 1.0, 0.0, 0.0, floor_of(theme))] + door_frame(along_v, stone)
    wood = plank_shader(WOOD, across=not along_v, bands=(5.0, 18.0))
    if s in ("vcdoor", "hcdoor"):
        if along_v:
            boxes.append((0.43, 0.57, 0.14, 0.86, 0.0, 24.0, wood))
        else:
            boxes.append((0.14, 0.86, 0.43, 0.57, 0.0, 24.0, wood))
    else:
        # swung back from the hinge post, standing across the doorway's side
        if along_v:
            boxes.append((0.02, T0, 0.14, 0.24, 0.0, 24.0, plank_shader(WOOD, True)))
        else:
            boxes.append((0.14, 0.24, 0.02, T0, 0.0, 24.0, plank_shader(WOOD)))
    blocks(cv, boxes)
    if s in ("vcdoor", "hcdoor"):
        # the handle on the visible face
        x, y = screen(0.57, 0.62, 12) if along_v else screen(0.62, 0.57, 12)
        ball(cv.view(IDENT), x, y, 1.6, 1.6, GOLD, outline=0.5)
    return cv


def broken_door_cell(theme):
    """A doorway: worn threshold, door gone, splinters left on the floor."""
    cv = IsoCanvas()
    base = THEME_FLOOR.get(theme, FLOOR)
    floor_tile(cv, flagstone_shader(mul(base, 0.92), seed=19, n=1))
    flat = cv.view(FLAT)
    for x0, y0, x1, y1, w in ((7, 22, 15, 19, 2.0), (18, 9, 25, 13, 1.8),
                              (20, 23, 27, 21, 1.5), (9, 8, 12, 14, 1.3)):
        stroke(flat, x0, y0, x1, y1, w, mul(WOOD, 1.05), outline=0.5)
    rrect(flat, 14, 14, 19, 17, 0.6, (95, 95, 108), outline=0.4)
    return cv


# --- other terrain ------------------------------------------------------------

def water_shader(base, crest, seed=1):
    def sh(face, u, v, h):
        x, y = u * 32, v * 32
        w = math.sin((x + 2.5 * math.sin(y * 0.45)) * 0.4 + y * 0.9 + seed)
        f = 0.85 + 0.12 * w + 0.08 * (hash2(int(x * 2), int(y * 2), seed) - 0.5)
        c = mul(base, f)
        return mix(c, crest, 0.6) if w > 0.93 else c
    return sh


def lava_shader(seed=9):
    def sh(face, u, v, h):
        if face == "top":
            x, y = u * 32, v * 32
        else:
            x, y = face_coord(face, u, v, h)
            x *= 32 / UNIT
            y = 32 - y
        w = math.sin(x * 0.5 + 2 * math.sin(y * 0.4)) * math.cos(y * 0.35 - x * 0.1)
        f = 0.75 + 0.35 * w + 0.15 * (hash2(int(x * 2), int(y * 2), seed) - 0.5)
        return mix((150, 30, 5), (255, 200, 60), max(0.0, min(1.0, f - 0.4)))
    return sh


def stairs_cell(up, theme, ladder_kind=False):
    cv = IsoCanvas()
    stone = (150, 145, 140)
    if ladder_kind:
        if up:
            floor_tile(cv, floor_of(theme))
            # a ladder leaning on the square's back corner, to a hatch above
            lv = cv.view(IDENT)
            for dx in (-7, 7):
                stroke(lv, 32 + dx, 50, 32 + dx * 0.8, 6, 2.6, WOOD)
            for k in range(6):
                y = 46 - k * 7.5
                stroke(lv, 25.5 + k * 0.2, y, 38.5 - k * 0.2, y, 1.8, mul(WOOD, 1.2))
        else:
            blocks(cv, hole(22, flat_shader((20, 18, 24)), floor_of(theme)))
            lv = cv.view(IDENT)
            for dx in (-6, 6):
                x0, y0 = screen(0.5, 0.5, -20)
                stroke(lv, x0 + dx, y0, x0 + dx, 36, 2.4, WOOD)
            for y in (38, 43, 48, 53):
                stroke(lv, 26, y, 38, y, 1.6, mul(WOOD, 1.2))
    elif up:
        boxes = [(0.0, 1.0, 0.0, 1.0, 0.0, 0.0, floor_of(theme))]
        for k in range(4):
            boxes.append((0.12, 0.88, 0.12, 0.88 - 0.19 * k, 0.0, 7.0 * (k + 1),
                          brick_shader(mul(stone, 0.85 + 0.06 * k), course=7.0,
                                       length=22.0)))
        blocks(cv, boxes)
    else:
        # steps going down from the back edge toward the viewer: the rim hides
        # the deeper ones, as it would
        boxes = hole(26, flat_shader((22, 20, 26)), floor_of(theme))
        for k in range(4):
            v0 = 0.16 + 0.17 * k
            boxes.append((0.16, 0.84, v0, v0 + 0.17, -26.0, -4.5 * (k + 1),
                          depth_shader(brick_shader(stone, course=4.5, length=22.0),
                                       dark=70.0)))
        blocks(cv, boxes)
    # which way it goes: a gold chevron over the square
    lv = cv.view(IDENT)
    tip, base_y = (8.0, 15.0) if up else (27.0, 20.0)
    poly(lv, [(32, tip), (25, base_y), (39, base_y)], (250, 220, 90), outline=0.7)
    return cv


def altar_cell(col, theme):
    cv = IsoCanvas()
    stone = (180, 175, 170)
    c = visible(col)
    blocks(cv, [(0.0, 1.0, 0.0, 1.0, 0.0, 0.0, floor_of(theme)),
                (0.2, 0.8, 0.25, 0.75, 0.0, 14.0, brick_shader(stone, course=7.0, length=12.0)),
                (0.14, 0.86, 0.19, 0.81, 14.0, 17.0, flat_shader(mix(stone, WHITE, 0.25)))])
    x, y = screen(0.5, 0.5, 17)
    glow(cv.view(IDENT), x, y - 3, 16, c, 0.75)
    ball(cv.view(IDENT), x, y - 4, 3.5, 3.5, c)
    return cv


def throne_cell(theme):
    cv = IsoCanvas()
    red = (170, 35, 45)
    gold = flat_shader(GOLD)
    blocks(cv, [(0.0, 1.0, 0.0, 1.0, 0.0, 0.0, floor_of(theme)),
                (0.22, 0.78, 0.22, 0.36, 0.0, 40.0, gold),
                (0.22, 0.78, 0.36, 0.8, 0.0, 12.0, gold),
                (0.28, 0.72, 0.36, 0.74, 12.0, 14.0, flat_shader(red)),
                (0.28, 0.72, 0.26, 0.36, 14.0, 36.0, flat_shader(red))])
    x, y = screen(0.5, 0.3, 38)
    ball(cv.view(IDENT), x, y, 2.6, 2.6, (220, 40, 60))
    return cv


def sink_cell(theme):
    cv = IsoCanvas()
    white = (200, 205, 215)
    blocks(cv, [(0.0, 1.0, 0.0, 1.0, 0.0, 0.0, floor_of(theme)),
                (0.22, 0.78, 0.22, 0.78, 0.0, 15.0, flat_shader(white))])
    x, y = screen(0.5, 0.5, 15)
    ball(cv.view(IDENT), x, y, 12, 5.5, (90, 100, 120), outline=0.7, gloss=False)
    lv = cv.view(IDENT)
    bx, by = screen(0.3, 0.3, 15)
    stroke(lv, bx, by, bx, by - 9, 2.2, SILVER)
    stroke(lv, bx, by - 9, bx + 6, by - 7, 2.0, SILVER)
    return cv


def fountain_cell(theme):
    cv = ground(theme)
    lv = cv.view(IDENT)
    x, y = ANCHOR
    ball(lv, x, y - 1, 24, 11, (165, 165, 175))
    ball(lv, x, y - 2, 19, 7.5, (60, 120, 220), outline=0.6)
    rrect(lv, x - 3, y - 16, x + 3, y - 2, 1.5, (165, 165, 175), outline=0.7)
    stroke(lv, x, y - 30, x, y - 16, 2.2, (190, 220, 255), outline=0)
    for side in (-1, 1):
        stroke(lv, x, y - 29, x + side * 9, y - 8, 1.4, (190, 220, 255), outline=0)
    glow(lv, x, y - 28, 7, (200, 230, 255), 0.8)
    return cv


def grave_cell():
    cv = IsoCanvas()
    grass = noise_shader((55, 75, 45), 0.5, 21)
    stone = brick_shader((150, 150, 155), course=40, length=40)
    blocks(cv, [(0.0, 1.0, 0.0, 1.0, 0.0, 0.0, grass),
                (0.3, 0.7, 0.35, 0.85, 0.0, 4.0, noise_shader((85, 70, 50), 0.5, 22)),
                (0.3, 0.7, 0.2, 0.3, 0.0, 22.0, stone)])
    lv = cv.view(IDENT)
    x, y = screen(0.7, 0.3, 0)
    # a cross cut into the headstone's south face
    stroke(lv, x - 6.5, y - 16, x - 6.5, y - 6, 1.3, (80, 80, 90), outline=0)
    stroke(lv, x - 10, y - 12.5, x - 3, y - 9, 1.3, (80, 80, 90), outline=0)
    return cv


def tree_cell():
    cv = IsoCanvas()
    floor_tile(cv, noise_shader((40, 80, 35), 0.5, 6))
    blocks(cv, [(0.43, 0.57, 0.43, 0.57, 0.0, 20.0, plank_shader(WOOD))])
    lv = cv.view(IDENT)
    shadow(cv, ry=7, rx=17, strength=0.35)
    ball(lv, 32, 20, 18, 15, (50, 140, 55))
    ball(lv, 24, 15, 7, 6, (70, 165, 70), outline=0, gloss=False)
    ball(lv, 39, 23, 6, 5, (40, 120, 48), outline=0, gloss=False)
    ball(lv, 26, 13, 2.5, 2.2, (110, 200, 110), outline=0, gloss=False)
    return cv


def bars_cell(theme):
    cv = IsoCanvas()
    iron = flat_shader((125, 130, 148))
    boxes = [(0.0, 1.0, 0.0, 1.0, 0.0, 0.0, floor_of(theme, dark=True))]
    for k in range(5):
        v = 0.1 + k * 0.2
        boxes.append((0.46, 0.54, v - 0.03, v + 0.03, 0.0, WALL_H, iron))
    boxes.append((0.44, 0.56, 0.0, 1.0, WALL_H - 3, WALL_H, iron))
    boxes.append((0.44, 0.56, 0.0, 1.0, 0.0, 3.0, iron))
    blocks(cv, boxes)
    return cv


def drawbridge_cell(s):
    cv = IsoCanvas()
    along_v = s[0] == "v"
    if s in ("vodbridge", "hodbridge"):
        floor_tile(cv, plank_shader(WOOD, across=not along_v))
        flat = cv.view(FLAT)
        for x in (5, 27):
            if along_v:
                stroke(flat, 2, x, 30, x, 1.4, (95, 95, 108), outline=0.3)
            else:
                stroke(flat, x, 2, x, 30, 1.4, (95, 95, 108), outline=0.3)
        return cv
    floor_tile(cv, water_shader((30, 60, 130), (150, 190, 240), 2))
    wood = plank_shader(mul(WOOD, 0.9), across=not along_v, bands=(8.0, 26.0))
    if along_v:
        blocks(cv, [(0.4, 0.6, 0.0, 1.0, 0.0, WALL_H, wood)])
    else:
        blocks(cv, [(0.0, 1.0, 0.4, 0.6, 0.0, WALL_H, wood)])
    return cv


def cloud_cell(s):
    base = {"air": (110, 160, 230), "cloud": (110, 115, 130),
            "poisoncloud": (90, 140, 60)}[s]
    cv = IsoCanvas()
    floor_tile(cv, noise_shader(base, 0.2, 4))
    lv = cv.view(IDENT)
    for x, y, r in ((20, 36, 11), (40, 34, 12), (31, 26, 12), (44, 44, 9), (22, 46, 8)):
        ball(lv, x, y, r, r * 0.7, mix(base, WHITE, 0.45), outline=0, alpha=0.8)
    return cv


def ice_cell():
    cv = IsoCanvas()
    floor_tile(cv, noise_shader((170, 210, 230), 0.15, 4, grain=10))
    flat = cv.view(FLAT)
    for (x0, y0, x1, y1) in ((3, 8, 14, 3), (12, 26, 28, 15), (20, 6, 29, 2)):
        stroke(flat, x0, y0, x1, y1, 1.0, (245, 250, 255), outline=0)
    return cv


def pit_cell(s, theme):
    cv = IsoCanvas()
    deep = "pit" not in s
    inner = flat_shader((8, 6, 10) if deep else (60, 48, 36))
    depth = 30 if deep else 14
    blocks(cv, hole(depth, inner, floor_of(theme), 0.14, 0.86, 0.14, 0.86))
    lv = cv.view(IDENT)
    if "spiked" in s:
        # at the back of the pit, where their points clear the near rim
        for u, v in ((0.22, 0.22), (0.4, 0.2), (0.2, 0.4), (0.32, 0.32), (0.55, 0.2),
                     (0.2, 0.55)):
            x, y = screen(u, v, -depth)
            poly(lv, [(x - 1.8, y), (x, y - 12), (x + 1.8, y)], SILVER, outline=0.4)
    if "trap_door" in s:
        # the hatch hangs open into the hole from its back edge
        x0, y0 = screen(0.14, 0.14)
        x1, y1 = screen(0.86, 0.14)
        poly(lv, [(x0, y0), (x1, y1), (x1 - 3, y1 + 14), (x0 - 3, y0 + 14)], WOOD,
             outline=0.7)
    return cv


UPRIGHT_TRAPS = ("fire", "rock", "boulder", "statue", "gas", "rust")


def trap_cell(s, col, theme):
    if "pit" in s or s in ("hole", "trap_door"):
        return pit_cell(s, theme)
    if s == "trapped_door":
        cv = door_cell("hcdoor", theme)
        diamond_glow(cv, (255, 90, 40), 5.0, 0.8)
        return cv
    cv = ground(theme)
    if s == "trapped_chest":
        shadow(cv, rx=14, ry=5.5)
        il.chest(cv.view(upright(1.1, (16, 27))), (150, 95, 45))
        diamond_glow(cv, (255, 90, 40), 5.0, 0.8)
        return cv
    if any(w in s for w in UPRIGHT_TRAPS):
        shadow(cv, rx=12, ry=5)
        il.trap_icon(cv.view(upright(1.1, (16, 26))), s, col)
    else:
        il.trap_icon(cv.view(FLAT), s, col)
    return cv


def terrain(row):
    sym = row["symname"]
    theme = theme_of(row["name"].lower())
    col = PALETTE[int(row["color"]) % 16]
    s = sym[2:] if sym.startswith("S_") else sym
    if s == "stone":
        cv = IsoCanvas()
        floor_tile(cv, noise_shader((26, 24, 30), 0.5, 3))
        return cv
    if s in WALL_ARMS:
        return wall_cell(WALL_ARMS[s], brick_shader(wall_colour(theme)))
    if s == "lavawall":
        return wall_cell("NSWE", lava_shader())
    if s in ("room", "darkroom", "engroom"):
        cv = IsoCanvas()
        floor_tile(cv, floor_of(theme, dark=s == "darkroom"))
        if s == "engroom":
            flat = cv.view(FLAT)
            for y in (12, 16, 20):
                stroke(flat, 9, y, 23, y, 0.9, (40, 36, 44), outline=0)
        return cv
    if s in ("corr", "litcorr", "engrcorr"):
        cv = IsoCanvas()
        floor_tile(cv, noise_shader((70, 66, 62) if s == "litcorr" else (50, 48, 48),
                                    0.6, 17))
        if s == "engrcorr":
            flat = cv.view(FLAT)
            for y in (12, 16, 20):
                stroke(flat, 9, y, 23, y, 0.9, (25, 22, 26), outline=0)
        return cv
    if s == "ndoor":
        return broken_door_cell(theme)
    if s in ("vodoor", "hodoor", "vcdoor", "hcdoor"):
        return door_cell(s, theme)
    if s in ("vodbridge", "hodbridge", "vcdbridge", "hcdbridge"):
        return drawbridge_cell(s)
    if s in ("upstair", "dnstair", "brupstair", "brdnstair"):
        return stairs_cell("up" in s, theme)
    if s in ("upladder", "dnladder", "brupladder", "brdnladder"):
        return stairs_cell("up" in s, theme, ladder_kind=True)
    if s == "altar":
        return altar_cell(col, theme)
    if s == "grave":
        return grave_cell()
    if s == "throne":
        return throne_cell(theme)
    if s == "sink":
        return sink_cell(theme)
    if s == "fountain":
        return fountain_cell(theme)
    if s in ("pool", "water"):
        cv = IsoCanvas()
        floor_tile(cv, water_shader((30, 70, 170) if s == "pool" else (24, 50, 140),
                                    (170, 210, 255)))
        return cv
    if s == "lava":
        cv = IsoCanvas()
        floor_tile(cv, lava_shader())
        return cv
    if s == "ice":
        return ice_cell()
    if s == "tree":
        return tree_cell()
    if s == "bars":
        return bars_cell(theme)
    if s in ("air", "cloud", "poisoncloud"):
        return cloud_cell(s)
    if s.endswith("_trap") or s in ("web", "hole", "trap_door", "magic_portal",
                                    "vibrating_square", "level_teleporter",
                                    "teleportation_trap", "pit", "spiked_pit",
                                    "land_mine", "squeaky_board", "trapped_door",
                                    "trapped_chest"):
        return trap_cell(s, col, theme)
    cv = IsoCanvas()
    if s in BEAM_DIRS:
        beam(cv, BEAM_DIRS[s], col)
    else:
        il.effect(cv.view(upright(1.0, (16, 16), (ANCHOR[0], ANCHOR[1] - 16))), s, col)
    return cv


# --- effects ------------------------------------------------------------------

# A beam's direction on screen for each map direction.
BEAM_DIRS = {"vbeam": (-FOOT_W / 2.0, FOOT_H / 2.0), "hbeam": (FOOT_W / 2.0, FOOT_H / 2.0),
             "lslant": (0.0, 1.0), "rslant": (1.0, 0.0)}
BEAM_Y = ANCHOR[1] - 16   # beams fly at a figure's chest height


def beam(cv, d, col):
    dx, dy = d
    ln = math.hypot(dx, dy)
    nx, ny = -dy / ln, dx / ln
    c = visible(col)

    def fn(x, y):
        dist = abs((x - ANCHOR[0]) * nx + (y - BEAM_Y) * ny)
        if dist > 7:
            return None
        a = math.exp(-dist * dist / 6.0)
        return mix(c, WHITE, max(0.0, 1.0 - dist / 1.8)) + (a,)

    cv.view(IDENT).paint(fn, ss=2)


POS = il.POS


def pos_offset(symname):
    """Screen offset of an explosion or engulf part from the middle square."""
    px, py = POS.get(symname.rsplit("_", 1)[-1], (0, 0))
    return (px - py) * FOOT_W / 2.0, (px + py) * FOOT_H / 2.0


def explosion(row):
    ox, oy = pos_offset(row["symname"])
    col = visible(PALETTE[int(row["color"]) % 16])
    cx, cy = ANCHOR[0] - ox, BEAM_Y - oy
    cv = IsoCanvas()

    def fn(x, y):
        d = math.hypot((x - cx) / 80.0, (y - cy) / 56.0)
        if d >= 1.0:
            return None
        n = hash2(int(x - cx) // 2, int(y - cy) // 2, 31) - 0.5
        t = max(0.0, min(1.0, d + 0.18 * n))
        c = mix(mix(WHITE, col, min(1.0, t * 2.2)), mul(col, 0.4), max(0.0, t * 1.6 - 0.6))
        return c + (min(1.0, (1.0 - t) * 1.8),)

    cv.view(IDENT).paint(fn, ss=1)
    return cv


def swallow(row):
    """A block of the engulfer's insides, ribbed round the hero's square."""
    ox, oy = pos_offset(row["symname"])
    col = visible(PALETTE[int(row["color"]) % 16])
    px, py = POS.get(row["symname"].rsplit("_", 1)[-1], (0, 0))
    cv = IsoCanvas()

    def sh(face, u, v, h):
        wu, wv = u + px - 0.5, v + py - 0.5
        d = math.hypot(wu, wv) * 32 + h * 0.4
        rib = 0.5 + 0.5 * math.sin(d * 0.55)
        f = 0.45 + 0.5 * rib + 0.1 * (hash2(int(u * 30), int(v * 30 + h), 23) - 0.5)
        return mul(col, f)

    blocks(cv, [(0.0, 1.0, 0.0, 1.0, 0.0, WALL_H, sh)])
    return cv


def warning(row):
    cv = IsoCanvas()
    col = visible(PALETTE[int(row["color"]) % 16])
    level = int(row["symname"][-1]) if row["symname"][-1:].isdigit() else 0
    lv = cv.view(upright(1.0, (16, 27)))
    diamond_glow(cv, col, 5.0, 0.6)
    glow(lv, 16, 14, 9 + level, col, 0.9, core=0.3)
    ball(lv, 16, 14, 4 + level * 0.6, 4 + level * 0.6, mul(col, 0.9))
    for k in range(level + 1):
        x = 16 + (k - level / 2.0) * 4.2
        ball(lv, x, 27, 1.5, 1.5, mix(col, WHITE, 0.3), outline=0.5, gloss=False)
    return cv


def invisible():
    cv = IsoCanvas()
    shadow(cv, strength=0.3)
    lv = cv.view(upright(1.3, (16, 27)))

    def fn(x, y):
        d = math.hypot(x - 16, y - 16)
        if abs(d - 11) > 1.0:
            return None
        a = math.atan2(y - 16, x - 16)
        if math.sin(a * 8) < 0:
            return None
        return (200, 205, 230, 0.8)

    lv.paint(fn, (4, 4, 28, 28))
    glow(lv, 16, 16, 10, (160, 170, 210), 0.35)
    for x in (12.5, 19.5):
        ball(lv, x, 15, 1.6, 2.2, (230, 235, 255), outline=0.5, gloss=False, alpha=0.85)
    return cv


# --- creatures and objects ------------------------------------------------------

def creature_on(cv, letter, color, name, xf):
    il.creature(cv.view(xf), letter, visible(PALETTE[color % 16]), name.lower())


OBJ_ITEM = upright(1.0, (16, 27), (ANCHOR[0], ANCHOR[1] + 2))
OBJ_BIG = upright(1.6, (16, 28), (ANCHOR[0], ANCHOR[1] + 2))


class Painter:
    def __init__(self, rows):
        self.monsters = {}
        for r in rows:
            if int(r["category"]) == MONSTER:
                self.monsters.setdefault(r["name"], (il.monster_letter(r), int(r["color"])))
        self.cache = {}
        self.sprites = {}

    def cell(self, row):
        cat = int(row["category"])
        name = row["name"]
        pile = "(pile)" in name
        color = int(row["color"])
        if cat in (MONSTER, PET, DETECTED, RIDDEN):
            base = il.dead_name(name, {PET: "tame ", DETECTED: "detected ",
                                       RIDDEN: "ridden "}.get(cat, ""), "")
            letter = il.monster_letter(row)
            return self._cached(("mon", cat, letter, color, base),
                                lambda: self._monster(letter, color, base, cat))
        if cat == BODY:
            base = il.dead_name(name, "", " corpse")
            letter, _ = self.monsters.get(base, ("?", color))
            return self._cached(("body", letter, color, base, pile),
                                lambda: self._body(letter, color, base, pile))
        if cat == STATUE:
            base = il.dead_name(name, "statue of ", "")
            letter, mcol = self.monsters.get(base, ("?", 7))
            return self._cached(("statue", letter, base, pile),
                                lambda: self._statue(letter, mcol, base, pile))
        if cat == OBJECT:
            ch = chr(int(row["ttychar"]) & 0xFF)
            return self._cached(("obj", ch, color, il.dead_name(name, "", ""), pile),
                                lambda: self._object(ch, color, name, pile))
        if cat == CMAP:
            return self._cached(("cmap", row["symname"], color,
                                 theme_of(name.lower())), lambda: terrain(row))
        if cat == ZAP:
            s = row["symname"][2:]
            return self._cached(("zap", s, color), lambda: self._zap(s, color))
        if cat == EXPLODE:
            return self._cached(("expl", row["symname"], color), lambda: explosion(row))
        if cat == SWALLOW:
            return self._cached(("swal", row["symname"], color), lambda: swallow(row))
        if cat == WARNING:
            return self._cached(("warn", row["symname"], color), lambda: warning(row))
        if cat == INVISIBLE:
            return self._cached(("invis",), invisible)
        # unexplored and nothing: left transparent, the renderer's background
        return self._cached(("blank",), IsoCanvas)

    def _cached(self, key, make):
        if key not in self.cache:
            self.cache[key] = make().to_bytes()
        return self.cache[key]

    def sprite(self, letter, color, name):
        key = (letter, color, name)
        if key not in self.sprites:
            cv = IsoCanvas()
            creature_on(cv, letter, color, name, STAND)
            self.sprites[key] = cv
        return self.sprites[key]

    def _monster(self, letter, color, base, cat):
        cv = ground()
        if cat == DETECTED:
            diamond_glow(cv, (80, 230, 255), 5.0)
        shadow(cv)
        cv.layer(self.sprite(letter, color, base))
        lv = cv.view(STAND)
        if cat == RIDDEN:
            il.saddle(lv)
        if cat == PET:
            il.heart(lv)
        return cv

    def _body(self, letter, color, base, pile):
        """The figure laid on its back on the floor, in a pool of blood."""
        cv = ground()
        flat = cv.view(FLAT)
        ball(flat, 17, 17, 11, 8, (120, 15, 20), outline=0, gloss=False, alpha=0.8)
        body = IsoCanvas()
        creature_on(body, letter, color, base, scaled_about(FLAT, 0.85))
        cv.layer(body.mapped(lambda c: mix(mul(c, 0.7), (110, 90, 80), 0.35)))
        if pile:
            il.pile_marker(cv.view(OBJ_ITEM))
        return cv

    def _statue(self, letter, mcol, base, pile):
        cv = ground()
        plinth = 5.0
        blocks(cv, [(0.24, 0.76, 0.24, 0.76, 0.0, plinth,
                     brick_shader((140, 140, 150), course=40, length=40))])
        stone = (170, 170, 178)
        fig = self.sprite(letter, mcol, base).mapped(
            lambda c: mul(stone, 0.35 + 0.8 * lum(c) / 255.0))
        cv.layer(fig, 0, -int(plinth))
        if pile:
            il.pile_marker(cv.view(OBJ_ITEM))
        return cv

    def _object(self, ch, color, name, pile):
        col = PALETTE[color % 16]
        n = name.lower()
        cv = ground()
        glow(cv.view(FLAT), 16, 16, 15, il.OBJ_GLOW.get(ch, (100, 100, 120)), 0.4)
        big = ch in ("`", "0")
        shadow(cv, rx=16 if big else 10, ry=6 if big else 4, cy=ANCHOR[1] + 1)
        il.object_icon(cv.view(OBJ_BIG if big else OBJ_ITEM), ch, col, n)
        if pile:
            il.pile_marker(cv.view(OBJ_ITEM))
        return cv

    def _zap(self, s, color):
        cv = IsoCanvas()
        beam(cv, BEAM_DIRS.get(s, BEAM_DIRS["hbeam"]), PALETTE[color % 16])
        return cv


# --- atlas --------------------------------------------------------------------

def atlas_size(count):
    rows = (count + COLUMNS - 1) // COLUMNS
    return COLUMNS * CELL, max(1, rows) * CELL


def cell_origin(index):
    return (index % COLUMNS) * CELL, (index // COLUMNS) * CELL


def build(rows):
    """(atlas, cells): each distinct tile is packed once, in order of first
    use, and cells[glyph] names the one that glyph shows; most glyphs share
    (a pet with its monster, objects of one class and colour ...)."""
    painter = Painter(rows)
    tiles, index, cells = [], {}, [0] * len(rows)
    for r in rows:
        data = painter.cell(r)
        if data not in index:
            index[data] = len(tiles)
            tiles.append(data)
        cells[int(r["glyph"])] = index[data]
    w, h = atlas_size(len(tiles))
    img = Image(w, h)
    stride = CELL * 4
    for i, data in enumerate(tiles):
        x, y = cell_origin(i)
        for ty in range(CELL):
            o = ((y + ty) * w + x) * 4
            img.data[o:o + stride] = data[ty * stride:(ty + 1) * stride]
    return img, cells


def write_map(path, rows, cells):
    """The glyph map: tile_atlas.gd's fields plus where the diamond sits."""
    data = {
        "tileset": "isometric",
        "tile_size": CELL,
        "columns": COLUMNS,
        "count": len(rows),
        "projection": "isometric",
        "cell_size": [CELL, CELL],
        "footprint": {"size": [FOOT_W, FOOT_H], "origin": [0, CELL - FOOT_H]},
        "anchor": list(ANCHOR),
        "step_x": [FOOT_W // 2, FOOT_H // 2],
        "step_y": [-(FOOT_W // 2), FOOT_H // 2],
        "wall_height": WALL_H,
        "draw_order": "x+y",
        "floor_in_sprites": True,
        "cells": cells,
        "names": [r["name"] for r in rows],
    }
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(data, fh, separators=(",", ":"))


def main(argv):
    if len(argv) != 3:
        print(__doc__)
        return 2
    rows = read_glyphs(argv[1])
    os.makedirs(argv[2], exist_ok=True)
    img, cells = build(rows)
    write_png(os.path.join(argv[2], "tiles_isometric.png"), img)
    write_map(os.path.join(argv[2], "glyph_map_isometric.json"), rows, cells)
    print("wrote %d glyphs as %d isometric tiles (%dx%d) to %s"
          % (len(rows), max(cells) + 1, img.width, img.height, argv[2]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
