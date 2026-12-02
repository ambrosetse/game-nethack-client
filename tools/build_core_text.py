#!/usr/bin/env python3
"""Generate the core-text translation tables from the i18n/core_text catalogue.

    python3 tools/build_core_text.py [CATALOGUE_DIR] [JSON_OUT] [INC_OUT]

The catalogue is one file per area (i18n/README.md), read in CATALOGUE_FILES
order; that order is the order pattern rows are tried in.  Each file is pipe
separated: english|zh_TW|zh_CN|ko|ja.  Lines starting with '#' and blank lines
are ignored.  The English column is stored with its whitespace collapsed
(lookups normalise the text the same way).  Outputs:

  godot/locale/core_text.json        read by godot/scripts/core/core_text.gd
  native/bridge/core_text_table.inc  compiled into native/bridge/core_text.cpp

Both carry the same rows in the same order, so the GDScript fallback and the
native translator give identical results.  check_translations.py verifies the
catalogue and that the outputs are current.
"""

import json
import os
import re
import sys

LANGS = ["zh_TW", "zh_CN", "ko", "ja"]
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))


def shown(path):
    """path relative to the repository for messages, or absolute when it is
    on another drive (Windows: relpath fails across drives)."""
    try:
        return os.path.relpath(path, ROOT)
    except ValueError:
        return os.path.abspath(path)
DEFAULT_CATALOGUE = os.path.join(ROOT, "i18n", "core_text")
DEFAULT_JSON = os.path.join(ROOT, "godot", "locale", "core_text.json")
DEFAULT_INC = os.path.join(ROOT, "native", "bridge", "core_text_table.inc")
# Message areas first: name patterns such as "{1:d} {2:t}" are generic and
# must not shadow a message pattern; ui_fallback.txt holds patterns generic
# enough to shadow a name pattern, so it comes last.
CATALOGUE_FILES = ["msg_combat.txt", "msg_items.txt", "msg_other.txt", "ui_text.txt",
                   "names.txt", "ui_fallback.txt"]
# {n} copies the text, {n:t} translates it, {n:d} only matches a number
PLACEHOLDER_RE = re.compile(r"\{(\d+)(:[td])?\}")
MAX_PLACEHOLDER = 15


def normalise(s):
    return " ".join(s.split())


def placeholders(s):
    """The sorted placeholder numbers in s ({1}, {1:t} and {1:d} all count as 1)."""
    return sorted(int(m.group(1)) for m in PLACEHOLDER_RE.finditer(s))


def check_pattern(english):
    """Problems with an English pattern: captures must be separated by text."""
    problems = []
    parts = PLACEHOLDER_RE.split(english)
    # split gives [text, num, flag, text, num, flag, ..., text]
    texts = parts[0::3]
    for i, t in enumerate(texts[1:-1], 1):
        if t == "":
            problems.append("placeholders %d and %d are adjacent" % (i, i + 1))
    nums = placeholders(english)
    if len(set(nums)) != len(nums):
        problems.append("placeholder used twice")
    if nums and max(nums) > MAX_PLACEHOLDER:
        problems.append("placeholder above {%d}" % MAX_PLACEHOLDER)
    return problems


def read_table(path, seen=None):
    """[(english, [zh_TW, zh_CN, ko, ja])] of one catalogue file, raising
    ValueError on a bad row.  `seen` maps English already read (from other
    files) to where, so a row is never in two files."""
    rows = []
    seen = {} if seen is None else seen
    with open(path, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            line = line.rstrip("\n")
            if not line.strip() or line.startswith("#"):
                continue
            cols = line.split("|")
            where = "%s:%d" % (shown(path), n)
            if len(cols) != len(LANGS) + 1:
                raise ValueError("%s: expected %d columns (english|%s), got %d"
                                 % (where, len(LANGS) + 1, "|".join(LANGS), len(cols)))
            english = normalise(cols[0])
            values = [c.strip() for c in cols[1:]]
            if not english:
                raise ValueError("%s: empty English text" % where)
            if english in seen:
                raise ValueError("%s: duplicate entry %r (also at %s)" % (where, english, seen[english]))
            seen[english] = where
            for lang, v in zip(LANGS, values):
                if not v:
                    raise ValueError("%s: missing %s translation" % (where, lang))
                if placeholders(v) != sorted(set(placeholders(english))):
                    raise ValueError("%s: %s placeholders %s do not match the English %s"
                                     % (where, lang, placeholders(v), placeholders(english)))
                if ":t}" in v or ":d}" in v:
                    raise ValueError("%s: %s uses {n:t}/{n:d}; mark them in English only"
                                     % (where, lang))
            for p in check_pattern(english):
                raise ValueError("%s: %s" % (where, p))
            rows.append((english, values))
    return rows


def read_catalogue(directory):
    """Every row of the catalogue, in CATALOGUE_FILES order.  A file in the
    directory that is not listed is an error, so nothing is silently left
    out."""
    present = sorted(f for f in os.listdir(directory) if f.endswith(".txt"))
    extra = [f for f in present if f not in CATALOGUE_FILES]
    if extra:
        raise ValueError("%s: unknown catalogue file(s) %s; add them to CATALOGUE_FILES"
                         % (shown(directory), ", ".join(extra)))
    rows = []
    seen = {}
    for name in CATALOGUE_FILES:
        path = os.path.join(directory, name)
        if os.path.exists(path):
            rows += read_table(path, seen)
    return rows


def render_json(rows):
    # one row per line keeps diffs readable
    body = ",\n".join(json.dumps([e] + v, ensure_ascii=False) for e, v in rows)
    return '{"langs": %s, "rows": [\n%s\n]}\n' % (json.dumps(LANGS), body)


def c_string(s):
    out = []
    for ch in s.encode("utf-8"):
        c = chr(ch)
        if c in '"\\':
            out.append("\\" + c)
        elif 32 <= ch < 127:
            out.append(c)
        else:
            # octal escapes cannot swallow the following characters
            out.append("\\%03o" % ch)
    return '"' + "".join(out) + '"'


def render_inc(rows):
    lines = [
        "/* Generated by tools/build_core_text.py from i18n/core_text/*.txt.",
        " * Do not edit; edit the catalogue and regenerate. */",
        "/* english, zh_TW, zh_CN, ko, ja */",
    ]
    for e, v in rows:
        lines.append("{%s}," % ", ".join(c_string(s) for s in [e] + v))
    return "\n".join(lines) + "\n"


def outputs(catalogue):
    rows = read_catalogue(catalogue)
    return rows, render_json(rows), render_inc(rows)


def build(catalogue, json_out, inc_out):
    rows, js, inc = outputs(catalogue)
    for path, text in ((json_out, js), (inc_out, inc)):
        os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
    return rows


def main(argv):
    catalogue = argv[1] if len(argv) > 1 else DEFAULT_CATALOGUE
    json_out = argv[2] if len(argv) > 2 else DEFAULT_JSON
    inc_out = argv[3] if len(argv) > 3 else DEFAULT_INC
    try:
        rows = build(catalogue, json_out, inc_out)
    except ValueError as e:
        print("error: %s" % e)
        return 1
    print("%d rows -> %s, %s" % (len(rows), os.path.basename(json_out), os.path.basename(inc_out)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
