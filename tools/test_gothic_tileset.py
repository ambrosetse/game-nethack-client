"""Tests for make_gothic_tileset.py.

    python3 -m unittest discover -s tools -p "test_*.py"

The gothic set must be deterministic whatever number of worker processes
paints it (CI compares a fresh regeneration with the committed files), cover
every glyph through its glyph map, use the isometric set's projection so the
same renderer draws it, fit a GPU texture, and draw each kind of thing the way
that renderer expects: floors inside the diamond, walls and figures rising
above it.  It must also look the part: torch-lit back corners, lit floors
warmer than dark ones, unseen squares a cold near-black.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
from pngio import read_png  # noqa: E402
from make_tileset import NOTHING, UNEXPLORED  # noqa: E402
from test_illustrated_tileset import GLYPHS, sample_of_real_table  # noqa: E402
from test_illustrated_tileset import write_tsv  # noqa: E402
from test_isometric_tileset import CREATURES, DOORS, OTHER_TERRAIN, ROOM, WALLS  # noqa: E402

SCRIPT = os.path.join(TOOLS, "make_gothic_tileset.py")
ISO_SCRIPT = os.path.join(TOOLS, "make_isometric_tileset.py")

DARKROOM = ("100", "0", "46", "8", "S_darkroom", "dark part of a room")
BLANKS = [("191", "8", "32", "13", "S_unexplored", "unexplored"),
          ("190", "8", "32", "14", "S_nothing", "nothing")]
SAMPLE = [ROOM] + WALLS + DOORS + OTHER_TERRAIN + CREATURES + [DARKROOM] + BLANKS


def generate(rows, out, jobs=1, script=SCRIPT):
    tsv = os.path.join(out, "GLYPHS.tsv")
    write_tsv(tsv, rows)
    subprocess.run([sys.executable, script, tsv, out] +
                   (["--jobs", str(jobs)] if script == SCRIPT else []),
                   check=True, stdout=subprocess.DEVNULL)
    name = "gothic" if script == SCRIPT else "isometric"
    with open(os.path.join(out, "glyph_map_%s.json" % name), "rb") as fh:
        js = fh.read()
    with open(os.path.join(out, "tiles_%s.png" % name), "rb") as fh:
        png = fh.read()
    return js, png


class Atlas:
    """A generated atlas: its glyph map and pixel access by glyph."""

    def __init__(self, out, name="gothic"):
        with open(os.path.join(out, "glyph_map_%s.json" % name), encoding="utf-8") as fh:
            self.gmap = json.load(fh)
        self.img = read_png(os.path.join(out, "tiles_%s.png" % name))
        self.tile = self.gmap["tile_size"]
        self.cols = self.gmap["columns"]

    def raw(self, g):
        c, t, w = self.gmap["cells"][g], self.tile, self.img.width
        x0, y0 = (c % self.cols) * t, (c // self.cols) * t
        return b"".join(bytes(self.img.data[((y0 + y) * w + x0) * 4:
                                            ((y0 + y) * w + x0 + t) * 4]) for y in range(t))

    def pixels(self, g, threshold=16):
        """(x, y, (r, g, b)) of the opaque pixels of glyph g's cell."""
        data, t = self.raw(g), self.tile
        return [(i % t, i // t, tuple(data[i * 4:i * 4 + 3])) for i in range(t * t)
                if data[i * 4 + 3] > threshold]


class GothicTilesetTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.dirs = [tempfile.mkdtemp(), tempfile.mkdtemp()]
        cls.js1, cls.png1 = generate(SAMPLE, cls.dirs[0], jobs=1)
        cls.js2, cls.png2 = generate(SAMPLE, cls.dirs[1], jobs=2)
        cls.atlas = Atlas(cls.dirs[0])

    @classmethod
    def tearDownClass(cls):
        for d in cls.dirs:
            shutil.rmtree(d, ignore_errors=True)

    def glyph(self, row):
        return SAMPLE.index(row)

    def check_covered(self, rows, out, js):
        data = json.loads(js)
        self.assertEqual(data["count"], len(rows))
        self.assertEqual(len(data["cells"]), len(rows), "every glyph needs a cell")
        img = read_png(os.path.join(out, "tiles_gothic.png"))
        tile, cols = data["tile_size"], data["columns"]
        self.assertEqual(img.width, cols * tile)
        grid = (img.width // tile) * (img.height // tile)
        for g, cell in enumerate(data["cells"]):
            self.assertTrue(0 <= cell < grid, "glyph %d: cell %d outside" % (g, cell))
            if int(rows[g][3]) in (UNEXPLORED, NOTHING):
                continue
            x0, y0 = (cell % cols) * tile, (cell // cols) * tile
            n = sum(1 for y in range(y0, y0 + tile, 2) for x in range(x0, x0 + tile, 2)
                    if img.data[(y * img.width + x) * 4 + 3])
            self.assertGreater(n, 64 * 64 // 8 // 4,
                               "glyph %d (%s) is nearly empty" % (g, rows[g][5]))

    def test_same_bytes_whatever_the_worker_count(self):
        self.assertEqual(self.js1, self.js2, "glyph map differs between runs")
        self.assertEqual(self.png1, self.png2, "atlas differs with two workers")

    def test_sample_is_covered(self):
        self.check_covered(SAMPLE, self.dirs[0], self.js1)

    def test_each_distinct_tile_is_packed_once(self):
        cells = self.atlas.gmap["cells"]
        self.assertEqual(sorted(set(cells)), list(range(max(cells) + 1)),
                         "cells are packed densely from 0")
        firsts = {c: g for g, c in reversed(list(enumerate(cells)))}
        self.assertEqual(len({self.atlas.raw(g) for g in firsts.values()}), len(firsts),
                         "a tile is stored twice")

    def test_same_projection_as_the_isometric_set(self):
        """map_view_iso.gd draws either set: the geometry fields agree up to
        the cell size."""
        with tempfile.TemporaryDirectory() as d:
            generate([ROOM], d, script=ISO_SCRIPT)
            iso = Atlas(d, "isometric").gmap
        g = self.atlas.gmap
        self.assertEqual(g["tileset"], "gothic")
        k = g["tile_size"] / iso["tile_size"]
        self.assertGreaterEqual(k, 1)
        for key in ("cell_size", "anchor", "step_x", "step_y"):
            self.assertEqual(g[key], [v * k for v in iso[key]], key)
        self.assertEqual(g["footprint"]["size"], [v * k for v in iso["footprint"]["size"]])
        self.assertEqual(g["footprint"]["origin"], [v * k for v in iso["footprint"]["origin"]])
        for key in ("projection", "draw_order", "floor_in_sprites", "columns"):
            self.assertEqual(g[key], iso[key], key)
        self.assertNotIn("background", iso, "the bright set keeps the default background")
        bg = g["background"]
        self.assertEqual(len(bg), 3)
        self.assertTrue(sum(bg) < 60 and bg[2] > bg[0], "background is a cold near-black")
        self.assertEqual(g["wall_height"], iso["wall_height"] * k)

    def test_full_atlas_fits_a_gpu_texture(self):
        sys.path.insert(0, TOOLS)
        import make_gothic_tileset as mg
        # every glyph of the real table drawn distinct is the worst case
        w, h = mg.atlas_size(10000)
        self.assertLessEqual(max(w, h), 16384)

    def test_floor_lies_inside_the_diamond(self):
        g = self.atlas.gmap
        ax, ay = g["anchor"]
        fw, fh = g["footprint"]["size"]
        for row in (ROOM, DARKROOM, OTHER_TERRAIN[8], OTHER_TERRAIN[6]):
            px = self.atlas.pixels(self.glyph(row))
            self.assertGreater(len(px), fw * fh // 2 * 0.95, "%s fills its diamond" % row[4])
            # floors bleed a pixel past the diamond so neighbours overlap
            for x, y, _ in px:
                inside = abs(x + 0.5 - ax) / (fw / 2) + abs(y + 0.5 - ay) / (fh / 2)
                self.assertLessEqual(inside, 1.1, "%s pixel (%d, %d) outside" % (row[4], x, y))

    def test_walls_rise_and_differ_by_shape(self):
        g = self.atlas.gmap
        top = g["footprint"]["origin"][1]
        for row in WALLS:
            above = [p for p in self.atlas.pixels(self.glyph(row))
                     if p[1] < top - g["wall_height"] // 2]
            self.assertTrue(above, "%s does not rise above the floor" % row[4])
        shapes = {self.atlas.raw(self.glyph(r)) for r in WALLS}
        self.assertEqual(len(shapes), len(WALLS), "every wall piece has its own shape")

    def test_torches_light_the_back_corners_of_a_room(self):
        def warm_light(row):
            return sum(1 for _, _, (r, g, b) in self.atlas.pixels(self.glyph(row))
                       if r > 200 and r > b + 60)
        for s in ("S_tlcorn", "S_trcorn", "S_blcorn"):
            row = next(r for r in WALLS if r[4] == s)
            self.assertGreater(warm_light(row), 20, "%s has no torch" % s)
        for s in ("S_vwall", "S_hwall", "S_brcorn"):
            row = next(r for r in WALLS if r[4] == s)
            self.assertEqual(warm_light(row), 0, "%s has a torch" % s)

    def test_lit_floor_is_warmer_and_brighter_than_dark(self):
        def mean(row):
            px = self.atlas.pixels(self.glyph(row), threshold=250)
            n = float(len(px))
            return [sum(p[2][k] for p in px) / n for k in range(3)]
        lit, dark = mean(ROOM), mean(DARKROOM)
        self.assertGreater(sum(lit), 1.5 * sum(dark))
        self.assertGreater(lit[0] - lit[2], 5, "lit floor is warm")
        self.assertGreater(dark[2] - dark[0], 0, "dark floor is cold")

    def test_unexplored_is_dark_and_nothing_is_clear(self):
        unexplored = self.atlas.pixels(self.glyph(BLANKS[0]), threshold=250)
        self.assertGreater(len(unexplored), 64 * 32 * 0.9)
        self.assertTrue(all(sum(c) < 120 and c[2] >= c[0] for _, _, c in unexplored),
                        "unexplored squares are a cold near-black")
        self.assertEqual(self.atlas.pixels(self.glyph(BLANKS[1]), threshold=0), [])

    def test_doors_differ_by_state_and_wall(self):
        self.assertEqual(len({self.atlas.raw(self.glyph(r)) for r in DOORS}), len(DOORS))

    def test_creatures_and_items_stand_on_the_diamond(self):
        top = self.atlas.gmap["footprint"]["origin"][1]
        for row in CREATURES:
            above = [p for p in self.atlas.pixels(self.glyph(row)) if p[1] < top - 8]
            self.assertTrue(above, "%s does not stand up from the floor" % row[5])

    def test_people_stand_within_their_height_and_nothing_is_cut_off(self):
        import make_gothic_tileset as mg
        painter = mg.Painter({})
        lo, hi = mg.HUMAN_HEIGHT
        for letter, color, name in (("@", 7, "valkyrie"), ("@", 1, "samurai"),
                                    ("G", 5, "gnome lord"), ("h", 1, "dwarf"),
                                    ("T", 2, "troll"), ("H", 1, "hill giant"),
                                    ("D", 1, "red dragon"), ("d", 3, "jackal")):
            _, fig, _ = painter.sprite(letter, color, name)
            top = mg.figure_top(fig)
            self.assertGreater(top, 0, "%s is cut off at the top" % name)
            if letter in mg.HUMANOID:
                h = (mg.ANCHOR[1] - top) / mg.CELL
                # measured from an unsupersampled sketch, so a little slack
                self.assertTrue(lo - 0.03 <= h <= hi + 0.03,
                                "%s stands %.2f of the cell" % (name, h))

    def test_parts_get_their_own_materials(self):
        import make_gothic_tileset as mg
        import make_illustrated_tileset as il
        from make_tileset import PALETTE
        for letter, color, name, want in (
                ("@", 7, "valkyrie", {"mail", "skin", "metal"}),
                ("@", 4, "wizard", {"cloth", "skin"}),
                ("f", 15, "kitten", {"fur"}), (":", 3, "newt", {"scale"}),
                ("a", 3, "giant ant", {"chitin"}), ("Z", 7, "kobold zombie", {"rot"})):
            cv = mg.GCanvas(record=True)
            col = il.visible(PALETTE[color])
            il.creature(cv.view(mg.STAND), letter, col, name)
            mats = set(mg.figure_materials(cv, col, mg.BODY_MATERIAL.get(letter, "hide"),
                                           letter in mg.HUMANOID, name in mg.ARMOURED))
            self.assertTrue(want <= mats, "%s has %s, wants %s" % (name, mats, want))

    def test_no_image_is_read(self):
        with open(SCRIPT, encoding="utf-8") as fh:
            src = fh.read()
        for word in ("read_png", "open(", "PIL", "imread"):
            if word == "open(":
                # the glyph map is the only file it writes, and it reads none
                self.assertEqual(src.count("open("), 1, "the generator opens a file")
            else:
                self.assertNotIn(word, src)

    @unittest.skipUnless(os.path.exists(GLYPHS), "build/GLYPHS.tsv not dumped")
    def test_every_symbol_of_the_real_table(self):
        rows = sample_of_real_table()
        with tempfile.TemporaryDirectory() as d:
            js, _ = generate(rows, d, jobs=0)
            self.check_covered(rows, d, js)


if __name__ == "__main__":
    unittest.main()
