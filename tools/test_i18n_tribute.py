#!/usr/bin/env python3
"""Tests for the translated tribute (the Discworld novel passages): its %
lines must stay as in English, and the shipped copies pass the checks.

    python3 -m unittest discover -s tools -p "test_*.py"
"""

import os
import shutil
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import i18n_dat  # noqa: E402

ENGLISH = ("# comment\n%section books\n%title Mort (1)\n%passage 1\nHello.\n"
           "  [Mort, by Terry Pratchett]\n%e passage\n%e title\n%e section\n")


class TributeMarkers(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp()
        self.nh = os.path.join(self.root, "nh")
        self.tr = os.path.join(self.root, "tr")
        os.makedirs(self.nh)
        with open(os.path.join(self.nh, "tribute"), "w") as f:
            f.write(ENGLISH)

    def tearDown(self):
        shutil.rmtree(self.root)

    def put(self, loc, text):
        d = os.path.join(self.tr, loc)
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, "tribute"), "w", encoding="utf-8") as f:
            f.write(text)

    def test_translated_body_passes(self):
        for loc in i18n_dat.LOCALES:
            self.put(loc, ENGLISH.replace("Hello.", "你好。\n第二行。"))
        self.assertEqual(i18n_dat.check(self.tr, self.nh), [])

    def test_changed_marker_fails(self):
        for loc in i18n_dat.LOCALES:
            self.put(loc, ENGLISH)
        self.put("ja", ENGLISH.replace("%title Mort (1)", "%title 死神の館 (1)"))
        self.put("ko", ENGLISH.replace("%passage 1\n", ""))
        problems = "\n".join(i18n_dat.check(self.tr, self.nh))
        self.assertIn("ja/tribute: % line 2 is '%title 死神の館 (1)', English has '%title Mort (1)'",
                      problems)
        self.assertIn("ko/tribute: % line 3 is '%e passage', English has '%passage 1'", problems)
        self.assertNotIn("zh_TW", problems)

    def test_shipped_tribute(self):
        problems = [p for p in i18n_dat.check() if "/tribute" in p]
        self.assertEqual(problems, [])
        for loc in i18n_dat.LOCALES:
            self.assertIn("tribute", i18n_dat.sources(loc))


if __name__ == "__main__":
    unittest.main()
