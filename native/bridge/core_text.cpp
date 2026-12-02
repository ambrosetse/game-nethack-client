/* Translation of core (NetHack-generated) text: nhb_core_text().
 *
 * The rows come from the i18n/core_text catalogue, compiled in through the
 * generated core_text_table.inc.  godot/scripts/core/core_text.gd implements
 * the same algorithm on the same rows for use without the native extension;
 * keep the two in step.
 *
 *  - English (or an unset language) and empty strings pass through.
 *  - Multi-line text is split into paragraphs at blank lines.  Each line is
 *    translated on its own; only when none of a paragraph's lines translates
 *    is the paragraph tried whole (lines joined, whitespace collapsed), for
 *    text the core wrapped.
 *  - A line keeps its leading/trailing whitespace and a trailing choice
 *    suffix (" [ynq]", " (y)").  The rest is looked up exactly, then with
 *    whitespace collapsed, then with the first letter's case swapped, then
 *    matched against the pattern rows in table order.
 *  - In a pattern, {n} is any non-empty text kept verbatim, {n:d} a number
 *    ([+-]digits) kept verbatim, and {n:t} is translated: whole, else by the
 *    pattern rows (nested up to kMaxDepth), else word by word (handling a
 *    trailing "," and "'s").  A pattern only matches when every one of its
 *    {n:t} captures translates; otherwise the next pattern is tried, and a
 *    line no pattern fully covers stays English.
 *  - In Korean, a particle written in both forms right after a slot
 *    ("{1}을(를)", "{1}(으)로") takes the form the filled value's last
 *    syllable needs; after anything that is not Hangul it stays as written.
 *  - Patterns are indexed by their leading or trailing literal text, so a
 *    line is only tried against the few patterns that can match it.
 *  - Anything not found comes back unchanged.
 *
 * Miss log: with NETHACK_I18N_MISSLOG set to a file path, every line that
 * comes back still English (ASCII with a letter in it) while a language is
 * set is appended to that file once.  Off by default; when unset the cost
 * is one load of a cached flag per call.
 */

#include "core_text_matcher.h"
#include "nhbridge.h"

#include <algorithm>
#include <atomic>
#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <string>
#include <unordered_set>

namespace nhb_text {

namespace {

constexpr int kKo = 2;
constexpr size_t kKey = 6;     /* bytes of literal text a pattern is indexed by */
constexpr int kMaxDepth = 4;   /* nesting of {n:t} captures through patterns */
constexpr int kMaxCaptures = 16;

bool is_space(char c) {
    return c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\f' || c == '\v';
}

std::string normalise(const std::string &s) {
    std::string out;
    bool pending = false;
    for (char c : s) {
        if (is_space(c)) {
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

bool is_number(const std::string &s, size_t pos, size_t len) {
    size_t i = pos, end = pos + len;
    if (i < end && (s[i] == '+' || s[i] == '-'))
        ++i;
    if (i == end)
        return false;
    for (; i < end; ++i)
        if (!std::isdigit((unsigned char)s[i]))
            return false;
    return true;
}

bool ends_with(const std::string &s, const char *suffix) {
    size_t n = std::strlen(suffix);
    return s.size() >= n && s.compare(s.size() - n, n, suffix) == 0;
}

/* Split a trailing " [abc]" and/or " (y)" choice suffix off s. */
void split_suffix(const std::string &s, std::string &body, std::string &suffix) {
    body = s;
    suffix.clear();
    for (int round = 0; round < 2; ++round) {
        size_t end = body.size();
        while (end > 0 && is_space(body[end - 1]))
            --end;
        if (end == 0)
            break;
        char close = body[end - 1];
        char open = close == ']' ? '[' : close == ')' ? '(' : 0;
        if (!open)
            break;
        size_t start = body.rfind(open, end - 1);
        if (start == std::string::npos || start == 0 || body[start - 1] != ' ')
            break;
        /* a prompt's default is one character, "(n)"; any other parenthesis
         * ("(lit)", "(being worn)") is part of the text */
        if (open == '(' && end - start != 3)
            break;
        size_t cut = start - 1;
        while (cut > 0 && is_space(body[cut - 1]))
            --cut;
        suffix = body.substr(cut) + suffix;
        body.resize(cut);
    }
}

/* The code point that ends s (UTF-8), or 0. */
unsigned last_code_point(const std::string &s) {
    size_t i = s.size();
    while (i > 0 && ((unsigned char)s[i - 1] & 0xC0) == 0x80)
        --i;
    if (i == 0)
        return 0;
    unsigned char lead = (unsigned char)s[i - 1];
    size_t len = lead < 0x80 ? 1 : lead >= 0xF0 ? 4 : lead >= 0xE0 ? 3 : lead >= 0xC0 ? 2 : 0;
    if (len != s.size() - i + 1)
        return 0;
    unsigned cp = len == 1 ? lead : lead & (0x3F >> (len - 1));
    for (size_t k = i; k < s.size(); ++k)
        cp = (cp << 6) | ((unsigned char)s[k] & 0x3F);
    return cp;
}

/* Korean particles written in both forms: as written, the form after a
 * final consonant, the form after a vowel. */
const char *const kParticles[][3] = {
    {"\xec\x9d\x84(\xeb\xa5\xbc)", "\xec\x9d\x84", "\xeb\xa5\xbc"}, /* 을(를) */
    {"\xeb\xa5\xbc(\xec\x9d\x84)", "\xec\x9d\x84", "\xeb\xa5\xbc"}, /* 를(을) */
    {"\xec\x9d\xb4(\xea\xb0\x80)", "\xec\x9d\xb4", "\xea\xb0\x80"}, /* 이(가) */
    {"\xea\xb0\x80(\xec\x9d\xb4)", "\xec\x9d\xb4", "\xea\xb0\x80"}, /* 가(이) */
    {"\xec\x9d\x80(\xeb\x8a\x94)", "\xec\x9d\x80", "\xeb\x8a\x94"}, /* 은(는) */
    {"\xeb\x8a\x94(\xec\x9d\x80)", "\xec\x9d\x80", "\xeb\x8a\x94"}, /* 는(은) */
    {"\xea\xb3\xbc(\xec\x99\x80)", "\xea\xb3\xbc", "\xec\x99\x80"}, /* 과(와) */
    {"\xec\x99\x80(\xea\xb3\xbc)", "\xea\xb3\xbc", "\xec\x99\x80"}, /* 와(과) */
    {"(\xec\x9c\xbc)", "\xec\x9c\xbc", ""},                            /* (으) */
    {"(\xec\x9d\xb4)", "\xec\x9d\xb4", ""},                            /* (이) */
};
const char *const kEu = "\xec\x9c\xbc"; /* 으 */

/* `text`, the literal after a slot, with a leading two-form particle
 * resolved for `value`, what filled the slot. */
std::string ko_particle(const std::string &value, const std::string &text) {
    unsigned cp = last_code_point(value);
    if (cp < 0xAC00 || cp > 0xD7A3)
        return text;
    unsigned final_consonant = (cp - 0xAC00) % 28; /* 0 none, 8 ㄹ */
    for (const auto &p : kParticles) {
        size_t n = std::strlen(p[0]);
        if (text.compare(0, n, p[0]) != 0)
            continue;
        /* (으)로: a final ㄹ takes the vowel form */
        bool with_final = final_consonant != 0 && !(final_consonant == 8 && !std::strcmp(p[1], kEu));
        return (with_final ? p[1] : p[2]) + text.substr(n);
    }
    return text;
}

} // namespace

std::vector<Matcher::Segment> Matcher::parse(const std::string &s) {
    std::vector<Segment> out;
    std::string lit;
    size_t i = 0;
    while (i < s.size()) {
        if (s[i] == '{') {
            size_t j = i + 1;
            int num = 0;
            bool digits = false;
            while (j < s.size() && std::isdigit((unsigned char)s[j])) {
                num = num * 10 + (s[j] - '0');
                ++j;
                digits = true;
            }
            char kind = 0;
            if (digits && j + 1 < s.size() && s[j] == ':' && (s[j + 1] == 't' || s[j + 1] == 'd')) {
                kind = s[j + 1];
                j += 2;
            }
            if (digits && j < s.size() && s[j] == '}') {
                if (!lit.empty())
                    out.push_back({false, lit, 0, 0});
                lit.clear();
                out.push_back({true, "", num, kind});
                i = j + 1;
                continue;
            }
        }
        lit += s[i++];
    }
    if (!lit.empty())
        out.push_back({false, lit, 0, 0});
    return out;
}

Matcher::Matcher(const char *const (*rows)[kLangCount + 1], size_t count) : rows_(rows) {
    /* a pattern's keys: the first kKey bytes of a leading literal, the last
     * kKey bytes of a trailing one */
    auto prefix_key = [](const Pattern &p) {
        const std::string &lit = p.segs.front().text;
        return lit.substr(0, std::min(kKey, lit.size()));
    };
    auto suffix_key = [](const Pattern &p) {
        const std::string &lit = p.segs.back().text;
        return lit.substr(lit.size() - std::min(kKey, lit.size()));
    };
    std::unordered_map<std::string, int> prefix_count, suffix_count;
    for (size_t i = 0; i < count; ++i) {
        std::string en = rows[i][0];
        std::vector<Segment> segs = parse(en);
        bool pattern = false, usable = true;
        for (const Segment &s : segs) {
            pattern = pattern || s.capture;
            usable = usable && (!s.capture || s.num < kMaxCaptures);
        }
        if (!pattern) {
            exact_.emplace(en, (int)i);
            continue;
        }
        if (!usable)
            continue;
        Pattern p{(int)i, segs, ""};
        if (!segs.front().capture)
            ++prefix_count[prefix_key(p)];
        if (!segs.back().capture)
            ++suffix_count[suffix_key(p)];
        patterns_.push_back(std::move(p));
    }
    /* each pattern goes in one index: with literals at both ends, whichever
     * key fewer patterns share */
    for (size_t idx = 0; idx < patterns_.size(); ++idx) {
        Pattern &p = patterns_[idx];
        bool lead = !p.segs.front().capture, trail = !p.segs.back().capture;
        if (lead && (!trail || prefix_count[prefix_key(p)] <= suffix_count[suffix_key(p)])) {
            by_prefix_[prefix_key(p)].push_back((int)idx);
        } else if (trail) {
            by_suffix_[suffix_key(p)].push_back((int)idx);
        } else {
            for (const Segment &s : p.segs)
                if (!s.capture && s.text.size() > p.anchor.size())
                    p.anchor = s.text;
            floating_.push_back((int)idx);
        }
    }
}

/* exact, collapsed-whitespace and first-letter case swapped lookups */
bool Matcher::lookup(const std::string &s, int lang, std::string &out) const {
    auto it = exact_.find(s);
    if (it == exact_.end()) {
        std::string n = normalise(s);
        it = exact_.find(n);
        if (it == exact_.end() && !n.empty() && std::isalpha((unsigned char)n[0])) {
            unsigned char c = (unsigned char)n[0];
            n[0] = (char)(std::isupper(c) ? std::tolower(c) : std::toupper(c));
            it = exact_.find(n);
        }
    }
    if (it == exact_.end())
        return false;
    out = rows_[it->second][lang + 1];
    return true;
}

/* A capture marked {n:t}: whole, else through the patterns, else word by
 * word; false if none of those translates all of it. */
bool Matcher::capture(const std::string &cap, int lang, int depth, std::string &out) const {
    if (lookup(cap, lang, out))
        return true;
    if (depth <= kMaxDepth && patterns(normalise(cap), lang, depth, out))
        return true;
    bool cjk = lang != kKo;
    std::string result;
    size_t i = 0;
    bool any = false;
    while (i < cap.size()) {
        while (i < cap.size() && cap[i] == ' ')
            ++i;
        size_t j = i;
        while (j < cap.size() && cap[j] != ' ')
            ++j;
        if (j == i)
            break;
        std::string word = cap.substr(i, j - i);
        i = j;
        std::string tail;
        if (word.size() > 1 && word.back() == ',') {
            word.pop_back();
            tail = cjk ? "\xe3\x80\x81" /* 、 */ : ",";
        }
        if (word.size() > 2 && ends_with(word, "'s")) {
            word.resize(word.size() - 2);
            static const char *const poss[] = {"\xe7\x9a\x84", "\xe7\x9a\x84", /* 的 */
                                               "\xec\x9d\x98" /* 의 */,
                                               "\xe3\x81\xae" /* の */};
            tail = poss[lang] + tail;
        }
        std::string w;
        if (!lookup(word, lang, w))
            return false;
        if (any && !cjk)
            result += ' ';
        result += w + tail;
        any = true;
    }
    if (!any)
        return false;
    out = result;
    return true;
}

/* Non-greedy backtracking match of segs[k..] against s from pos. */
bool Matcher::match_from(const std::vector<Segment> &segs, size_t k, const std::string &s,
                         size_t pos, std::vector<std::string> &caps) const {
    if (k == segs.size())
        return pos == s.size();
    const Segment &seg = segs[k];
    if (!seg.capture) {
        if (s.compare(pos, seg.text.size(), seg.text) != 0)
            return false;
        return match_from(segs, k + 1, s, pos + seg.text.size(), caps);
    }
    if (pos >= s.size())
        return false;
    if (k + 1 == segs.size()) {
        if (seg.kind == 'd' && !is_number(s, pos, s.size() - pos))
            return false;
        caps[seg.num] = s.substr(pos);
        return true;
    }
    /* the next segment is literal text (the generator rejects adjacent
     * captures); try each place it occurs, shortest capture first */
    const std::string &next = segs[k + 1].text;
    for (size_t at = s.find(next, pos + 1); at != std::string::npos; at = s.find(next, at + 1)) {
        if (seg.kind == 'd' && !is_number(s, pos, at - pos))
            continue;
        caps[seg.num] = s.substr(pos, at - pos);
        if (match_from(segs, k + 1, s, at, caps))
            return true;
    }
    return false;
}

/* The patterns that can match s, in row order. */
void Matcher::candidates(const std::string &s, std::vector<int> &out) const {
    out.clear();
    for (size_t n = 1; n <= kKey && n <= s.size(); ++n) {
        auto p = by_prefix_.find(s.substr(0, n));
        if (p != by_prefix_.end())
            out.insert(out.end(), p->second.begin(), p->second.end());
        auto q = by_suffix_.find(s.substr(s.size() - n));
        if (q != by_suffix_.end())
            out.insert(out.end(), q->second.begin(), q->second.end());
    }
    for (int idx : floating_) {
        const std::string &a = patterns_[idx].anchor;
        if (a.empty() || s.find(a) != std::string::npos)
            out.push_back(idx);
    }
    std::sort(out.begin(), out.end());
    out.erase(std::unique(out.begin(), out.end()), out.end());
}

/* The first pattern matching s whose {n:t} captures all translate: a
 * pattern with a capture it cannot translate does not match, so a line no
 * row covers stays English rather than half-translated. */
bool Matcher::patterns(const std::string &s, int lang, int depth, std::string &out) const {
    if (s.empty())
        return false;
    std::vector<int> cands;
    candidates(s, cands);
    for (int idx : cands) {
        const Pattern &p = patterns_[idx];
        /* cheap reject: a trailing literal must end s and every literal
         * must occur in it */
        if (!p.segs.back().capture && !ends_with(s, p.segs.back().text.c_str()))
            continue;
        bool present = true;
        for (const Segment &seg : p.segs)
            if (!seg.capture && s.find(seg.text) == std::string::npos) {
                present = false;
                break;
            }
        if (!present)
            continue;
        std::vector<std::string> caps(kMaxCaptures);
        if (!match_from(p.segs, 0, s, 0, caps))
            continue;
        std::vector<char> kinds(kMaxCaptures, 0);
        for (const Segment &seg : p.segs)
            if (seg.capture)
                kinds[seg.num] = seg.kind;
        std::string result, filled;
        bool ok = true, after_slot = false;
        for (const Segment &seg : parse(rows_[p.row][lang + 1])) {
            if (!seg.capture) {
                result += lang == kKo && after_slot ? ko_particle(filled, seg.text) : seg.text;
                after_slot = false;
                continue;
            }
            if (seg.num >= kMaxCaptures)
                continue;
            std::string v = caps[seg.num];
            if (kinds[seg.num] == 't') {
                std::string t;
                if (capture(v, lang, depth + 1, t))
                    v = t;
                else
                    ok = false;
            }
            result += v;
            filled = v;
            after_slot = true;
        }
        if (!ok)
            continue;
        out = result;
        return true;
    }
    return false;
}

/* One line; false when nothing was found. */
bool Matcher::line(const std::string &line, int lang, std::string &out) const {
    size_t a = 0, b = line.size();
    while (a < b && is_space(line[a]))
        ++a;
    while (b > a && is_space(line[b - 1]))
        --b;
    if (a == b)
        return false;
    std::string core = line.substr(a, b - a);
    std::string body, suffix;
    split_suffix(core, body, suffix);
    if (body.empty()) {
        body = core;
        suffix.clear();
    }
    std::string t;
    if (!lookup(body, lang, t) && !patterns(normalise(body), lang, 0, t))
        return false;
    out = line.substr(0, a) + t + suffix + line.substr(b);
    return true;
}

std::string Matcher::translate(const std::string &s, int lang) const {
    if (s.empty() || lang < 0 || lang >= kLangCount)
        return s;
    if (s.find('\n') == std::string::npos) {
        std::string out;
        return line(s, lang, out) ? out : s;
    }
    std::vector<std::string> lines;
    size_t start = 0;
    for (;;) {
        size_t nl = s.find('\n', start);
        lines.push_back(s.substr(start, nl == std::string::npos ? std::string::npos : nl - start));
        if (nl == std::string::npos)
            break;
        start = nl + 1;
    }
    std::vector<std::string> out;
    size_t i = 0;
    while (i < lines.size()) {
        if (normalise(lines[i]).empty()) {
            out.push_back(lines[i++]);
            continue;
        }
        size_t j = i;
        std::string para;
        while (j < lines.size() && !normalise(lines[j]).empty())
            para += lines[j++] + " ";
        /* lines first: a paragraph is only tried whole when none of its
         * lines translates on its own (text the core wrapped) */
        std::vector<std::string> each;
        bool any = false;
        std::string t;
        for (size_t k = i; k < j; ++k) {
            bool ok = line(lines[k], lang, t);
            any = any || ok;
            each.push_back(ok ? t : lines[k]);
        }
        if (!any && j - i > 1 && line(normalise(para), lang, t)) {
            /* keep the first line's indentation */
            size_t k = 0;
            while (k < lines[i].size() && is_space(lines[i][k]))
                ++k;
            out.push_back(lines[i].substr(0, k) + t);
        } else {
            out.insert(out.end(), each.begin(), each.end());
        }
        i = j;
    }
    std::string joined;
    for (size_t k = 0; k < out.size(); ++k) {
        if (k)
            joined += '\n';
        joined += out[k];
    }
    return joined;
}

} // namespace nhb_text

namespace {

const char *const kRows[][nhb_text::kLangCount + 1] = {
#include "core_text_table.inc"
};

const char *const kLangs[] = {"zh_TW", "zh_CN", "ko", "ja"};

std::atomic<int> g_lang{-1};

const nhb_text::Matcher &matcher() {
    static const nhb_text::Matcher m(kRows, sizeof(kRows) / sizeof(kRows[0]));
    return m;
}

/* Lines of a translation result that are still English: ASCII only and
 * holding a letter.  Translated text, and the frontend passing it through
 * again, always carries non-ASCII characters. */
bool still_english(const std::string &line) {
    bool letter = false;
    for (unsigned char c : line) {
        if (c >= 0x80)
            return false;
        if (std::isalpha(c))
            letter = true;
    }
    return letter;
}

class MissLog {
  public:
    static MissLog *get() {
        static MissLog *log = open();
        return log;
    }

    void record(const std::string &out) {
        std::lock_guard<std::mutex> lock(mu_);
        size_t start = 0;
        for (;;) {
            size_t nl = out.find('\n', start);
            std::string line = out.substr(start, nl == std::string::npos ? std::string::npos : nl - start);
            std::string key = nhb_text::normalise(line);
            if (still_english(key) && seen_.insert(key).second) {
                std::fprintf(f_, "%s\n", key.c_str());
                std::fflush(f_);
            }
            if (nl == std::string::npos)
                break;
            start = nl + 1;
        }
    }

  private:
    static MissLog *open() {
        const char *path = std::getenv("NETHACK_I18N_MISSLOG");
        if (!path || !*path)
            return nullptr;
        MissLog *log = new MissLog();
        /* lines already in the file (an earlier run) are not added again */
        if (FILE *in = std::fopen(path, "rb")) {
            char buf[4096];
            while (std::fgets(buf, sizeof buf, in)) {
                std::string l(buf);
                while (!l.empty() && (l.back() == '\n' || l.back() == '\r'))
                    l.pop_back();
                log->seen_.insert(l);
            }
            std::fclose(in);
        }
        log->f_ = std::fopen(path, "ab");
        if (!log->f_) {
            delete log;
            return nullptr;
        }
        return log;
    }

    std::mutex mu_;
    std::unordered_set<std::string> seen_;
    FILE *f_ = nullptr;
};

} // namespace

extern "C" {

void nhb_set_core_lang(const char *lang) {
    int idx = -1;
    for (int i = 0; lang && i < nhb_text::kLangCount; ++i)
        if (std::strcmp(lang, kLangs[i]) == 0)
            idx = i;
    g_lang = idx;
}

const char *nhb_core_lang(void) {
    int lang = g_lang;
    return lang < 0 ? nullptr : kLangs[lang];
}

const char *nhb_core_text(const char *s) {
    int lang = g_lang;
    if (!s || !*s || lang < 0)
        return s;
    std::string out = matcher().translate(s, lang);
    if (MissLog *log = MissLog::get())
        log->record(out);
    if (out == s)
        return s;
    /* callers copy or use the result before translating much more text; a
     * per-thread ring keeps several results alive at once */
    static thread_local std::string ring[16];
    static thread_local int next = 0;
    std::string &slot = ring[next];
    next = (next + 1) % 16;
    slot = out;
    return slot.c_str();
}

} // extern "C"
