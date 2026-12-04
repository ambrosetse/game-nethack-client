#!/usr/bin/env python3
"""Build the "Dungeon" isometric tileset from the RLTiles and Dungeon Crawl packs.

    make_rltiles_iso_tileset.py GLYPHS.tsv OUT_DIR [AI_THEME_DIR]

Writes, in the isometric set's layout and projection (64 px cells, a 64x32
floor diamond whose centre is the anchor, walls 32 px high; see
make_isometric_tileset.py), so map_view_iso.gd draws it unchanged:

    OUT_DIR/tiles_rltiles.png
    OUT_DIR/glyph_map_rltiles.json

Which picture each glyph gets is the table tools/rltiles_iso_map.tsv (its
header explains the source syntax): walls, floors, doors, stairs, fountains,
altars, thrones, statues and the like come from the RLTiles 64x64 isometric
pack (assets/third_party/rltiles-iso64/), cut out of its sheets as they are;
creatures and items come from that pack where it has a close match, else
from the Dungeon Crawl 32x32 tiles (assets/third_party/dungeon-crawl-32x32/),
scaled up by whole pixels and stood upright on the diamond with a shadow;
anything neither pack has is the AI Theme's own figure (tiles_gothic.png in
AI_THEME_DIR, default godot/assets/tiles), lifted off its floor and halved.

Objects are named in the glyph table only by class, so the table lists them
in glyph order (otyp order); the build stops if the counts disagree.

Everything is integer arithmetic on the committed files: the same inputs
always give the same bytes.
"""

import json
import os
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from make_tileset import (  # noqa: E402
    BODY, CMAP, COLUMNS, DETECTED, EXPLODE, INVISIBLE, MONSTER, NOTHING, OBJECT,
    PALETTE, PET, RIDDEN, STATUE, SWALLOW, UNEXPLORED, WARNING, ZAP, read_glyphs,
)
from pngio import Image, decode_png, read_png, write_png  # noqa: E402

ROOT = os.path.dirname(HERE)
ISO_DIR = os.path.join(ROOT, "assets", "third_party", "rltiles-iso64")
DC_ZIP = os.path.join(ROOT, "assets", "third_party", "dungeon-crawl-32x32",
                      "crawl-tiles-Oct-5-2010.zip")
DC_ROOT = "crawl-tiles Oct-5-2010/"
MAP_TSV = os.path.join(HERE, "rltiles_iso_map.tsv")
DOLLS_TSV = os.path.join(HERE, "rltiles_iso_dolls.tsv")
AI_DIR = os.path.join(ROOT, "godot", "assets", "tiles")

CELL = 64
FOOT_W, FOOT_H = 64, 32
ANCHOR = (CELL // 2, CELL - FOOT_H // 2)
WALL_H = 32
BACKGROUND = (10, 10, 14)
MONSTERS = 383                  # monster forms per category block
ROOM_STYLE = "normal"
PET_RED = (230, 40, 60, 255)


# --- pixel helpers --------------------------------------------------------------

def blank():
    return Image(CELL, CELL)


def crop(img, x0, y0, w, h):
    out = Image(w, h)
    for y in range(h):
        o = ((y0 + y) * img.width + x0) * 4
        out.data[y * w * 4:(y + 1) * w * 4] = img.data[o:o + w * 4]
    return out


def copy(img):
    out = Image(img.width, img.height)
    out.data[:] = img.data
    return out


def over(dst, src, dx=0, dy=0, alpha=255):
    """Composite src over dst at (dx, dy), straight alpha, integer maths."""
    for y in range(src.height):
        ty = y + dy
        if ty < 0 or ty >= dst.height:
            continue
        for x in range(src.width):
            tx = x + dx
            if tx < 0 or tx >= dst.width:
                continue
            so = (y * src.width + x) * 4
            sa = src.data[so + 3] * alpha // 255
            if sa == 0:
                continue
            do = (ty * dst.width + tx) * 4
            if sa == 255:
                dst.data[do:do + 3] = src.data[so:so + 3]
                dst.data[do + 3] = 255
                continue
            da = dst.data[do + 3]
            oa = sa + da * (255 - sa) // 255
            for c in range(3):
                dst.data[do + c] = (src.data[so + c] * sa
                                    + dst.data[do + c] * da * (255 - sa) // 255) // oa
            dst.data[do + 3] = oa


def scale_up(img, k):
    out = Image(img.width * k, img.height * k)
    for y in range(img.height * k):
        sy = y // k
        for x in range(img.width * k):
            so = (sy * img.width + x // k) * 4
            do = (y * out.width + x) * 4
            out.data[do:do + 4] = img.data[so:so + 4]
    return out


def halve(img):
    """2x2 box filter, alpha-weighted, for the AI Theme's 128 px cells."""
    w, h = img.width // 2, img.height // 2
    out = Image(w, h)
    d = img.data
    for y in range(h):
        for x in range(w):
            r = g = b = a = 0
            for oy in (0, 1):
                for ox in (0, 1):
                    o = ((2 * y + oy) * img.width + 2 * x + ox) * 4
                    pa = d[o + 3]
                    r += d[o] * pa
                    g += d[o + 1] * pa
                    b += d[o + 2] * pa
                    a += pa
            o = (y * w + x) * 4
            if a:
                out.data[o:o + 4] = bytes((r // a, g // a, b // a, a // 4))
    return out


def mapped(img, fn):
    out = copy(img)
    d = out.data
    for o in range(0, len(d), 4):
        if d[o + 3]:
            d[o:o + 3] = bytes(fn(d[o], d[o + 1], d[o + 2]))
    return out


def lum(r, g, b):
    return (r * 3 + g * 6 + b) // 10


def tinted(img, rgb, amount=150):
    """Recolour towards rgb keeping the shading (amount of 255)."""
    def fn(r, g, b):
        v = lum(r, g, b)
        out = []
        for c, t in zip((r, g, b), rgb):
            want = min(255, v * t // 160)
            out.append((c * (255 - amount) + want * amount) // 255)
        return out
    return mapped(img, fn)


def darkened(img, num, den):
    return mapped(img, lambda r, g, b: (r * num // den, g * num // den, b * num // den))


def greyed(img, stone=(176, 172, 166)):
    """Stone-coloured, keeping shadows (black and translucent pixels) out."""
    out = Image(img.width, img.height)
    d = img.data
    for o in range(0, len(d), 4):
        if d[o + 3] == 255 and d[o] + d[o + 1] + d[o + 2] > 24:
            v = 80 + lum(d[o], d[o + 1], d[o + 2])
            out.data[o:o + 4] = bytes(tuple(min(255, v * c // 255) for c in stone) + (255,))
    return out


def bbox(img):
    xs, ys = [], []
    for y in range(img.height):
        for x in range(img.width):
            if img.data[(y * img.width + x) * 4 + 3]:
                xs.append(x)
                ys.append(y)
    if not xs:
        return None
    return min(xs), min(ys), max(xs), max(ys)


def ellipse(img, cx, cy, rx, ry, rgba):
    """A filled ellipse, its edge pixels at half alpha."""
    for y in range(cy - ry - 1, cy + ry + 2):
        for x in range(cx - rx - 1, cx + rx + 2):
            if not (0 <= x < img.width and 0 <= y < img.height):
                continue
            # inside test in integer units of (rx * ry)^2
            v = ((x - cx) * ry) ** 2 + ((y - cy) * rx) ** 2
            lim = (rx * ry) ** 2
            if v <= lim:
                a = rgba[3] if v * 10 <= lim * 7 else rgba[3] // 2
                dot = Image(1, 1, rgba[:3] + (a,))
                over(img, dot, x, y)


def flat(tile32):
    """A 32 px top-down tile laid on the floor diamond (as make_isometric's FLAT)."""
    out = blank()
    top = (CELL // 2, CELL - FOOT_H)
    for y in range(top[1], CELL):
        for x in range(CELL):
            # inverse of X = u - v + 32, Y = (u + v) / 2 + 32 at pixel centres (x2)
            X2, Y2 = 2 * (x - top[0]) + 1, 2 * (y - top[1]) + 1
            u2, v2 = (X2 + 2 * Y2) // 2, (2 * Y2 - X2) // 2
            u, v = u2 // 2, v2 // 2
            if 0 <= u < tile32.width and 0 <= v < tile32.height:
                so = (v * tile32.width + u) * 4
                out.data[(y * CELL + x) * 4:(y * CELL + x) * 4 + 4] = tile32.data[so:so + 4]
    return out


# --- sources --------------------------------------------------------------------

class Sources:
    def __init__(self, ai_dir):
        self.iso = read_png(os.path.join(ISO_DIR, "64x64.png"))
        self.pack = zipfile.ZipFile(os.path.join(ISO_DIR, "rltiles-pack.zip"))
        self.dc = zipfile.ZipFile(DC_ZIP)
        self.ai_dir = ai_dir
        self._walls, self._dc, self._ai = {}, {}, None

    def iso_tile(self, n):
        return crop(self.iso, (n % 16) * CELL, (n // 16) * CELL, CELL, CELL)

    def wall_tile(self, style, n):
        if style not in self._walls:
            self._walls[style] = decode_png(self.pack.read(style + ".png"), style)
        return crop(self._walls[style], (n % 8) * CELL, (n // 8) * CELL, CELL, CELL)

    def dc_tile(self, path):
        if path not in self._dc:
            self._dc[path] = decode_png(self.dc.read(DC_ROOT + path + ".png"), path)
        return self._dc[path]

    def ai(self):
        """(atlas, glyph map, floor cell) of the AI Theme (the gothic set)."""
        if self._ai is None:
            with open(os.path.join(self.ai_dir, "glyph_map_gothic.json"), encoding="utf-8") as fh:
                gmap = json.load(fh)
            atlas = read_png(os.path.join(self.ai_dir, "tiles_gothic.png"))
            self._ai = (atlas, gmap)
        return self._ai

    def ai_cell(self, glyph):
        atlas, gmap = self.ai()
        t, cols = gmap["tile_size"], gmap["columns"]
        c = gmap["cells"][glyph]
        return crop(atlas, (c % cols) * t, (c // cols) * t, t, t)


def lift(cell, floor):
    """The AI Theme figure in `cell` without the floor it was painted on:
    unchanged floor pixels drop out, uniformly darkened ones become shadow."""
    out = Image(cell.width, cell.height)
    a, f = cell.data, floor.data
    for o in range(0, len(a), 4):
        if a[o:o + 4] == f[o:o + 4]:
            continue
        if f[o + 3] and a[o + 3] == 255:
            fr, fg, fb = f[o], f[o + 1], f[o + 2]
            ar, ag, ab = a[o], a[o + 1], a[o + 2]
            fs, as_ = fr + fg + fb, ar + ag + ab
            if fs > 30 and as_ < fs and all(abs(x * fs - y * as_) <= fs * 12
                                           for x, y in ((ar, fr), (ag, fg), (ab, fb))):
                out.data[o:o + 4] = bytes((0, 0, 0, (fs - as_) * 255 // fs))
                continue
        out.data[o:o + 4] = a[o:o + 4]
    return out


# --- the mapping table ------------------------------------------------------------

def read_map(path=MAP_TSV):
    mons, objs, cmap, expl = [], [], [], []
    with open(path, encoding="utf-8") as fh:
        for ln in fh:
            if ln.startswith("#") or not ln.strip():
                continue
            kind, ident, name, src = ln.rstrip("\n").split("\t")[:4]
            {"mon": mons, "obj": objs, "cmap": cmap, "expl": expl}[kind].append((ident, name, src))
    return mons, objs, cmap, expl


def read_dolls(path=DOLLS_TSV):
    """{(role, "m" or "f"): [player/ layer paths, back to front]}"""
    dolls = {}
    with open(path, encoding="utf-8") as fh:
        for ln in fh:
            if ln.startswith("#") or not ln.strip():
                continue
            role, sex, layers = ln.rstrip("\n").split("\t")[:3]
            dolls[(role, sex)] = ["player/" + p for p in layers.split()]
    return dolls


def parse(src):
    """'dc:path|tint+floor:lair' -> (kind, arg, mods, floor style or None)."""
    floor = None
    if "+" in src:
        src, _, f = src.partition("+")
        floor = f.partition(":")[2] or ROOM_STYLE
    body, _, mods = src.partition("|")
    kind, _, arg = body.partition(":")
    return kind, arg, set(mods.split("|")) if mods else set(), floor


# --- painter -----------------------------------------------------------------------

class Painter:
    def __init__(self, rows, src):
        self.rows = rows
        self.src = src
        self.cache = {}
        self.mons, self.objs, cmap, expl = read_map()
        self.dolls = read_dolls()
        self.expl = [e[2] for e in expl]
        if len(self.mons) != MONSTERS:
            raise SystemExit("rltiles_iso_map.tsv: %d monsters, expected %d" % (len(self.mons), MONSTERS))
        nobj = sum(1 for r in rows if int(r["category"]) == OBJECT and "(pile)" not in r["name"])
        if nobj != len(self.objs):
            raise SystemExit("rltiles_iso_map.tsv lists %d objects, the glyph table has %d"
                             % (len(self.objs), nobj))
        self.cmap = {}
        for sym, name, s in cmap:
            self.cmap[(sym, name)] = s
        self.first = {}
        for r in rows:
            self.first.setdefault(int(r["category"]), int(r["glyph"]))
        # monster number of every creature, corpse and statue glyph, and the
        # object number of every object glyph (piles are a later block of
        # glyphs, offset by object number like the plain ones)
        self.index = {}
        self.female = set()         # creature, corpse and statue glyphs of a second form
        seen = {}
        first_pile = None
        for r in rows:
            cat, g, pile = int(r["category"]), int(r["glyph"]), "(pile)" in r["name"]
            if cat == OBJECT:
                if pile and first_pile is None:
                    first_pile = g
                self.index[g] = g - (first_pile if pile else self.first[OBJECT])
            elif cat in (MONSTER, PET, DETECTED, RIDDEN, BODY, STATUE):
                k = seen.get((cat, pile), 0)
                seen[(cat, pile)] = k + 1
                self.index[g] = k % MONSTERS
                if k // MONSTERS % 2:
                    self.female.add(g)
        self.fallback = set()       # glyphs drawn with an AI Theme cell
        self._floor = {}
        self._ai_floor = None

    def floor(self, style=ROOM_STYLE, dark=False):
        key = (style, dark)
        if key not in self._floor:
            f = self.src.wall_tile(style, 20)
            self._floor[key] = darkened(f, 11, 20) if dark else f
        return copy(self._floor[key])

    def ai_floor(self):
        if self._ai_floor is None:
            g = next(int(r["glyph"]) for r in self.rows
                     if int(r["category"]) == CMAP and r["symname"] == "S_room")
            self._ai_floor = self.src.ai_cell(g)
        return self._ai_floor

    def ai_figure(self, glyph):
        return halve(lift(self.src.ai_cell(glyph), self.ai_floor()))

    # creatures

    def figure(self, mon, color, glyph):
        """(64 px figure with its own shadow, from the AI Theme?) for monster number mon;
        player roles (doll:ROLE) get their female figure on female glyphs."""
        kind, arg, mods, _ = parse(self.mons[mon][2])
        sex = "f" if kind == "doll" and glyph in self.female else "m"
        key = ("fig", mon, color, sex)
        if key in self.cache:
            return self.cache[key]
        ai = False
        if kind == "iso":
            fig = self.src.iso_tile(int(arg))
        elif kind == "dc":
            t = self.src.dc_tile(arg)
            if "tint" in mods:
                t = tinted(t, PALETTE[color % 16])
            fig = stand(t)
        elif kind == "doll":
            fig = stand(self.doll(arg, sex))
        else:
            fig = self.ai_figure(self.first[MONSTER] + mon)
            ai = True
        self.cache[key] = (fig, ai)
        return self.cache[key]

    def doll(self, role, sex):
        """The 32 px figure for a player role, its Crawl doll layers drawn in order."""
        layers = self.dolls.get((role, sex))
        if not layers:
            raise SystemExit("rltiles_iso_dolls.tsv has no %s %s" % (role, sex))
        t = self.src.dc_tile(layers[0])
        out = Image(t.width, t.height)
        for path in layers:
            over(out, self.src.dc_tile(path))
        return out

    def mon_index(self, glyph, cat):
        return self.index[glyph]

    def creature(self, glyph, cat, color):
        mon = self.mon_index(glyph, cat)
        fig, ai = self.figure(mon, color, glyph)
        if ai:
            self.fallback.add(glyph)
        cv = self.floor()
        if cat == DETECTED:
            ellipse(cv, ANCHOR[0], ANCHOR[1], 26, 13, (80, 230, 255, 90))
        over(cv, fig)
        if cat == PET:
            heart(cv, 6, 6)
        if cat == RIDDEN:
            ellipse(cv, ANCHOR[0], ANCHOR[1] - 18, 7, 3, (120, 70, 30, 255))
        return cv

    def body(self, glyph, color, pile):
        mon = self.mon_index(glyph, BODY)
        fig, ai = self.figure(mon, color, glyph)
        if ai:
            self.fallback.add(glyph)
        cv = self.floor()
        ellipse(cv, ANCHOR[0], ANCHOR[1] + 2, 18, 7, (110, 12, 18, 200))
        box = bbox(fig)
        if box:
            fig = crop(fig, box[0], box[1], box[2] - box[0] + 1, box[3] - box[1] + 1)
            # laid down: squashed to under half its height, darkened
            h = max(1, fig.height * 2 // 5)
            low = Image(fig.width, h)
            for y in range(h):
                sy = y * fig.height // h
                low.data[y * fig.width * 4:(y + 1) * fig.width * 4] = \
                    fig.data[sy * fig.width * 4:(sy + 1) * fig.width * 4]
            low = mapped(low, lambda r, g, b: (r * 3 // 4, g * 3 // 5, b * 3 // 5))
            over(cv, low, (CELL - low.width) // 2, ANCHOR[1] + 4 - low.height)
        if pile:
            pile_marker(cv)
        return cv

    def statue(self, glyph, pile):
        mon = self.mon_index(glyph, STATUE)
        fig, ai = self.figure(mon, 7, glyph)
        if ai:
            self.fallback.add(glyph)
        cv = self.floor()
        slab(cv)
        over(cv, greyed(fig), 0, -4)
        if pile:
            pile_marker(cv)
        return cv

    # objects

    def obj(self, glyph, color, pile):
        _, name, s = self.objs[self.index[glyph]]
        kind, arg, mods, _ = parse(s)
        cv = self.floor()
        if kind == "iso":
            over(cv, self.src.iso_tile(int(arg)))
        elif kind == "dc":
            t = self.src.dc_tile(arg)
            if "tint" in mods:
                t = tinted(t, PALETTE[color % 16])
            big = name.endswith("boulder")
            if big:
                t = scale_up(t, 2)
            box = bbox(t) or (0, 0, t.width - 1, t.height - 1)
            bx = (box[0] + box[2] + 1) // 2
            ellipse(cv, ANCHOR[0], ANCHOR[1] + 4, 16 if big else 9, 6 if big else 3, (0, 0, 0, 100))
            over(cv, t, ANCHOR[0] - bx, ANCHOR[1] + 6 - box[3])
        else:
            self.fallback.add(glyph)
            over(cv, self.ai_figure(glyph))
        if pile:
            pile_marker(cv)
        return cv

    # terrain

    def terrain(self, row):
        sym, name = row["symname"], row["name"]
        s = self.cmap.get((sym, name))
        if s is None:
            raise SystemExit("rltiles_iso_map.tsv has no row for %s %s" % (sym, name))
        return self.draw_source(s, int(row["glyph"]), int(row["color"]))

    def draw_source(self, s, glyph, color):
        kind, arg, mods, floor = parse(s)
        cv = self.floor(floor) if floor else blank()
        if kind == "blank":
            return cv
        if kind == "gothic":
            self.fallback.add(glyph)
            return halve(self.src.ai_cell(glyph))
        if kind == "iso":
            t = self.src.iso_tile(int(arg))
        elif kind == "wall":
            style, _, n = arg.partition(":")
            t = self.src.wall_tile(style, int(n))
        elif kind == "floor":
            t = self.src.wall_tile(arg, 20)
        elif kind == "flat":
            d = self.src.dc_tile(arg)
            t = self.floor()
            over(t, flat(d))
        elif kind == "dc":
            d = self.src.dc_tile(arg)
            t = blank()
            over(t, scale_up(d, 2), (CELL - 2 * d.width) // 2, CELL - 2 * d.height - 4)
        else:
            raise SystemExit("unknown source %r" % s)
        if "tint" in mods:
            t = tinted(t, PALETTE[color % 16])
        if "dark" in mods:
            t = darkened(t, 11, 20)
        if "engraved" in mods:
            engrave(t)
        over(cv, t)
        return cv

    def explosion(self, row):
        g = int(row["glyph"])
        k, pos = divmod(g - self.first[EXPLODE], 9)
        kind, arg, _, _ = parse(self.expl[k])
        n = int(arg)
        if n in (169, 172):                     # fire and frost come in three sizes
            n += 1 if pos == 4 else (0 if pos % 2 else -1)
        return self.src.iso_tile(n)

    # dispatch

    def cell(self, row):
        cat = int(row["category"])
        g = int(row["glyph"])
        color = int(row["color"])
        pile = "(pile)" in row["name"]
        if cat in (MONSTER, PET, DETECTED, RIDDEN):
            key = ("c", cat, self.mon_index(g, cat), color, g in self.female)
            return self._cached(key, g, lambda: self.creature(g, cat, color))
        if cat == BODY:
            key = ("b", self.mon_index(g, BODY), color, pile, g in self.female)
            return self._cached(key, g, lambda: self.body(g, color, pile))
        if cat == STATUE:
            key = ("s", self.mon_index(g, STATUE), pile, g in self.female)
            return self._cached(key, g, lambda: self.statue(g, pile))
        if cat == OBJECT:
            return self._cached(("o", g), g, lambda: self.obj(g, color, pile))
        if cat == CMAP:
            return self._cached(("t", row["symname"], row["name"]), g, lambda: self.terrain(row))
        if cat == EXPLODE:
            return self._cached(("x", g), g, lambda: self.explosion(row))
        if cat in (UNEXPLORED, NOTHING):
            return self._cached(("blank",), g, blank)
        # zaps, swallowing, warnings and the remembered unseen monster
        assert cat in (ZAP, SWALLOW, WARNING, INVISIBLE), cat
        self.fallback.add(g)
        return self._cached(("ai", g), g, lambda: halve(self.src.ai_cell(g)))

    def _cached(self, key, glyph, make):
        if key not in self.cache:
            before = set(self.fallback)
            self.cache[key] = (bytes(make().data), self.fallback - before)
        data, fell = self.cache[key]
        if fell:
            self.fallback.add(glyph)
        return data


def stand(t):
    """A 32 px Dungeon Crawl figure scaled 2x and stood on the diamond, with a shadow."""
    fig = blank()
    box = bbox(t)
    lift_px = min(8, 2 * box[1]) if box else 0
    ellipse(fig, CELL // 2, min(CELL - 6, 2 * (box[3] if box else 30) - lift_px - 1),
            15, 5, (0, 0, 0, 110))
    over(fig, scale_up(t, 2), (CELL - 2 * t.width) // 2, CELL - 2 * t.height - lift_px)
    return fig


def heart(img, x, y):
    for dy, row in enumerate(("0110110", "1111111", "1111111", "0111110", "0011100", "0001000")):
        for dx, ch in enumerate(row):
            if ch == "1":
                img.set(x + dx, y + dy, PET_RED)


def pile_marker(img):
    for dx, dy in ((0, 0), (4, 0), (8, 0), (2, -3), (6, -3), (4, -6)):
        ellipse(img, CELL - 14 + dx, 16 + dy, 1, 1, (235, 205, 80, 255))


def slab(img):
    """A low stone plinth on the diamond for statues."""
    top, side = (150, 150, 158, 255), (96, 96, 104, 255)
    cx, cy = ANCHOR
    for y in range(-10, 11):
        half = (10 - abs(y)) * 2
        for x in range(-half, half + 1):
            img.set(cx + x, cy + y - 4, top)
    for x in range(-20, 21):
        for k in range(4):
            yy = cy + (10 - abs(x) // 2) - 4 + k + 1
            img.set(cx + x, yy, side)


def engrave(img):
    for x0, y0, n in ((22, 44, 10), (30, 50, 8), (36, 46, 7)):
        for k in range(n):
            img.set(x0 + k, y0 + (k % 3 == 0), (210, 205, 190, 255))


# --- atlas ----------------------------------------------------------------------------

def build(rows, ai_dir=AI_DIR):
    painter = Painter(rows, Sources(ai_dir))
    tiles, index, cells = [], {}, [0] * len(rows)
    for r in rows:
        data = painter.cell(r)
        if data not in index:
            index[data] = len(tiles)
            tiles.append(data)
        cells[int(r["glyph"])] = index[data]
    rows_n = (len(tiles) + COLUMNS - 1) // COLUMNS
    img = Image(COLUMNS * CELL, max(1, rows_n) * CELL)
    stride = CELL * 4
    for i, data in enumerate(tiles):
        x, y = (i % COLUMNS) * CELL, (i // COLUMNS) * CELL
        for ty in range(CELL):
            o = ((y + ty) * img.width + x) * 4
            img.data[o:o + stride] = data[ty * stride:(ty + 1) * stride]
    return img, cells, sorted(painter.fallback)


def write_map(path, rows, cells, fallback):
    data = {
        "tileset": "rltiles",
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
        "fallback": fallback,
    }
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(data, fh, separators=(",", ":"))


def main(argv):
    if len(argv) not in (3, 4):
        print(__doc__)
        return 2
    rows = read_glyphs(argv[1])
    os.makedirs(argv[2], exist_ok=True)
    img, cells, fallback = build(rows, argv[3] if len(argv) == 4 else AI_DIR)
    write_png(os.path.join(argv[2], "tiles_rltiles.png"), img)
    write_map(os.path.join(argv[2], "glyph_map_rltiles.json"), rows, cells, fallback)
    print("wrote %d glyphs as %d tiles (%dx%d) to %s; %d glyphs use AI Theme cells"
          % (len(rows), max(cells) + 1, img.width, img.height, argv[2], len(fallback)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
