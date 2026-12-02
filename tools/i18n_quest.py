#!/usr/bin/env python3
"""Checks on a translated quest.lua (i18n/dat/<locale>/quest.lua) against
NetHack's English dat/quest.lua.  Used by tools/i18n_dat.py.

    python3 tools/i18n_quest.py [LOCALIZED ...]   # print problems, exit 1 on any

quest.lua is one Lua table of the quest's messages.  A translation changes
only the player-visible strings: every table key, message name and `output`
value stays as in English, and every string keeps the English one's
substitution codes (%l, %nC, %oh ...), which questpgr.c fills in.  The
native test (nethack_native_test --quest-lua) also loads each copy with the
engine's Lua.
"""

import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
ENGLISH = os.path.join(ROOT, "thirdparty", "NetHack", "dat", "quest.lua")

# values that are names the code reads, not text
KEPT_KEYS = {"output"}
KEPT_TABLES = {"msg_fallbacks"}

# convert_line() in questpgr.c builds a line in BUFSZ (256) bytes; the port
# cuts a name short rather than overflow it (native/port/nhgodot_quest.c).
# So that no name is cut, a line plus room for its names is held to
# LINE_BYTES.  Most names are under 30 bytes; the Tourist's artifact is 66.
LINE_BYTES = 250
CODE_ROOM = 30
CODE_ROOM_IN = {"Tou": {"o": 66, "O": 66}}


class ParseError(Exception):
    pass


_TOKEN = re.compile(r"""
    (?P<space>\s+)
  | (?P<comment>--(?:\[(?P<ceq>=*)\[.*?\](?P=ceq)\]|[^\n]*))
  | (?P<long>\[(?P<leq>=*)\[(?P<lbody>.*?)\](?P=leq)\])
  | (?P<str>"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')
  | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
  | (?P<num>\d+)
  | (?P<punct>[{}=,;\[\]])
""", re.S | re.X)

_ESCAPES = {"n": "\n", "t": "\t", "\\": "\\", '"': '"', "'": "'", "r": "\r",
            "a": "\a", "b": "\b", "f": "\f", "v": "\v", "\n": "\n"}


def _unescape(body):
    out, i = [], 0
    while i < len(body):
        ch = body[i]
        if ch == "\\" and i + 1 < len(body):
            nxt = body[i + 1]
            if nxt not in _ESCAPES:
                raise ParseError("unsupported escape \\%s" % nxt)
            out.append(_ESCAPES[nxt])
            i += 2
        else:
            out.append(ch)
            i += 1
    return "".join(out)


def _tokens(text):
    pos, line = 0, 1
    while pos < len(text):
        m = _TOKEN.match(text, pos)
        if not m:
            raise ParseError("line %d: unexpected %r" % (line, text[pos:pos + 20]))
        kind = m.lastgroup if m.lastgroup not in ("ceq", "leq", "lbody") else None
        if m.group("long") is not None:
            body = m.group("lbody")
            if body.startswith("\r\n"):
                body = body[2:]
            elif body.startswith("\n"):
                body = body[1:]
            yield ("str", body, line)
        elif m.group("str") is not None:
            yield ("str", _unescape(m.group("str")[1:-1]), line)
        elif m.group("name") is not None:
            yield ("name", m.group("name"), line)
        elif m.group("num") is not None:
            yield ("num", m.group("num"), line)
        elif m.group("punct") is not None:
            yield ("punct", m.group("punct"), line)
        line += m.group(0).count("\n")
        pos = m.end()
    yield ("end", None, line)


def parse(text):
    """quest.lua's strings as [(path, value, line)], path being the keys
    (names, or 1-based positions in an array) down to the string.  Raises
    ParseError when the text is not the one-table shape quest.lua has."""
    toks = list(_tokens(text))
    pos = [0]

    def peek(k=0):
        return toks[pos[0] + k]

    def take(kind, value=None):
        t = toks[pos[0]]
        if t[0] != kind or (value is not None and t[1] != value):
            raise ParseError("line %d: expected %s, found %r" % (t[2], value or kind, t[1]))
        pos[0] += 1
        return t

    out = []

    def table(path):
        take("punct", "{")
        n = 0
        while not (peek()[0] == "punct" and peek()[1] == "}"):
            if peek()[0] == "name" and peek(1)[:2] == ("punct", "="):
                key = take("name")[1]
            else:
                n += 1
                key = n
            if key != n:
                take("punct", "=")
            value(path + (key,))
            if peek()[0] == "punct" and peek()[1] in ",;":
                pos[0] += 1
            elif not (peek()[0] == "punct" and peek()[1] == "}"):
                raise ParseError("line %d: expected , or }" % peek()[2])
        take("punct", "}")

    def value(path):
        t = peek()
        if t[0] == "str":
            pos[0] += 1
            out.append((path, t[1], t[2]))
        elif t[0] == "punct" and t[1] == "{":
            table(path)
        else:
            raise ParseError("line %d: unexpected %r" % (t[2], t[1]))

    take("name", "questtext")
    take("punct", "=")
    table(("questtext",))
    if peek()[0] != "end":
        raise ParseError("line %d: text after the questtext table" % peek()[2])
    return out


def codes(s):
    """The substitution codes in a string, as questpgr.c's convert_line()
    reads them: % and the code letter, and a modifier letter after it."""
    out = []
    for line in s.split("\n"):
        i = 0
        while i < len(line):
            if line[i] == "%" and i + 1 < len(line):
                code = line[i + 1]
                mod = line[i + 2] if i + 2 < len(line) else ""
                if mod in "AaCPpSst" and mod:
                    i += 3
                elif mod and mod in "hHiIjJ" and code.lower() in "dlno":
                    i += 3
                else:
                    mod = ""
                    i += 2
                out.append("%" + code + mod)
            else:
                i += 1
    return sorted(out)


def kept(path):
    return path[-1] in KEPT_KEYS or any(p in KEPT_TABLES for p in path)


def check(localized, english=ENGLISH, rel=None):
    """Problems with one translated quest.lua, as strings."""
    rel = rel or localized
    with open(english, encoding="utf-8") as f:
        want = parse(f.read())
    try:
        with open(localized, encoding="utf-8") as f:
            got = parse(f.read())
    except ParseError as e:
        return ["%s: not a quest.lua table (%s)" % (rel, e)]
    except UnicodeDecodeError as e:
        return ["%s: not UTF-8 (%s)" % (rel, e)]
    problems = []
    want_paths = [p for p, _, _ in want]
    got_paths = [p for p, _, _ in got]
    if want_paths != got_paths:
        missing = sorted(set(want_paths) - set(got_paths), key=str)
        extra = sorted(set(got_paths) - set(want_paths), key=str)
        problems.append("%s: keys differ from the English quest.lua (missing %s; extra %s)"
                        % (rel, [".".join(map(str, p[1:])) for p in missing[:5]] or "none",
                           [".".join(map(str, p[1:])) for p in extra[:5]] or "none"))
        return problems
    for (path, en, _), (_, tr, line) in zip(want, got):
        name = ".".join(map(str, path[1:]))
        if kept(path) and tr != en:
            problems.append("%s:%d: %s must stay %r" % (rel, line, name, en))
        if codes(tr) != codes(en):
            problems.append("%s:%d: %s: substitution codes %s differ from English %s"
                            % (rel, line, name, " ".join(codes(tr)) or "none",
                               " ".join(codes(en)) or "none"))
        rooms = CODE_ROOM_IN.get(path[1], {})
        for k, ln in enumerate(tr.split("\n")):
            room = len(ln.encode("utf-8")) + sum(rooms.get(c[1], CODE_ROOM)
                                                 for c in codes(ln) if c[1] != "%")
            if room > LINE_BYTES:
                problems.append("%s:%d: %s line %d is %d bytes with room for its codes (max %d)"
                                % (rel, line, name, k + 1, room, LINE_BYTES))
    return problems


def main(argv):
    paths = argv or [os.path.join(ROOT, "i18n", "dat", loc, "quest.lua")
                     for loc in ("zh_TW", "zh_CN", "ko", "ja")]
    problems = []
    for p in paths:
        problems += check(p, rel=os.path.relpath(p, ROOT))
    for p in problems:
        print("PROBLEM " + p)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
