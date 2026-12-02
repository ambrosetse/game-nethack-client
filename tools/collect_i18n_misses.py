#!/usr/bin/env python3
"""Play a fixed tour of the game in each language and list the text that
stayed English.

    python3 tools/collect_i18n_misses.py [--test BIN] [--data DIR]
                                         [--out DIR] [--lang LANG ...]

For each language it stages a fresh game directory from DATA_DIR (default
godot/nethack_data, built by SCons), then runs the native test's two tours
(`nethack_native_test --sweep play|death`, see native/test/native_test.cpp)
with NETHACK_I18N_MISSLOG pointing at OUT/<lang>.txt.  The translator
appends every line that comes back still English to that file, once.  The
tours cover character selection, the tutorial query, the intro, the status
lines, the help menu and every item of it, the options menu, the extended
command list, inventory, look and farlook, moves, a drop and pickup, saving,
the quit prompt and a death with its disclosure and tombstone.  The death
tour then runs once more for every role, so the intro, the quest synopsis,
rank titles and gods of each role are seen too.

Lines that stay English on purpose (names, paths, option names, command
syntax, the Lua licence ...) are listed as regular expressions in
i18n/miss_exempt.txt; they go to OUT/<lang>.exempt.txt instead.  Prints the
number of misses per language; exit status 1 when a tour did not run to its
end.  The output lists are working files: do not commit them.
"""

import argparse
import os
import platform
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
LANGS = ["zh_TW", "zh_CN", "ko", "ja"]
TOURS = ["play", "death"]
ROLES = ["Archeologist", "Barbarian", "Caveman", "Healer", "Knight", "Monk", "Priest",
         "Rogue", "Ranger", "Samurai", "Tourist", "Valkyrie", "Wizard"]
EXEMPT = os.path.join(ROOT, "i18n", "miss_exempt.txt")
sys.path.insert(0, HERE)
import stage_gamedir  # noqa: E402


def exempt_patterns(path=EXEMPT):
    with open(path, encoding="utf-8") as f:
        return [re.compile(ln.rstrip("\n")) for ln in f
                if ln.strip() and not ln.startswith("#")]


def split_exempt(lines, patterns):
    """(misses, exempt): lines no pattern matches whole, and the rest."""
    misses, exempt = [], []
    for ln in lines:
        (exempt if any(p.fullmatch(ln) for p in patterns) else misses).append(ln)
    return misses, exempt


def default_test_binary():
    plat = {"Linux": "linux", "Darwin": "macos", "Windows": "windows"}.get(platform.system(), "linux")
    exe = "nethack_native_test" + (".exe" if plat == "windows" else "")
    return os.path.join(ROOT, "build", plat, exe)


def run_tour(test, data, workdir, lang, tour, misslog, role=None):
    game = os.path.join(workdir, "%s-%s" % (lang, role or tour))
    shutil.rmtree(game, ignore_errors=True)
    if stage_gamedir.main(["stage_gamedir.py", data, game]) != 0:
        return False
    env = dict(os.environ, NETHACK_I18N_MISSLOG=misslog)
    cmd = [test, "--sweep", tour, game, "--lang", lang, "--seed", "42"]
    if role:
        cmd += ["--role", role]
    r = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       universal_newlines=True, timeout=600)
    last = r.stdout.strip().splitlines()[-1:] or ["(no output)"]
    print("  %s %s: %s" % (lang, role or tour, last[0]))
    return r.returncode == 0


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--test", default=default_test_binary(), help="nethack_native_test binary")
    ap.add_argument("--data", default=os.path.join(ROOT, "godot", "nethack_data"),
                    help="staged NetHack data (SCons output)")
    ap.add_argument("--out", default=os.path.join(ROOT, "build", "i18n-misses"),
                    help="directory for <lang>.txt and the game directories")
    ap.add_argument("--lang", action="append", choices=LANGS, help="language (default: all four)")
    args = ap.parse_args(argv[1:])
    langs = args.lang or LANGS
    os.makedirs(args.out, exist_ok=True)
    ok = True
    counts = {}
    patterns = exempt_patterns()
    for lang in langs:
        misslog = os.path.abspath(os.path.join(args.out, lang + ".txt"))
        if os.path.exists(misslog):
            os.remove(misslog)
        for tour in TOURS:
            ok = run_tour(args.test, args.data, args.out, lang, tour, misslog) and ok
        for role in ROLES:
            ok = run_tour(args.test, args.data, args.out, lang, "death", misslog, role) and ok
        lines = []
        if os.path.exists(misslog):
            with open(misslog, encoding="utf-8") as f:
                lines = [ln for ln in f.read().splitlines() if ln.strip()]
        misses, exempt = split_exempt(lines, patterns)
        for path, part in ((misslog, misses), (misslog[:-4] + ".exempt.txt", exempt)):
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write("".join(ln + "\n" for ln in part))
        counts[lang] = (len(misses), len(exempt))
    print("untranslated lines per language (lists in %s):" % os.path.relpath(args.out, ROOT))
    for lang in langs:
        print("  %-6s %d (and %d exempt)" % ((lang,) + counts[lang]))
    if not ok:
        print("error: a tour did not run to its end")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
