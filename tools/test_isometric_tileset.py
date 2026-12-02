"""Tests for make_isometric_tileset.py.

    python3 -m unittest discover -s tools -p "test_*.py"

The tileset must be deterministic (CI compares a fresh regeneration with the
committed files), cover every glyph through its glyph map, record where the
diamond sits, and draw each kind of thing the way an isometric renderer
expects: floors inside the diamond, walls and figures rising above it.
"""

import json
import os
import subprocess
import sys
import tempfile
import unittest

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
from pngio import read_png  # noqa: E402
from make_tileset import NOTHING, UNEXPLORED  # noqa: E402
from test_illustrated_tileset import (  # noqa: E402
    GLYPHS, sample_of_real_table, write_tsv,
)

SCRIPT = os.path.join(TOOLS, "make_isometric_tileset.py")

ROOM = ("100", "7", "46", "8", "S_room", "floor of a room")
WALLS = [("101", "7", str(ord("|")), "8", "S_" + s, "wall") for s in (
    "vwall", "hwall", "tlcorn", "trcorn", "blcorn", "brcorn",
    "crwall", "tuwall", "tdwall", "tlwall", "trwall")]
DOORS = [
    ("110", "3", str(ord(".")), "8", "S_ndoor", "doorway"),
    ("111", "3", str(ord("-")), "8", "S_vodoor", "open door"),
    ("112", "3", str(ord("|")), "8", "S_hodoor", "open door"),
    ("113", "3", str(ord("+")), "8", "S_vcdoor", "closed door"),
    ("114", "3", str(ord("+")), "8", "S_hcdoor", "closed door"),
]
OTHER_TERRAIN = [
    ("120", "7", str(ord("<")), "8", "S_upstair", "staircase up"),
    ("121", "7", str(ord(">")), "8", "S_dnstair", "staircase down"),
    ("122", "12", str(ord("{")), "8", "S_fountain", "fountain"),
    ("123", "7", str(ord("_")), "8", "S_altar", "altar"),
    ("124", "11", str(ord("\\")), "8", "S_throne", "opulent throne"),
    ("125", "2", str(ord("#")), "8", "S_tree", "tree"),
    ("126", "4", str(ord("}")), "8", "S_pool", "water"),
    ("127", "1", str(ord("}")), "8", "S_lava", "molten lava"),
    ("128", "7", str(ord("#")), "8", "S_corr", "corridor"),
    ("129", "1", str(ord("^")), "8", "S_bear_trap", "bear trap"),
    ("130", "7", str(ord("^")), "8", "S_pit", "pit"),
]
CREATURES = [
    ("200", "5", str(ord("@")), "0", "S_HUMAN", "wizard"),
    ("201", "15", str(ord("d")), "1", "S_DOG", "tame little dog"),
    ("202", "1", str(ord("a")), "0", "S_ANT", "fire ant"),
    ("300", "6", str(ord(")")), "7", "S_weapon", "long sword"),
    ("301", "1", str(ord("!")), "7", "S_potion", "ruby potion"),
]
SAMPLE = [ROOM] + WALLS + DOORS + OTHER_TERRAIN + CREATURES


class IsometricTilesetTest(unittest.TestCase):
    def generate(self, rows, out):
        tsv = os.path.join(out, "GLYPHS.tsv")
        write_tsv(tsv, rows)
        subprocess.run([sys.executable, SCRIPT, tsv, out], check=True,
                       stdout=subprocess.DEVNULL)
        with open(os.path.join(out, "glyph_map_isometric.json"), "rb") as fh:
            js = fh.read()
        with open(os.path.join(out, "tiles_isometric.png"), "rb") as fh:
            png = fh.read()
        return js, png

    def load(self, rows):
        """(glyph map, cell(g) -> list of (x, y, alpha) for opaque pixels,
        cell bytes(g))."""
        out = tempfile.mkdtemp()
        self.addCleanup(lambda: __import__("shutil").rmtree(out, ignore_errors=True))
        js, _ = self.generate(rows, out)
        gmap = json.loads(js)
        img = read_png(os.path.join(out, "tiles_isometric.png"))
        tile, cols = gmap["tile_size"], gmap["columns"]

        def raw(g):
            c = gmap["cells"][g]
            x0, y0 = (c % cols) * tile, (c // cols) * tile
            return b"".join(bytes(img.data[((y0 + y) * img.width + x0) * 4:
                                           ((y0 + y) * img.width + x0 + tile) * 4])
                            for y in range(tile))

        def opaque(g, threshold=16):
            data = raw(g)
            return [(i % tile, i // tile) for i in range(tile * tile)
                    if data[i * 4 + 3] > threshold]

        return gmap, opaque, raw

    def check_rows(self, rows):
        with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
            js1, png1 = self.generate(rows, a)
            js2, png2 = self.generate(rows, b)
            self.assertEqual(js1, js2, "glyph map differs between runs")
            self.assertEqual(png1, png2, "atlas differs between runs")
            data = json.loads(js1)
            self.assertEqual(data["count"], len(rows))
            self.assertEqual(len(data["cells"]), len(rows), "every glyph needs a cell")
            img = read_png(os.path.join(a, "tiles_isometric.png"))
            tile, cols = data["tile_size"], data["columns"]
            self.assertEqual(img.width, cols * tile)
            grid = (img.width // tile) * (img.height // tile)
            for g, cell in enumerate(data["cells"]):
                self.assertTrue(0 <= cell < grid, "glyph %d: cell %d outside" % (g, cell))
                if int(rows[g][3]) in (UNEXPLORED, NOTHING):
                    continue  # left transparent for the renderer's background
                x0, y0 = (cell % cols) * tile, (cell // cols) * tile
                n = sum(1 for y in range(y0, y0 + tile) for x in range(x0, x0 + tile)
                        if img.data[(y * img.width + x) * 4 + 3])
                # the illustrated test's floor in pixels: a thrown boomerang
                # fills little of the larger cell, and should
                self.assertGreater(n, 32 * 32 // 8,
                                   "glyph %d (%s) is nearly empty" % (g, rows[g][5]))

    def test_sample_is_deterministic_and_covered(self):
        self.check_rows(SAMPLE)

    def test_each_distinct_tile_is_packed_once(self):
        # rows that draw the same tile share a cell, and no two cells match
        rows = [CREATURES[0], CREATURES[0], ROOM, CREATURES[3], ROOM]
        gmap, _, raw = self.load(rows)
        cells = gmap["cells"]
        self.assertEqual(cells[0], cells[1])
        self.assertEqual(cells[2], cells[4])
        self.assertEqual(sorted(set(cells)), list(range(max(cells) + 1)),
                         "cells are packed densely from 0")
        firsts = {c: g for g, c in reversed(list(enumerate(cells)))}
        self.assertEqual(len({raw(g) for g in firsts.values()}), len(firsts),
                         "a tile is stored twice")

    def test_map_records_the_geometry(self):
        gmap, _, _ = self.load([ROOM])
        self.assertEqual(gmap["tileset"], "isometric")
        self.assertEqual(gmap["projection"], "isometric")
        tile = gmap["tile_size"]
        self.assertEqual(gmap["cell_size"], [tile, tile], "tile_atlas.gd needs square cells")
        fw, fh = gmap["footprint"]["size"]
        ox, oy = gmap["footprint"]["origin"]
        self.assertEqual(fw, 2 * fh, "2:1 diamond")
        self.assertLessEqual(ox + fw, tile)
        self.assertLessEqual(oy + fh, tile)
        self.assertEqual(gmap["anchor"], [ox + fw // 2, oy + fh // 2],
                         "anchor is the diamond's centre")
        self.assertEqual(gmap["step_x"], [fw // 2, fh // 2])
        self.assertEqual(gmap["step_y"], [-(fw // 2), fh // 2])
        self.assertGreater(gmap["wall_height"], 0)
        for key in ("columns", "count", "cells", "names"):
            self.assertIn(key, gmap, "tile_atlas.gd reads %s" % key)

    def test_floor_lies_inside_the_diamond(self):
        gmap, opaque, _ = self.load([ROOM, OTHER_TERRAIN[6], OTHER_TERRAIN[8]])
        ax, ay = gmap["anchor"]
        fw, fh = gmap["footprint"]["size"]
        for g in range(3):
            px = opaque(g)
            self.assertGreater(len(px), fw * fh // 2 * 0.9, "floor %d fills its diamond" % g)
            for x, y in px:
                inside = abs(x + 0.5 - ax) / (fw / 2) + abs(y + 0.5 - ay) / (fh / 2)
                self.assertLessEqual(inside, 1.08, "floor %d pixel (%d, %d) outside" % (g, x, y))

    def test_walls_rise_and_differ_by_shape(self):
        gmap, opaque, raw = self.load(WALLS)
        top = gmap["footprint"]["origin"][1]
        for g, row in enumerate(WALLS):
            above = [p for p in opaque(g) if p[1] < top - gmap["wall_height"] // 2]
            self.assertTrue(above, "%s does not rise above the floor" % row[4])
        shapes = {raw(g) for g in range(len(WALLS))}
        self.assertEqual(len(shapes), len(WALLS), "every wall piece has its own shape")

    def test_doors_differ_by_state_and_wall(self):
        _, _, raw = self.load(DOORS)
        self.assertEqual(len({raw(g) for g in range(len(DOORS))}), len(DOORS))

    def test_creatures_and_items_stand_on_the_diamond(self):
        gmap, opaque, _ = self.load(CREATURES)
        top = gmap["footprint"]["origin"][1]
        for g, row in enumerate(CREATURES):
            px = opaque(g)
            self.assertTrue([p for p in px if p[1] < top],
                            "%s does not stand up from the floor" % row[5])

    def test_class_letter_is_not_drawn(self):
        # '1' and '2' are not monster classes: with the same name and colour
        # their tiles can differ only if the letter itself is drawn.
        rows = [("125", "2", str(ord("1")), "0", "S_BLOB", "acid blob"),
                ("125", "2", str(ord("2")), "0", "S_BLOB", "acid blob"),
                ("125", "2", str(ord("1")), "1", "S_BLOB", "tame acid blob"),
                ("125", "2", str(ord("2")), "1", "S_BLOB", "tame acid blob")]
        _, _, raw = self.load(rows)
        self.assertEqual(raw(0), raw(1), "monster tile depends on its letter")
        self.assertEqual(raw(2), raw(3), "pet tile depends on its letter")

    @unittest.skipUnless(os.path.exists(GLYPHS), "build/GLYPHS.tsv not dumped")
    def test_every_symbol_of_the_real_table(self):
        self.check_rows(sample_of_real_table())


if __name__ == "__main__":
    unittest.main()
