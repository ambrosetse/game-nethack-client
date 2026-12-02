/*
 * nhgodot_quest.c - quest text substitutions in the game language.
 *
 * quest.lua's messages insert names with codes (%l the leader, %d the god,
 * %o the artifact ...) followed by an optional modifier (%lC capitalized,
 * %ns possessive, %nh "he"/"she" ...).  questpgr.c fills them in in English.
 * SConstruct compiles questpgr.c with a call to nhgodot_quest_arg() after
 * each code's English value is in gc.cvt_buf (NH_PATCHES): while the game
 * language is set, the value goes through the core-text catalogue
 * (nhb_core_text) and the modifier is applied the way the language needs,
 * so the translated quest.lua (i18n/dat/<locale>/quest.lua) shows no English
 * names.  A name the catalogue does not have stays English.
 *
 * NetHack may be freely redistributed.  See license for details.
 */
#include "hack.h"
#include "nhbridge.h"

enum { QL_ZH_TW, QL_ZH_CN, QL_KO, QL_JA, QL_COUNT };

struct quest_lang {
    const char *code;
    const char *pronoun[4][3]; /* genders[] index: he, him, his */
    const char *possessive;    /* %ls: "the leader's" */
    const char *plural;        /* %gP: "guards" */
};

static const struct quest_lang quest_langs[QL_COUNT] = {
    { "zh_TW",
      { { "他", "他", "他的" }, { "她", "她", "她的" },
        { "它", "它", "它的" }, { "它們", "它們", "它們的" } },
      "的", "們" },
    { "zh_CN",
      { { "他", "他", "他的" }, { "她", "她", "她的" },
        { "它", "它", "它的" }, { "它们", "它们", "它们的" } },
      "的", "们" },
    { "ko",
      { { "그", "그", "그의" }, { "그녀", "그녀", "그녀의" },
        { "그것", "그것", "그것의" }, { "그것들", "그것들", "그것들의" } },
      "의", "들" },
    { "ja",
      { { "彼", "彼", "彼の" }, { "彼女", "彼女", "彼女の" },
        { "それ", "それ", "その" }, { "それら", "それら", "それらの" } },
      "の", "たち" },
};

/* Values quest text inserts that are looked up here first: they are
 * common English words ("see", "son", "Set"), so a catalogue row for
 * the same word elsewhere would give the wrong sense. */
static const struct {
    const char *english, *text[QL_COUNT];
} quest_terms[] = {
    { "sister", { "姊妹", "姐妹", "자매", "姉妹" } },
    { "brother", { "兄弟", "兄弟", "형제", "兄弟" } },
    { "daughter", { "女兒", "女儿", "딸", "娘" } },
    { "son", { "兒子", "儿子", "아들", "息子" } },
    { "see", { "看見", "看见", "보인다", "見える" } },
    { "sense", { "感覺到", "感觉到", "느껴진다", "感じられる" } },
    { "The Dungeons of Doom",
      { "末日地城", "末日地城", "파멸의 던전", "破滅のダンジョン" } },
    { "Set", { "賽特", "赛特", "세트", "セト" } },
};

static boolean quest_english;

/* stinky_nemesis() in questpgr.c scans the nemesis' death message for
 * English words: while set, quest.lua opens in English. */
void
nhgodot_quest_english(int on)
{
    quest_english = on != 0;
}

boolean
nhgodot_quest_reading_english(void)
{
    return quest_english;
}

static const struct quest_lang *
current_lang(void)
{
    const char *code = nhb_core_lang();
    int i;

    if (!code || quest_english)
        return (const struct quest_lang *) 0;
    for (i = 0; i < QL_COUNT; ++i)
        if (!strcmp(code, quest_langs[i].code))
            return &quest_langs[i];
    return (const struct quest_lang *) 0;
}

/* The translation of an English name, or the name itself. */
static const char *
translated(const struct quest_lang *ql, const char *english)
{
    const char *t;
    int i;

    for (i = 0; i < SIZE(quest_terms); ++i)
        if (!strcmp(english, quest_terms[i].english))
            return quest_terms[i].text[ql - quest_langs];
    t = nhb_core_text(english);

    if (t != english)
        return t;
    if (!strncmpi(english, "the ", 4) && (t = nhb_core_text(english + 4)) != english + 4)
        return t;
    return english;
}

/* genders[] index of who a pronoun stands for, as qtext_pronoun() picks it */
static int
quest_gender(char who, const char *english)
{
    if (who == 'o')
        return (strstri(english, "Eyes ") || strcmpi(english, makesingular(english)))
                   ? 3 : 2;
    return (who == 'd') ? svq.quest_status.godgend
           : (who == 'l') ? svq.quest_status.ldrgend
           : (who == 'n') ? svq.quest_status.nemgend
           : 2;
}

/* A Korean particle pair written after a code ("%l을(를)") takes the form
 * that fits the inserted name's last syllable, as the core-text matcher
 * does after a slot.  Appends that form to out and returns the bytes of the
 * pair, or 0 when next does not start with a pair or the name does not end
 * in Hangul (the pair then stays as written). */
static const struct {
    const char *pair, *after_consonant, *after_vowel;
} ko_particles[] = {
    { "을(를)", "을", "를" }, { "이(가)", "이", "가" },
    { "은(는)", "은", "는" }, { "와(과)", "과", "와" },
    { "(으)로", "으로", "로" }, { "(이)라", "이라", "라" },
};

static const char *
ko_particle(const char *value, const char *next, int *used)
{
    const unsigned char *v = (const unsigned char *) value + strlen(value);
    unsigned long cp;
    int jong, i;

    *used = 0;
    if (v - (const unsigned char *) value < 3 || (v[-3] & 0xF0) != 0xE0)
        return "";
    cp = ((unsigned long) (v[-3] & 0x0F) << 12)
         | ((unsigned long) (v[-2] & 0x3F) << 6) | (v[-1] & 0x3F);
    if (cp < 0xAC00 || cp > 0xD7A3)
        return "";
    jong = (int) ((cp - 0xAC00) % 28);
    for (i = 0; i < SIZE(ko_particles); ++i) {
        size_t n = strlen(ko_particles[i].pair);

        if (strncmp(next, ko_particles[i].pair, n))
            continue;
        *used = (int) n;
        /* (으)로 after ㄹ is 로 */
        return (jong && !(jong == 8 && i == 4)) ? ko_particles[i].after_consonant
                                                : ko_particles[i].after_vowel;
    }
    return "";
}

/* Called by convert_line() (questpgr.c, patched) with *pc at the code
 * letter, its English value in gc.cvt_buf, and out_end the last byte of the
 * line being built.  In a translated game, appends the value in the game
 * language to out, moves *pc past the modifier and any Korean particle pair
 * it used and returns TRUE; otherwise returns FALSE and questpgr.c goes on
 * as usual.  The value is cut (at a character) so that the rest of the line
 * still fits: convert_line() stops the game when a line overflows. */
boolean
nhgodot_quest_arg(char **pc, char *out, const char *out_end)
{
    const struct quest_lang *ql = current_lang();
    char code, mod, english[BUFSZ], value[BUFSZ];
    const char *v;
    long room;
    size_t n;
    int g, used = 0;

    if (!ql)
        return FALSE;
    code = **pc;
    mod = *(*pc + 1);
    Strcpy(english, gc.cvt_buf);
    switch (code) {
    case 'p': /* the player's own name */
    case '%':
        v = english;
        break;
    case 'O': /* "the Orb" from "the Orb of Fate": use the whole name */
        v = translated(ql, the(artiname(gu.urole.questarti)));
        break;
    default:
        v = translated(ql, english);
        break;
    }
    (void) strncpy(value, v, sizeof value - 1);
    value[sizeof value - 1] = '\0';

    switch (mod) {
    case 'h': case 'H': case 'i': case 'I': case 'j': case 'J':
        if (!strchr("dlno", code))
            goto no_modifier;
        g = quest_gender(code, english);
        Strcpy(value, ql->pronoun[g][(lowc(mod) == 'h') ? 0
                                    : (lowc(mod) == 'i') ? 1 : 2]);
        break;
    case 's': case 'S':
        if (strlen(value) + strlen(ql->possessive) < sizeof value)
            Strcat(value, ql->possessive);
        break;
    case 'p': case 'P':
        if (strlen(value) + strlen(ql->plural) < sizeof value)
            Strcat(value, ql->plural);
        break;
    case 'a': case 'A': /* no articles */
    case 'C':           /* no capitals */
    case 't':           /* translated names have no "the" */
        break;
    default:
 no_modifier:
        --*pc;
        break;
    }
    ++*pc;
    if (ql == &quest_langs[QL_KO]) {
        v = ko_particle(value, *pc + 1, &used);
        if (strlen(value) + strlen(v) < sizeof value)
            Strcat(value, v);
        *pc += used;
    }
    /* leave room for the rest of the line, copied at most byte for byte */
    room = (long) (out_end - out) - (long) strlen(*pc + 1);
    n = strlen(value);
    if ((long) n > room) {
        n = room > 0 ? (size_t) room : 0;
        while (n > 0 && (value[n] & 0xC0) == 0x80)
            --n;
        value[n] = '\0';
    }
    Strcat(out, value);
    return TRUE;
}
