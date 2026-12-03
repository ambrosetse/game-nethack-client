#!/usr/bin/env python3
"""Generate the gothic isometric NetHack-Godot tileset.

    make_gothic_tileset.py GLYPHS.tsv OUT_DIR [--jobs N]

Same input and glyph map format as make_isometric_tileset.py, at twice its
size, written as

    OUT_DIR/tiles_gothic.png
    OUT_DIR/glyph_map_gothic.json

Every cell is CELL x CELL pixels and holds one map square seen from the
south-east and above in the same 2:1 isometric projection: the floor diamond
is FOOT_W x FOOT_H with its back corner at (CELL / 2, CELL - FOOT_H) and its
centre at ANCHOR, and the glyph map records those numbers, so the isometric
renderer draws this set exactly as it draws the other one.

The look is a dark, torch-lit dungeon in a muted earthy palette: weathered
flagstones with cracks and grime in their joints, heavy rough-hewn walls with
mortar, moss and grime, iron-banded doors, torches on the back corners of
rooms whose light falls on the walls and floor near them, cold blue shadow on
the faces turned away from it and ambient occlusion where walls meet the
floor.  Floors of lit squares are warm and of remembered dark ones cold, so
the light the hero sees by reads as a warm pool in the dark.  Creatures, the
hero and items are the illustrated set's figures (make_illustrated_tileset.py)
redrawn large through an affine transform, then graded to the palette, given
softer edges, a warm and a cold rim light and a cast shadow on the floor.

Every pixel is computed here from shapes, gradients and hash-based noise: no
image is read, so the result is original work (CC0, see assets/LICENSES.md),
and the same GLYPHS.tsv always gives the same bytes, however many worker
processes (--jobs, default the CPU count up to 8) share the painting.
"""

import json
import math
import os
import sys
from multiprocessing import get_context

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_illustrated_tileset as il  # noqa: E402
import make_isometric_tileset as mi  # noqa: E402
from make_illustrated_tileset import (  # noqa: E402
    WHITE, clamp, hash2, lum, mix, mul, poly, ring, rrect, stroke, theme_of, visible,
)
from make_tileset import (  # noqa: E402
    BODY, CMAP, COLUMNS, DETECTED, EXPLODE, INVISIBLE, MONSTER, OBJECT, PALETTE, PET,
    RIDDEN, STATUE, SWALLOW, UNEXPLORED, WARNING, ZAP, read_glyphs,
)
from pngio import Image, write_png  # noqa: E402

CELL = 128
FOOT_W, FOOT_H = 128, 64
TOP = (CELL // 2, CELL - FOOT_H)            # the diamond's back corner
ANCHOR = (CELL // 2, CELL - FOOT_H // 2)     # the diamond's centre
WALL_H = 64
FIG_SCALE = 3.3                              # figure size against the 32px set
ITEM_SCALE = 2.7
UNIT = math.hypot(FOOT_W / 2, FOOT_H / 2)    # on-screen length of one map step
SS = 2                                       # supersampling per axis

IDENT = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
STAND = (FIG_SCALE, 0.0, 0.0, FIG_SCALE,
         ANCHOR[0] - il.FEET[0] * FIG_SCALE, ANCHOR[1] - il.FEET[1] * FIG_SCALE)
# A 32px flat drawing laid on the diamond: (0, 0) at the back corner, (32, 32)
# at the front one.
FLAT = (FOOT_W / 64.0, -FOOT_W / 64.0, FOOT_H / 64.0, FOOT_H / 64.0,
        float(TOP[0]), float(TOP[1]))

# Illustrated outlines are softened to a translucent dark umber.
INK = (22, 15, 12)
INK_ALPHA = 0.84

# --- palette ------------------------------------------------------------------

UMBER = (92, 70, 50)
SLATE = (70, 72, 80)
RUST = (128, 62, 34)
BONE = (204, 194, 168)
BLOOD = (118, 18, 20)
MOSS = (64, 78, 44)
IRON = (56, 54, 58)
OAK = (110, 72, 42)
MORTAR = (34, 30, 30)
FLAME = (255, 168, 84)
COLD = (110, 140, 215)

FLOOR_BASE = {"": (94, 90, 88), "mines": (100, 84, 66), "gehennom": (94, 62, 54),
              "knox": (100, 96, 82), "sokoban": (80, 86, 98)}
WALL_BASE = {"": (100, 94, 88), "mines": (104, 86, 66), "gehennom": (96, 56, 46),
             "knox": (108, 102, 86), "sokoban": (78, 88, 106)}
# Where the renderer draws no square: the cold blue-black the light is set
# against (the glyph map's "background").
BACKGROUND = (12, 13, 19)
# Floor albedo tints: a square the hero sees lit, and a dark one.
WARM = (1.14, 1.0, 0.86)
DARK = (0.46, 0.51, 0.68)

# --- small maths ----------------------------------------------------------------


def smooth(e0, e1, x):
    t = (x - e0) / (e1 - e0)
    t = 0.0 if t < 0 else (1.0 if t > 1 else t)
    return t * t * (3 - 2 * t)


def tint(c, t):
    return (c[0] * t[0], c[1] * t[1], c[2] * t[2])


def vnoise(x, y, seed, px=0, py=0):
    """Smooth value noise in [0, 1); periodic in x (y) with period px (py)."""
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    x0, x1, y0, y1 = ix, ix + 1, iy, iy + 1
    if px:
        x0, x1 = x0 % px, x1 % px
    if py:
        y0, y1 = y0 % py, y1 % py
    a = hash2(x0, y0, seed)
    b = hash2(x1, y0, seed)
    c = hash2(x0, y1, seed)
    d = hash2(x1, y1, seed)
    top = a + (b - a) * sx
    return top + (c + (d - c) * sx - top) * sy


def fbm(x, y, seed, px=0, py=0, octaves=3):
    """Fractal value noise in about [0, 1); px/py are the base periods."""
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        total += amp * vnoise(x, y, seed + o * 17, px, py)
        norm += amp
        x, y, px, py, amp = x * 2, y * 2, px * 2, py * 2, amp * 0.5
    return total / norm


def cells2(x, y, n, seed, jitter=0.75):
    """Periodic Voronoi over [0, 1)^2 with n x n jittered sites: (distance to
    the nearest site, to the second nearest, the nearest site's id), the
    distances in units of one site spacing."""
    return cells_at(x, y, n, seed, jitter)[:3]


def cells_at(x, y, n, seed, jitter=0.75):
    """cells2, plus where the point lies from its nearest site (dx, dy)."""
    fx, fy = x * n, y * n
    ix, iy = math.floor(fx), math.floor(fy)
    b1 = b2 = 9.0
    best = 0
    ox = oy = 0.0
    lo = (1.0 - jitter) / 2
    for dy in (-1, 0, 1):
        cy = iy + dy
        wy = cy % n
        for dx in (-1, 0, 1):
            cx = ix + dx
            wx = cx % n
            sx = cx + lo + jitter * hash2(wx, wy, seed)
            sy = cy + lo + jitter * hash2(wx, wy, seed + 1)
            d = (sx - fx) ** 2 + (sy - fy) ** 2
            if d < b1:
                b1, b2, best = d, b1, wy * n + wx
                ox, oy = fx - sx, fy - sy
            elif d < b2:
                b2 = d
    return math.sqrt(b1), math.sqrt(b2), best, ox, oy


# --- canvas -----------------------------------------------------------------

def _tagged(fn):
    """An illustrated primitive that first tells a recording canvas the base
    colour it paints, so a figure's materials can be told apart later."""
    pos = fn.__code__.co_varnames[:fn.__code__.co_argcount].index("color")

    def wrapper(cv, *args, **kw):
        st = getattr(cv, "state", None)
        if st is not None:
            col = kw.get("color", args[pos - 1] if len(args) >= pos else None)
            st["tag"] = tuple(col[:3]) if col is not None else None
        return fn(cv, *args, **kw)

    wrapper.__wrapped__ = fn
    return wrapper


for _name in ("ball", "rrect", "poly", "stroke", "ring", "dome", "hood"):
    _fn = getattr(il, _name)
    if not hasattr(_fn, "__wrapped__"):
        setattr(il, _name, _tagged(_fn))

EYE_WHITE = (198, 188, 166)


def _eyes(cv, x0, x1, y, r=1.3, iris=(20, 10, 10)):
    """On this set's canvas: eyes set in shadowed sockets, smaller and darker
    than the illustrated set's, with a glint."""
    if getattr(cv, "state", None) is None:
        return _eyes.__wrapped__(cv, x0, x1, y, r, iris)
    for x in (x0, x1):
        il.ball(cv, x, y - 0.1, r * 1.05, r * 0.9, (40, 26, 22), outline=0, gloss=False,
                alpha=0.45)
        il.ball(cv, x, y, r * 0.66, r * 0.5, EYE_WHITE, outline=0.4, gloss=False)
        il.ball(cv, x + 0.15, y + 0.05, r * 0.38, r * 0.4, iris, outline=0, gloss=False)
        il.ball(cv, x - 0.12, y - 0.14, r * 0.12, r * 0.12, (255, 250, 235), outline=0,
                gloss=False)


if not hasattr(il.eyes, "__wrapped__"):
    _eyes.__wrapped__ = il.eyes
    il.eyes = _eyes



class GCanvas:
    """A CELL x CELL straight-alpha RGBA buffer drawn through an affine
    transform (as make_isometric_tileset.IsoCanvas, at this set's size), so the
    illustrated set's primitives paint at any size, standing or laid flat.
    Their dark outlines come out as a translucent umber."""

    def __init__(self, xf=IDENT, px=None, meta=None, state=None, record=False):
        self.px = px if px is not None else [[0.0, 0.0, 0.0, 0.0] for _ in range(CELL * CELL)]
        self.xf = xf
        a, b, c, d, tx, ty = xf
        det = a * d - b * c
        self.inv = (d / det, -b / det, -c / det, a / det, tx, ty)
        # With record: meta[i] is (primitive number, its base colour, outline)
        # for the primitive that covers pixel i most, for finish_figure's
        # materials.  state carries the colour being painted and the count.
        self.meta = meta if meta is not None or not record else [None] * (CELL * CELL)
        self.state = state if state is not None else {"tag": None, "n": 0, "ss": SS}

    def view(self, xf):
        return GCanvas(xf=xf, px=self.px, meta=self.meta, state=self.state)

    def blank(self):
        return GCanvas(xf=self.xf)

    def copy(self):
        return GCanvas(xf=self.xf, px=[p[:] for p in self.px])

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

    def paint(self, fn, box=None, ss=SS):
        x0, y0, x1, y1 = self.device_box(box)
        ss = min(ss, self.state["ss"])
        ia, ib, ic, id_, tx, ty = self.inv
        offs = [(k + 0.5) / ss for k in range(ss)]
        n = float(ss * ss)
        ink = il.OUTLINE
        meta = self.meta
        self.state["n"] += 1
        prim, tag = self.state["n"], self.state["tag"]
        for py in range(y0, y1):
            for px in range(x0, x1):
                r = g = b = a = 0.0
                inks = 0
                for oy in offs:
                    ey = py + oy - ty
                    for ox in offs:
                        ex = px + ox - tx
                        c = fn(ia * ex + ib * ey, ic * ex + id_ * ey)
                        if c is None:
                            continue
                        ca = c[3] if len(c) > 3 else 1.0
                        if c[0] == ink[0] and c[1] == ink[1] and c[2] == ink[2]:
                            c, ca = INK, ca * INK_ALPHA
                            inks += 1
                        r += c[0] * ca
                        g += c[1] * ca
                        b += c[2] * ca
                        a += ca
                if a > 0:
                    i = py * CELL + px
                    self.over(i, r / a, g / a, b / a, a / n)
                    if meta is not None and a / n >= 0.5:
                        meta[i] = (prim, tag, inks * 2 > n)

    def layer(self, other, dx=0, dy=0, alpha=1.0):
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
                        self.over(y * CELL + x, s[0], s[1], s[2], s[3] * alpha)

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


def upright(k=1.0, foot=(16.0, 28.0), at=ANCHOR):
    """A 32px drawing scaled by k with its point `foot` on `at`."""
    return (k, 0.0, 0.0, k, at[0] - foot[0] * k, at[1] - foot[1] * k)


def scaled_about(xf, k, cx=16.0, cy=16.0):
    a, b, c, d, tx, ty = xf
    ox, oy = cx * (1 - k), cy * (1 - k)
    return (a * k, b * k, c * k, d * k, a * ox + b * oy + tx, c * ox + d * oy + ty)


def from_iso(iso_cv):
    """A make_isometric_tileset cell (half this size) enlarged, bilinear."""
    src = iso_cv.px
    s = mi.CELL
    out = GCanvas()
    k = s / float(CELL)
    for y in range(CELL):
        fy = (y + 0.5) * k - 0.5
        y0 = max(0, min(s - 1, int(math.floor(fy))))
        y1 = min(s - 1, y0 + 1)
        wy = max(0.0, min(1.0, fy - y0))
        for x in range(CELL):
            fx = (x + 0.5) * k - 0.5
            x0 = max(0, min(s - 1, int(math.floor(fx))))
            x1 = min(s - 1, x0 + 1)
            wx = max(0.0, min(1.0, fx - x0))
            r = g = b = a = 0.0
            for (xx, yy, w) in ((x0, y0, (1 - wx) * (1 - wy)), (x1, y0, wx * (1 - wy)),
                                (x0, y1, (1 - wx) * wy), (x1, y1, wx * wy)):
                p = src[yy * s + xx]
                pa = p[3] * w
                r += p[0] * pa
                g += p[1] * pa
                b += p[2] * pa
                a += pa
            if a > 0:
                out.px[y * CELL + x] = [r / a, g / a, b / a, a]
    return out


# --- lighting -------------------------------------------------------------------
#
# A shader returns the albedo of a point on a face; lit() turns it into the
# colour seen: a cold ambient that differs by face (the south faces catch the
# warm light of the dungeon's torches, the east faces are in blue shadow, the
# tops between) plus point lights at (x, y, z) pixels in the square (x along
# map x, y along map y, z up).

FACE_N = {"top": (0.0, 0.0, 1.0), "south": (0.0, 1.0, 0.0), "east": (1.0, 0.0, 0.0)}
AMBIENT = {"top": (0.84, 0.83, 0.88), "south": (0.96, 0.82, 0.68),
           "east": (0.40, 0.46, 0.64)}


def light(x, y, z, colour=FLAME, radius=40.0, strength=2.6):
    return (x, y, z, (colour[0] / 255.0, colour[1] / 255.0, colour[2] / 255.0),
            radius, strength)


def at_uvh(u, v, h, **kw):
    return light(u * UNIT, v * UNIT, h, **kw)


def lit(c, face, u, v, h, lights, ambient=AMBIENT):
    lr, lg, lb = ambient[face]
    if lights:
        nx, ny, nz = FACE_N[face]
        x, y = u * UNIT, v * UNIT
        for lx, ly, lz, col, r, k in lights:
            dx, dy, dz = lx - x, ly - y, lz - h
            d2 = dx * dx + dy * dy + dz * dz
            d = math.sqrt(d2) + 1e-6
            ndl = (nx * dx + ny * dy + nz * dz) / d
            if ndl <= 0:
                continue
            f = k * (0.25 + 0.75 * ndl) / (1.0 + d2 / (r * r))
            lr += col[0] * f
            lg += col[1] * f
            lb += col[2] * f
    return (_tone(c[0] * lr), _tone(c[1] * lg), _tone(c[2] * lb))


def _tone(v):
    """Roll bright values off instead of clipping them flat."""
    if v <= 190.0:
        return v
    return 190.0 + 65.0 * (1.0 - math.exp(-(v - 190.0) / 65.0))


# --- blocks -----------------------------------------------------------------
#
# As in make_isometric_tileset.py: a block is a box in map-square space, u and
# v from 0 to 1, h in pixels up from the floor, and each pixel's ray finds the
# face it meets first.  Here a shader may return None for a hole in a face
# (an arch, an open doorway), and the ray goes on to what lies behind it.


# A shader's answer for a face that is there but not drawn: the ray stops.
CLEAR = (0.0, 0.0, 0.0, 0.0)


def screen(u, v, h=0.0):
    return (TOP[0] + (u - v) * FOOT_W / 2.0, TOP[1] + (u + v) * FOOT_H / 2.0 - h)


def blocks(cv, boxes, lights=(), ambient=AMBIENT, ss=SS):
    """Paint boxes (u0, u1, v0, v1, h0, h1, shader); shader(face, u, v, h)
    returns rgb, rgba or None before lighting.  A pixel whose subsamples all
    see the same faces is shaded once at its centre: only edges, and shaders
    marked `cutout` (whose own None draws an edge), are supersampled."""
    hw, hh = FOOT_W / 2.0, FOOT_H / 2.0
    lo_y = min(screen(b[0], b[2], b[5])[1] for b in boxes)
    hi_y = max(screen(b[1], b[3], b[4])[1] for b in boxes)
    lo_x = min(screen(b[0], b[3])[0] for b in boxes)
    hi_x = max(screen(b[1], b[2])[0] for b in boxes)
    cut = [getattr(b[6], "cutout", False) for b in boxes]

    def hits_at(x, y):
        d = (x - TOP[0]) / hw
        yp = (y - TOP[1]) / hh
        hits = []
        for n, box in enumerate(boxes):
            u0, u1, v0, v1, h0, h1, _ = box
            su1 = 2 * u1 - d
            sv1 = 2 * v1 + d
            sh1 = yp + h1 / hh
            hi = su1 if su1 < sv1 else sv1
            if sh1 < hi:
                hi = sh1
            if hi < 2 * u0 - d or hi < 2 * v0 + d or hi < yp + h0 / hh:
                continue
            face = "top" if hi == sh1 else ("east" if hi == su1 else "south")
            hits.append((-hi, n, face))
        hits.sort()
        return d, yp, hits

    def shade(d, yp, hits):
        for nhi, n, face in hits:
            u, v = (-nhi + d) / 2.0, (-nhi - d) / 2.0
            h = (-nhi - yp) * hh
            c = boxes[n][6](face, u, v, h)
            if c is None:
                continue
            return lit(c, face, u, v, h, lights, ambient) + tuple(c[3:])
        return None

    x0 = max(0, int(math.floor(lo_x - 1)))
    y0 = max(0, int(math.floor(lo_y - 1)))
    x1 = min(CELL, int(math.ceil(hi_x + 1)))
    y1 = min(CELL, int(math.ceil(hi_y + 1)))
    ss = min(ss, SS)
    offs = [(k + 0.5) / ss for k in range(ss)]
    nsub = float(ss * ss)
    for py in range(y0, y1):
        for px in range(x0, x1):
            subs = [hits_at(px + ox, py + oy) for oy in offs for ox in offs]
            sig = [(n, f) for _, n, f in subs[0][2]]
            same = bool(sig) and not any(cut[n] for n, _ in sig) and all(
                [(n, f) for _, n, f in s[2]] == sig for s in subs[1:])
            if same:
                c = shade(*hits_at(px + 0.5, py + 0.5))
                if c is not None:
                    cv.over(py * CELL + px, c[0], c[1], c[2], c[3] if len(c) > 3 else 1.0)
                continue
            r = g = b = a = 0.0
            for s in subs:
                c = shade(*s)
                if c is None:
                    continue
                ca = c[3] if len(c) > 3 else 1.0
                r += c[0] * ca
                g += c[1] * ca
                b += c[2] * ca
                a += ca
            if a > 0:
                cv.over(py * CELL + px, r / a, g / a, b / a, a / nsub)


def face_coord(face, u, v, h):
    """(along, up) in pixels on a face."""
    if face == "east":
        return v * UNIT, h
    if face == "south":
        return u * UNIT, h
    return u * UNIT, v * UNIT


def depth_shader(inner, dark=40.0):
    def sh(face, u, v, h):
        c = inner(face, u, v, h)
        if c is None or h >= 0:
            return c
        f = max(0.08, 1.0 + h / dark)
        return mul(c[:3], f) + tuple(c[3:])
    return sh


def flat_shader(color):
    def sh(face, u, v, h):
        return color
    return sh


# --- stone ------------------------------------------------------------------

def flagstone_shader(base, seed=11, n=3, warm=None, ao=None, crack=0.3):
    """Irregular worn flagstones that tile seamlessly from square to square:
    each stone its own tone, rounded worn edges, grime in the joints, a few
    hairline cracks.  `ao(u, v)` darkens near walls."""
    hues = (mix(base, UMBER, 0.2), mix(base, SLATE, 0.45), base, mix(base, BONE, 0.1))

    def sh(face, u, v, h):
        u %= 1.0
        v %= 1.0
        d1, d2, sid, ou, ov = cells_at(u, v, n, seed)
        edge = (d2 - d1) * UNIT / n * 0.5            # pixels to the joint
        rough = 1.2 * (vnoise(u * 40, v * 40, seed + 5, 40, 40) - 0.5)
        e = edge + rough
        g = fbm(u * 6, v * 6, seed + 9, 6, 6)
        if e < 0.9:
            c = mix(mul(base, 0.5), MOSS, 0.3 * smooth(0.5, 0.8, g))
            c = mul(c, 0.85 + 0.3 * hash2(int(u * 60), int(v * 60), seed))
        else:
            c = hues[int(hash2(sid, 7, seed) * 4)]
            f = 0.86 + 0.2 * hash2(sid, 3, seed)
            # each slab worn to a low dome, its side toward the light brighter
            f *= 1.0 + 0.16 * max(-1.0, min(1.0, ov * 1.5 + ou * 0.5))
            f *= 0.82 + 0.28 * fbm(u * 10, v * 10, seed + 21, 10, 10)
            f *= 0.93 + 0.14 * hash2(int(u * 90), int(v * 90), seed + 2)
            f *= 0.8 + 0.2 * smooth(0.9, 5.0, e)        # worn, rounded edges
            c = mul(c, f)
            # grime settles in patches and along the joints
            grime = smooth(0.5, 0.85, g) * 0.45 + (1.0 - smooth(0.9, 3.5, e)) * 0.3
            c = mix(c, (50, 42, 36), grime)
            if hash2(sid, 11, seed) < crack and e > 3.0:
                # a hairline crack: one cell edge of a finer pattern, cut
                # short by a noise mask
                c1, c2, _ = cells2(u, v, n * 2, seed + 31, 1.0)
                if (c2 - c1) * UNIT / (n * 2) * 0.5 < 0.5 \
                        and vnoise(u * 18, v * 18, seed + 33, 18, 18) > 0.55:
                    c = mul(c, 0.5)
        if warm:
            c = tint(c, warm)
        if ao:
            c = mul(c, ao(u, v))
        return c
    return sh


def rubble_shader(base, seed=17, warm=None):
    """A corridor's rough ground: packed earth and small broken stones."""
    def sh(face, u, v, h):
        u %= 1.0
        v %= 1.0
        d1, d2, sid = cells2(u, v, 5, seed, 0.9)
        e = (d2 - d1) * UNIT / 5 * 0.5
        g = fbm(u * 8, v * 8, seed + 3, 8, 8)
        earth = mix(mul(base, 0.6), (58, 52, 46), 0.4)
        earth = mul(earth, 0.8 + 0.4 * g)
        c = earth
        if hash2(sid, 1, seed) < 0.7 and e > 1.0:
            stone = mul(mix(base, SLATE, hash2(sid, 2, seed)),
                        0.8 + 0.35 * hash2(sid, 3, seed))
            stone = mul(stone, 0.7 + 0.3 * smooth(1.0, 4.0, e) + 0.12 * (d1 < 0.25))
            c = mix(earth, stone, smooth(1.0, 2.0, e))
        c = mul(c, 0.92 + 0.16 * hash2(int(u * 90), int(v * 90), seed + 4))
        if warm:
            c = tint(c, warm)
        return c
    return sh


def courses(b):
    """(row, bottom, height) of the wall course holding height b."""
    heights = (14.0, 12.0, 13.0, 11.0, 14.0, 12.0)
    y = 0.0
    for k, ht in enumerate(heights * 3):
        if b < y + ht:
            return k, y, ht
        y += ht
    return 99, y, 12.0


def rough_stone_shader(base, seed=5, moss=0.5, top=None):
    """Heavy rough-hewn blocks on the sides, set in mortar, with moss and
    grime low down and ambient occlusion at the foot of the wall; a rough
    darker cap on top.  Patterns repeat every map step, so a run of wall
    squares joins without a seam."""
    cap = top or mix(mul(base, 0.5), SLATE, 0.35)

    def sh(face, u, v, h):
        a, b = face_coord(face, u, v, h)
        if face == "top":
            uu, vv = u % 1.0, v % 1.0
            d1, d2, sid = cells2(uu, vv, 4, seed + 40)
            e = (d2 - d1) * UNIT / 4 * 0.5
            c = mul(cap, 0.75 + 0.2 * hash2(sid, 1, seed)
                    + 0.35 * (fbm(uu * 12, vv * 12, seed, 12, 12) - 0.5))
            c = mul(c, 0.8 + 0.2 * smooth(0.0, 2.5, e))
            return c
        row, y0, ht = courses(b)
        per = 2 if row % 3 else 3
        ln = UNIT / per
        off = ln * hash2(row, 0, seed)
        a2 = (a + off) % UNIT
        col = int(a2 // ln)
        la = a2 - col * ln
        lb = b - y0
        wob = 1.6 * (vnoise(a * 0.35, b * 0.35, seed + 3, int(UNIT * 0.35) or 1) - 0.5)
        e = min(la, ln - la, lb, ht - lb) + wob
        g = fbm(a / 9.0, b / 9.0, seed + 7, int(UNIT / 9.0 + 0.5) or 1)
        if e < 1.2:
            c = mix(MORTAR, MOSS, smooth(0.35, 0.7, g) * 0.6)
        else:
            k = hash2(col, row, seed)
            c = mix(base, mix(UMBER, SLATE, hash2(col, row, seed + 1)), 0.25 + 0.2 * k)
            f = 0.78 + 0.28 * k
            f *= 0.8 + 0.34 * fbm(a / 5.0, b / 5.0, seed + 11, int(UNIT / 5.0 + 0.5) or 1)
            f *= 0.92 + 0.16 * hash2(int(a * 1.5), int(b * 1.5), seed + 13)
            f *= 0.7 + 0.3 * smooth(1.2, 5.0, e)              # chiselled edges
            f *= 0.9 + 0.2 * (lb / ht) - 0.08 * abs(la / ln - 0.4)   # hewn, bulging faces
            if ht - lb < 3.0 and e > 1.2:                     # light catches the top lip
                f *= 1.12
            if lb < 2.5 and e > 1.2:
                f *= 0.82
            c = mul(c, f)
            # moss creeps up from the floor, in patches
            m = g * 1.25 - b / WALL_H * 0.9
            c = mix(c, mul(MOSS, 0.8 + 0.4 * k), moss * smooth(0.35, 0.75, m))
            # pitting, and damp stains running down
            c = mul(c, 0.9 + 0.2 * vnoise(a / 1.6, b / 1.6, seed + 23, int(UNIT / 1.6 + 0.5) or 1))
            s = vnoise(a / 6.0, b / 30.0, seed + 19, int(UNIT / 6.0 + 0.5) or 1)
            c = mul(c, 1.0 - 0.18 * smooth(0.65, 0.95, s))
        # ambient occlusion where the wall meets the floor
        return mul(c, 0.5 + 0.5 * smooth(0.0, 16.0, b))
    return sh


def smooth_stone_shader(base, seed=31, moss=0.5):
    """Dressed stone: one piece, weathered, mossy low down."""
    def sh(face, u, v, h):
        a, b = face_coord(face, u, v, h)
        n = fbm(a / 6.0, b / 6.0, seed)
        c = mul(base, 0.75 + 0.4 * n)
        c = mul(c, 0.92 + 0.16 * hash2(int(a * 1.5), int(b * 1.5), seed + 1))
        m = fbm(a / 9.0, b / 7.0, seed + 2) * 1.2 - b / 50.0
        c = mix(c, MOSS, moss * smooth(0.35, 0.75, m))
        if face == "top":
            c = mul(c, 0.85)
        return c
    return sh


def iron_shader(base=IRON, rust=0.35, seed=29):
    def sh(face, u, v, h):
        a, b = face_coord(face, u, v, h)
        n = fbm(a / 3.0, b / 3.0, seed)
        c = mix(base, RUST, rust * smooth(0.45, 0.8, n))
        return mul(c, 0.85 + 0.3 * hash2(int(a * 2), int(b * 2), seed))
    return sh


def oak_shader(across=False, bands=(), plank=8.0, seed=3, arch=None, rivets=True):
    """Heavy planks with grain, dark seams and iron bands with rivets.
    `arch(a, b)` returns False where the face is not door (above an arch)."""
    def sh(face, u, v, h):
        a, b = face_coord(face, u, v, h)
        if face == "top":
            k = (v if across else u) * UNIT
            return mul(OAK, 0.55 if k % plank < 1.0 else 0.75)
        if arch is not None:
            r = arch(face, a, b)
            if r is not True:
                return r
        for y in bands:
            if abs(b - y) < 2.4:
                c = mix(IRON, RUST, 0.3 * vnoise(a / 3.0, y, seed))
                c = mul(c, 1.25 if b > y + 1.0 else 0.9)
                if rivets and (a % plank) > plank * 0.35 and (a % plank) < plank * 0.65 \
                        and abs(b - y) < 1.2:
                    c = mix(c, (150, 140, 130), 0.6)
                return c
        p = int(a // plank)
        la = a - p * plank
        if la < 1.0:
            return mul(OAK, 0.35)
        grain = math.sin(b * 0.55 + 6.0 * vnoise(la / 3.0, b / 14.0, seed + p) + p * 1.7)
        f = 0.78 + 0.3 * hash2(p, 1, seed) + 0.1 * grain
        f *= 0.8 + 0.2 * smooth(1.0, 2.6, min(la, plank - la))
        return mul(mix(OAK, UMBER, 0.3 * hash2(p, 2, seed)), f)
    return sh


# --- floors -----------------------------------------------------------------

def floor_base(theme=""):
    return FLOOR_BASE.get(theme, FLOOR_BASE[""])


def floor_shader(theme="", dark=False, ao=None):
    return flagstone_shader(floor_base(theme), warm=DARK if dark else WARM, ao=ao)


# Floors reach this far past their square so neighbouring diamonds overlap
# by a pixel and no seam of background shows between them.
BLEED = 0.03
GROUND = (-BLEED, 1.0 + BLEED, -BLEED, 1.0 + BLEED, 0.0, 0.0)


def floor_tile(cv, shader, lights=()):
    blocks(cv, [GROUND + (shader,)], lights)


_GROUND = {}


def ground(theme=""):
    """The lit floor every creature and item stands on (painted once)."""
    if theme not in _GROUND:
        cv = GCanvas()
        floor_tile(cv, floor_shader(theme))
        _GROUND[theme] = cv
    return _GROUND[theme].copy()


PLINTH = 8.0
_PLINTH = []


def plinth_ground():
    """The floor with a statue's low stone plinth (painted once)."""
    if not _PLINTH:
        cv = ground()
        blocks(cv, [(0.22, 0.78, 0.22, 0.78, 0.0, PLINTH,
                     rough_stone_shader((120, 118, 120), seed=33, moss=0.4))])
        _PLINTH.append(cv)
    return _PLINTH[0].copy()


def soft_ellipse(cv, cx, cy, rx, ry, colour, strength):
    def fn(x, y):
        a, b = (x - cx) / rx, (y - cy) / ry
        q = a * a + b * b
        if q >= 1.0:
            return None
        return colour + (strength * (1.0 - q) ** 1.5,)

    cv.view(IDENT).paint(fn, (cx - rx, cy - ry, cx + rx, cy + ry), ss=1)


def contact_shadow(cv, rx=30.0, ry=12.0, cx=ANCHOR[0], cy=ANCHOR[1], strength=0.65):
    soft_ellipse(cv, cx, cy, rx, ry, (6, 6, 10), strength)


def diamond_edge(x, y):
    u = abs(x - ANCHOR[0]) / (FOOT_W / 2.0) + abs(y - ANCHOR[1]) / (FOOT_H / 2.0)
    return (1.0 - u) * FOOT_H / 2.0


def diamond_glow(cv, color, width=7.0, strength=0.9):
    def fn(x, y):
        e = diamond_edge(x, y)
        if e < 0 or e > width:
            return None
        return color + (strength * (1.0 - e / width) ** 1.3,)

    cv.view(IDENT).paint(fn, (0, TOP[1], CELL, CELL), ss=1)


def halo(cv, x, y, radius, colour, strength):
    def fn(px, py):
        d = math.hypot(px - x, py - y) / radius
        if d >= 1.0:
            return None
        return colour + (strength * (1.0 - d) ** 2.2,)

    cv.view(IDENT).paint(fn, (x - radius, y - radius, x + radius, y + radius), ss=1)


def flame(cv, x, y, s=1.0):
    """A torch or candle flame with its base at (x, y)."""
    halo(cv, x, y - 6 * s, 40 * s, (255, 150, 70), 0.4)
    tip = (x + 0.8 * s, y - 15 * s)
    r = 4.2 * s

    def fn(px, py):
        dx, dy = tip[0] - x, tip[1] - y
        t = max(0.0, min(1.0, ((px - x) * dx + (py - y) * dy) / (dx * dx + dy * dy)))
        wob = 0.6 * s * math.sin(t * 7.0)
        d = math.hypot(px - x - t * dx - wob, py - y - t * dy)
        w = r * (1.0 - t) ** 0.8
        if d > w:
            return None
        q = d / max(w, 0.01)
        c = mix((255, 250, 220), (255, 170, 50), smooth(0.0, 0.6, q + t * 0.5))
        c = mix(c, (200, 60, 20), smooth(0.7, 1.0, q) * 0.8)
        return c + (0.95 * (1.0 - smooth(0.75, 1.0, q)) + 0.05,)

    cv.view(IDENT).paint(fn, (x - r - 2, tip[1] - 2, x + r + 2, y + r + 1))


def torch(cv, u, v, h, out):
    """An iron sconce and burning torch fixed to a wall face at (u, v, h);
    `out` is the face's outward direction on the map, (du, dv)."""
    lv = cv.view(IDENT)
    bx, by = screen(u, v, h)
    ox, oy = screen(u + out[0] * 0.1, v + out[1] * 0.1, h + 4)
    stroke(lv, bx, by + 3, ox, oy + 2, 2.4, (40, 38, 42), outline=0.5)
    stroke(lv, bx, by - 3, ox, oy + 2, 1.6, (40, 38, 42), outline=0.4)
    stroke(lv, ox - 0.5, oy + 6, ox + 1.0, oy - 6, 3.4, mix(OAK, (40, 30, 20), 0.3), outline=0.6)
    ring(lv, ox, oy + 1, 1.8, 3.4, (60, 58, 62))
    flame(cv, ox + 1.0, oy - 5)
    return at_uvh(u + out[0] * 0.12, v + out[1] * 0.12, h + 12)


# --- walls and doors ----------------------------------------------------------

T0, T1 = 0.27, 0.73   # a wall's thickness across its square

WALL_ARMS = mi.WALL_ARMS
ARM_BOX = {
    "N": (T0, T1, 0.0, T0), "S": (T0, T1, T1, 1.0),
    "W": (0.0, T0, T0, T1), "E": (T1, 1.0, T0, T1),
}
# Torches on the back corners of a room, on the face that looks into it:
# (u, v, h) on the face and the face's outward direction.
TORCHES = {
    "tlcorn": (0.84, T1, 38.0, (0, 1)),
    "trcorn": (0.16, T1, 38.0, (0, 1)),
    "blcorn": (T1, 0.16, 38.0, (1, 0)),
}


def wall_colour(theme):
    return WALL_BASE.get(theme, WALL_BASE[""])


def rock_shader(dark=False):
    def sh(face, u, v, h):
        u %= 1.0
        v %= 1.0
        n = fbm(u * 6, v * 6, 3, 6, 6)
        c = mul((34, 33, 40), 0.7 + 0.6 * n)
        c = mul(c, 0.9 + 0.2 * hash2(int(u * 70), int(v * 70), 4))
        return mul(c, 0.7) if dark else c
    return sh


def wall_ao(arms):
    """Darkening of the floor round a wall's footprint."""
    rects = [(T0, T1, T0, T1)] + [ARM_BOX[a] for a in arms]

    def ao(u, v):
        best = 9.0
        for u0, u1, v0, v1 in rects:
            du = max(u0 - u, 0.0, u - u1)
            dv = max(v0 - v, 0.0, v - v1)
            best = min(best, math.hypot(du, dv))
        return 0.45 + 0.55 * smooth(0.0, 0.22, best)
    return ao


def wall_boxes(arms, shader, height=WALL_H):
    boxes = [(T0, T1, T0, T1, 0.0, height, shader)]
    for a in arms:
        u0, u1, v0, v1 = ARM_BOX[a]
        boxes.append((u0, u1, v0, v1, 0.0, height, shader))
    return boxes


def wall_cell(s, theme, shader=None):
    arms = WALL_ARMS[s]
    cv = GCanvas()
    sh = shader or rough_stone_shader(wall_colour(theme))
    base = rock_shader()
    ao = wall_ao(arms)

    def floor(face, u, v, h):
        return mul(base(face, u, v, h), ao(u, v))

    lights = []
    spot = TORCHES.get(s) if shader is None else None
    if spot:
        u, v, h, out = spot
        lights.append(at_uvh(u + out[0] * 0.12, v + out[1] * 0.12, h + 12))
    blocks(cv, [GROUND + (floor,)] + wall_boxes(arms, sh), lights)
    if spot:
        torch(cv, *spot)
    return cv


def door_frame(along_v, stone, top=WALL_H, lintel=46.0):
    def box(a0, a1, h0, h1):
        if along_v:
            return (T0, T1, a0, a1, h0, h1, stone)
        return (a0, a1, T0, T1, h0, h1, stone)
    return [box(0.0, 0.16, 0.0, top), box(0.84, 1.0, 0.0, top),
            box(0.16, 0.84, lintel, top)]


def arch_of(stone, a0, a1, spring=34.0, rise=12.0):
    """A pointed arch across a doorway from a0 to a1 (pixels along the
    face): above it the face is stone."""
    mid, half = (a0 + a1) / 2.0, (a1 - a0) / 2.0

    def arch(face, a, b):
        t = abs(a - mid) / half
        if b < spring:
            return True
        # two arcs meeting in a point
        y = spring + rise * math.sqrt(max(0.0, 1.0 - t * t)) - rise * 0.35 * t
        if b < y:
            return True
        return stone(face, a / UNIT if face == "south" else 0.0,
                     a / UNIT if face == "east" else 0.0, b)
    return arch


def door_cell(s, theme):
    cv = GCanvas()
    stone = rough_stone_shader(wall_colour(theme), seed=8)
    along_v = s[0] == "v"
    boxes = [GROUND + (floor_shader(theme),)] + door_frame(along_v, stone)
    a0, a1 = 0.16 * UNIT, 0.84 * UNIT
    if s in ("vcdoor", "hcdoor"):
        wood = oak_shader(across=not along_v, bands=(9.0, 33.0),
                          arch=arch_of(stone, a0, a1))
        if along_v:
            boxes.append((0.5, 0.62, 0.16, 0.84, 0.0, 46.0, wood))
        else:
            boxes.append((0.16, 0.84, 0.5, 0.62, 0.0, 46.0, wood))
    else:
        # swung back from the hinge post against the doorway's side
        wood = oak_shader(across=True, bands=(9.0, 33.0), plank=7.0)
        if along_v:
            boxes.append((0.03, T0, 0.16, 0.25, 0.0, 44.0, wood))
        else:
            boxes.append((0.16, 0.25, 0.03, T0, 0.0, 44.0, oak_shader(bands=(9.0, 33.0),
                                                                       plank=7.0)))
    blocks(cv, boxes)
    if s in ("vcdoor", "hcdoor"):
        # an iron ring pull on the visible face
        x, y = screen(0.63, 0.66, 22) if along_v else screen(0.66, 0.63, 22)
        lv = cv.view(IDENT)
        ring(lv, x, y + 3, 2.6, 4.4, (70, 66, 64))
        il.ball(lv, x, y - 1, 1.8, 1.8, (90, 84, 80), outline=0.5, gloss=False)
    return cv


def broken_door_cell(theme):
    """A doorway: a worn threshold, the door gone, splinters on the floor."""
    cv = GCanvas()
    floor_tile(cv, flagstone_shader(mul(floor_base(theme), 0.9), seed=19, n=2, warm=WARM))
    flat = cv.view(FLAT)
    for x0, y0, x1, y1, w in ((7, 22, 15, 19, 2.0), (18, 9, 25, 13, 1.8),
                              (20, 23, 27, 21, 1.5), (9, 8, 12, 14, 1.3)):
        stroke(flat, x0, y0, x1, y1, w, mul(OAK, 1.1), outline=0.4)
    rrect(flat, 14, 14, 19, 17, 0.6, IRON, outline=0.4)
    return cv


# --- other terrain ------------------------------------------------------------

def water_shader(base, crest, seed=1, murk=0.0):
    def sh(face, u, v, h):
        x, y = u * 64, v * 64
        w = math.sin((x + 5.0 * math.sin(y * 0.22)) * 0.2 + y * 0.45 + seed)
        n = fbm(u * 5, v * 5, seed + 2, 5, 5)
        f = 0.75 + 0.18 * w + 0.3 * (n - 0.5)
        c = mul(base, f)
        if w > 0.94:
            c = mix(c, crest, 0.45)
        c = mix(c, (30, 34, 22), murk * smooth(0.4, 0.8, n))
        return c
    return sh


def lava_shader(seed=9):
    def sh(face, u, v, h):
        if face == "top":
            x, y = u, v
        else:
            a, b = face_coord(face, u, v, h)
            x, y = a / UNIT, 1.0 - b / UNIT
        d1, d2, _ = cells2(x % 1.0, y % 1.0, 3, seed)
        e = d2 - d1
        n = fbm(x * 6, y * 6, seed + 1, 6, 6)
        crust = mix((40, 22, 18), (70, 40, 30), n)
        hot = mix((255, 230, 120), (220, 70, 10), smooth(0.0, 0.18, e))
        return mix(hot, crust, smooth(0.04, 0.2, e - 0.08 * (n - 0.5)))
    return sh


def lava_lights():
    return [at_uvh(0.5, 0.5, 6.0, colour=(255, 120, 40), radius=60.0, strength=1.0)]


def stairs_cell(up, theme, ladder_kind=False):
    cv = GCanvas()
    stone = WALL_BASE.get(theme, WALL_BASE[""])
    fl = floor_shader(theme)
    if ladder_kind:
        if up:
            floor_tile(cv, fl)
            lv = cv.view(IDENT)
            for dx in (-13, 13):
                stroke(lv, 64 + dx, 100, 64 + dx * 0.8, 10, 4.6, OAK, outline=0.7)
            for k in range(7):
                y = 92 - k * 12.5
                stroke(lv, 52 + k * 0.4, y, 76 - k * 0.4, y, 3.2, mul(OAK, 1.15), outline=0.6)
        else:
            blocks(cv, hole(44, flat_shader((10, 9, 12)), fl))
            lv = cv.view(IDENT)
            x0, y0 = screen(0.5, 0.5, -40)
            for dx in (-11, 11):
                stroke(lv, x0 + dx, y0, x0 + dx, 70, 4.2, OAK, outline=0.7)
            for y in (76, 86, 96, 106):
                stroke(lv, 52, y, 76, y, 3.0, mul(OAK, 1.15), outline=0.6)
    elif up:
        boxes = [GROUND + (fl,)]
        for k in range(5):
            boxes.append((0.1, 0.9, 0.1, 0.9 - 0.16 * k, 0.0, 9.0 * (k + 1),
                          rough_stone_shader(mul(stone, 0.85 + 0.05 * k), seed=40 + k,
                                             moss=0.25)))
        blocks(cv, boxes, [at_uvh(0.9, 0.95, 40.0, strength=0.9, radius=50.0)])
    else:
        boxes = hole(50, flat_shader((10, 9, 12)), fl)
        for k in range(5):
            v0 = 0.14 + 0.144 * k
            boxes.append((0.14, 0.86, v0, v0 + 0.144, -50.0, -8.0 * (k + 1),
                          depth_shader(rough_stone_shader(stone, seed=50 + k, moss=0.2),
                                       dark=55.0)))
        blocks(cv, boxes)
    # which way it goes: a faint bone chevron over the square
    lv = cv.view(IDENT)
    tip, base_y = (14.0, 28.0) if up else (52.0, 40.0)
    poly(lv, [(64, tip), (52, base_y), (76, base_y)], mix(BONE, FLAME, 0.3), outline=1.0,
         alpha=0.85)
    return cv


def hole(depth, inner, rim, u0=0.14, u1=0.86, v0=0.14, v1=0.86):
    """Floor slabs round an opening, plus the opening's bottom."""
    inside = depth_shader(rim)

    def sh(face, u, v, h):
        if (face == "south" and v > 0.999) or (face == "east" and u > 0.999):
            return CLEAR
        c = inside(face, u, v, h)
        if face != "top" and c is not None:
            c = mul(c[:3], 0.7)
        return c

    return [
        (0.0, u0, 0.0, 1.0, -depth, 0.0, sh),
        (u1, 1.0, 0.0, 1.0, -depth, 0.0, sh),
        (u0, u1, 0.0, v0, -depth, 0.0, sh),
        (u0, u1, v1, 1.0, -depth, 0.0, sh),
        (u0, u1, v0, v1, -depth, -depth, depth_shader(inner)),
    ]


def altar_cell(col, theme):
    cv = GCanvas()
    stone = mix(WALL_BASE.get(theme, WALL_BASE[""]), BONE, 0.25)
    c = visible(col)
    cloth = grade(mix(mul(c, 0.5), BLOOD, 0.5), 0.3)

    def cloth_sh(face, u, v, h):
        a, b = face_coord(face, u, v, h)
        f = 0.85 + 0.15 * math.sin(a * 0.9)
        if face != "top" and b < 22.0 + 2.5 * math.sin(a * 0.7):
            return None
        return mul(cloth, f)

    cloth_sh.cutout = True
    lights = [at_uvh(0.28, 0.4, 50.0, radius=30.0, strength=0.9),
              at_uvh(0.72, 0.4, 50.0, radius=30.0, strength=0.9)]
    blocks(cv, [GROUND + (floor_shader(theme),),
                (0.18, 0.82, 0.24, 0.76, 0.0, 26.0,
                 rough_stone_shader(stone, seed=61, moss=0.1)),
                (0.14, 0.86, 0.2, 0.8, 26.0, 31.0, flat_shader(mul(stone, 1.1))),
                (0.16, 0.84, 0.28, 0.72, 15.0, 32.0, cloth_sh)], lights)
    lv = cv.view(IDENT)
    for u in (0.28, 0.72):
        x, y = screen(u, 0.34, 32)
        rrect(lv, x - 2.6, y - 13, x + 2.6, y, 1.2, BONE, outline=0.6)
        flame(cv, x, y - 13, 0.55)
    x, y = screen(0.5, 0.5, 32)
    halo(cv, x, y - 10, 34, c, 0.45)
    il.ball(lv, x, y - 8, 5.0, 5.0, mix(c, WHITE, 0.15), outline=0.7)
    return cv


def throne_cell(theme):
    cv = GCanvas()
    wood = oak_shader(bands=(), plank=6.0, rivets=False)
    velvet = flat_shader(mul(BLOOD, 1.25))
    gold = flat_shader((176, 136, 64))
    blocks(cv, [GROUND + (floor_shader(theme),),
                (0.2, 0.8, 0.2, 0.36, 0.0, 84.0, wood),
                (0.2, 0.8, 0.36, 0.8, 0.0, 22.0, wood),
                (0.26, 0.74, 0.36, 0.76, 22.0, 26.0, velvet),
                (0.26, 0.74, 0.27, 0.36, 26.0, 76.0, velvet),
                (0.17, 0.25, 0.36, 0.8, 22.0, 40.0, gold),
                (0.75, 0.83, 0.36, 0.8, 22.0, 40.0, gold)],
           [at_uvh(0.6, 1.2, 60.0, strength=1.2, radius=60.0)])
    lv = cv.view(IDENT)
    # spires on the back
    for u in (0.24, 0.5, 0.76):
        x, y = screen(u, 0.28, 84)
        poly(lv, [(x - 3.5, y + 2), (x, y - 12), (x + 3.5, y + 2)], (150, 116, 56),
             outline=0.8)
    x, y = screen(0.5, 0.3, 66)
    il.ball(lv, x, y, 4.2, 4.2, (190, 30, 40), outline=0.7)
    return cv


def sink_cell(theme):
    cv = GCanvas()
    stone = mix(WALL_BASE.get(theme, WALL_BASE[""]), BONE, 0.2)
    blocks(cv, [GROUND + (floor_shader(theme),),
                (0.2, 0.8, 0.2, 0.8, 0.0, 28.0, rough_stone_shader(stone, seed=71, moss=0.3))])
    x, y = screen(0.5, 0.5, 28)
    lv = cv.view(IDENT)
    il.ball(lv, x, y, 24, 11, (34, 40, 46), outline=1.0, gloss=False)
    soft_ellipse(cv, x - 4, y - 2, 14, 5, (90, 110, 130), 0.35)
    bx, by = screen(0.28, 0.28, 28)
    stroke(lv, bx, by, bx, by - 18, 4.2, (82, 80, 84))
    stroke(lv, bx, by - 18, bx + 12, by - 14, 3.8, (82, 80, 84))
    return cv


def fountain_cell(theme):
    cv = GCanvas()
    lights = [at_uvh(0.5, 0.5, 30.0, colour=(110, 150, 220), radius=46.0, strength=0.9)]
    floor_tile(cv, floor_shader(theme), lights)
    lv = cv.view(IDENT)
    x, y = ANCHOR
    stone = mix(WALL_BASE[""], BONE, 0.2)

    def basin(px, py):
        a, b = (px - x) / 50.0, (py - y + 2) / 23.0
        q = a * a + b * b
        if q > 1.0:
            return None
        if q > 0.66:
            ang = math.atan2(b, a)
            n = fbm(ang * 3.0, q * 4.0, 81)
            c = mul(stone, (0.65 + 0.45 * n) * (1.05 - 0.35 * b))
            if q > 0.95:
                c = mul(c, 0.5)
            return c
        # dark water with a ripple ring and a cold sheen
        r = math.sqrt(q)
        w = math.sin(r * 24.0 - 1.0)
        c = mix((12, 22, 36), (44, 72, 104), 0.5 + 0.3 * w)
        c = mix(c, (130, 160, 190), smooth(0.3, 0.0, abs(a + 0.25) + abs(b + 0.3)) * 0.35)
        return c

    lv.paint(basin, (x - 51, y - 26, x + 51, y + 24))
    rrect(lv, x - 5, y - 32, x + 5, y - 4, 2.0, stone, outline=1.0)
    il.ball(lv, x, y - 32, 12, 5, mul(stone, 0.9), outline=1.0, gloss=False)
    for side in (-1, 1):
        stroke(lv, x + side * 4, y - 34, x + side * 18, y - 10, 2.0, (170, 210, 255),
               outline=0, alpha=0.7)
    stroke(lv, x, y - 52, x, y - 34, 3.2, (190, 225, 255), outline=0, alpha=0.8)
    halo(cv, x, y - 40, 22, (150, 190, 235), 0.35)
    return cv


def grave_cell():
    cv = GCanvas()

    def grass(face, u, v, h):
        n = fbm(u * 7, v * 7, 21, 7, 7)
        c = mix((52, 50, 34), (78, 70, 44), n)
        return mul(c, 0.85 + 0.3 * hash2(int(u * 80), int(v * 80), 22))

    earth = rubble_shader((70, 56, 44), seed=23)
    stone = smooth_stone_shader((118, 116, 118), seed=24, moss=0.7)
    blocks(cv, [GROUND + (grass,),
                (0.28, 0.72, 0.36, 0.88, 0.0, 6.0, earth),
                (0.28, 0.72, 0.2, 0.32, 0.0, 44.0, stone)])
    lv = cv.view(IDENT)
    x, y = screen(0.72, 0.32, 0)
    # a cross cut into the headstone's south face, and a crack
    stroke(lv, x - 14, y - 38, x - 14, y - 16, 2.4, (40, 36, 36), outline=0)
    stroke(lv, x - 21, y - 31, x - 7, y - 24, 2.4, (40, 36, 36), outline=0)
    stroke(lv, x - 28, y - 20, x - 22, y - 10, 1.0, (30, 28, 30), outline=0)
    return cv


def tree_cell():
    """A dead, twisted tree."""
    cv = GCanvas()
    floor_tile(cv, rubble_shader((70, 64, 44), seed=6))
    contact_shadow(cv, 30, 12, strength=0.55)
    lv = cv.view(IDENT)
    bark = (58, 46, 38)
    x, y = ANCHOR
    for (x0, y0, x1, y1, w) in (
            (x, y + 2, x + 2, y - 40, 10.0), (x + 2, y - 40, x - 4, y - 62, 7.0),
            (x - 4, y - 62, x - 20, y - 84, 4.5), (x - 4, y - 62, x + 12, y - 88, 4.0),
            (x + 1, y - 46, x + 26, y - 62, 4.2), (x + 26, y - 62, x + 34, y - 80, 2.6),
            (x - 1, y - 30, x - 26, y - 48, 4.0), (x - 26, y - 48, x - 38, y - 52, 2.4),
            (x - 20, y - 84, x - 26, y - 94, 2.0), (x + 12, y - 88, x + 20, y - 96, 1.8),
            (x - 4, y, x - 16, y + 6, 4.0), (x + 4, y, x + 18, y + 4, 3.6)):
        stroke(lv, x0, y0, x1, y1, w, bark, outline=1.0)
    for (cx, cy, r) in ((x - 24, y - 86, 9), (x + 16, y - 90, 8), (x + 30, y - 70, 7),
                        (x - 34, y - 52, 6)):
        il.ball(lv, cx, cy, r, r * 0.75, (52, 64, 38), outline=0.8, gloss=False, alpha=0.9)
    return cv


def bars_cell(theme):
    cv = GCanvas()
    iron = iron_shader(rust=0.55)
    boxes = [GROUND + (floor_shader(theme, dark=True),)]
    for k in range(6):
        v = 0.08 + k * 0.168
        boxes.append((0.47, 0.53, v - 0.025, v + 0.025, 0.0, WALL_H, iron))
    boxes.append((0.45, 0.55, 0.0, 1.0, WALL_H - 5, WALL_H, iron))
    boxes.append((0.45, 0.55, 0.0, 1.0, 0.0, 5.0, iron))
    blocks(cv, boxes)
    return cv


def drawbridge_cell(s):
    cv = GCanvas()
    along_v = s[0] == "v"
    if s in ("vodbridge", "hodbridge"):
        floor_tile(cv, oak_shader(across=not along_v))
        flat = cv.view(FLAT)
        for x in (5, 27):
            if along_v:
                stroke(flat, 2, x, 30, x, 1.4, IRON, outline=0.3)
            else:
                stroke(flat, x, 2, x, 30, 1.4, IRON, outline=0.3)
        return cv
    floor_tile(cv, water_shader((22, 40, 70), (110, 140, 170), 2, murk=0.4))
    wood = oak_shader(across=not along_v, bands=(14.0, 50.0))
    if along_v:
        blocks(cv, [(0.4, 0.6, 0.0, 1.0, 0.0, WALL_H, wood)])
    else:
        blocks(cv, [(0.0, 1.0, 0.4, 0.6, 0.0, WALL_H, wood)])
    return cv


def cloud_cell(s):
    base = {"air": (90, 120, 170), "cloud": (96, 98, 110),
            "poisoncloud": (80, 110, 56)}[s]
    cv = GCanvas()

    def sh(face, u, v, h):
        return mul(base, 0.6 + 0.5 * fbm(u * 4, v * 4, 4, 4, 4))

    floor_tile(cv, sh)
    lv = cv.view(IDENT)
    for x, y, r in ((40, 72, 22), (80, 68, 24), (62, 52, 24), (88, 88, 18), (44, 92, 16)):
        il.ball(lv, x, y, r, r * 0.7, mix(base, BONE, 0.4), outline=0, gloss=False, alpha=0.7)
    return cv


def ice_cell():
    cv = GCanvas()

    def sh(face, u, v, h):
        n = fbm(u * 3, v * 3, 4, 3, 3)
        c = mix((120, 150, 170), (190, 215, 230), n)
        d1, d2, _ = cells2(u % 1.0, v % 1.0, 2, 44, 1.0)
        if (d2 - d1) * UNIT / 4 < 0.6:
            c = mix(c, WHITE, 0.6)
        return c

    floor_tile(cv, sh)
    return cv


def pit_cell(s, theme):
    cv = GCanvas()
    deep = "pit" not in s
    inner = rubble_shader((40, 34, 30), seed=91) if not deep else flat_shader((6, 5, 8))
    depth = 60 if deep else 28
    blocks(cv, hole(depth, inner, floor_shader(theme), 0.14, 0.86, 0.14, 0.86))
    lv = cv.view(IDENT)
    if "spiked" in s:
        for u, v in ((0.22, 0.22), (0.4, 0.2), (0.2, 0.4), (0.32, 0.32), (0.55, 0.2),
                     (0.2, 0.55)):
            x, y = screen(u, v, -depth)
            poly(lv, [(x - 3.5, y), (x, y - 24), (x + 3.5, y)], (150, 140, 130), outline=0.8)
    if "trap_door" in s:
        x0, y0 = screen(0.14, 0.14)
        x1, y1 = screen(0.86, 0.14)
        poly(lv, [(x0, y0), (x1, y1), (x1 - 6, y1 + 28), (x0 - 6, y0 + 28)], OAK,
             outline=1.0)
    return cv


UPRIGHT_TRAPS = ("fire", "rock", "boulder", "statue", "gas", "rust")


def trap_cell(s, col, theme):
    if "pit" in s or s in ("hole", "trap_door"):
        return pit_cell(s, theme)
    if s == "trapped_door":
        cv = door_cell("hcdoor", theme)
        diamond_glow(cv, (255, 90, 40), 8.0, 0.8)
        return cv
    cv = ground(theme)
    if s == "trapped_chest":
        contact_shadow(cv, 28, 11)
        il.chest(cv.view(upright(2.2, (16, 27))), mix((150, 95, 45), OAK, 0.4))
        diamond_glow(cv, (255, 90, 40), 8.0, 0.8)
        return cv
    if any(w in s for w in UPRIGHT_TRAPS):
        contact_shadow(cv, 24, 10)
        il.trap_icon(cv.view(upright(2.2, (16, 26))), s, col)
    else:
        il.trap_icon(cv.view(FLAT), s, col)
    return cv


def terrain(sym, color, theme):
    col = PALETTE[color % 16]
    s = sym[2:] if sym.startswith("S_") else sym
    if s == "stone":
        cv = GCanvas()
        floor_tile(cv, rock_shader(dark=True))
        return cv
    if s in WALL_ARMS:
        return wall_cell(s, theme)
    if s == "lavawall":
        return wall_cell("crwall", theme, lava_shader())
    if s in ("room", "darkroom", "engroom"):
        cv = GCanvas()
        floor_tile(cv, floor_shader(theme, dark=s == "darkroom"))
        if s == "engroom":
            engraving(cv, (44, 36, 30))
        return cv
    if s in ("corr", "litcorr", "engrcorr"):
        cv = GCanvas()
        floor_tile(cv, rubble_shader((70, 66, 60), warm=WARM if s == "litcorr" else DARK))
        if s == "engrcorr":
            engraving(cv, (22, 18, 16))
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
        cv = GCanvas()
        floor_tile(cv, water_shader((24, 46, 84) if s == "pool" else (18, 34, 70),
                                    (120, 150, 190), murk=0.3))
        return cv
    if s == "lava":
        cv = GCanvas()
        floor_tile(cv, lava_shader(), [])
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
    cv = GCanvas()
    if s in mi.BEAM_DIRS:
        cv = from_iso(mi.terrain({"symname": sym, "name": "", "color": str(color)}))
    else:
        il.effect(cv.view(upright(2.0, (16, 16), (ANCHOR[0], ANCHOR[1] - 32))), s, col)
    return cv


def unexplored():
    """Unseen squares: the cold blue-black the torchlight is set against."""
    cv = GCanvas()

    def sh(face, u, v, h):
        n = fbm(u * 3, v * 3, 61, 3, 3)
        return mul((14, 15, 22), 0.85 + 0.3 * n)

    floor_tile(cv, sh, [])
    return cv


def engraving(cv, colour):
    flat = cv.view(FLAT)
    for k, y in enumerate((11, 15.5, 20)):
        x = 8.5
        while x < 23:
            w = 1.2 + 2.2 * hash2(k, int(x), 77)
            stroke(flat, x, y - 1.2 * hash2(int(x), k, 78), x + w, y + 0.8, 0.7, colour,
                   outline=0)
            x += w + 0.9
    return cv


# --- figures ------------------------------------------------------------------

def box_blur(vals, r):
    """Separable box blur of a CELL x CELL list of floats."""
    n = CELL
    tmp = [0.0] * (n * n)
    k = 2 * r + 1
    for y in range(n):
        row = y * n
        acc = 0.0
        for x in range(-r, r + 1):
            acc += vals[row + min(n - 1, max(0, x))]
        for x in range(n):
            tmp[row + x] = acc / k
            acc += vals[row + min(n - 1, x + r + 1)] - vals[row + max(0, x - r)]
    out = [0.0] * (n * n)
    for x in range(n):
        acc = 0.0
        for y in range(-r, r + 1):
            acc += tmp[min(n - 1, max(0, y)) * n + x]
        for y in range(n):
            out[y * n + x] = acc / k
            acc += tmp[min(n - 1, y + r + 1) * n + x] - tmp[max(0, y - r) * n + x]
    return out


def grade(c, warm=0.42):
    """Pull a figure's bright illustrated colour toward the palette: less
    saturated, a little darker, warmer, highlights rolled off."""
    y = lum(c)
    g = (y * 1.04, y * 0.94, y * 0.82)
    c = mix(c, g, warm)
    c = mul(c, 0.86)
    return (_tone(c[0]), _tone(c[1]), _tone(c[2]))


# --- figure materials -----------------------------------------------------------
#
# A figure is painted from the illustrated set's primitives at this cell's
# size, recording which primitive and base colour covers each pixel.  Each
# pixel is then given a material -- from the colour it was painted with and
# the creature's class -- and the material's surface detail is computed here,
# at the full 128 px: fur strands, scales, chitin plates, cloth folds,
# brushed metal with sheen and lit edges, and so on.

HUMANOID = set("@hGKOTkoHAVWLnQi&lg")
# People whose own colour is their armour: it is drawn as mail.
ARMOURED = ("valkyrie", "knight", "soldier", "sergeant", "lieutenant", "captain",
            "watchman", "watch captain", "warrior", "Woodland-elf", "Grey-elf",
            "elf-lord", "Elvenking", "dwarf lord", "dwarf king")
BODY_MATERIAL = {}
for _letters, _mat in (("dfruqYzBC", "fur"), (":SNDcJ;", "scale"), ("axsR", "chitin"),
                       ("jbPe", "slime"), ("F", "plant"), ("Z", "rot"), ("M", "wrap"),
                       ("'X", "stone"), ("vyE", "glow")):
    for _ch in _letters:
        BODY_MATERIAL[_ch] = _mat
ITEM_MATERIAL = {")": "metal", "[": "metal", "!": "glass", "?": "paper", "+": "leather",
                 "/": "wood", "=": "metal", '"': "metal", "%": "skin", "*": "gem",
                 "(": "metal", "$": "gold", "`": "stone", "0": "metal", "_": "metal"}
GLOSS = {"mail": (1.4, 10.0), "metal": (2.4, 12.0), "gold": (2.2, 12.0), "eye": (0.6, 20.0), "chitin": (1.0, 22.0),
         "slime": (1.1, 12.0), "glass": (2.2, 34.0), "gem": (1.8, 30.0),
         "scale": (0.45, 14.0), "skin": (0.15, 10.0), "leather": (0.25, 10.0)}
_TEX = {}


def textures():
    """Surface patterns over the cell, computed once per process."""
    if _TEX:
        return _TEX
    n = CELL
    fur, fold, brush, mottle, grain, fine, cedge, cup, cid = ([0.0] * (n * n) for _ in range(9))
    for y in range(n):
        for x in range(n):
            i = y * n + x
            fur[i] = (0.62 * vnoise(x / 1.15, y / 4.2 + 2.6 * vnoise(x / 9.0, y / 9.0, 71), 72)
                      + 0.38 * vnoise(x / 2.3, y / 8.0, 73))
            fold[i] = 0.5 + 0.5 * math.sin(x * 0.95 + 3.4 * vnoise(x / 7.0, y / 18.0, 74)
                                           + 0.9 * vnoise(x / 3.0, y / 30.0, 82))
            brush[i] = 0.6 * vnoise(x / 11.0, y / 0.9, 75) + 0.4 * vnoise(x / 3.0, y / 0.7, 76)
            mottle[i] = fbm(x / 9.0, y / 9.0, 77)
            grain[i] = 0.5 + 0.5 * math.sin(x * 1.05 + 5.0 * vnoise(x / 4.0, y / 26.0, 78))
            fine[i] = hash2(x, y, 79)
            d1, d2, best, _, oy = cells_at(x / n, y / n, 24, 80)
            cedge[i] = d2 - d1
            cup[i] = -oy
            cid[i] = hash2(best, 7, 81)
    _TEX.update(fur=fur, fold=fold, brush=brush, mottle=mottle, grain=grain, fine=fine,
                cedge=cedge, cup=cup, cid=cid)
    return _TEX


def _hsv(c):
    mx, mn = max(c), min(c)
    if mx <= 0:
        return 0.0, 0.0, 0.0
    s = (mx - mn) / mx
    if mx == mn:
        h = 0.0
    elif mx == c[0]:
        h = (60.0 * (c[1] - c[2]) / (mx - mn)) % 360.0
    elif mx == c[1]:
        h = 60.0 * (c[2] - c[0]) / (mx - mn) + 120.0
    else:
        h = 60.0 * (c[0] - c[1]) / (mx - mn) + 240.0
    return h, s, mx / 255.0


def _chroma_near(a, b, tol=0.035):
    sa, sb = float(sum(a)) or 1.0, float(sum(b)) or 1.0
    return all(abs(a[k] / sa - b[k] / sb) < tol for k in range(3))


def material_of(tag, body, base, humanoid, armoured=False):
    """The material a primitive of base colour `tag` is, on a figure whose own
    colour is `body` and whose class material is `base`."""
    if tag is None:
        return base
    if tag == EYE_WHITE or tag == (255, 250, 235):
        return "eye"
    if _chroma_near(tag, il.STEEL, 0.01):
        return "metal"
    if body is not None and _chroma_near(tag, body) and base not in ("metal",):
        if armoured:
            return "mail"
        return "cloth" if humanoid else base
    h, s, v = _hsv(tag)
    if _chroma_near(tag, il.BONE, 0.02):
        return "bone"
    if _chroma_near(tag, il.SKIN, 0.03):
        return "skin"
    if _chroma_near(tag, il.GOLD, 0.03):
        return "gold"
    if s < 0.14 and v > 0.5:
        return "metal"
    if _chroma_near(tag, il.HAIR, 0.012) and v < 0.4:
        return "hair"
    if _chroma_near(tag, il.WOOD, 0.012):
        return "wood"
    if _chroma_near(tag, il.LEATHER, 0.012):
        return "leather"
    if humanoid:
        return "mail" if armoured else "cloth"
    return base


def surface(mat, c, i, x, y, t):
    """(colour, alpha factor) of material `mat` at pixel i of base colour c."""
    k = 1.0
    if mat in ("fur", "hair"):
        f = t["fur"][i]
        k = 0.55 + 0.75 * f
    elif mat == "scale":
        e = t["cedge"][i]
        k = 0.5 + 0.6 * smooth(0.02, 0.2, e) + 0.3 * t["cup"][i]
    elif mat == "chitin":
        band = 0.5 + 0.5 * math.sin(y * 0.5 + 0.15 * x)
        k = 0.66 + 0.42 * smooth(0.15, 0.85, band)
    elif mat == "slime":
        k = 0.84 + 0.22 * t["mottle"][i]
        if t["cedge"][i] < 0.05 and t["cid"][i] < 0.3:
            k += 0.35
    elif mat == "plant":
        k = 0.8 + 0.28 * t["mottle"][i]
        if t["cid"][i] < 0.22 and t["cedge"][i] > 0.08:
            c = mix(c, BONE, 0.4)
    elif mat == "rot":
        m = t["mottle"][i]
        c = mix(c, (96, 112, 84), 0.35 * m)
        k = 0.7 + 0.38 * m
        if t["cedge"][i] < 0.03:
            k *= 0.6
    elif mat == "wrap":
        band = math.sin(y * 0.95 + x * 0.38)
        k = 0.74 + 0.28 * smooth(-0.4, 0.7, band) + 0.08 * t["fine"][i]
    elif mat == "stone":
        k = 0.74 + 0.3 * t["mottle"][i] + 0.06 * t["fine"][i]
        if t["cedge"][i] < 0.025:
            k *= 0.7
    elif mat == "bone":
        k = 0.86 + 0.18 * t["mottle"][i]
        if t["fine"][i] < 0.04:
            k *= 0.72
    elif mat == "cloth":
        f = t["fold"][i]
        k = 0.6 + 0.55 * f * f * (3 - 2 * f) + 0.07 * t["fine"][i]
    elif mat == "leather":
        k = 0.8 + 0.26 * t["mottle"][i]
        if t["cedge"][i] < 0.02:
            k *= 0.8
    elif mat == "wood":
        k = 0.66 + 0.46 * t["grain"][i]
    elif mat in ("metal", "gold"):
        k = 0.74 + 0.36 * t["brush"][i]
    elif mat == "mail":
        # rows of interlocking rings, each lit on its upper left
        ox = (x + 1.5 * ((y // 3) % 2)) % 3.0 - 1.5
        oy = y % 3 - 1.0
        r = math.sqrt(ox * ox + oy * oy)
        k = 0.62 + 0.55 * smooth(0.4, 0.9, r) * (1.0 - smooth(1.1, 1.5, r)) - 0.1 * (oy > 0)
    elif mat == "skin":
        k = 0.88 + 0.2 * t["mottle"][i]
        c = (c[0] * 1.04, c[1], c[2] * 0.97)
    elif mat == "paper":
        k = 0.86 + 0.1 * t["brush"][i] + 0.06 * t["fine"][i]
    elif mat == "gem":
        k = 0.62 + 0.62 * t["cid"][i]
    elif mat == "glass":
        k = 0.92 + 0.1 * t["mottle"][i]
    elif mat == "eye":
        k = 1.0
    elif mat == "glow":
        k = 0.9 + 0.25 * t["mottle"][i]
    else:
        k = 0.82 + 0.28 * t["mottle"][i] + 0.05 * math.sin(x * 0.9 + y * 0.4)
    return mul(c, k)


def figure_materials(fig, body, base, humanoid, armoured=False):
    """Per pixel material names (None where nothing is drawn)."""
    mats = [None] * (CELL * CELL)
    cache = {}
    for i, p in enumerate(fig.px):
        if p[3] <= 0.0:
            continue
        m = fig.meta[i] if fig.meta is not None else None
        if m is None:
            mats[i] = base
            continue
        if m[2]:
            mats[i] = "ink"
            continue
        if m[1] not in cache:
            cache[m[1]] = material_of(m[1], body, base, humanoid, armoured)
        mats[i] = cache[m[1]]
    return mats


def finish_figure(fig, top_y=0.0, foot_y=ANCHOR[1], seed=0, body=None, base="hide",
                  humanoid=False, armoured=False):
    """Give a figure its materials' surface detail, shape it as a solid lit
    from the torch side (upper left), crease where its parts meet, light the
    edges of metal, grade it to the palette, darken it toward the feet, rim
    it warm from the torch and cold from the right, and outline it dark.
    Returns (canvas, blurred alpha)."""
    n = CELL
    t = textures()
    alpha = [p[3] for p in fig.px]
    blur = box_blur(alpha, 2)
    form = box_blur(alpha, 3)
    mats = figure_materials(fig, body, base, humanoid, armoured)
    meta = fig.meta
    span = max(8.0, foot_y - top_y)
    lx, ly, lz = -0.5, -0.6, 0.62
    hx, hy, hz = lx, ly, lz + 1.0
    hl = math.sqrt(hx * hx + hy * hy + hz * hz)
    hx, hy, hz = hx / hl, hy / hl, hz / hl
    out = GCanvas()
    for y in range(n):
        for x in range(n):
            i = y * n + x
            p = fig.px[i]
            if p[3] <= 0.0:
                continue
            mat = mats[i]
            c = (p[0], p[1], p[2])
            a = p[3]
            # the solid: a normal from the figure's blurred mass
            fx = form[i + 1 if x + 1 < n else i] - form[i - 1 if x > 0 else i]
            fy = form[i + n if y + 1 < n else i] - form[i - n if y > 0 else i]
            nx, ny, nz = -fx * 3.2, -fy * 3.2, 1.0
            nl = math.sqrt(nx * nx + ny * ny + nz * nz)
            nx, ny, nz = nx / nl, ny / nl, nz / nl
            ndl = nx * lx + ny * ly + nz * lz
            if mat != "ink":
                c = surface(mat, c, i, x, y, t)
                c = mul(c, 0.72 + 0.5 * max(0.0, ndl))
                g = GLOSS.get(mat)
                if g is not None:
                    sp = max(0.0, nx * hx + ny * hy + nz * hz) ** g[1] * g[0]
                    if mat in ("metal", "gold", "gem", "glass", "mail"):
                        sp += 0.25 * g[0] * smooth(0.55, 1.0, t["brush"][i]) * max(0.0, ndl)
                    tint = (255, 236, 205) if mat != "gold" else (255, 214, 140)
                    c = (c[0] + tint[0] * 0.32 * sp, c[1] + tint[1] * 0.32 * sp,
                         c[2] + tint[2] * 0.32 * sp)
                # where two parts meet: a crease below and right, a lit lip above
                # and left
                if meta is not None and meta[i] is not None:
                    pid = meta[i][0]
                    dn = meta[i + n] if y + 1 < n else None
                    rt = meta[i + 1] if x + 1 < n else None
                    up = meta[i - n] if y > 0 else None
                    lf = meta[i - 1] if x > 0 else None
                    if (dn is not None and dn[0] != pid and not dn[2]) or (
                            rt is not None and rt[0] != pid and not rt[2]):
                        c = mul(c, 0.6)
                    elif (up is not None and up[0] != pid) or (lf is not None and lf[0] != pid):
                        lip = 85.0 if mat in ("metal", "gold", "mail") else 20.0
                        c = (c[0] + lip, c[1] + lip * 0.95, c[2] + lip * 0.85)
                if mat in ("fur", "hair") and (blur[i] < 0.75):
                    a *= min(1.0, 0.35 + 0.95 * t["fur"][i])
            c = grade(c)
            tt = (y - top_y) / span
            c = mul(c, 1.08 - 0.4 * smooth(0.25, 1.05, tt))
            c = mul(c, 0.93 + 0.14 * vnoise((x + y * 0.5) / 3.0, (y - x * 0.5) / 7.0, seed + 5))
            gx = blur[i + 1 if x + 1 < n else i] - blur[i - 1 if x > 0 else i]
            gy = blur[i + n if y + 1 < n else i] - blur[i - n if y > 0 else i]
            gl = math.hypot(gx, gy)
            if gl > 1e-4:
                ex = smooth(0.02, 0.25, gl) * (1.0 - smooth(0.6, 1.0, blur[i]))
                ex_x, ex_y = -gx / gl, -gy / gl
                w = max(0.0, -0.72 * ex_x - 0.69 * ex_y) * ex
                kk = max(0.0, 0.95 * ex_x - 0.3 * ex_y) * ex
                c = (c[0] + 130 * w + 48 * kk, c[1] + 84 * w + 64 * kk, c[2] + 42 * w + 104 * kk)
            # the silhouette: a dark line where the figure meets the floor
            if alpha[i] > 0.2 and (
                    (x > 0 and alpha[i - 1] < 0.1) or (x + 1 < n and alpha[i + 1] < 0.1)
                    or (y > 0 and alpha[i - n] < 0.1) or (y + 1 < n and alpha[i + n] < 0.1)):
                c = mix(c, INK, 0.6)
            out.px[i] = [c[0], c[1], c[2], a]
    return out, blur


def cast_shadow(cv, blur, foot_y=ANCHOR[1], lean=0.55, squash=0.38,
                strength=0.5):
    """The figure's shadow thrown back and to the right across the floor,
    away from the torchlight: each floor pixel looks up the figure point
    whose shadow falls there."""
    n = CELL
    px = cv.px
    for sy in range(TOP[1] - 6, foot_y + 1):
        hgt = (foot_y - sy) / squash
        fy = foot_y - hgt
        if fy < 0:
            continue
        fade = strength * (1.0 - min(1.0, hgt / 110.0)) ** 0.7
        iy = int(fy)
        for sx in range(n):
            fx = sx - lean * hgt
            ix = int(fx)
            if not 0 <= ix < n:
                continue
            a = blur[iy * n + ix] * fade
            if a > 0.01 and diamond_edge(sx + 0.5, sy + 0.5) > -2.0:
                cv.over(sy * n + sx, 4, 4, 10, a)


# How tall a figure stands, as a part of the cell: people and other humanoids
# within HUMAN_HEIGHT, and nothing past MAX_HEIGHT or the cell's sides.
HUMAN_HEIGHT = (0.55, 0.65)
MAX_HEIGHT = 0.7


def figure_scale(letter, col, name):
    """The factor that brings a figure drawn at STAND to its height, from a
    quick unsupersampled sketch of it."""
    k0 = 0.7                                  # small enough that nothing is cut off
    cv = GCanvas()
    cv.state["ss"] = 1
    il.creature(cv.view(scaled_about(STAND, k0, *il.FEET)), letter, col, name)
    top = figure_top(cv)
    xs = [i % CELL for i, p in enumerate(cv.px) if p[3] > 0.3]
    if not xs:
        return 1.0
    h = (ANCHOR[1] - top) / CELL / k0         # the height at STAND
    k = 1.0
    if letter in HUMANOID:
        lo, hi = HUMAN_HEIGHT
        k = lo / h if h < lo else (hi / h if h > hi else 1.0)
    elif h > MAX_HEIGHT:
        k = MAX_HEIGHT / h
    half = max(ANCHOR[0] - min(xs), max(xs) + 1 - ANCHOR[0]) / k0
    if half * k > CELL / 2 - 3:
        k = (CELL / 2 - 3) / half
    return k


def figure_top(fig):
    for y in range(CELL):
        row = fig.px[y * CELL:(y + 1) * CELL]
        if any(p[3] > 0.3 for p in row):
            return float(y)
    return 0.0


# --- the painter ----------------------------------------------------------------

OBJ_ITEM = upright(ITEM_SCALE, (16, 27), (ANCHOR[0], ANCHOR[1] + 4))
OBJ_BIG = upright(3.4, (16, 28), (ANCHOR[0], ANCHOR[1] + 4))


class Painter:
    """key(row) names the tile a glyph shows; render(key) paints it.  Keys
    are plain tuples so worker processes can paint them."""

    def __init__(self, monsters):
        self.monsters = monsters
        self.sprites = {}

    @staticmethod
    def monsters_of(rows):
        out = {}
        for r in rows:
            if int(r["category"]) == MONSTER:
                out.setdefault(r["name"], (il.monster_letter(r), int(r["color"])))
        return out

    def key(self, row):
        cat = int(row["category"])
        name = row["name"]
        pile = "(pile)" in name
        color = int(row["color"])
        if cat in (MONSTER, PET, DETECTED, RIDDEN):
            base = il.dead_name(name, {PET: "tame ", DETECTED: "detected ",
                                       RIDDEN: "ridden "}.get(cat, ""), "")
            return ("mon", cat, il.monster_letter(row), color, base)
        if cat == BODY:
            base = il.dead_name(name, "", " corpse")
            letter, _ = self.monsters.get(base, ("?", color))
            return ("body", letter, color, base, pile)
        if cat == STATUE:
            base = il.dead_name(name, "statue of ", "")
            letter, mcol = self.monsters.get(base, ("?", 7))
            return ("statue", letter, mcol, base, pile)
        if cat == OBJECT:
            ch = chr(int(row["ttychar"]) & 0xFF)
            return ("obj", ch, color, il.dead_name(name, "", ""), pile)
        if cat == CMAP:
            return ("cmap", row["symname"], color, theme_of(name.lower()))
        if cat in (ZAP, EXPLODE, SWALLOW, WARNING):
            return ({ZAP: "zap", EXPLODE: "expl", SWALLOW: "swal", WARNING: "warn"}[cat],
                    row["symname"], color)
        if cat == INVISIBLE:
            return ("invis",)
        if cat == UNEXPLORED:
            return ("unexplored",)
        return ("blank",)

    @staticmethod
    def group(key):
        """Keys that share a figure go to the same worker."""
        if key[0] in ("mon", "body", "statue"):
            k = key[2:5] if key[0] == "mon" else key[1:4]
            return ("fig",) + tuple(k)
        return key

    def render(self, key):
        kind = key[0]
        if kind == "mon":
            _, cat, letter, color, base = key
            return self._monster(letter, color, base, cat)
        if kind == "body":
            return self._body(*key[1:])
        if kind == "statue":
            return self._statue(*key[1:])
        if kind == "obj":
            return self._object(*key[1:])
        if kind == "cmap":
            return terrain(*key[1:])
        row = {"symname": key[1] if len(key) > 1 else "", "color": str(key[2]) if len(key) > 2
               else "7", "name": ""}
        if kind == "zap":
            return from_iso(mi.Painter([])._zap(key[1][2:], key[2]))
        if kind == "expl":
            return from_iso(mi.explosion(row))
        if kind == "swal":
            return from_iso(mi.swallow(row))
        if kind == "warn":
            return from_iso(mi.warning(row))
        if kind == "invis":
            return from_iso(mi.invisible())
        if kind == "unexplored":
            return unexplored()
        # nothing: left transparent, the renderer's background
        return GCanvas()

    def sprite(self, letter, color, name):
        """(its transform, finished figure, blurred alpha) standing on ANCHOR."""
        key = (letter, color, name)
        if key not in self.sprites:
            col = visible(PALETTE[color % 16])
            stand = scaled_about(STAND, figure_scale(letter, col, name.lower()), *il.FEET)
            cv = GCanvas(record=True)
            il.creature(cv.view(stand), letter, col, name.lower())
            self.sprites[key] = (stand,) + finish_figure(
                cv, figure_top(cv), seed=color, body=col,
                base=BODY_MATERIAL.get(letter, "hide"), humanoid=letter in HUMANOID,
                armoured=name in ARMOURED)
        return self.sprites[key]

    def _monster(self, letter, color, base, cat):
        stand, fig, blur = self.sprite(letter, color, base)
        key = ("standing", letter, color, base, cat == DETECTED)
        if key not in self.sprites:
            cv = ground()
            if cat == DETECTED:
                diamond_glow(cv, (80, 200, 240), 8.0)
            cast_shadow(cv, blur)
            contact_shadow(cv)
            cv.layer(fig)
            self.sprites[key] = cv
        cv = self.sprites[key].copy()
        lv = cv.view(stand)
        if cat == RIDDEN:
            il.saddle(lv)
        if cat == PET:
            il.heart(cv.view(upright(2.2, (6.0, 6.0), (20, 18))))
        return cv

    def _piled(self, kind, paint, args, pile):
        """A body or statue tile, painted once for both its plain and its
        pile glyph."""
        key = (kind,) + args
        if key not in self.sprites:
            self.sprites[key] = paint(*args)
        cv = self.sprites[key].copy()
        if pile:
            il.pile_marker(cv.view(upright(2.0, (27, 3), (100, 50))))
        return cv

    def _body(self, letter, color, base, pile):
        return self._piled("body", self._paint_body, (letter, color, base), pile)

    def _statue(self, letter, mcol, base, pile):
        return self._piled("statue", self._paint_statue, (letter, mcol, base), pile)

    def _paint_body(self, letter, color, base):
        """The figure laid on its back on the floor, in a pool of blood."""
        cv = ground()
        flat = cv.view(FLAT)
        il.ball(flat, 17, 18, 11, 8, mul(BLOOD, 0.8), outline=0, gloss=False, alpha=0.75)
        body = GCanvas()
        il.creature(body.view(scaled_about(FLAT, 0.85)), letter,
                    visible(PALETTE[color % 16]), base.lower())
        cv.layer(body.mapped(lambda c: mix(grade(c), (150, 132, 116), 0.3)))
        return cv

    def _paint_statue(self, letter, mcol, base):
        cv = plinth_ground()
        plinth = PLINTH
        stone = (150, 148, 146)
        _, fig, _ = self.sprite(letter, mcol, base)
        fig = fig.mapped(lambda c: mul(stone, 0.3 + 0.85 * lum(c) / 255.0))
        cv.layer(fig, 0, -int(plinth))
        return cv

    def _object(self, ch, color, name, pile):
        col = PALETTE[color % 16]
        cv = ground()
        big = ch in ("`", "0")
        fig = GCanvas(record=True)
        il.object_icon(fig.view(OBJ_BIG if big else OBJ_ITEM), ch, col, name.lower())
        fig, blur = finish_figure(fig, figure_top(fig), ANCHOR[1] + 4, seed=color + 40,
                                  body=visible(col), base=ITEM_MATERIAL.get(ch, "metal"))
        cast_shadow(cv, blur, ANCHOR[1] + 4, strength=0.4)
        contact_shadow(cv, 30 if big else 20, 12 if big else 8, cy=ANCHOR[1] + 3,
                       strength=0.55)
        cv.layer(fig)
        if pile:
            il.pile_marker(cv.view(upright(2.0, (27, 3), (100, 50))))
        return cv


# --- workers --------------------------------------------------------------------

_painter = None


def _init(monsters):
    global _painter
    _painter = Painter(monsters)


def _render_group(keys):
    _painter.sprites.clear()
    return [(k, _painter.render(k).to_bytes()) for k in keys]


def default_jobs():
    env = os.environ.get("GOTHIC_JOBS", "")
    if env.isdigit() and int(env) > 0:
        return int(env)
    return max(1, min(os.cpu_count() or 1, 8))


# --- atlas --------------------------------------------------------------------

def atlas_size(count):
    rows = (count + COLUMNS - 1) // COLUMNS
    return COLUMNS * CELL, max(1, rows) * CELL


def cell_origin(index):
    return (index % COLUMNS) * CELL, (index // COLUMNS) * CELL


def render_all(rows, jobs=None):
    """{key: tile bytes} and each row's key."""
    monsters = Painter.monsters_of(rows)
    painter = Painter(monsters)
    keys = [painter.key(r) for r in rows]
    groups = {}
    for k in keys:
        groups.setdefault(Painter.group(k), [])
        if k not in groups[Painter.group(k)]:
            groups[Painter.group(k)].append(k)
    work = list(groups.values())
    jobs = jobs or default_jobs()
    done = {}
    if jobs <= 1:
        _init(monsters)
        for g in work:
            done.update(_render_group(g))
    else:
        with get_context("spawn").Pool(jobs, _init, (monsters,)) as pool:
            for res in pool.imap(_render_group, work, chunksize=1):
                done.update(res)
    return done, keys


def build(rows, jobs=None):
    """(atlas, cells): each distinct tile is packed once, in order of first
    use, and cells[glyph] names the one that glyph shows."""
    done, keys = render_all(rows, jobs)
    tiles, index, cells = [], {}, [0] * len(rows)
    for r, k in zip(rows, keys):
        data = done[k]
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
        "tileset": "gothic",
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
        "background": list(BACKGROUND),
        "cells": cells,
        "names": [r["name"] for r in rows],
    }
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(data, fh, separators=(",", ":"))


def main(argv):
    args = list(argv[1:])
    jobs = None
    if "--jobs" in args:
        i = args.index("--jobs")
        jobs = int(args[i + 1])
        del args[i:i + 2]
    if len(args) != 2:
        print(__doc__)
        return 2
    rows = read_glyphs(args[0])
    os.makedirs(args[1], exist_ok=True)
    img, cells = build(rows, jobs)
    write_png(os.path.join(args[1], "tiles_gothic.png"), img)
    write_map(os.path.join(args[1], "glyph_map_gothic.json"), rows, cells)
    print("wrote %d glyphs as %d gothic tiles (%dx%d) to %s"
          % (len(rows), max(cells) + 1, img.width, img.height, args[1]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
