/* The core-text matcher behind nhb_core_text() (core_text.cpp), usable on
 * any rows so the native test can check it on fixtures and at scale.
 *
 * godot/scripts/core/core_text.gd implements the same algorithm; keep the
 * two in step.  The rules are documented in i18n/README.md.
 */
#ifndef CORE_TEXT_MATCHER_H
#define CORE_TEXT_MATCHER_H

#include <string>
#include <unordered_map>
#include <vector>

namespace nhb_text {

constexpr int kLangCount = 4; /* zh_TW, zh_CN, ko, ja */

class Matcher {
public:
    /* rows[i][0] is the English, rows[i][1..4] the translations; the
     * strings must outlive the matcher.  Rows whose English has a {n} are
     * patterns, tried in row order; the rest are looked up exactly. */
    Matcher(const char *const (*rows)[kLangCount + 1], size_t count);

    /* `s` in language `lang` (0..3); `s` itself when nothing matches. */
    std::string translate(const std::string &s, int lang) const;

private:
    struct Segment {
        bool capture;
        std::string text; /* literal text, or "" for a capture */
        int num;
        char kind; /* capture: 0 copy, 't' translate, 'd' number */
    };
    struct Pattern {
        int row;
        std::vector<Segment> segs;
        std::string anchor; /* longest literal, for patterns indexed by neither end */
    };

    const char *const (*rows_)[kLangCount + 1];
    std::unordered_map<std::string, int> exact_;
    std::vector<Pattern> patterns_;
    /* each pattern is in one index: by the first kKey bytes of its leading
     * literal or the last kKey bytes of its trailing one (all of it when
     * shorter; with both, whichever key fewer patterns share), or, when it
     * starts and ends with a capture, in floating_ */
    std::unordered_map<std::string, std::vector<int>> by_prefix_, by_suffix_;
    std::vector<int> floating_;

    static std::vector<Segment> parse(const std::string &s);
    bool lookup(const std::string &s, int lang, std::string &out) const;
    bool capture(const std::string &cap, int lang, int depth, std::string &out) const;
    bool match_from(const std::vector<Segment> &segs, size_t k, const std::string &s,
                    size_t pos, std::vector<std::string> &caps) const;
    void candidates(const std::string &s, std::vector<int> &out) const;
    bool patterns(const std::string &s, int lang, int depth, std::string &out) const;
    bool line(const std::string &line, int lang, std::string &out) const;
};

} // namespace nhb_text

#endif /* CORE_TEXT_MATCHER_H */
