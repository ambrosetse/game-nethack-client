# Translation catalogue

Everything the NetHack core shows the player is translated here, into
`zh_TW`, `zh_CN`, `ko` and `ja`. (The frontend's own UI strings are in
`tools/locale_table.txt`.) Text with no translation is shown in English.

| Path | What it is |
|---|---|
| `engine_strings.txt` | Every string the engine can show, extracted from `thirdparty/NetHack` by `tools/extract_core_strings.py`. Generated; CI fails if it is stale. |
| `core_text/*.txt` | Translation rows, one file per area. `tools/build_core_text.py` compiles them into `godot/locale/core_text.json` and `native/bridge/core_text_table.inc`. |
| `dat/<locale>/<file>` | Translated copies of NetHack's data files: help and text files, rumours, oracles and the encyclopedia. |

## Areas

Each area has exactly one file, and a row lives in the file of the area whose
source produces it, so work on one area never touches another area's file. The
`area` column of `engine_strings.txt` gives the area of every extracted
string. A string used in several source files belongs to the area with most
of the uses; ties go to the earlier area in this table.

| Area | File | Source files |
|---|---|---|
| Names | `core_text/names.txt` | Monster names (`include/monsters.h`), objects and their unidentified appearances (`include/objects.h`), artifacts (`include/artilist.h`), dungeon features (`include/defsym.h`), roles, ranks, gods and races (`src/role.c`); the name-building code in `objnam.c` and `do_name.c` |
| Messages: combat and monsters | `core_text/msg_combat.txt` | `uhitm.c mhitu.c mhitm.c mthrowu.c dothrow.c explode.c mcastu.c monmove.c mon.c dog.c dogmove.c makemon.c muse.c steal.c were.c worm.c minion.c wizard.c weapon.c dokick.c` |
| Messages: items and inventory | `core_text/msg_items.txt` | `invent.c pickup.c mkobj.c o_init.c do_wear.c wield.c worn.c eat.c potion.c read.c apply.c zap.c artifact.c write.c music.c` |
| Messages: everything else | `core_text/msg_other.txt` | every other `src/*.c`, including `decl.c`'s shared messages |
| Interface text | `core_text/ui_text.txt` | Text outside the messages that the miss tool finds: character selection, help, option and command menus, the key and command lists, `^X` attributes, the end-of-game disclosure, rank titles on the status line |
| Generic patterns | `core_text/ui_fallback.txt` | Patterns so general they would shadow a row in any other file, tried last |
| Help and text files | `dat/<locale>/help hh cmdhelp keyhelp history opthelp optmenu usagehlp wizhelp tribute porthelp`, and `dat/<locale>/quest.lua` for quest text | `dat/` |
| Rumours and oracles | `dat/<locale>/rumors.tru rumors.fal oracles.txt engrave.txt epitaph.txt bogusmon.txt` | `dat/` |
| Encyclopedia | `dat/<locale>/data.base` | `dat/data.base` |

The area lists are `AREA_OF_FILE` in `tools/extract_core_strings.py`. If you
change them, regenerate `engine_strings.txt` and update this table.

## Rows

```
english|zh_TW|zh_CN|ko|ja
```

- Lines starting with `#`, and blank lines, are ignored. The English column
  is matched with its whitespace collapsed.
- Every row needs all four translations. Each translation must use exactly
  the English row's placeholders. CI fails a row that breaks either rule, and
  a row that appears in two files.
- Placeholders, in the English column:
  - `{n}` matches any text and copies it unchanged. `%s`, `%c` and `%x`
    become `{n}`.
  - `{n:d}` matches only a number (`[+-]digits`) and copies it. `%d`, `%ld`,
    `%u` and `%i` become `{n:d}`.
  - `{n:t}` matches any text and translates it (see below).

  Translations write plain `{n}` and may reorder placeholders. Two
  placeholders may not touch: `"{1}{2}"` cannot be matched. `engine_strings.txt`
  marks such formats with `!adjacent`. Write one row per variant instead, or
  a pattern around the parts that do vary.
- `engine_strings.txt` gives each string in this form already. For example,
  `You("see here %s.", ...)` is listed as `You see here {1}.`. The `You`,
  `Your`, `You_feel`, `pline_The`, `There` and `verbalize` functions add
  their prefix ("You ", "The " …) or quotes, and the list includes them.
- A format the engine fills in from fragments (for example `"This door%s."`
  with `" is locked"`) is best written as exact rows for its whole messages:
  `This door is locked.`.

### How a line is matched

The matcher is in `native/bridge/core_text.cpp`, with a GDScript copy in
`godot/scripts/core/core_text.gd`. CI holds both to the same cases
(`godot/tests/core_text_cases.txt`) and compares them on every row.

1. A trailing choice suffix (` [ynq]`, ` (y)`) is set aside and put back on
   afterwards.
2. Exact rows are tried first: as written, then with whitespace collapsed,
   then with the first letter's case swapped.
3. Then pattern rows are tried, in file order (`msg_combat`, `msg_items`,
   `msg_other`, `names`), and within a file in row order. The first match
   wins, so put specific patterns before general ones. Patterns are indexed
   by their leading or trailing literal text, so only a few are tried per
   line. A pattern with placeholders at both ends (`{1} and {2}`) is checked
   against every line and should be rare.
4. In multi-line text, each line is translated on its own. A paragraph is
   tried as one string only when none of its lines translates, which covers
   text the core wrapped.

### Names inside messages (`{n:t}`)

The engine builds object and monster names ("a +0 dagger", "2 uncursed food
rations", "the newt") and puts them into messages with `%s`. A `{n:t}`
capture translates such a name like this:

1. as an exact row (`newt`);
2. else through the pattern rows, up to four levels deep (`the {1:t}` →
   `newt`);
3. else word by word, which suits short phrases such as "neutral female
   human".

A pattern only matches when every one of its `{n:t}` captures translates.
Otherwise the next pattern is tried, and a line that no pattern fully covers
stays in English: with no row for `door`, "The door opens." is not turned
into a half-translated line by the `The {1:t}` name pattern.

So names are translated in two parts:

- **Name rows** (`names.txt`): every monster, object, appearance and
  artifact, singular and plural (`food ration`, `food rations`). Capitalised
  forms only when the engine prints them at the start of a sentence.
- **Composition patterns** (`names.txt`) for what `doname()`/`xname()`
  and `x_monnam()` add: articles (`a {1:t}`, `an {1:t}`, `the {1:t}`,
  `The {1:t}`), counts (`{1:d} {2:t}`), BUC and erosion (`uncursed {1:t}`,
  `rusty {1:t}`), enchantment (`+{1:d} {2:t}`), and suffixes (`{1:t} (being
  worn)`, `{1:t} named {2}`). Each pattern handles one layer. Nesting builds
  "2 uncursed food rations" from `{1:d} {2:t}`, then `uncursed {1:t}`, then
  `food rations`. Use `{n:d}` for numbers so that a count pattern only
  matches a count.
- **Message rows** (the three `msg_*.txt` files) mark the name slots `{n:t}`:
  `You see here {1:t}.`, `{1:t} bites!`. Mark only the slots that hold a
  name: a `{n}` slot is copied as it is.

`names.txt` is searched after the message and interface files, so a
general name pattern such as `{1:d} {2:t}` never wins over a message
pattern. Only `ui_fallback.txt` comes later. The order is
`CATALOGUE_FILES` in `tools/build_core_text.py`.
`godot/tests/core_text_fixture.txt` is a small worked example, and the cases
in `godot/tests/core_text_cases.txt` show what it produces.

CI fails a pattern row that can never match because a row tried before it
already matches its English. For example, `Contents of {1:t}` above
`Contents of the {1:t}` takes every line the second would. Move the specific
row above the general one.

### Korean particles

A Korean particle after a slot depends on the name that fills it, so ko
rows write both forms: `{1}을(를)`, `{1}이(가)`, `{1}은(는)`, `{1}와(과)`,
`{1}(으)로`, `{1}(이)라고`. The matcher picks one from the last syllable of
the filled-in text: `영원을`, `나무를`, `물로`, `단검으로`. When that text does
not end in Hangul, such as a player name in Latin letters, both forms stay.

## Translated data files

The engine reads its help and text files, rumours, oracles and the
encyclopedia from data files. A translated copy goes in
`dat/<locale>/<name>`, where `<name>` is the file's name in
`thirdparty/NetHack/dat`. SConstruct stages copies as
`godot/nethack_data/i18n/<locale>/`. Files that `makedefs` compiles
(`data.base`, `rumors.tru`/`.fal`, `oracles.txt`, `engrave.txt`,
`epitaph.txt`, `bogusmon.txt`) are compiled by a build of `makedefs` that
keeps UTF-8 (`native/tools/makedefs_utf8.c`). While the game language is
`<locale>`, the game opens the copy in place of the English file
(`nhgodot_fopen`). Without a copy it reads English.

- Translate a file into all four locales. CI fails when a file is missing
  for any of them. The list of translatable files is `tools/i18n_dat.py`.
- `data.base`: translate only the indented (tab) text. The lookup keys must
  stay exactly as in English, because the game matches them against English
  names. CI checks this.
- Lines have a byte limit, not counting the newline. A line of
  `oracles.txt` can be at most 78 bytes. A line of any other file `makedefs`
  compiles can be at most 142 bytes: `makedefs` cuts a longer line short and
  drops the rest of the file. A line of a file that is copied can be at most
  254 bytes. UTF-8 Chinese, Japanese and Korean take 3 bytes per character.
  CI checks the limits.
- Rumours and oracles follow the language the game was started in, because
  the game keeps their file offsets for the whole game. A game restored in
  a different language from the one it was saved in can show a garbled
  oracle.

### Quest text (`quest.lua`)

`quest.lua` holds the quest's messages: the legacy introduction, each
role's leader, guardians, nemesis and arrival texts, and the angels' and
demons' taunts. The game loads it each time it shows one, so it follows the
current language.

- Translate only the strings. Every table key, message name and `output`
  value stays as in English, and every string keeps exactly the English
  one's substitution codes (`%p`, `%l`, `%nC`, `%oh` …). CI checks both
  (`tools/i18n_quest.py`) and loads each copy with the engine's Lua
  (`nethack_native_test --quest-lua`).
- The codes insert the player's name, role, rank, god, leader, nemesis,
  guardians, artifact and places. In a translated game each name comes from
  the names catalogue (`native/port/nhgodot_quest.c`, called from a patched
  `questpgr.c`, see `NH_PATCHES` in SConstruct). The modifiers become:
  `s` a possessive (的, の, 의), `p` a plural (們, たち, 들), `h`/`i`/`j`
  a pronoun; `a`, `C` and `t` do nothing. `%x` is "see" or "sense" as a
  verb (看見, 見える, 보인다).
- Korean: a particle pair written right after a code (`%l을(를)`,
  `%n이(가)`, `%d와(과)`, `%H(으)로` …) takes the form that fits the name.
- Each line, plus about 30 bytes for each name it inserts, must fit 250
  bytes. A text window wraps at about 33 Chinese or Japanese characters.
- `nethack_native_test --quest GAMEDIR LANG ROLE` plays to the quest home
  in debug mode and fails on any English left in the legacy or arrival text.

## Checks

```sh
python3 tools/extract_core_strings.py        # regenerate engine_strings.txt
python3 tools/build_core_text.py             # regenerate the compiled tables
python3 tools/check_translations.py          # validate everything; prints coverage
```

`check_translations.py` fails on a row missing a language, a placeholder that
differs from the English, a duplicate row, a pattern row that can never
match, stale compiled tables, or a bad data-file copy. It also prints, per area, how many extracted engine strings
have a row. Coverage is only informational and never fails the build.

### Finding untranslated text

```sh
python3 tools/collect_i18n_misses.py         # needs `scons tests=yes`
```

plays a fixed tour of the game (character selection, help, options, command
lists, inventory, look, moves, ^X, a death and its disclosure, and the death
again for every role) in each of the four languages and lists, per language, every line that came back still
English, in `build/i18n-misses/<lang>.txt`. Lines that stay English on
purpose (people's names, paths, option names, command syntax, licences) are
regular expressions in `i18n/miss_exempt.txt` and go to
`<lang>.exempt.txt`. Do not commit the lists.

The tool uses the miss log, which also works in the game itself: set
`NETHACK_I18N_MISSLOG` to a file path and both translators (native and
GDScript) append each still-English line to it once. Unset, nothing is
recorded and nothing is opened.
