"""Tests for the "Dungeon" isometric theme (make_rltiles_iso_tileset.py).

    python3 -m unittest discover -s tools -p "test_*.py"

A full build needs the core's whole glyph table, so CI regenerates it and
check_tiles_current.py compares; these tests cover what that cannot: every
row of the mapping table names a tile that exists in the third-party packs,
the walls join by the right neighbour masks, the committed glyph map shares
the isometric projection, and the RLTiles attribution shown in game is the
pack's own text, word for word.
"""

import json
import os
import re
import sys
import unittest

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
import make_rltiles_iso_tileset as rl  # noqa: E402

ROOT = os.path.dirname(TOOLS)
TILES = os.path.join(ROOT, "godot", "assets", "tiles")
KINDS = {"iso", "wall", "floor", "dc", "flat", "doll", "gothic", "blank"}
CC_BY = "https://creativecommons.org/licenses/by/3.0/"
MODS = {"tint", "dark", "engraved"}


def load_map(name):
    with open(os.path.join(TILES, "glyph_map_%s.json" % name), encoding="utf-8") as fh:
        return json.load(fh)


class MappingTable(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mons, cls.objs, cls.cmap, cls.expl = rl.read_map()
        cls.src = rl.Sources(TILES)
        cls.dolls = rl.read_dolls()

    def rows(self):
        return self.mons + self.objs + self.cmap + self.expl

    def test_one_row_per_monster_and_object(self):
        self.assertEqual(len(self.mons), rl.MONSTERS)
        self.assertEqual([int(i) for i, _, _ in self.objs], list(range(len(self.objs))))

    def test_every_source_exists(self):
        dc = {n[len(rl.DC_ROOT):-4] for n in self.src.dc.namelist() if n.endswith(".png")}
        styles = {n[:-4] for n in self.src.pack.namelist() if n.endswith(".png")}
        for ident, name, src in self.rows():
            kind, arg, mods, floor = rl.parse(src)
            with self.subTest(row=(ident, name, src)):
                self.assertIn(kind, KINDS)
                self.assertLessEqual(mods, MODS)
                if floor:
                    self.assertIn(floor, styles)
                if kind == "iso":
                    self.assertTrue(0 <= int(arg) < 16 * 12)
                elif kind == "wall":
                    style, _, n = arg.partition(":")
                    self.assertIn(style, styles)
                    self.assertTrue(0 <= int(n) < 24)
                elif kind == "floor":
                    self.assertIn(arg, styles)
                elif kind in ("dc", "flat"):
                    self.assertIn(arg, dc)
                elif kind == "doll":
                    self.assertIn((arg, "m"), self.dolls)
                    self.assertIn((arg, "f"), self.dolls)

    def test_doll_layers_exist(self):
        names = set(self.src.dc.namelist())
        for (role, sex), layers in self.dolls.items():
            for path in layers:
                with self.subTest(role=role, sex=sex, layer=path):
                    self.assertIn(rl.DC_ROOT + path + ".png", names)
            self.assertIn("player/base/human_%s" % sex, layers)

    def test_walls_join_by_neighbour_mask(self):
        # 1 west, 2 north, 4 south, 8 east: the arms each wall glyph draws
        want = {"S_vwall": 6, "S_hwall": 9, "S_tlcorn": 12, "S_trcorn": 5,
                "S_blcorn": 10, "S_brcorn": 3, "S_crwall": 15, "S_tuwall": 11,
                "S_tdwall": 13, "S_tlwall": 7, "S_trwall": 14}
        got = {}
        for sym, _, src in self.cmap:
            if sym in want and src.startswith("wall:%s:" % rl.ROOM_STYLE):
                got[sym] = int(src.split(":")[2])
        self.assertEqual(got, want)

    def test_wall_sheets_have_the_isometric_geometry(self):
        floor = self.src.wall_tile(rl.ROOM_STYLE, 20)
        x0, y0, x1, y1 = rl.bbox(floor)
        self.assertEqual((x1 + 1 - x0, y1 + 1 - y0), (rl.FOOT_W, rl.FOOT_H))
        self.assertEqual(((x0 + x1 + 1) // 2, (y0 + y1 + 1) // 2), rl.ANCHOR)
        wall = self.src.wall_tile(rl.ROOM_STYLE, 15)
        self.assertEqual(rl.bbox(wall)[1], rl.ANCHOR[1] - rl.FOOT_H // 2 - rl.WALL_H)


class CommittedSet(unittest.TestCase):
    def test_same_projection_as_the_isometric_set(self):
        ours, iso = load_map("rltiles"), load_map("isometric")
        for key in ("tile_size", "projection", "cell_size", "footprint", "anchor",
                    "step_x", "step_y", "wall_height", "draw_order", "count"):
            self.assertEqual(ours[key], iso[key], key)
        self.assertEqual(ours["tileset"], "rltiles")
        self.assertEqual(ours["background"], list(rl.BACKGROUND))

    def test_every_role_and_gender_has_its_own_tile(self):
        gmap = load_map("rltiles")
        mons = rl.read_map()[0]
        roles = [i for i, m in enumerate(mons) if m[2].startswith("doll:")]
        self.assertEqual(len(roles), 13)
        # the monster block holds every male form, then every female one
        cells = [gmap["cells"][base + m] for base in (0, rl.MONSTERS) for m in roles]
        self.assertEqual(len(set(cells)), 26)

    def test_fallbacks_are_listed_glyphs(self):
        gmap = load_map("rltiles")
        fb = gmap["fallback"]
        self.assertEqual(fb, sorted(set(fb)))
        self.assertTrue(all(0 <= g < gmap["count"] for g in fb))
        self.assertLess(len(fb), gmap["count"] // 2)


class Credits(unittest.TestCase):
    def test_attribution_is_verbatim(self):
        with open(os.path.join(rl.ISO_DIR, "ATTRIBUTION.txt"), encoding="utf-8") as fh:
            text = fh.read().strip()
        self.assertNotIn("YOURNAME", text)
        self.assertIn("have been modified by", text)
        path = os.path.join(ROOT, "godot", "scripts", "ui", "credits.gd")
        with open(path, encoding="utf-8") as fh:
            m = re.search(r'RLTILES_ATTRIBUTION := "(.*)"', fh.read())
        self.assertEqual(m.group(1).replace("\\n", "\n"), text)

    def test_licence_uri_shown_with_the_attribution(self):
        path = os.path.join(ROOT, "godot", "scripts", "ui", "credits.gd")
        with open(path, encoding="utf-8") as fh:
            self.assertIn('RLTILES_LICENCE := "CC-BY 3.0: %s"' % CC_BY, fh.read())
        with open(os.path.join(ROOT, "assets", "LICENSES.md"), encoding="utf-8") as fh:
            self.assertIn(CC_BY, fh.read())
        locale = os.path.join(ROOT, "godot", "locale")
        for po in sorted(f for f in os.listdir(locale) if f.endswith(".po")):
            with open(os.path.join(locale, po), encoding="utf-8") as fh:
                entry = fh.read().split('msgid "CREDITS_DUNGEON"')[1].split("msgid")[0]
            self.assertIn(CC_BY, entry, po)


if __name__ == "__main__":
    unittest.main()
