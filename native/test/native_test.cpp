/*
 * native_test.cpp - headless test harness for the NetHack bridge.
 *
 *   nethack_native_test --dump-glyphs OUT.tsv
 *       Writes the glyph table (one line per glyph) for tools/check_glyph_
 *       coverage.py and tools/make_tileset.py.
 *
 *   nethack_native_test --play GAMEDIR [--seed N] [--expect-restore]
 *       Starts a game with a fixed seed, plays a scripted key sequence,
 *       answers every prompt, asserts that map, status, message and
 *       inventory events arrived (the inventory before the first command),
 *       then saves (S, y) and checks the game exited cleanly and a save file
 *       exists.  With --expect-restore, asserts that the run restored the
 *       previous save instead of starting a new character.
 *
 *   nethack_native_test --sweep play|death GAMEDIR --lang LANG [--seed N]
 *                       [--role ROLE]
 *       Plays a fixed tour of the game in LANG for tools/collect_i18n_
 *       misses.py: "play" covers character selection, the tutorial query,
 *       the intro, the status lines, '?' and every item of its menu, 'O',
 *       '#', 'i', ':', ';', moves, pickups and saving; "death" covers the
 *       quit prompt and a death in wizard mode (DYWYPI, disclosure,
 *       tombstone), as a neutral female human Valkyrie or, with --role,
 *       as ROLE with the rest left random.  Text the frontend translates itself (status fields,
 *       inventory names, data files) goes through nhb_core_text() here too,
 *       so with NETHACK_I18N_MISSLOG set every untranslated line is logged.
 *       Exit status 0 when the tour ran to its end.
 *
 *   nethack_native_test --core-text [DIR]
 *       Checks the core-text translator (nhb_core_text and its matcher) on
 *       DIR/core_text_cases.txt (default godot/tests, the cases the GDScript
 *       tests also run), and bounds its lookup time on a large synthetic
 *       table.
 *
 *   nethack_native_test --tombstone
 *       Checks that the window port's tombstone, with no language set, is
 *       the core's genl_outrip line for line, over causes of death that
 *       wrap at a space, mid-word and not at all.
 *
 *   nethack_native_test --dat-i18n SCRATCHDIR
 *       Checks that data files open their translated copy for the current
 *       language (nhgodot_fopen), using SCRATCHDIR as the game directory.
 *
 *   nethack_native_test --yn-count
 *       Checks the port's y/n answer to a count prompt ([yn#aq]): a count
 *       from the frontend's field sets yn_number, and a later '#' or digit
 *       answer never reuses it.
 *
 *   nethack_native_test --wipeout
 *       Checks that wearing an engraving (wipeout_text, nhgodot_engrave.c)
 *       rubs out whole UTF-8 characters, so translated text stays valid.
 *
 * Exit status 0 = pass.  Uses only the bridge (no Godot).
 *
 * NetHack may be freely redistributed.  See license for details.
 */
#include <algorithm>
#include <array>
#include <cctype>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <string>
#include <vector>

#include "core_text_matcher.h"
#include "nhbridge_cpp.h"

namespace fs = std::filesystem;

static int dump_glyphs(const char *path) {
    std::vector<nhb::GlyphInfo> t = nhb::glyph_table();
    FILE *f = std::fopen(path, "wb");
    if (!f) {
        std::perror(path);
        return 2;
    }
    std::fprintf(f, "glyph\tsymidx\tcolor\tttychar\tcategory\tsymname\tname\n");
    for (const nhb::GlyphInfo &g : t)
        std::fprintf(f, "%d\t%d\t%d\t%d\t%d\t%s\t%s\n", g.glyph, g.symidx,
                     g.color, g.ttychar, g.category, g.symname.c_str(),
                     g.name.c_str());
    std::fclose(f);
    std::printf("wrote %zu glyphs to %s\n", t.size(), path);
    return t.empty() ? 1 : 0;
}

static bool contains(const std::string &hay, const char *needle) {
    return hay.find(needle) != std::string::npos;
}

static int play(const std::string &game_dir, unsigned long seed,
                bool expect_restore) {
    nhb::Config cfg;
    cfg.game_dir = game_dir;
    if (cfg.game_dir.back() != '/' && cfg.game_dir.back() != '\\')
        cfg.game_dir += '/';
    cfg.name = "tester";
    cfg.role = "Valkyrie";
    cfg.race = "human";
    cfg.gender = "female";
    cfg.align = "neutral";
    cfg.extra_options = "color,!autopickup,!legacy,!splash_screen,"
                        "pettype:none,time,showexp";
    cfg.seed = seed;

    /* a free-text name must never add options to NETHACKOPTIONS */
    const struct {
        const char *in, *out;
    } names[] = {
        {"tester", "tester"},
        {"Bob,!autopickup", "Bob!autopickup"},
        {"x,windowtype:tty", "xwindowtypetty"},
        {"  a\tb\n ", "ab"},
        {",:", ""},
    };
    for (const auto &n : names) {
        std::string got = nhb::clean_player_name(n.in);
        if (got != n.out) {
            std::fprintf(stderr, "FAIL: clean_player_name(\"%s\") = \"%s\", "
                                 "want \"%s\"\n",
                         n.in, got.c_str(), n.out);
            return 1;
        }
    }

    /* glyph metadata must be usable before and during a game */
    if (nhb::glyph_table().empty()) {
        std::fprintf(stderr, "FAIL: empty glyph table\n");
        return 1;
    }
    if (!nhb::start(cfg)) {
        std::fprintf(stderr, "FAIL: could not start the worker\n");
        return 1;
    }

    /* scripted keys: search, walk around, look at inventory, then save */
    const char *script = "s" "l" "h" "j" "k" "i" "5s" ":" "\x10";
    size_t pos = 0;
    bool saving = false;
    int n_glyph = 0, n_status = 0, n_msg = 0, n_req = 0, n_menu = 0;
    /* inventory events with items before the first command prompt */
    int n_inv_start = 0;
    bool commanded = false;
    bool restored = false, game_over = false;
    int status = -1;
    std::string all_msgs;
    auto t0 = std::chrono::steady_clock::now();

    while (!game_over) {
        if (std::chrono::steady_clock::now() - t0 > std::chrono::seconds(120)) {
            std::fprintf(stderr, "FAIL: timed out\nmessages so far:\n%s\n",
                         all_msgs.c_str());
            nhb::request_save_quit();
            nhb::join(5000);
            return 1;
        }
        for (const nhb::Event &ev : nhb::wait(200)) {
            switch (ev.type) {
            case NHB_EV_PRINT_GLYPH:
                ++n_glyph;
                break;
            case NHB_EV_STATUS_UPDATE:
                ++n_status;
                break;
            case NHB_EV_INVENTORY:
                if (!commanded && !ev.items.empty())
                    ++n_inv_start;
                break;
            case NHB_EV_PUTSTR:
                if (ev.i[2] == 1 /* NHW_MESSAGE */) {
                    ++n_msg;
                    all_msgs += ev.s;
                    all_msgs += '\n';
                    if (contains(ev.s, "welcome back")
                        || contains(ev.s, "Restoring"))
                        restored = true;
                }
                break;
            case NHB_EV_RAW_PRINT:
                std::printf("raw: %s\n", ev.s.c_str());
                break;
            case NHB_EV_DISPLAY_WINDOW:
            case NHB_EV_DISPLAY_FILE:
                if (ev.i[2])
                    nhb::send_key(27);
                break;
            case NHB_EV_REQ_KEY:
                ++n_req;
                if (ev.i[0] == 1)
                    commanded = true;
                if (script[pos]) {
                    nhb::send_key((unsigned char) script[pos++]);
                } else if (!saving) {
                    saving = true;
                    nhb::send_key('S');
                } else {
                    nhb::send_key(27);
                }
                break;
            case NHB_EV_REQ_YN:
                ++n_req;
                /* "Really save?" and any other confirmation */
                if (saving || contains(ev.s, "save"))
                    nhb::send_key('y');
                else
                    nhb::send_key(ev.i[0] ? (int) ev.i[0] : 'n');
                break;
            case NHB_EV_REQ_LINE:
                ++n_req;
                nhb::send_text(ev.i[0] == 1 ? "tester" : "", ev.i[0] != 1);
                break;
            case NHB_EV_REQ_EXTCMD:
                ++n_req;
                nhb::send_extcmd(-1);
                break;
            case NHB_EV_REQ_MENU:
                ++n_req;
                ++n_menu;
                nhb::send_menu({}, {}, true);
                break;
            case NHB_EV_GAME_OVER:
                game_over = true;
                status = (int) ev.i[0];
                break;
            default:
                break;
            }
        }
    }
    nhb::join(5000);

    std::printf("events: glyphs=%d status=%d messages=%d requests=%d "
                "menus=%d inventory-at-start=%d exit=%d restored=%d\n",
                n_glyph, n_status, n_msg, n_req, n_menu, n_inv_start, status,
                restored ? 1 : 0);
    std::printf("--- messages ---\n%s----------------\n", all_msgs.c_str());

    int fails = 0;
    if (n_glyph == 0) {
        std::fprintf(stderr, "FAIL: no map (print_glyph) events\n");
        ++fails;
    }
    if (n_status == 0) {
        std::fprintf(stderr, "FAIL: no status_update events\n");
        ++fails;
    }
    if (n_msg == 0) {
        std::fprintf(stderr, "FAIL: no message window output\n");
        ++fails;
    }
    /* perm_invent is on by default, so the frontend's inventory panel is
     * filled before the player's first command, new game or restored */
    if (n_inv_start == 0) {
        std::fprintf(stderr, "FAIL: no inventory event before the first command\n");
        ++fails;
    }
    if (!saving) {
        std::fprintf(stderr, "FAIL: the scripted keys were not consumed\n");
        ++fails;
    }
    if (status != 0) {
        std::fprintf(stderr, "FAIL: exit status %d\n", status);
        ++fails;
    }
    bool have_save = false;
    std::error_code ec;
    fs::path save_dir = fs::path(game_dir) / "save";
    if (fs::is_directory(save_dir, ec))
        for (const auto &e : fs::directory_iterator(save_dir, ec))
            if (e.is_regular_file())
                have_save = true;
    if (!have_save) {
        std::fprintf(stderr, "FAIL: no save file in %s\n",
                     save_dir.string().c_str());
        ++fails;
    }
    if (expect_restore && !restored) {
        std::fprintf(stderr, "FAIL: the saved game was not restored\n");
        ++fails;
    }
    std::printf(fails ? "FAILED (%d)\n" : "PASSED\n", fails);
    return fails ? 1 : 0;
}

/* --- core text ------------------------------------------------------------ */

static std::string unescape(const std::string &s) {
    std::string out;
    for (size_t i = 0; i < s.size(); ++i) {
        if (s[i] == '\\' && i + 1 < s.size()) {
            char n = s[++i];
            out += n == 'n' ? '\n' : n == 't' ? '\t' : n;
        } else {
            out += s[i];
        }
    }
    return out;
}

static std::vector<std::string> split(const std::string &s, char sep) {
    std::vector<std::string> out;
    size_t start = 0;
    for (;;) {
        size_t at = s.find(sep, start);
        out.push_back(s.substr(start, at == std::string::npos ? std::string::npos : at - start));
        if (at == std::string::npos)
            return out;
        start = at + 1;
    }
}

static bool read_lines(const std::string &path, std::vector<std::string> &lines) {
    FILE *f = std::fopen(path.c_str(), "rb");
    if (!f) {
        std::perror(path.c_str());
        return false;
    }
    std::string cur;
    int c;
    while ((c = std::fgetc(f)) != EOF) {
        if (c == '\n') {
            lines.push_back(cur);
            cur.clear();
        } else if (c != '\r') {
            cur += (char)c;
        }
    }
    if (!cur.empty())
        lines.push_back(cur);
    std::fclose(f);
    return true;
}

/* Rows owned by the caller, viewed as the matcher's row array. */
struct OwnedRows {
    std::vector<std::array<std::string, nhb_text::kLangCount + 1>> text;
    std::vector<std::array<const char *, nhb_text::kLangCount + 1>> ptrs;

    void add(const std::array<std::string, nhb_text::kLangCount + 1> &row) { text.push_back(row); }
    const char *const (*view())[nhb_text::kLangCount + 1] {
        ptrs.clear();
        for (auto &r : text) {
            std::array<const char *, nhb_text::kLangCount + 1> p;
            for (int k = 0; k <= nhb_text::kLangCount; ++k)
                p[k] = r[k].c_str();
            ptrs.push_back(p);
        }
        return reinterpret_cast<const char *const (*)[nhb_text::kLangCount + 1]>(ptrs.data());
    }
};

static std::string collapse(const std::string &s) {
    std::string out;
    bool pending = false;
    for (char c : s) {
        if (c == ' ' || c == '\t') {
            pending = !out.empty();
        } else {
            if (pending)
                out += ' ';
            pending = false;
            out += c;
        }
    }
    return out;
}

static std::string trim(const std::string &s) {
    size_t a = s.find_first_not_of(" \t"), b = s.find_last_not_of(" \t");
    return a == std::string::npos ? "" : s.substr(a, b - a + 1);
}

/* A catalogue file (english|zh_TW|zh_CN|ko|ja) read the way
 * tools/build_core_text.py reads it. */
static bool read_catalogue(const std::string &path, OwnedRows &rows) {
    std::vector<std::string> lines;
    if (!read_lines(path, lines))
        return false;
    for (const std::string &line : lines) {
        if (trim(line).empty() || line[0] == '#')
            continue;
        std::vector<std::string> cols = split(line, '|');
        if (cols.size() != nhb_text::kLangCount + 1) {
            std::printf("FAIL %s: bad row %s\n", path.c_str(), line.c_str());
            return false;
        }
        std::array<std::string, nhb_text::kLangCount + 1> row;
        row[0] = collapse(cols[0]);
        for (int k = 1; k <= nhb_text::kLangCount; ++k)
            row[k] = trim(cols[k]);
        rows.add(row);
    }
    return true;
}

static int lang_index(const std::string &lang) {
    static const char *const langs[] = {"zh_TW", "zh_CN", "ko", "ja"};
    for (int i = 0; i < nhb_text::kLangCount; ++i)
        if (lang == langs[i])
            return i;
    return -1;
}

/* 2 * kRowsHalf synthetic rows (half exact, half patterns of every shape the
 * index handles) and a fixed mix of messages; fails when a lookup takes
 * longer than kBoundUs on average, which a scan of every pattern would. */
static int core_text_bench() {
    constexpr int kRowsHalf = 5000;
    constexpr int kLookups = 20000;
    /* well above an indexed lookup, well below trying every pattern */
    constexpr double kBoundUs = 40.0;
    static const char *const verbs[] = {"hit", "miss", "bite", "kick", "zap", "read", "drop",
                                        "wield", "quaff", "eat", "see", "hear", "feel", "push"};
    const int nverbs = (int)(sizeof verbs / sizeof verbs[0]);
    OwnedRows rows;
    auto add = [&](const std::string &en) {
        std::string tr = en;
        for (const char *m : {":t}", ":d}"}) {
            size_t at;
            while ((at = tr.find(m)) != std::string::npos)
                tr.replace(at, 3, "}");
        }
        rows.add({en, "T " + tr, "S " + tr, "K " + tr, "J " + tr});
    };
    for (int i = 0; i < kRowsHalf; ++i)
        add("Synthetic message number " + std::to_string(i) + " is here.");
    /* the names the {1:t} captures below hold: a capture must translate */
    add("newt");
    add("jackal");
    /* pattern shapes: mostly a leading literal, a fifth a leading capture, ~1% captures at
     * both ends (scanned with a substring prefilter) */
    auto shape = [](int i) { return i % 100 == 2 ? 2 : i % 5 == 1 ? 1 : i % 2 ? 3 : 0; };
    for (int i = 0; i < kRowsHalf; ++i) {
        std::string v = verbs[i % nverbs], n = std::to_string(i);
        switch (shape(i)) {
        case 0: add("You " + v + " the {1:t} number " + n + " with {2}."); break;
        case 1: add("{1} " + v + "s you number " + n + "!"); break;
        case 2: add("{1} and " + v + " " + n + " {2}"); break;
        default: add("The {1:t} " + v + "s {2:d} times, " + n + "."); break;
        }
    }
    nhb_text::Matcher m(rows.view(), rows.text.size());
    std::vector<std::string> msgs;
    unsigned long x = 12345;
    int want = 0;
    for (int k = 0; k < kLookups; ++k) {
        x = x * 1103515245UL + 12345UL;
        int i = (int)((x >> 8) % kRowsHalf);
        std::string n = std::to_string(i);
        if (k % 6 == 5) {
            msgs.push_back("Nothing in the table looks like message " + n + " at all.");
            continue;
        }
        ++want;
        if (k % 6 == 4) {
            msgs.push_back("Synthetic message number " + n + " is here.");
            continue;
        }
        std::string v = verbs[i % nverbs];
        switch (shape(i)) {
        case 0: msgs.push_back("You " + v + " the newt number " + n + " with a dagger."); break;
        case 1: msgs.push_back("The gnome lord " + v + "s you number " + n + "!"); break;
        case 2: msgs.push_back("You hear a door open and " + v + " " + n + " far away"); break;
        default: msgs.push_back("The jackal " + v + "s 3 times, " + n + "."); break;
        }
    }
    int translated = 0;
    auto t0 = std::chrono::steady_clock::now();
    for (int k = 0; k < kLookups; ++k)
        if (m.translate(msgs[k], k % nhb_text::kLangCount) != msgs[k])
            ++translated;
    auto t1 = std::chrono::steady_clock::now();
    double us = std::chrono::duration<double, std::micro>(t1 - t0).count() / kLookups;
    int fails = 0;
    std::printf("core_text bench: %zu rows, %d lookups, %.2f us/lookup (bound %.0f), "
                "%d translated\n",
                rows.text.size(), kLookups, us, kBoundUs, translated);
    if (us > kBoundUs) {
        std::printf("FAIL core_text bench: %.2f us/lookup is over the bound\n", us);
        ++fails;
    }
    if (translated != want) {
        std::printf("FAIL core_text bench: %d of %d messages matched\n", translated, want);
        ++fails;
    }
    return fails;
}

/* nhb_core_text() and the matcher on the cases in DIR/core_text_cases.txt
 * ("real": the compiled-in catalogue through the C API; "fixture": a matcher
 * on DIR/core_text_fixture.txt).  godot/tests/run_tests.gd checks the
 * GDScript matcher on the same file, so the two give identical results. */
static int core_text(const std::string &dir) {
    std::vector<std::string> lines;
    OwnedRows fixture_rows;
    if (!read_lines(dir + "/core_text_cases.txt", lines)
        || !read_catalogue(dir + "/core_text_fixture.txt", fixture_rows))
        return 2;
    nhb_text::Matcher fixture(fixture_rows.view(), fixture_rows.text.size());
    int fails = 0, n = 0;
    for (const std::string &line : lines) {
        if (line.empty() || line[0] == '#')
            continue;
        std::vector<std::string> c = split(line, '\t');
        if (c.size() != 4) {
            std::printf("FAIL core_text_cases.txt: bad line %s\n", line.c_str());
            ++fails;
            continue;
        }
        std::string in = unescape(c[2]), want = unescape(c[3]), got;
        if (c[0] == "fixture") {
            got = fixture.translate(in, lang_index(c[1]));
        } else {
            nhb_set_core_lang(c[1].c_str());
            got = nhb_core_text(in.c_str());
        }
        ++n;
        if (got != want) {
            std::printf("FAIL core_text[%s %s] %s\n  got  %s\n  want %s\n", c[0].c_str(),
                        c[1].c_str(), in.c_str(), got.c_str(), want.c_str());
            ++fails;
        }
    }
    /* untranslated text is returned as the same pointer */
    nhb_set_core_lang("ja");
    const char *same = "Unknown message";
    if (nhb_core_text(same) != same) {
        std::printf("FAIL core_text: unknown text was copied\n");
        ++fails;
    }
    if (std::strcmp(nhb_core_lang(), "ja") != 0) {
        std::printf("FAIL core_text: nhb_core_lang() is not ja\n");
        ++fails;
    }
    nhb_set_core_lang(nullptr);
    if (nhb_core_lang() != nullptr) {
        std::printf("FAIL core_text: nhb_core_lang() is set after clearing it\n");
        ++fails;
    }
    std::printf("core_text: %d cases\n", n);
    fails += core_text_bench();
    std::printf(fails ? "core_text FAILED (%d)\n" : "core_text PASSED\n", fails);
    return fails ? 1 : 0;
}

/* --- translation sweep ----------------------------------------------------- */

/* One command typed at the command prompt, and the answers to the prompts it
 * raises, in order.  Answer tokens:
 *   y<c>      a y/n or object prompt: key c
 *   y@<text>  an object prompt: the letter of the inventory item whose
 *             (English) name contains <text>
 *   l<text>   a text prompt: <text>
 *   m<c>      a menu: the item whose accelerator is c
 *   m#<n>     a menu: the n-th selectable item
 *   x<name>   the extended command list: <name>
 *   k<c>      a key read outside the command prompt: c
 * A prompt with no answer queued gets ESC (or its cancel); answers left over
 * when the next command prompt arrives are dropped. */
struct SweepStep {
    std::string key;
    std::vector<std::string> answers;
};

/* index of "The NetHack license." in the help menu outside wizard mode */
constexpr int kHelpLicense = 13;

static std::vector<SweepStep> sweep_script(const std::string &which, int help_items) {
    std::vector<SweepStep> out;
    auto add = [&](const std::string &k, std::vector<std::string> a = {}) {
        out.push_back({k, a});
    };
    if (which == "death") {
        add("#", {"xquit", "yn"});       /* Really quit? no */
        add("\x17", {"lwand of death"}); /* ^W: wish (wizard mode) */
        add("z", {"y@wand", "y."});      /* zap it at yourself */
        return out;
    }
    add("i");
    add(":");
    add(";");
    add(".");
    /* the help menu and every item of it; the license is exempt */
    for (int n = 0; n < help_items; ++n) {
        if (n == kHelpLicense)
            continue;
        add("?", {"m#" + std::to_string(n)});
        add("\x1b");
        add("\x1b");
    }
    add("O");
    add("m");
    add("O");
    add("#", {"x?"});
    add("#");
    add("\x18"); /* ^X: attributes */
    add("\\");   /* discoveries */
    for (const char *k : {"h", "j", "k", "l", "y", "u", "b", "n", "s", ","})
        add(k);
    add("d", {"y@dagger"});
    add(",", {"m#0"});
    add("E", {"y-", "lElbereth"});
    add("x");
    add("x");
    add("w", {"y-"});
    add("w", {"y@long sword"});
    add("F", {"yh"});
    add("_", {"k\x1b"});
    add("\x10"); /* ^P */
    add("S", {"yy"});
    return out;
}

static std::string sweep_answer(std::vector<std::string> &queue, char kind) {
    if (queue.empty() || queue.front()[0] != kind)
        return std::string();
    std::string a = queue.front().substr(1);
    queue.erase(queue.begin());
    return a;
}

static int sweep(const std::string &which, const std::string &game_dir, const std::string &lang,
                 unsigned long seed, const std::string &role) {
    nhb::Config cfg;
    cfg.game_dir = game_dir;
    if (cfg.game_dir.back() != '/' && cfg.game_dir.back() != '\\')
        cfg.game_dir += '/';
    cfg.seed = seed;
    bool death = which == "death";
    if (death) {
        cfg.name = "wizard";
        cfg.role = role.empty() ? "Valkyrie" : role;
        cfg.race = role.empty() ? "human" : "random";
        cfg.gender = role.empty() ? "female" : "random";
        cfg.align = role.empty() ? "neutral" : "random";
        cfg.extra_options = "playmode:debug,!autopickup,pettype:none,time,showexp";
    } else {
        /* no role: the core asks, as when the player leaves it to the game */
        cfg.name = "tester";
        cfg.extra_options = "!autopickup,time,showexp";
    }
    nhb_set_core_lang(lang.c_str());
    if (!nhb::start(cfg)) {
        std::fprintf(stderr, "FAIL: could not start the worker\n");
        return 1;
    }
    /* before the first command: "Shall I pick?" no, then Valkyrie, human,
     * neutral (a Valkyrie is always female, so no gender menu), "Is this
     * ok?" yes, and no tutorial */
    std::vector<std::string> queue;
    if (!death)
        queue = {"yn", "mv", "mh", "mn", "my", "mn"};
    std::vector<SweepStep> script;
    size_t pos = 0;
    bool scripted = false, game_over = false;
    int help_items = 0, status = -1;
    std::vector<nhb::MenuItem> inventory;
    auto t0 = std::chrono::steady_clock::now();
    auto tr = [](const std::string &s) { (void) nhb_core_text(s.c_str()); };

    while (!game_over) {
        if (std::chrono::steady_clock::now() - t0 > std::chrono::seconds(300)) {
            std::fprintf(stderr, "FAIL: sweep timed out at step %zu\n", pos);
            nhb::request_save_quit();
            nhb::join(5000);
            return 1;
        }
        for (const nhb::Event &ev : nhb::wait(200)) {
            if (std::getenv("SWEEP_TRACE") && (ev.type >= 100 || ev.type == NHB_EV_GAME_OVER || ev.type == NHB_EV_RAW_PRINT))
                std::fprintf(stderr, "TRACE %d a=%ld s=%s | queue=%zu pos=%zu\n", ev.type, ev.i[0], ev.s.c_str(), queue.size(), pos);
            switch (ev.type) {
            /* text the frontend passes through core_text itself */
            case NHB_EV_STATUS_UPDATE:
                tr(ev.s);
                break;
            case NHB_EV_INVENTORY:
                inventory = ev.items;
                for (const nhb::MenuItem &it : ev.items)
                    tr(it.text);
                break;
            case NHB_EV_DISPLAY_FILE:
            case NHB_EV_DISPLAY_WINDOW:
                if (std::getenv("SWEEP_TRACE"))
                    std::fprintf(stderr, "%s\n", ev.s.c_str());
                tr(ev.s);
                if (ev.i[2])
                    nhb::send_key(27);
                break;
            case NHB_EV_RAW_PRINT:
                tr(ev.s);
                break;
            case NHB_EV_REQ_KEY:
                if (ev.i[0] == 1) {
                    if (!scripted) {
                        script = sweep_script(which, 1);
                        scripted = true;
                    }
                    queue.clear();
                    if (pos < script.size()) {
                        const SweepStep &st = script[pos++];
                        queue = st.answers;
                        for (char c : st.key)
                            nhb::send_key((unsigned char) c);
                    } else {
                        nhb::send_key(27);
                        if (!death)
                            nhb::request_save_quit();
                    }
                } else {
                    std::string a = sweep_answer(queue, 'k');
                    nhb::send_key(a.empty() ? 27 : (unsigned char) a[0]);
                }
                break;
            case NHB_EV_REQ_YN: {
                std::string a = sweep_answer(queue, 'y');
                int key = 27;
                if (!a.empty() && a[0] == '@') {
                    /* the last match: an item just wished for has the newest
                     * letter, after any of the same kind the role started with */
                    for (const nhb::MenuItem &it : inventory)
                        if (it.text.find(a.substr(1)) != std::string::npos)
                            key = it.ch;
                } else if (!a.empty()) {
                    key = (unsigned char) a[0];
                } else if (death && scripted && pos >= script.size()) {
                    key = 'y'; /* Die?, DYWYPI and every disclosure */
                }
                nhb::send_key(key);
                break;
            }
            case NHB_EV_REQ_LINE: {
                std::string a = sweep_answer(queue, 'l');
                if (ev.i[0] == 1)
                    nhb::send_text(cfg.name, false);
                else
                    nhb::send_text(a, a.empty());
                break;
            }
            case NHB_EV_REQ_EXTCMD: {
                std::string a = sweep_answer(queue, 'x');
                int id = -1;
                for (const nhb::MenuItem &it : ev.items)
                    if (!a.empty() && it.text == a)
                        id = it.identifier;
                nhb::send_extcmd(id);
                break;
            }
            case NHB_EV_REQ_MENU: {
                tr(ev.s2);
                std::vector<int> selectable;
                for (size_t k = 0; k < ev.items.size(); ++k)
                    if (ev.items[k].identifier)
                        selectable.push_back((int) k);
                /* the first help menu sets how many items the tour opens */
                if (scripted && !help_items && pos >= 1 && script[pos - 1].key == "?") {
                    help_items = (int) selectable.size();
                    script = sweep_script(which, help_items); /* same steps so far */
                }
                std::string a = sweep_answer(queue, 'm');
                int pick = -1;
                if (a.size() > 1 && a[0] == '#') {
                    int n = std::atoi(a.c_str() + 1);
                    if (n < (int) selectable.size())
                        pick = selectable[n];
                } else if (!a.empty()) {
                    for (int k : selectable)
                        if (ev.items[k].ch == (unsigned char) a[0])
                            pick = k;
                }
                if (pick >= 0)
                    nhb::send_menu({pick}, {-1}, false);
                else
                    nhb::send_menu({}, {}, true);
                break;
            }
            case NHB_EV_GAME_OVER:
                game_over = true;
                status = (int) ev.i[0];
                break;
            default:
                break;
            }
        }
    }
    nhb::join(5000);
    std::printf("sweep %s %s: %zu of %zu steps, help items %d, exit %d\n", which.c_str(),
                lang.c_str(), pos, script.size(), help_items, status);
    return pos >= script.size() ? 0 : 1;
}

extern "C" {
void nhgodot_configure(const char *game_dir, unsigned long seed);
FILE *nhgodot_fopen(const char *name, const char *mode);
int nhgodot_rip_check(const char *name, const char *killer, int format, long gold, char *why,
                      size_t whysize);
}

/* killer.format values (include/hack.h) */
enum { KILLED_BY_AN = 0, KILLED_BY = 1, NO_KILLER_PREFIX = 2 };

static int tombstone() {
    struct Case {
        const char *name, *killer;
        int format;
        long gold;
    };
    const Case cases[] = {
        {"wizard", "jackal", KILLED_BY_AN, 0},
        /* "killed by an orc" fills the line and a space follows it */
        {"wizard", "orc shaman", KILLED_BY_AN, 12},
        {"tester", "shot herself with a death ray", NO_KILLER_PREFIX, 1529},
        {"Agnes", "the wrath of an angry god while praying", KILLED_BY, 999999999},
        {"Abcdefghijklmnopqrstuvwxyz", "supercalifragilisticexpialidocious", NO_KILLER_PREFIX, 7},
        {"x", "a cockatrice corpse", KILLED_BY, 3},
    };
    nhb_set_core_lang(nullptr);
    int fails = 0;
    char why[2048];
    for (const Case &c : cases)
        if (nhgodot_rip_check(c.name, c.killer, c.format, c.gold, why, sizeof why)) {
            std::printf("FAIL tombstone: %s\n", why);
            ++fails;
        }
    std::printf(fails ? "tombstone FAILED (%d)\n" : "tombstone PASSED (%zu causes)\n",
                fails ? fails : sizeof cases / sizeof cases[0]);
    return fails ? 1 : 0;
}

static std::string read_via_port(const std::string &name) {
    FILE *f = nhgodot_fopen(name.c_str(), "r");
    if (!f)
        return "<none>";
    char buf[64] = {0};
    size_t n = std::fread(buf, 1, sizeof buf - 1, f);
    std::fclose(f);
    return std::string(buf, n);
}

/* nhgodot_fopen(): a data file opens its translated copy
 * (<game dir>i18n/<lang>/<name>) while that language is set, by bare name
 * and by the full name fqname() builds; English otherwise; never for
 * writing.  rumors/oracles follow the language the game started in. */
static int dat_i18n(const std::string &dir) {
    fs::remove_all(dir);
    fs::create_directories(dir + "/i18n/ja");
    auto put = [](const std::string &path, const char *text) {
        FILE *f = std::fopen(path.c_str(), "wb");
        std::fputs(text, f);
        std::fclose(f);
    };
    put(dir + "/hh", "english help");
    put(dir + "/i18n/ja/hh", "japanese help");
    put(dir + "/rumors", "english rumours");
    put(dir + "/i18n/ja/rumors", "japanese rumours");
    nhgodot_configure(dir.c_str(), 0);
    std::string full = dir + "/hh";
    struct Case {
        const char *lang;
        std::string name, want;
    };
    const Case cases[] = {
        {"ja", "hh", "japanese help"},
        {"ja", full, "japanese help"},
        {"ko", "hh", "english help"},
        {nullptr, "hh", "english help"},
        /* no game has started, so no language is fixed for these */
        {"ja", "rumors", "english rumours"},
        {"ja", "missing", "<none>"},
    };
    int fails = 0;
    for (const Case &c : cases) {
        nhb_set_core_lang(c.lang);
        std::string got = read_via_port(c.name);
        if (got != c.want) {
            std::printf("FAIL dat_i18n[%s] %s: got \"%s\", want \"%s\"\n", c.lang ? c.lang : "en",
                        c.name.c_str(), got.c_str(), c.want.c_str());
            ++fails;
        }
    }
    /* writing never goes to the translated copy */
    nhb_set_core_lang("ja");
    FILE *w = nhgodot_fopen("hh", "a");
    if (w) {
        std::fputs(" appended", w);
        std::fclose(w);
    }
    nhb_set_core_lang(nullptr);
    if (read_via_port("hh") != "english help appended") {
        std::printf("FAIL dat_i18n: append did not go to the English file\n");
        ++fails;
    }
    std::printf(fails ? "dat_i18n FAILED (%d)\n" : "dat_i18n PASSED\n", fails);
    return fails ? 1 : 0;
}

/* --- quest text ----------------------------------------------------------- */

extern "C" {
#include "lauxlib.h"
#include "lua.h"
#include "lualib.h"
void nhgodot_quest_english(int on);
}

static const char *const kQuestLangs[] = {"zh_TW", "zh_CN", "ko", "ja"};

/* Every key path in a Lua table, with the type of what it leads to. */
static void lua_paths(lua_State *L, int idx, const std::string &prefix,
                      std::vector<std::string> &out) {
    idx = lua_absindex(L, idx);
    lua_pushnil(L);
    while (lua_next(L, idx)) {
        std::string key = lua_type(L, -2) == LUA_TSTRING
                              ? std::string(lua_tostring(L, -2))
                              : "#" + std::to_string((long long) lua_tointeger(L, -2));
        std::string path = prefix + "." + key;
        if (lua_istable(L, -1))
            lua_paths(L, -1, path, out);
        else
            out.push_back(path + ":" + luaL_typename(L, -1));
        lua_pop(L, 1);
    }
}

/* quest.lua as the game opens it now (nhgodot_fopen), run with the
 * engine's Lua: its key paths and its source. */
static bool load_quest_lua(std::vector<std::string> &paths, std::string &source,
                           std::string &err) {
    FILE *f = nhgodot_fopen("quest.lua", "rb");
    if (!f) {
        err = "quest.lua does not open";
        return false;
    }
    std::string src;
    char buf[8192];
    size_t n;
    while ((n = std::fread(buf, 1, sizeof buf, f)) > 0)
        src.append(buf, n);
    std::fclose(f);
    lua_State *L = luaL_newstate();
    bool ok = luaL_loadbuffer(L, src.data(), src.size(), "quest.lua") == LUA_OK
              && lua_pcall(L, 0, 0, 0) == LUA_OK;
    if (!ok) {
        err = lua_tostring(L, -1) ? lua_tostring(L, -1) : "error";
    } else if (lua_getglobal(L, "questtext") != LUA_TTABLE) {
        ok = false;
        err = "questtext is not a table";
    } else {
        paths.clear();
        lua_paths(L, -1, "questtext", paths);
        std::sort(paths.begin(), paths.end());
        source = src;
    }
    lua_close(L);
    return ok;
}

/* Each language's quest.lua opens in place of the English one, loads with
 * the engine's Lua and has exactly the English keys; the English file opens
 * while nhgodot_quest_english() is set (the nemesis gas-cloud check). */
static int quest_lua(const std::string &dir) {
    nhgodot_configure(dir.c_str(), 0);
    int fails = 0;
    std::vector<std::string> en_paths, paths;
    std::string en_text, text, err;
    nhb_set_core_lang(nullptr);
    if (!load_quest_lua(en_paths, en_text, err)) {
        std::printf("FAIL quest_lua[en]: %s\n", err.c_str());
        return 1;
    }
    for (const char *lang : kQuestLangs) {
        nhb_set_core_lang(lang);
        if (!load_quest_lua(paths, text, err)) {
            std::printf("FAIL quest_lua[%s]: %s\n", lang, err.c_str());
            ++fails;
            continue;
        }
        if (text == en_text) {
            std::printf("FAIL quest_lua[%s]: the English quest.lua was opened\n", lang);
            ++fails;
        }
        if (paths != en_paths) {
            std::printf("FAIL quest_lua[%s]: keys differ from English (%zu vs %zu)\n", lang,
                        paths.size(), en_paths.size());
            ++fails;
        }
        nhgodot_quest_english(1);
        bool english = load_quest_lua(paths, text, err) && text == en_text;
        nhgodot_quest_english(0);
        if (!english) {
            std::printf("FAIL quest_lua[%s]: the English quest.lua did not open on request\n",
                        lang);
            ++fails;
        }
    }
    nhb_set_core_lang(nullptr);
    std::printf(fails ? "quest_lua FAILED (%d)\n" : "quest_lua PASSED (%zu keys)\n",
                fails ? fails : en_paths.size());
    return fails ? 1 : 0;
}

/* A line with ASCII letters left in it once the allowed words are taken out. */
static bool has_english(std::string line, const std::vector<std::string> &allowed) {
    for (const std::string &a : allowed)
        for (size_t p; (p = line.find(a)) != std::string::npos;)
            line.erase(p, a.size());
    for (unsigned char c : line)
        if (std::isalpha(c) && c < 0x80)
            return true;
    return false;
}

/* A debug-mode game in LANG as ROLE: the legacy introduction, then a level
 * teleport (^V, "?" and the quest home from the menu) to the quest home,
 * whose arrival text the game shows.  Both texts must be there and have no
 * English letters left but the player's name. */
static int quest_entry(const std::string &game_dir_in, const std::string &lang,
                       const std::string &role) {
    nhb::Config cfg;
    cfg.game_dir = game_dir_in;
    if (cfg.game_dir.back() != '/' && cfg.game_dir.back() != '\\')
        cfg.game_dir += '/';
    std::error_code ec;
    fs::remove_all(fs::path(cfg.game_dir) / "save", ec);
    cfg.name = "tester";
    cfg.role = role;
    cfg.race = "human";
    cfg.gender = "random";
    cfg.align = "random";
    cfg.extra_options = "playmode:debug,legacy,!autopickup,!splash_screen,pettype:none";
    cfg.seed = 7;
    nhb_set_core_lang(lang.c_str());
    if (!nhb::start(cfg)) {
        std::fprintf(stderr, "FAIL: could not start the worker\n");
        return 1;
    }
    enum { START, ASKED, CHOSE, ARRIVED } phase = START;
    std::vector<std::string> legacy, arrival;
    bool game_over = false;
    auto t0 = std::chrono::steady_clock::now();
    while (!game_over && phase != ARRIVED) {
        if (std::chrono::steady_clock::now() - t0 > std::chrono::seconds(60)) {
            std::fprintf(stderr, "FAIL: timed out in phase %d\n", (int) phase);
            break;
        }
        for (const nhb::Event &ev : nhb::wait(200)) {
            switch (ev.type) {
            case NHB_EV_PUTSTR:
                if (ev.i[2] == 5 /* NHW_TEXT */ || ev.i[2] == 4 /* NHW_MENU */)
                    (phase == START ? legacy : arrival).push_back(ev.s);
                break;
            case NHB_EV_DISPLAY_WINDOW:
            case NHB_EV_DISPLAY_FILE:
                if (ev.i[1])
                    nhb::send_key(27);
                break;
            case NHB_EV_REQ_KEY:
                if (phase == START) {
                    phase = ASKED;
                    nhb::send_key(0x16); /* ^V: level teleport */
                } else if (phase == CHOSE) {
                    phase = ARRIVED;
                } else {
                    nhb::send_key(27);
                }
                break;
            case NHB_EV_REQ_LINE:
                nhb::send_text(phase == ASKED ? "?" : "", phase != ASKED);
                break;
            case NHB_EV_REQ_YN:
                nhb::send_key(ev.i[0] ? (int) ev.i[0] : 'n');
                break;
            case NHB_EV_REQ_EXTCMD:
                nhb::send_extcmd(-1);
                break;
            case NHB_EV_REQ_MENU: {
                int pick = -1;
                for (size_t k = 0; phase == ASKED && k < ev.items.size(); ++k)
                    if (ev.items[k].identifier && contains(ev.items[k].text, "-strt"))
                        pick = (int) k;
                if (pick >= 0) {
                    phase = CHOSE;
                    nhb::send_menu({pick}, {-1}, false);
                } else {
                    nhb::send_menu({}, {}, true);
                }
                break;
            }
            case NHB_EV_GAME_OVER:
                game_over = true;
                break;
            default:
                break;
            }
        }
    }
    nhb::request_save_quit();
    nhb::join(10000);
    nhb_set_core_lang(nullptr);

    const std::vector<std::string> allowed = {"tester"};
    int fails = 0;
    auto check = [&](const char *what, const std::vector<std::string> &lines) {
        int text = 0;
        for (const std::string &ln : lines) {
            if (ln.find_first_not_of(" \t") == std::string::npos)
                continue;
            ++text;
            std::printf("  %s| %s\n", what, ln.c_str());
            if (has_english(ln, allowed)) {
                std::printf("FAIL quest[%s %s] %s has English: %s\n", lang.c_str(),
                            role.c_str(), what, ln.c_str());
                ++fails;
            }
        }
        if (text < 2) {
            std::printf("FAIL quest[%s %s] no %s text was shown\n", lang.c_str(),
                        role.c_str(), what);
            ++fails;
        }
    };
    if (phase != ARRIVED) {
        std::printf("FAIL quest[%s %s] did not reach the quest home\n", lang.c_str(),
                    role.c_str());
        ++fails;
    }
    check("legacy", legacy);
    check("arrival", arrival);
    std::printf(fails ? "quest[%s %s] FAILED (%d)\n" : "quest[%s %s] PASSED\n", lang.c_str(),
                role.c_str(), fails);
    return fails ? 1 : 0;
}

extern "C" {
void wipeout_text(char *engr, int cnt, unsigned seed);
void nhgodot_wipeout_bytes(char *engr, int cnt, unsigned seed);
unsigned nhgodot_utf8_len(const char *s);
}

/* The UTF-8 characters of s, or an empty vector when s is not valid UTF-8. */
static std::vector<std::string> utf8_chars(const std::string &s, bool &valid) {
    std::vector<std::string> out;
    valid = true;
    for (size_t i = 0; i < s.size();) {
        unsigned char c = (unsigned char)s[i];
        size_t n = c < 0x80 ? 1 : (c >= 0xC2 && c < 0xE0) ? 2 : (c >= 0xE0 && c < 0xF0) ? 3
                 : (c >= 0xF0 && c <= 0xF4) ? 4 : 0;
        for (size_t k = 1; n && k < n; ++k)
            if (i + k >= s.size() || ((unsigned char)s[i + k] & 0xC0) != 0x80)
                n = 0;
        if (!n) {
            valid = false;
            return {};
        }
        out.push_back(s.substr(i, n));
        i += n;
    }
    return out;
}

/* wipeout_text() on translated engravings: every result is valid UTF-8 and
 * each of its characters is the original one or an ASCII rub-out; some
 * characters do get worn; all-ASCII text is worn exactly as NetHack's own
 * wipeout_text() wears it. */
static int wipeout() {
    const char *const texts[] = {
        "\xe3\x82\xa8\xe3\x83\xab\xe3\x83\x99\xe3\x83\xac\xe3\x82\xb9",                 /* エルベレス */
        "\xe9\x80\x99\xe8\xa3\xa1\xe9\x95\xb7\xe7\x9c\xa0\xe8\x91\x97\xe4\xb8\x80\xe4\xbd\x8d"
        "\xe5\x8b\x87\xe8\x80\x85\xe3\x80\x82",                                         /* 這裡長眠著一位勇者。 */
        "\xec\x97\xac\xea\xb8\xb0\xec\x97\x90 \xec\x9a\xa9\xec\x82\xac\xea\xb0\x80 "
        "\xec\x9e\xa0\xeb\x93\xa4\xeb\x8b\xa4",                                         /* 여기에 용사가 잠들다 */
        "Elbereth \xec\x97\x98\xeb\xb2\xa0\xeb\xa0\x88\xec\x8a\xa4, ok?",               /* Elbereth 엘베레스, ok? */
    };
    int fails = 0, worn = 0;
    for (const char *text : texts) {
        bool valid;
        std::vector<std::string> want = utf8_chars(text, valid);
        if (nhgodot_utf8_len(text) != want.size()) {
            std::printf("FAIL wipeout: nhgodot_utf8_len(\"%s\") = %u, want %zu\n", text,
                        nhgodot_utf8_len(text), want.size());
            ++fails;
        }
        for (unsigned seed = 0; seed < 400; ++seed) {
            /* seed 0 is the random (rn2) path; the rest are predictable */
            int cnt = 1 + (int)(seed % (want.size() + 2));
            char buf[256];
            std::snprintf(buf, sizeof buf, "%s", text);
            wipeout_text(buf, cnt, seed % 200);
            std::vector<std::string> got = utf8_chars(buf, valid);
            bool ok = valid && got.size() <= want.size();
            for (size_t k = 0; ok && k < got.size(); ++k) {
                if (got[k] == want[k])
                    continue;
                ++worn;
                ok = got[k].size() == 1 && (unsigned char)got[k][0] < 0x80;
            }
            if (!ok) {
                std::printf("FAIL wipeout(\"%s\", %d, %u): \"%s\"\n", text, cnt, seed % 200, buf);
                ++fails;
            }
        }
    }
    if (!worn) {
        std::printf("FAIL wipeout: no character was ever worn\n");
        ++fails;
    }
    const char *ascii = "Elbereth, the Ancient Name.";
    for (unsigned seed = 1; seed < 200; ++seed) {
        char a[64], b[64];
        std::snprintf(a, sizeof a, "%s", ascii);
        std::snprintf(b, sizeof b, "%s", ascii);
        wipeout_text(a, 5, seed);
        nhgodot_wipeout_bytes(b, 5, seed);
        if (std::strcmp(a, b) != 0) {
            std::printf("FAIL wipeout ASCII seed %u: \"%s\", NetHack's gives \"%s\"\n", seed, a, b);
            ++fails;
        }
    }
    std::printf(fails ? "wipeout FAILED (%d)\n" : "wipeout PASSED (%d characters worn)\n",
                fails ? fails : worn);
    return fails ? 1 : 0;
}

extern "C" char nhgodot_test_yn(const char *query, const char *resp, char def, long *count);

/* The port's y/n answer to a count prompt, as pickup and drop ask it. */
static int yn_count() {
    struct Case {
        const char *what;
        bool text;
        const char *input;
        char want;
        long want_count;
    };
    const Case cases[] = {
        {"count 5 from the field", true, "5", '#', 5},
        {"'#' typed after it", false, "#", '#', 0},
        {"count 12 from the field", true, "12", '#', 12},
        {"'y' after it", false, "y", 'y', 0},
        {"digit 3 typed", false, "3", '#', 3},
        {"'n'", false, "n", 'n', 0},
    };
    int fails = 0;
    for (const Case &c : cases) {
        if (c.text)
            nhb::send_text(c.input, false);
        else
            nhb::send_key((unsigned char) c.input[0]);
        long count = -1;
        char got = nhgodot_test_yn("Drop how many?", "yn#aq", 'n', &count);
        if (got != c.want || count != c.want_count) {
            std::printf("FAIL yn-count %s: got '%c' count %ld, want '%c' count %ld\n", c.what,
                        got, count, c.want, c.want_count);
            ++fails;
        }
    }
    nhb::poll();
    std::printf(fails ? "yn-count FAILED (%d)\n" : "yn-count PASSED\n", fails);
    return fails ? 1 : 0;
}

int main(int argc, char **argv) {
    std::string game_dir;
    unsigned long seed = 42;
    bool expect_restore = false;
    std::string sweep_which, lang, role;
    for (int k = 1; k < argc; ++k) {
        if (!std::strcmp(argv[k], "--sweep") && k + 2 < argc) {
            sweep_which = argv[++k];
            game_dir = argv[++k];
            continue;
        }
        if (!std::strcmp(argv[k], "--lang") && k + 1 < argc) {
            lang = argv[++k];
            continue;
        }
        if (!std::strcmp(argv[k], "--role") && k + 1 < argc) {
            role = argv[++k];
            continue;
        }
        if (!std::strcmp(argv[k], "--dump-glyphs") && k + 1 < argc)
            return dump_glyphs(argv[++k]);
        if (!std::strcmp(argv[k], "--tombstone"))
            return tombstone();
        if (!std::strcmp(argv[k], "--dat-i18n") && k + 1 < argc)
            return dat_i18n(argv[k + 1]);
        if (!std::strcmp(argv[k], "--quest-lua") && k + 1 < argc)
            return quest_lua(argv[k + 1]);
        if (!std::strcmp(argv[k], "--quest") && k + 3 < argc)
            return quest_entry(argv[k + 1], argv[k + 2], argv[k + 3]);
        if (!std::strcmp(argv[k], "--wipeout"))
            return wipeout();
        if (!std::strcmp(argv[k], "--yn-count"))
            return yn_count();
        if (!std::strcmp(argv[k], "--core-text"))
            return core_text(k + 1 < argc ? argv[k + 1] : "godot/tests");
        if (!std::strcmp(argv[k], "--play") && k + 1 < argc)
            game_dir = argv[++k];
        else if (!std::strcmp(argv[k], "--seed") && k + 1 < argc)
            seed = std::strtoul(argv[++k], nullptr, 10);
        else if (!std::strcmp(argv[k], "--expect-restore"))
            expect_restore = true;
    }
    if (!sweep_which.empty())
        return sweep(sweep_which, game_dir, lang, seed, role);
    if (game_dir.empty()) {
        std::fprintf(stderr,
                     "usage: %s --dump-glyphs OUT.tsv | --core-text [DIR] | --tombstone | --dat-i18n DIR | --wipeout | --yn-count | --play GAMEDIR "
                     "[--seed N] [--expect-restore] | --sweep play|death GAMEDIR --lang LANG [--seed N] [--role ROLE]\n",
                     argv[0]);
        return 2;
    }
    return play(game_dir, seed, expect_restore);
}
