#!/usr/bin/env python3
"""Tests for the miss tool (collect_i18n_misses.py), its exemption list
(i18n/miss_exempt.txt) and the native miss log it reads.

    python3 -m unittest discover -s tools -p "test_*.py"
"""

import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import collect_i18n_misses as cim  # noqa: E402


class Exemptions(unittest.TestCase):
    def setUp(self):
        self.patterns = cim.exempt_patterns()

    def test_split_keeps_order(self):
        misses, exempt = cim.split_exempt(
            ["You see here a dagger.", "nethack -u name", "Your strength is 16."],
            self.patterns)
        self.assertEqual(misses, ["You see here a dagger.", "Your strength is 16."])
        self.assertEqual(exempt, ["nethack -u name"])

    def test_intended_english_is_exempt(self):
        for line in [
            "Jean-Christophe Collet, Steve Creps, Eric Hendrickson, Izchak Miller,",
            "hackdir [/usr/games/lib/nethackdir/]",
            "autopickup [true]",
            "!autopickup,!tombstone,name:Gandalf,scores:own/3 top/2 around",
            "h- . -l",
            "Unix NetHack Version 5.0.0 Work-in-progress",
            "Ron Van Iwaarden Dylan O'Donnell Jon W{tte",
            "| 1529 Au |",
            "| wizard |",
        ]:
            _, exempt = cim.split_exempt([line], self.patterns)
            self.assertEqual(exempt, [line], line)

    def test_messages_are_not_exempt(self):
        for line in ["Do not pass Go.", "You are dead.", "Status", "Map", "REST IN PEACE",
                     "/ REST \\", "| shot herself |", "| with a death ray |"]:
            misses, _ = cim.split_exempt([line], self.patterns)
            self.assertEqual(misses, [line], line)


class NativeMissLog(unittest.TestCase):
    """The native translator writes each still-English line once, and keeps
    a line already in the file from an earlier run.  Needs the native test
    binary (built by `scons tests=yes`)."""

    def setUp(self):
        self.test = cim.default_test_binary()
        if not os.path.exists(self.test):
            self.skipTest("no native test binary at " + self.test)
        self.dir = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.dir)

    def run_core_text(self, log):
        env = dict(os.environ, NETHACK_I18N_MISSLOG=log)
        r = subprocess.run([self.test, "--core-text", os.path.join(cim.ROOT, "godot", "tests")],
                           env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           universal_newlines=True, timeout=300)
        self.assertEqual(r.returncode, 0, r.stdout)

    def read(self, log):
        with open(log, encoding="utf-8") as f:
            return f.read().splitlines()

    def test_lines_once_and_still_english(self):
        log = os.path.join(self.dir, "miss.txt")
        self.run_core_text(log)
        first = self.read(log)
        self.assertTrue(first, "the core-text cases leave some text untranslated")
        self.assertEqual(len(first), len(set(first)))
        for line in first:
            self.assertTrue(line.isascii() and line == " ".join(line.split()), line)
        self.run_core_text(log)
        self.assertEqual(self.read(log), first)

    def test_off_without_the_variable(self):
        env = {k: v for k, v in os.environ.items() if k != "NETHACK_I18N_MISSLOG"}
        r = subprocess.run([self.test, "--core-text", os.path.join(cim.ROOT, "godot", "tests")],
                           env=env, cwd=self.dir, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, universal_newlines=True, timeout=300)
        self.assertEqual(r.returncode, 0, r.stdout)
        self.assertEqual(os.listdir(self.dir), [])


if __name__ == "__main__":
    unittest.main()
