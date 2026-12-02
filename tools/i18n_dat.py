#!/usr/bin/env python3
"""Translated copies of NetHack's data files: what may be translated, how
each is built, and the checks on them.  Used by SConstruct (staging) and
tools/check_translations.py (CI).

    python3 tools/i18n_dat.py      # print the checks, exit 1 on a problem

A translated source lives at i18n/dat/<locale>/<name>, where <name> is the
file's name in thirdparty/NetHack/dat.  SConstruct stages it, compiled by
makedefs where the English one is, as godot/nethack_data/i18n/<locale>/<file>;
the game opens that copy in place of the English file while the language is
<locale> (nhgodot_fopen in native/port/nhgodot_main.c) and the English file
otherwise.
"""

import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))


def shown(path):
    """path relative to the repository for messages, or absolute when it is
    on another drive (Windows: relpath fails across drives)."""
    try:
        return os.path.relpath(path, ROOT)
    except ValueError:
        return os.path.abspath(path)
DAT_I18N = os.path.join(ROOT, "i18n", "dat")
NH_DAT = os.path.join(ROOT, "thirdparty", "NetHack", "dat")
LOCALES = ["zh_TW", "zh_CN", "ko", "ja"]

# source -> (staged file, makedefs flag) for files makedefs compiles
COMPILED = {
    "data.base": ("data", "-d"),
    "rumors.tru": ("rumors", "-r"),
    "rumors.fal": ("rumors", "-r"),
    "oracles.txt": ("oracles", "-h"),
    "epitaph.txt": ("epitaph", "-1"),
    "engrave.txt": ("engrave", "-2"),
    "bogusmon.txt": ("bogusmon", "-3"),
}
# files the game displays as they are (display_file and the like); any
# dat/*.lua (quest.lua's quest text) is also copied as it is
COPIED = ["help", "hh", "cmdhelp", "keyhelp", "history", "opthelp", "optmenu",
          "usagehlp", "wizhelp", "tribute", "porthelp"]
# the engine reads these a line at a time into fixed buffers (bytes,
# newline included): oracles.txt into COLNO, everything else into BUFSZ
LINE_LIMIT = {"oracles.txt": 80}
DEFAULT_LINE_LIMIT = 256


def allowed(name):
    return name in COMPILED or name in COPIED or name.endswith(".lua")


def sources(locale, root=DAT_I18N):
    """The translated source names present for one locale."""
    d = os.path.join(root, locale)
    if not os.path.isdir(d):
        return []
    return sorted(f for f in os.listdir(d) if not f.startswith(".") and f != "README.md")


def staged_names(locale, root=DAT_I18N):
    """The files staged for one locale (compiled names, not sources)."""
    out = set()
    for name in sources(locale, root):
        out.add(COMPILED[name][0] if name in COMPILED else name)
    return sorted(out)


def stage(makedefs, nh_dat, out_dir, work_root, root=DAT_I18N):
    """Stage every locale's translated files into out_dir/i18n/<locale>/:
    copied, or compiled by makedefs from the English sources (nh_dat) with
    the translated ones laid over them, in work_root/mkdat-<locale>.
    Returns the staged paths relative to out_dir, for the manifest."""
    staged = []
    shutil.rmtree(os.path.join(out_dir, "i18n"), ignore_errors=True)
    outputs = {c[0] for c in COMPILED.values()}
    for loc in LOCALES:
        srcs = sources(loc, root)
        if not srcs:
            continue
        dest = os.path.join(out_dir, "i18n", loc)
        os.makedirs(dest)
        work = os.path.join(work_root, "mkdat-" + loc)
        flags = sorted({COMPILED[s][1] for s in srcs if s in COMPILED})
        if flags:
            shutil.rmtree(work, ignore_errors=True)
            shutil.copytree(nh_dat, os.path.join(work, "dat"))
            os.makedirs(os.path.join(work, "include"))
            os.makedirs(os.path.join(work, "util"))
            for s in srcs:
                if s in COMPILED:
                    shutil.copy2(os.path.join(root, loc, s), os.path.join(work, "dat", s))
            for flag in flags:
                subprocess.check_call([os.path.abspath(makedefs), flag],
                                      cwd=os.path.join(work, "util"))
        for name in staged_names(loc, root):
            src = os.path.join(work, "dat", name) if name in outputs else os.path.join(root, loc, name)
            shutil.copy2(src, dest)
            staged.append("i18n/%s/%s" % (loc, name))
    return staged


def encyclopedia_keys(lines):
    """data.base lookup keys: the lines that are not comments, not blank and
    not indented body text.  They must stay English (they are matched
    against the names the game looks up)."""
    return [ln.rstrip("\r\n") for ln in lines
            if ln.strip() and not ln.startswith(("#", "\t", " "))]


def tribute_markers(lines):
    """tribute's % lines (%section, %title, %passage, %e).  The game finds a
    novel's passage by matching them against the English title and passage
    number, so they must stay exactly as in English, in the same order."""
    return [ln.rstrip("\r\n") for ln in lines if ln.startswith("%")]


def check(root=DAT_I18N, nh_dat=NH_DAT):
    """Problems with the translated data files, as strings."""
    problems = []
    if not os.path.isdir(root):
        return problems
    for entry in sorted(os.listdir(root)):
        if os.path.isdir(os.path.join(root, entry)) and entry not in LOCALES:
            problems.append("i18n/dat/%s: not a locale (%s)" % (entry, ", ".join(LOCALES)))
    present = {loc: set(sources(loc, root)) for loc in LOCALES}
    every = set().union(*present.values())
    for name in sorted(every):
        if not allowed(name):
            problems.append("i18n/dat/*/%s: not a translatable data file" % name)
            continue
        missing = [loc for loc in LOCALES if name not in present[loc]]
        if missing:
            problems.append("i18n/dat/*/%s: missing for %s" % (name, ", ".join(missing)))
        limit = LINE_LIMIT.get(name, DEFAULT_LINE_LIMIT)
        english = os.path.join(nh_dat, name)
        for loc in LOCALES:
            path = os.path.join(root, loc, name)
            if not os.path.exists(path):
                continue
            rel = shown(path)
            with open(path, "rb") as f:
                raw = f.read()
            try:
                text = raw.decode("utf-8")
            except UnicodeDecodeError as e:
                problems.append("%s: not UTF-8 (%s)" % (rel, e))
                continue
            lines = text.splitlines(True)
            for n, ln in enumerate(lines, 1):
                if len(ln.encode("utf-8")) + (0 if ln.endswith("\n") else 1) > limit - 1:
                    problems.append("%s:%d: line is over %d bytes" % (rel, n, limit - 2))
            if name == "data.base" and os.path.exists(english):
                with open(english, encoding="latin-1") as f:
                    want = encyclopedia_keys(f.readlines())
                if encyclopedia_keys(lines) != want:
                    problems.append("%s: lookup keys differ from the English data.base "
                                    "(translate only the indented text)" % rel)
            if name == "tribute" and os.path.exists(english):
                with open(english, encoding="latin-1") as f:
                    want = tribute_markers(f.readlines())
                got = tribute_markers(lines)
                for n, (g, w) in enumerate(zip(got, want), 1):
                    if g != w:
                        problems.append("%s: %% line %d is %r, English has %r "
                                        "(keep every %% line as in English)" % (rel, n, g, w))
                        break
                else:
                    if len(got) != len(want):
                        problems.append("%s: %d %% lines, English has %d" % (rel, len(got), len(want)))
    return problems


def main():
    problems = check()
    counts = ", ".join("%s %d" % (loc, len(sources(loc))) for loc in LOCALES)
    print("translated data files: %s" % counts)
    for p in problems:
        print("PROBLEM " + p)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
