#!/usr/bin/env python3
"""Tests for the translation catalogue tools: build_core_text.py (catalogue
validation), extract_core_strings.py (engine string extraction) and
i18n_dat.py (translated data files).

    python3 -m unittest discover -s tools -p "test_*.py"
"""

import glob
import os
import shutil
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import build_core_text  # noqa: E402
import extract_core_strings as ex  # noqa: E402
import i18n_dat  # noqa: E402

ROW = "Hello|你好|你好|안녕|こんにちは\n"


class Catalogue(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.dir)

    def write(self, name, text):
        with open(os.path.join(self.dir, name), "w", encoding="utf-8") as f:
            f.write(text)

    def test_shipped_catalogue_is_valid(self):
        rows = build_core_text.read_catalogue(build_core_text.DEFAULT_CATALOGUE)
        english = [e for e, _ in rows]
        self.assertIn("This door is locked.", english)
        self.assertIn("cmdassist: {1:t}", english)
        # the base rows the frontend relies on (status line, roles,
        # prompts, floor messages) are present
        for e in ("Dlvl:{1}", "valkyrie", "Really save?", "You see here {1:t}."):
            self.assertIn(e, english)

    def test_files_read_in_area_order(self):
        self.write("names.txt", "a {1:t}|{1}|{1}|{1}|{1}\n")
        self.write("msg_other.txt", ROW)
        rows = build_core_text.read_catalogue(self.dir)
        self.assertEqual([e for e, _ in rows], ["Hello", "a {1:t}"])

    def test_missing_language_fails(self):
        self.write("msg_other.txt", "Hello|你好|你好||こんにちは\n")
        with self.assertRaisesRegex(ValueError, "missing ko"):
            build_core_text.read_catalogue(self.dir)

    def test_missing_column_fails(self):
        self.write("msg_other.txt", "Hello|你好|你好|안녕\n")
        with self.assertRaisesRegex(ValueError, "expected 5 columns"):
            build_core_text.read_catalogue(self.dir)

    def test_placeholder_mismatch_fails(self):
        self.write("msg_items.txt", "You see {1}.|你看到{1}。|你看到。|{1} 보임|{1}が見える\n")
        with self.assertRaisesRegex(ValueError, "zh_CN placeholders"):
            build_core_text.read_catalogue(self.dir)

    def test_marker_in_translation_fails(self):
        self.write("msg_items.txt", "You have {1:d}.|{1:d}|{1}|{1}|{1}\n")
        with self.assertRaisesRegex(ValueError, "English only"):
            build_core_text.read_catalogue(self.dir)

    def test_number_placeholder_accepted(self):
        self.write("msg_items.txt", "You have {1:d} gold.|{1} 金|{1} 金|{1} 금|{1} 金\n")
        rows = build_core_text.read_catalogue(self.dir)
        self.assertEqual(rows[0][0], "You have {1:d} gold.")

    def test_duplicate_across_files_fails(self):
        self.write("msg_combat.txt", ROW)
        self.write("msg_other.txt", ROW)
        with self.assertRaisesRegex(ValueError, "duplicate entry 'Hello' .also at"):
            build_core_text.read_catalogue(self.dir)

    def test_unknown_file_fails(self):
        self.write("misc.txt", ROW)
        with self.assertRaisesRegex(ValueError, "unknown catalogue file"):
            build_core_text.read_catalogue(self.dir)

    def test_adjacent_placeholders_fail(self):
        self.write("msg_other.txt", "{1}{2}|{1}{2}|{1}{2}|{1}{2}|{1}{2}\n")
        with self.assertRaisesRegex(ValueError, "adjacent"):
            build_core_text.read_catalogue(self.dir)


class Printf(unittest.TestCase):
    def test_conversions(self):
        cases = [
            ("%s hits!", "{1} hits!", False),
            ("You have %d gold, %ld turns.", "You have {1:d} gold, {2:d} turns.", False),
            ("%-10s|%5.2f|%c|%02x|%lu%%", "{1}|{2}|{3}|{4}|{5:d}%", False),
            ("Valid keys%s%s are:", "Valid keys{1}{2} are:", True),
            ("  spaced   out  ", "spaced out", False),
        ]
        for fmt, want, adjacent in cases:
            self.assertEqual(ex.to_pattern(fmt), (want, adjacent), fmt)


class Extract(unittest.TestCase):
    SRC = r'''
/* pline("in a comment"); */
static const char *const insults[] = { "antic", "blackguard" };
void
You(const char *line, ...)
{
}
static void f(void)
{
    pline("This door%s.", mesg);
    You("see %s here.", Blind ? "nothing" : "something");
    pline_The("door %s.", "opens");
    verbalize("Halt!");
    pline(Blind ? "You feel a %s." : "You see a %s.", x);
    pline("%s", an(xname("not a format")));
    Sprintf(buf, "%s.%d", fname, n);
    Sprintf(buf, "Things that are %s:", where);
    if (ynq("Kick it?") == 'y')
        help_dir(0, 0, help ? (const char *) 0 : "Invalid direction key!");
    putstr(win, 0, "line one "
                   "continued");
    nomovemsg = "You pull free.";
    mesg = " is locked";
    if (!strcmp(opt, "not for players"))
        impossible("bad lock state %d", n);
}
'''

    def setUp(self):
        self.root = tempfile.mkdtemp()
        os.makedirs(os.path.join(self.root, "src"))
        os.makedirs(os.path.join(self.root, "include"))
        with open(os.path.join(self.root, "src", "lock.c"), "w") as f:
            f.write(self.SRC)
        with open(os.path.join(self.root, "src", "uhitm.c"), "w") as f:
            f.write('void g(void) { You("hit %s!", mon_nam(m)); pline("This door%s.", m); }\n')
        with open(os.path.join(self.root, "src", "role.c"), "w") as f:
            f.write('const struct Role roles[NUM_ROLES + 1] = {\n'
                    '    { { "Archeologist", 0 }, { { "Digger", 0 } }, "Arc" },\n};\n')
        with open(os.path.join(self.root, "src", "decl.c"), "w") as f:
            f.write('const struct c_common_strings c_common_strings =\n'
                    '    { "Nothing happens.", "something",\n};\n')
        with open(os.path.join(self.root, "include", "monsters.h"), "w") as f:
            f.write('#define NAM(x) x\n    MON(NAM("newt"), S_LIZARD, LVL(0)),\n'
                    '    MON(NAMS("priest", "priestess", "aligned cleric"), S_HUMAN),\n')
        with open(os.path.join(self.root, "include", "objects.h"), "w") as f:
            f.write('WEAPON("dagger", None, 1, 1, 0, 30),\nPOTION("gain ability", "ruby", 1),\n')
        for name in ("artilist.h", "defsym.h"):
            open(os.path.join(self.root, "include", name), "w").close()

    def tearDown(self):
        shutil.rmtree(self.root)

    def test_extract(self):
        got = {(e[0], e[1], e[2]): e[4] for e in ex.extract(self.root)}
        want = {
            # used once in lock.c (msg_other) and once in uhitm.c (combat):
            # a tie goes to the earlier area
            ("msg_combat", "message", "This door{1}."),
            ("msg_combat", "message", "You hit {1}!"),
            ("msg_other", "message", "You see {1} here."),
            ("msg_other", "message", "The door {1}."),
            ("msg_other", "message", '"Halt!"'),
            ("msg_other", "message", "You feel a {1}."),
            ("msg_other", "message", "You see a {1}."),
            ("msg_other", "message", "Nothing happens."),
            ("msg_other", "message", "something"),
            ("msg_other", "built", "Things that are {1}:"),
            ("msg_other", "prompt", "Kick it?"),
            ("msg_other", "cmdassist", "Invalid direction key!"),
            ("msg_other", "window", "line one continued"),
            # held in variables and tables, or passed into a name function
            ("msg_other", "literal", "You pull free."),
            ("msg_other", "literal", "is locked"),
            ("msg_other", "literal", "antic"),
            ("msg_other", "literal", "blackguard"),
            ("msg_other", "literal", "not a format"),
            ("names", "name", "Archeologist"),
            ("names", "name", "Digger"),
            ("names", "name", "newt"),
            ("names", "name", "priest"),
            ("names", "name", "priestess"),
            ("names", "name", "aligned cleric"),
            ("names", "name", "dagger"),
            ("names", "name", "gain ability"),
            ("names", "name", "ruby"),
        }
        self.assertEqual(set(got), want)
        self.assertEqual(got[("msg_combat", "message", "This door{1}.")], ["lock.c", "uhitm.c"])

    def test_render_round_trip(self):
        entries = ex.extract(self.root)
        path = os.path.join(self.root, "list.txt")
        with open(path, "w", encoding="utf-8") as f:
            f.write(ex.render(entries))
        self.assertEqual(ex.read_list(path), [(a, k, e, adj, files) for a, k, e, adj, files in entries])


class Dat(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp()
        self.nh = os.path.join(self.root, "nhdat")
        self.tr = os.path.join(self.root, "dat")
        os.makedirs(self.nh)
        with open(os.path.join(self.nh, "data.base"), "w") as f:
            f.write("# comment\nnewt\n\tA small amphibian.\n~orc ??m*\norc*\n\tGreen.\n")

    def tearDown(self):
        shutil.rmtree(self.root)

    def put(self, loc, name, text):
        os.makedirs(os.path.join(self.tr, loc), exist_ok=True)
        with open(os.path.join(self.tr, loc, name), "w", encoding="utf-8") as f:
            f.write(text)

    def test_complete_set_passes(self):
        for loc in i18n_dat.LOCALES:
            self.put(loc, "help", "說明\n")
            self.put(loc, "data.base", "newt\n\t小型兩棲動物。\n~orc ??m*\norc*\n\t綠色。\n")
            self.put(loc, "quest.lua", "questtext = {}\n")
        self.assertEqual(i18n_dat.check(self.tr, self.nh), [])

    def test_problems(self):
        self.put("zh_TW", "help", "說明\n")
        self.put("zh_TW", "symbols", "x\n")
        self.put("fr", "help", "aide\n")
        for loc in i18n_dat.LOCALES:
            self.put(loc, "data.base", "蠑螈\n\t小型兩棲動物。\n")
            self.put(loc, "oracles.txt", "神" * 30 + "\n")
        problems = "\n".join(i18n_dat.check(self.tr, self.nh))
        self.assertIn("help: missing for zh_CN, ko, ja", problems)
        self.assertIn("symbols: not a translatable data file", problems)
        self.assertIn("i18n/dat/fr: not a locale", problems)
        self.assertIn("lookup keys differ", problems)
        self.assertIn("oracles.txt:1: line is over 78 bytes", problems)

    def test_stage_copies(self):
        self.put("ja", "help", "ヘルプ\n")
        self.put("ja", "quest.lua", "-- quest\n")
        out = os.path.join(self.root, "out")
        os.makedirs(out)
        staged = i18n_dat.stage("no-makedefs-needed", self.nh, out, self.root, self.tr)
        self.assertEqual(staged, ["i18n/ja/help", "i18n/ja/quest.lua"])
        with open(os.path.join(out, "i18n", "ja", "help"), encoding="utf-8") as f:
            self.assertEqual(f.read(), "ヘルプ\n")

    def test_stage_compiles_with_makedefs(self):
        util = os.path.join(HERE, "..", "build", "host", "util")
        makedefs = glob.glob(os.path.join(util, "makedefs_utf8")) + glob.glob(
            os.path.join(util, "makedefs_utf8.exe"))
        nh_dat = os.path.join(HERE, "..", "thirdparty", "NetHack", "dat")
        if not makedefs or not os.path.isdir(nh_dat):
            self.skipTest("makedefs_utf8 not built (scons) or NetHack source missing")
        self.put("ko", "rumors.tru", "번역된 소문입니다.\n")
        out = os.path.join(self.root, "out")
        os.makedirs(out)
        staged = i18n_dat.stage(makedefs[0], nh_dat, out, self.root, self.tr)
        self.assertEqual(staged, ["i18n/ko/rumors"])
        with open(os.path.join(out, "i18n", "ko", "rumors"), "rb") as f:
            # makedefs writes in text mode: CRLF on Windows, which the game
            # also reads in text mode
            lines = [xcrypt(ln.rstrip(b"\r")).rstrip(b"_").rstrip(b"\r") for ln in f.read().split(b"\n")]
        # the UTF-8 text survives makedefs (the stock one turns it into '#')
        self.assertIn("번역된 소문입니다.".encode("utf-8"), lines)


def xcrypt(line):
    """hacklib.c's xcrypt(), which makedefs applies to each rumour."""
    out = bytearray()
    mask = 1
    for c in line:
        if c & (32 | 64):
            c ^= mask
        out.append(c)
        mask <<= 1
        if mask >= 32:
            mask = 1
    return bytes(out)

if __name__ == "__main__":
    unittest.main()
