#!/usr/bin/env python3
"""Extract every English string the NetHack core can show, for translation.

    python3 tools/extract_core_strings.py [--nethack DIR] [--out FILE]
    python3 tools/extract_core_strings.py --check     # CI: fail if stale

Reads the pinned NetHack source (thirdparty/NetHack) and writes
i18n/engine_strings.txt: one line per distinct string, sorted by area,

    area<TAB>kind<TAB>english<TAB>sources

  area     the catalogue file that owns the string (i18n/README.md):
           names, msg_combat, msg_items or msg_other
  kind     message  - pline family (pline, You, Your, You_feel, There ...),
                      with the prefix the function adds ("You ", "The " ...)
           prompt   - yn_function and its macros, getlin, getdir, getobj ...
           window   - putstr / add_menu_str / end_menu text-window lines
           built    - Sprintf / Snprintf / Strcpy / Strcat literals (text
                      assembled into a buffer that may reach the player)
           cmdassist- the direction-key help (help_dir) message argument
           literal  - any other string literal in src/*.c that reads like
                      player text: messages kept in variables ("nomovemsg =
                      ...", "mesg = ...") or tables, and fragments filled
                      into a format; single words only from string tables
           name     - monster, object (incl. unidentified appearances),
                      artifact, role, race and dungeon-feature names
  english  the string in catalogue form: whitespace collapsed, printf
           conversions turned into placeholders (%s %c %x -> {n};
           %d %ld %u %i ... -> {n:d}), %% -> %.  "!adjacent" is appended
           (after a TAB) when two conversions touch and the string cannot
           be a pattern row as it stands.
  sources  the source files it appears in, comma separated

The list is reproducible from the pinned source; CI regenerates it with
--check and fails when the committed copy differs.
"""

import argparse
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
DEFAULT_NH = os.path.join(ROOT, "thirdparty", "NetHack")
DEFAULT_OUT = os.path.join(ROOT, "i18n", "engine_strings.txt")

# --- what to extract -------------------------------------------------------

# function -> (index of the text argument, kind, prefix the core adds)
CALLS = {
    "pline": (0, "message", ""),
    "pline_dir": (1, "message", ""),
    "pline_xy": (2, "message", ""),
    "pline_mon": (1, "message", ""),
    "custompline": (1, "message", ""),
    "urgent_pline": (0, "message", ""),
    "Norep": (0, "message", ""),
    "raw_printf": (0, "message", ""),
    "You": (0, "message", "You "),
    "Your": (0, "message", "Your "),
    "You_feel": (0, "message", "You feel "),
    "You_cant": (0, "message", "You can't "),
    "You_hear": (0, "message", "You hear "),
    "You_see": (0, "message", "You see "),
    "pline_The": (0, "message", "The "),
    "There": (0, "message", "There "),
    "verbalize": (0, "message", '"'),
    "yn_function": (0, "prompt", ""),
    "y_n": (0, "prompt", ""),
    "ynq": (0, "prompt", ""),
    "ynaq": (0, "prompt", ""),
    "nyaq": (0, "prompt", ""),
    "nyNaq": (0, "prompt", ""),
    "ynNaq": (0, "prompt", ""),
    "YN": (0, "prompt", ""),
    "paranoid_query": (1, "prompt", ""),
    "getlin": (0, "prompt", ""),
    "getdir": (0, "prompt", ""),
    "getobj": (0, "prompt", ""),
    "putstr": (2, "window", ""),
    "add_menu_str": (1, "window", ""),
    "add_menu_heading": (1, "window", ""),
    "end_menu": (1, "window", ""),
    "Sprintf": (1, "built", ""),
    "Snprintf": (2, "built", ""),
    "Strcpy": (1, "built", ""),
    "Strcat": (1, "built", ""),
    "help_dir": (2, "cmdassist", ""),
}
SUFFIX = {"verbalize": '"'}

# Calls whose string arguments never reach the player: comparisons, debug
# and error logs, file and environment names, scanning, the Lua bindings.
# A literal anywhere inside one of these is not extracted as kind "literal".
QUIET_CALLS = set("""
    impossible panic paniclog debugpline0 debugpline1 debugpline2 debugpline3
    debugpline4 config_error_add config_error_init sanity_check
    strcmp strcmpi strncmp strncmpi strcasecmp strncasecmp str_start_is
    str_end_is strstri strstr strchr strrchr index rindex strspn strcspn
    sscanf fopen dlb_fopen fopen_datafile fopen_config_file freopen getenv
    nh_getenv setenv fprintf Fprintf printf puts fputs perror
    match_optname fqname load_lua nhl_loadlua nhl_error nhl_add_table_entry_int
    nhl_add_table_entry_str nhl_add_table_entry_bool nhl_add_table_entry_char
    nhl_add_table_entry_region nhl_get_field_str get_table_str
    get_table_str_opt get_table_int get_table_int_opt get_table_boolean
    get_table_boolean_opt get_table_option get_table_mapchr
    get_table_mapchr_opt lua_getfield lua_setfield lua_pushstring
    lua_setglobal lua_getglobal luaL_error luaL_checkoption luaL_newmetatable
    luaL_checkudata luaL_testudata luaL_setfuncs luaL_requiref lua_pushliteral
    l_selection_check nhl_push_anything Sfo_char Sfi_char Sfo_int Sfi_int
    Sfo_string Sfi_string livelog_printf gamelog_add
""".split())

# Message sources by area.  A string used in several files belongs to the
# area most of its uses are in (ties: the order of AREAS).  Files not listed
# are msg_other.  Names (kind "name") always belong to names.
AREAS = ["names", "msg_combat", "msg_items", "msg_other"]
AREA_OF_FILE = {}
for _f in ("objnam.c do_name.c").split():
    AREA_OF_FILE[_f] = "names"
for _f in ("uhitm.c mhitu.c mhitm.c mthrowu.c dothrow.c explode.c mcastu.c "
           "monmove.c mon.c dog.c dogmove.c makemon.c muse.c steal.c were.c "
           "worm.c minion.c wizard.c weapon.c dokick.c").split():
    AREA_OF_FILE[_f] = "msg_combat"
for _f in ("invent.c pickup.c mkobj.c o_init.c do_wear.c wield.c worn.c eat.c "
           "potion.c read.c apply.c zap.c artifact.c write.c music.c").split():
    AREA_OF_FILE[_f] = "msg_items"

# name tables: file -> {macro: [argument indexes holding names]}
NAME_TABLES = {
    "include/monsters.h": {"NAM": [0], "NAMS": [0, 1, 2]},
    "include/objects.h": {m: [0, 1] for m in (
        "OBJ WEAPON PROJECTILE BOW ARMOR HELM CLOAK SHIELD GLOVES BOOTS "
        "DRGN_ARMR RING AMULET TOOL CONTAINER EYEWEAR WEPTOOL FOOD POTION "
        "SCROLL SPELL WAND COIN GEM ROCK").split()},
    "include/artilist.h": {"A": [0]},
    "include/defsym.h": {"PCHAR": [3], "PCHAR2": [4]},
}
# role.c: every literal inside the roles[] and races[] tables (names); decl.c:
# every literal of the c_common_strings table (shared messages)
ROLE_FILE = "src/role.c"
FILECODE_RE = re.compile(r"^[A-Z][a-z]{2}$")  # "Arc", "Hum": file codes

# --- C scanning ------------------------------------------------------------

TOKEN_RE = re.compile(r"""
    (?P<comment>/\*.*?\*/|//[^\n]*)
  | (?P<string>"(?:\\.|[^"\\\n])*")
  | (?P<char>'(?:\\.|[^'\\\n])*')
  | (?P<ident>[A-Za-z_][A-Za-z_0-9]*)
  | (?P<newline>\n)
  | (?P<punct>[(){}\[\],?:;#])
  | (?P<other>.)
""", re.S | re.X)

C_ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'",
             "a": "\a", "b": "\b", "f": "\f", "v": "\v", "?": "?", "0": "\0"}


def c_unescape(body):
    out = []
    i = 0
    while i < len(body):
        c = body[i]
        if c != "\\" or i + 1 == len(body):
            out.append(c)
            i += 1
            continue
        n = body[i + 1]
        if n in "01234567":
            j = i + 1
            while j < len(body) and j < i + 4 and body[j] in "01234567":
                j += 1
            out.append(chr(int(body[i + 1:j], 8)))
            i = j
        elif n == "x":
            j = i + 2
            while j < len(body) and body[j] in "0123456789abcdefABCDEF":
                j += 1
            out.append(chr(int(body[i + 2:j] or "0", 16)))
            i = j
        else:
            out.append(C_ESCAPES.get(n, n))
            i += 2
    return "".join(out)


def tokens(text):
    """[(type, value, line)] without comments, whitespace and preprocessor
    lines."""
    text = text.replace("\\\r\n", " ").replace("\\\n", " ")
    out = []
    line = 1
    bol = True
    in_pp = False
    for m in TOKEN_RE.finditer(text):
        kind = m.lastgroup
        val = m.group()
        if kind == "newline":
            line += 1
            bol = True
            in_pp = False
            continue
        if kind == "comment":
            line += val.count("\n")
            continue
        if kind == "other" and val.isspace():
            continue
        if bol and val == "#":
            in_pp = True
        bol = False
        if not in_pp:
            out.append((kind, val, line))
    return out


def call_args(toks, i):
    """toks[i] is '('.  Returns (list of argument token lists, index after
    the closing ')')."""
    depth = 0
    args = [[]]
    j = i
    while j < len(toks):
        kind, val, _ = toks[j]
        if val in "([{" and kind == "punct":
            depth += 1
            if depth > 1:
                args[-1].append(toks[j])
        elif val in ")]}" and kind == "punct":
            depth -= 1
            if depth == 0:
                return args, j + 1
            args[-1].append(toks[j])
        elif val == "," and kind == "punct" and depth == 1:
            args.append([])
        else:
            args[-1].append(toks[j])
        j += 1
    return args, j


def literal_groups(arg, used=None):
    """The string-literal groups (adjacent literals concatenated) in one
    argument, skipping literals that are arguments of nested calls.  The
    tokens taken are added to the set used (by id)."""
    groups = []
    cur = None
    stack = []  # True for a call's parentheses, False for grouping
    prev = None
    for tok in arg:
        kind, val, _ = tok
        if kind == "punct" and val == "(":
            stack.append(prev is not None and prev[0] == "ident")
        elif kind == "punct" and val == ")":
            if stack:
                stack.pop()
        in_call = any(stack)
        if kind == "string" and not in_call:
            if used is not None:
                used.add(id(tok))
            s = c_unescape(val[1:-1])
            if cur is None:
                cur = s
            else:
                cur += s
        else:
            if cur is not None:
                groups.append(cur)
            cur = None
        prev = (kind, val)
    if cur is not None:
        groups.append(cur)
    return groups


# --- printf -> catalogue placeholders --------------------------------------

CONV_RE = re.compile(r"%(?:%|[-+ #0]*(?:\*|\d+)?(?:\.(?:\*|\d+))?"
                     r"(?:hh|h|ll|l|L|z|j|t)?([diouxXeEfgGcsp]))")
INT_CONVS = set("diou")


def normalise(s):
    return " ".join(s.split())


def to_pattern(fmt):
    """(english in catalogue form, adjacent) for a printf format."""
    out = []
    n = 0
    pos = 0
    adjacent = False
    last_cap_end = None
    for m in CONV_RE.finditer(fmt):
        out.append(fmt[pos:m.start()])
        if m.group() == "%%":
            out.append("%")
        else:
            if last_cap_end == m.start():
                adjacent = True
            n += 1
            out.append("{%d:d}" % n if m.group(1) in INT_CONVS else "{%d}" % n)
            last_cap_end = m.end()
        pos = m.end()
    out.append(fmt[pos:])
    return normalise("".join(out)), adjacent


HAS_WORD = re.compile(r"[A-Za-z]{2}")


def wanted(kind, text):
    if not HAS_WORD.search(CONV_RE.sub("", text)):
        return False
    if kind in ("built", "literal"):
        # buffers and literals also hold file names, option names and debug
        # text; keep what reads like words shown to a player
        plain = CONV_RE.sub("", text)
        if " " not in plain.strip() and not re.search(r"[.!?:]$", plain.strip()):
            return False
    return True


# --- extraction -------------------------------------------------------------

def scan_calls(path, rel):
    with open(path, encoding="latin-1") as f:
        toks = tokens(f.read())
    found = []
    used = set()
    for i, (kind, val, line) in enumerate(toks):
        if kind != "ident" or val not in CALLS:
            continue
        if i + 1 >= len(toks) or toks[i + 1][1] != "(":
            continue
        # skip the definitions themselves: "void\nYou(const char *line, ...)"
        if i > 0 and toks[i - 1][0] == "ident" and toks[i - 1][1] in (
                "void", "char", "int", "boolean", "staticfn", "extern"):
            continue
        idx, kind_, prefix = CALLS[val]
        args, _ = call_args(toks, i + 1)
        if idx >= len(args):
            continue
        for g in literal_groups(args[idx], used):
            text = prefix + g + SUFFIX.get(val, "")
            if wanted(kind_, text):
                found.append((kind_, text, rel))
    return found + scan_literals(toks, rel, used)


def string_table_ranges(toks):
    """{index of an initialiser's "{": index of its "}"} for initialisers
    holding only string literals ("= { "a", "b" "c", ... }")."""
    out = {}
    for i, (kind, val, _) in enumerate(toks):
        if not (kind == "punct" and val == "{" and i > 0 and toks[i - 1][1] == "="):
            continue
        j = i + 1
        expect_str = True
        ok = False
        while j < len(toks):
            k, v, _ = toks[j]
            if k == "string":
                ok = True
                expect_str = False
            elif k == "punct" and v == "," and not expect_str:
                expect_str = True
            elif k == "punct" and v == "}":
                break
            else:
                ok = False
                break
            j += 1
        if ok and j < len(toks):
            out[i] = j
    return out


def scan_literals(toks, rel, used):
    """The string literals not already taken as a call's text: messages held
    in variables and tables.  Skips literals inside QUIET_CALLS."""
    found = []
    tables = string_table_ranges(toks)
    stack = []  # callee name (or None) per open "(", "[" or "{"
    table_end = -1
    cur = None
    prev = None
    for i, tok in enumerate(toks):
        kind, val, _ = tok
        if kind == "string" and id(tok) not in used:
            s = c_unescape(val[1:-1])
            cur = s if cur is None else cur + s
            prev = tok
            continue
        if cur is not None:
            quiet = any(c in QUIET_CALLS or (c or "").startswith(("lua", "nhl_"))
                        for c in stack)
            in_table = i <= table_end
            if not quiet and (wanted("literal", cur)
                              or (in_table and HAS_WORD.search(cur)
                                  and not FILECODE_RE.match(cur))):
                found.append(("literal", cur, rel))
            cur = None
        if kind == "punct" and val in "([{":
            stack.append(prev[1] if val == "(" and prev and prev[0] == "ident" else None)
            if i in tables:
                table_end = tables[i]
        elif kind == "punct" and val in ")]}" and stack:
            stack.pop()
        prev = tok
    return found


def scan_names(path, rel, macros):
    with open(path, encoding="latin-1") as f:
        toks = tokens(f.read())
    found = []
    for i, (kind, val, line) in enumerate(toks):
        if kind != "ident" or val not in macros:
            continue
        if i + 1 >= len(toks) or toks[i + 1][1] != "(":
            continue
        args, _ = call_args(toks, i + 1)
        for idx in macros[val]:
            if idx < len(args):
                arg = args[idx]
                if len(arg) >= 1 and all(t[0] == "string" for t in arg):
                    s = "".join(c_unescape(t[1][1:-1]) for t in arg)
                    if HAS_WORD.search(s):
                        found.append(("name", s, rel))
    return found


def scan_tables(path, rel, tables, kind):
    """Every literal inside the named initialised tables of one file."""
    with open(path, encoding="latin-1") as f:
        text = f.read()
    found = []
    for table in tables:
        m = re.search(r"\b%s\s*(?:\[[^\]]*\])?\s*=\s*\{" % table, text)
        if not m:
            continue
        # the table ends at the first "};" at the start of a line
        end = text.find("\n};", m.end())
        for tkind, val, _ in tokens(text[m.end():end]):
            if tkind == "string":
                s = c_unescape(val[1:-1])
                if not HAS_WORD.search(s):
                    continue
                if kind == "name" and (FILECODE_RE.match(s) or "%" in s):
                    continue
                found.append((kind, s, rel))
    return found


def extract(nh):
    raw = []
    src = os.path.join(nh, "src")
    for name in sorted(os.listdir(src)):
        if name.endswith(".c"):
            raw += scan_calls(os.path.join(src, name), name)
    for rel, macros in sorted(NAME_TABLES.items()):
        raw += scan_names(os.path.join(nh, rel), os.path.basename(rel), macros)
    raw += scan_tables(os.path.join(nh, ROLE_FILE), "role.c", ("roles", "races"), "name")
    # decl.c c_common_strings: shared messages ("Nothing happens.", "Never mind." ...)
    raw += scan_tables(os.path.join(nh, "src", "decl.c"), "decl.c", ("c_common_strings",), "message")
    return merge(raw)


KIND_ORDER = ["message", "prompt", "window", "cmdassist", "built", "name", "literal"]


def merge(raw):
    """One entry per distinct catalogue English: area, kind, english,
    adjacent, sources."""
    by = {}
    for kind, text, src in raw:
        english, adjacent = (normalise(text), False) if kind == "name" else to_pattern(text)
        if not english:
            continue
        e = by.setdefault(english, {"kinds": set(), "files": {}, "adjacent": adjacent})
        e["kinds"].add(kind)
        e["files"][src] = e["files"].get(src, 0) + 1
    out = []
    for english, e in by.items():
        kind = min(e["kinds"], key=KIND_ORDER.index)
        if "name" in e["kinds"]:
            area = "names"
        else:
            votes = {}
            for f, n in e["files"].items():
                a = AREA_OF_FILE.get(f, "msg_other")
                votes[a] = votes.get(a, 0) + n
            area = max(AREAS, key=lambda a: (votes.get(a, 0), -AREAS.index(a)))
        out.append((area, kind, english, e["adjacent"], sorted(e["files"])))
    out.sort(key=lambda r: (AREAS.index(r[0]), r[2]))
    return out


def escape(s):
    return s.replace("\\", "\\\\").replace("\t", "\\t").replace("\n", "\\n")


def render(entries):
    lines = [
        "# Generated by tools/extract_core_strings.py from thirdparty/NetHack; do not edit.",
        "# area\tkind\tenglish\tsources[\t!adjacent]",
    ]
    for area, kind, english, adjacent, files in entries:
        cols = [area, kind, escape(english), ",".join(files)]
        if adjacent:
            cols.append("!adjacent")
        lines.append("\t".join(cols))
    return "\n".join(lines) + "\n"


def read_list(path):
    """[(area, kind, english, adjacent, sources)] from a written list."""
    out = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            cols = line.split("\t")
            english = cols[2].replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")
            out.append((cols[0], cols[1], english, len(cols) > 4, cols[3].split(",")))
    return out


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--nethack", default=DEFAULT_NH)
    ap.add_argument("--out", default=DEFAULT_OUT)
    ap.add_argument("--check", action="store_true",
                    help="fail if --out differs from a fresh extraction")
    a = ap.parse_args(argv[1:])
    if not os.path.isdir(os.path.join(a.nethack, "src")):
        print("NetHack source not found at %s (git submodule update --init)" % a.nethack)
        return 2
    entries = extract(a.nethack)
    text = render(entries)
    counts = {}
    for e in entries:
        counts[e[0]] = counts.get(e[0], 0) + 1
    summary = ", ".join("%s %d" % (k, counts.get(k, 0)) for k in AREAS)
    if a.check:
        try:
            with open(a.out, encoding="utf-8") as f:
                have = f.read()
        except OSError:
            have = None
        if have != text:
            print("%s is out of date: run python3 tools/extract_core_strings.py"
                  % os.path.relpath(a.out, ROOT))
            return 1
        print("%s is current (%d strings: %s)" % (os.path.relpath(a.out, ROOT), len(entries), summary))
        return 0
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("%d strings (%s) -> %s" % (len(entries), summary, os.path.relpath(a.out, ROOT)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
