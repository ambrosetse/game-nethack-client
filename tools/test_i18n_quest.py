#!/usr/bin/env python3
"""Tests for tools/i18n_quest.py (translated quest.lua checks) and the
quest.lua entries in tools/i18n_dat.py.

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
import i18n_quest as q  # noqa: E402

ENGLISH = '''-- comment with "quotes" and [[brackets]]
questtext = {
   msg_fallbacks = {
      goal_alt = "goal_next"
   },
   common = {
      cuss = {
         "\\"Die, %p!\\"",
         "\\"%dC hates you.\\"",
      },
   },
   Arc = {
      firsttime = {
         synopsis = "[You arrive at %H.]",
         output = "text",
         text = [[You are back at %H.
%lC greets you, %ra, and %nh is gone.]],
      },
   },
}
'''

GOOD = ENGLISH.replace('"\\"Die, %p!\\""', '"「去死吧，%p！」"') \
    .replace('"\\"%dC hates you.\\""', '"「%dC恨你。」"') \
    .replace('"[You arrive at %H.]"', '"[你抵達了%H。]"') \
    .replace("You are back at %H.\n%lC greets you, %ra, and %nh is gone.",
             "你回到了%H。\n%lC向你這位%ra打招呼，而%nh已經走了。")


class Quest(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp()
        self.en = self.write("en.lua", ENGLISH)

    def tearDown(self):
        shutil.rmtree(self.root)

    def write(self, name, text):
        path = os.path.join(self.root, name)
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)
        return path

    def problems(self, text):
        return "\n".join(q.check(self.write("tr.lua", text), self.en, "tr.lua"))

    def test_parse(self):
        paths = [(".".join(map(str, p[1:])), v) for p, v, _ in q.parse(ENGLISH)]
        self.assertEqual(paths, [
            ("msg_fallbacks.goal_alt", "goal_next"),
            ("common.cuss.1", '"Die, %p!"'),
            ("common.cuss.2", '"%dC hates you."'),
            ("Arc.firsttime.synopsis", "[You arrive at %H.]"),
            ("Arc.firsttime.output", "text"),
            ("Arc.firsttime.text", "You are back at %H.\n%lC greets you, %ra, and %nh is gone."),
        ])

    def test_codes(self):
        # a modifier is a letter questpgr.c reads as one; h/i/j only after d, l, n, o
        self.assertEqual(q.codes("%lC %ra %nh %ph %p%% %Z"),
                         ["%%", "%Z", "%lC", "%nh", "%p", "%p", "%ra"])
        self.assertEqual(q.codes("%d的%n"), ["%d", "%n"])

    def test_translation_passes(self):
        self.assertEqual(self.problems(GOOD), "")
        self.assertEqual(q.check(q.ENGLISH, q.ENGLISH, "en"), [])

    def test_changed_code(self):
        self.assertIn("Arc.firsttime.text: substitution codes",
                      self.problems(GOOD.replace("%nh已經", "%n已經")))

    def test_changed_key(self):
        self.assertIn("keys differ", self.problems(GOOD.replace("firsttime", "first_time")))
        self.assertIn("keys differ", self.problems(GOOD.replace('"「%dC恨你。」",', "")))

    def test_kept_values(self):
        self.assertIn("Arc.firsttime.output must stay 'text'",
                      self.problems(GOOD.replace('output = "text"', 'output = "文字"')))
        self.assertIn("msg_fallbacks.goal_alt must stay",
                      self.problems(GOOD.replace('"goal_next"', '"下一個"')))

    def test_not_lua(self):
        self.assertIn("not a quest.lua table", self.problems(GOOD.replace("},\n}", "},\n")))

    def test_long_line(self):
        self.assertIn("line 1 is", self.problems(GOOD.replace("你回到了%H。", "你" * 80 + "%H。")))


class DatList(unittest.TestCase):
    def test_quest_lua_is_required_in_every_locale(self):
        root = tempfile.mkdtemp()
        try:
            os.makedirs(os.path.join(root, "zh_TW"))
            with open(os.path.join(root, "zh_TW", "quest.lua"), "w") as f:
                f.write("questtext = {}\n")
            problems = "\n".join(i18n_dat.check(root, root))
            self.assertIn("quest.lua: missing for zh_CN, ko, ja", problems)
            self.assertTrue(i18n_dat.allowed("quest.lua"))
            self.assertFalse(i18n_dat.allowed("castle.lua"))
        finally:
            shutil.rmtree(root)


if __name__ == "__main__":
    unittest.main()
