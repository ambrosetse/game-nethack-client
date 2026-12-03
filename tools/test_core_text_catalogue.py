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
import check_translations  # noqa: E402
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


def row(english):
    return "%s|x|x|x|x\n" % english if "{" not in english else "%s|%s|%s|%s|%s\n" % (
        (english,) + (" ".join("{%s}" % n for n in build_core_text.placeholders(english)),) * 4)


class Shadowed(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.dir)

    def write(self, name, *rows):
        with open(os.path.join(self.dir, name), "w", encoding="utf-8") as f:
            f.write("".join(row(r) for r in rows))

    def shadowed(self):
        return [p.split(": pattern ", 1)[1] for p in check_translations.shadowed(self.dir)]

    def test_shipped_catalogue_has_none(self):
        self.assertEqual(check_translations.shadowed(build_core_text.DEFAULT_CATALOGUE), [])

    def test_general_row_first_shadows(self):
        self.write("msg_items.txt", "Contents of {1:t}", "Contents of the {1:t}",
                   "You have {1:d} {2:t}.", "You have {1:d} gold.")
        self.write("names.txt", "gold", "the {1:t}")
        got = self.shadowed()
        self.assertEqual(len(got), 2)
        self.assertTrue(got[0].startswith("'Contents of the {1:t}' can never match: "))
        self.assertTrue(got[0].endswith("msg_items.txt:1 'Contents of {1:t}' matches it first"))
        self.assertTrue(got[1].startswith("'You have {1:d} gold.' can never match"))

    def test_specific_row_first_passes(self):
        self.write("msg_items.txt", "Contents of the {1:t}", "Contents of {1:t}")
        self.write("names.txt", "the {1:t}")
        self.assertEqual(self.shadowed(), [])

    def test_across_files_in_matcher_order(self):
        self.write("msg_combat.txt", "{1:t} disappears!")
        self.write("msg_other.txt", "The {1:t} disappears!")
        self.write("names.txt", "The {1:t}")
        got = self.shadowed()
        self.assertEqual(len(got), 1)
        self.assertIn("msg_combat.txt:1 '{1:t} disappears!'", got[0])

    def test_untranslatable_capture_does_not_shadow(self):
        # "You see {1:t}." only wins when "here <text>" translates, which
        # it does not without a row for "here"; a copied {n} sample never
        # translates
        self.write("msg_items.txt", "You see {1:t}.", "You see here {1:t}.", "You feel {1:t}.",
                   "You feel {1}.")
        self.assertEqual(self.shadowed(), [])
        self.write("names.txt", "here")
        self.assertEqual(len(self.shadowed()), 1)

    def test_capture_with_leading_space_translates(self):
        # the matcher trims a capture before looking it up, so " even more"
        # translates through the "even more" row and the general row wins
        self.write("msg_items.txt", "Your {1:t} tingle{2:t}.", "Your {1:t} tingle even more.")
        self.write("names.txt", "even more")
        got = self.shadowed()
        self.assertEqual(len(got), 1)
        self.assertIn("'Your {1:t} tingle even more.'", got[0])

    def test_copy_and_number_slots_always_match(self):
        self.write("msg_other.txt", "You hear {1}.", "You hear the {1:t}.", "Gold: {1:d}",
                   "Gold: {1:d} pieces")
        got = self.shadowed()
        self.assertEqual(len(got), 1)
        self.assertIn("'You hear the {1:t}.'", got[0])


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
        with open(os.path.join(self.tr, loc, name), "w", encoding="utf-8", newline="") as f:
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

    def test_line_limits(self):
        # 3-byte characters: 47 of them is 141 bytes, 48 is 144
        for loc in i18n_dat.LOCALES:
            self.put(loc, "rumors.tru", "名" * 47 + "x\n" + "名" * 47 + "xy\n")
            self.put(loc, "data.base", "newt\n\t" + "名" * 47 + "\n~orc ??m*\norc*\n\t" + "名" * 48 + "\n")
            self.put(loc, "oracles.txt", "a" * 78 + "\n" + "a" * 79 + "\n")
            self.put(loc, "help", "a" * 254 + "\n" + "a" * 255)
        problems = [p.replace(os.sep, "/") for p in i18n_dat.check(self.tr, self.nh)]
        for loc in i18n_dat.LOCALES:
            mine = [p.split("/%s/" % loc)[1] for p in problems if "/%s/" % loc in p]
            self.assertEqual(mine, [
                "data.base:5: line is over 142 bytes",
                "help:2: line is over 254 bytes",
                "oracles.txt:2: line is over 78 bytes",
                "rumors.tru:2: line is over 142 bytes",
            ])

    def test_line_limits_ignore_crlf(self):
        # a Windows checkout ends lines with CRLF; makedefs strips both bytes
        for loc in i18n_dat.LOCALES:
            self.put(loc, "oracles.txt", "a" * 78 + "\r\n" + "a" * 79 + "\r\n")
        problems = [p.replace(os.sep, "/") for p in i18n_dat.check(self.tr, self.nh)]
        for loc in i18n_dat.LOCALES:
            mine = [p.split("/%s/" % loc)[1] for p in problems
                    if "/%s/" % loc in p and "line is over" in p]
            self.assertEqual(mine, ["oracles.txt:2: line is over 78 bytes"])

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

    def test_makedefs_keeps_a_line_at_the_limit(self):
        """The longest line check() allows in a compiled file comes through
        makedefs whole, and so does the line after it."""
        util = os.path.join(HERE, "..", "build", "host", "util")
        makedefs = glob.glob(os.path.join(util, "makedefs_utf8")) + glob.glob(
            os.path.join(util, "makedefs_utf8.exe"))
        nh_dat = os.path.join(HERE, "..", "thirdparty", "NetHack", "dat")
        if not makedefs or not os.path.isdir(nh_dat):
            self.skipTest("makedefs_utf8 not built (scons) or NetHack source missing")
        longest = "명" * 47 + "x"  # 142 bytes
        self.assertEqual(len(longest.encode("utf-8")), i18n_dat.COMPILED_LINE_LIMIT)
        self.put("ko", "engrave.txt", longest + "\n" + "다음 줄\n")
        out = os.path.join(self.root, "out")
        os.makedirs(out)
        i18n_dat.stage(makedefs[0], nh_dat, out, self.root, self.tr)
        with open(os.path.join(out, "i18n", "ko", "engrave"), "rb") as f:
            lines = [xcrypt(ln.rstrip(b"\r")).rstrip(b"_").rstrip(b"\r") for ln in f.read().split(b"\n")]
        self.assertIn(longest.encode("utf-8"), lines)
        self.assertIn("다음 줄".encode("utf-8"), lines)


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
