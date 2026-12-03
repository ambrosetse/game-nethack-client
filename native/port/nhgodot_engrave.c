/*
 * nhgodot_engrave.c - engraving wear on whole UTF-8 characters.
 *
 * engrave.c's wipeout_text() rubs out single bytes, so wearing a translated
 * (UTF-8) engraving, rumour or scroll label would leave invalid text.
 * SConstruct compiles engrave.c with that function renamed
 * nhgodot_wipeout_bytes() (NH_PATCHES), and this wipeout_text() takes its
 * place for every caller.  Each multibyte character reaches the original as
 * one placeholder byte, which it either leaves alone or rubs out as an
 * unreadable character ('?'); the placeholders it left alone are put back.
 * Text that is all ASCII goes to the original unchanged.
 *
 * NetHack may be freely redistributed.  See license for details.
 */
#include "hack.h"

#define NHGODOT_PLACEHOLDER '\177'

/* Bytes in the UTF-8 character at s; 1 for ASCII and for a byte that does
 * not start a valid sequence. */
static int
utf8_width(const char *s)
{
    unsigned char c = (unsigned char) *s;
    int n, i;

    if (c < 0xC2 || c > 0xF4)
        return 1;
    n = c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4;
    for (i = 1; i < n; ++i)
        if (((unsigned char) s[i] & 0xC0) != 0x80)
            return 1;
    return n;
}

unsigned
nhgodot_utf8_len(const char *s)
{
    unsigned n = 0;

    while (*s) {
        s += utf8_width(s);
        ++n;
    }
    return n;
}

void
wipeout_text(char *engr, int cnt, unsigned seed)
{
    size_t lth = strlen(engr), i, k;
    char *orig, *flat, *before, *out;
    unsigned char *width;
    boolean ascii = TRUE;

    for (i = 0; i < lth; ++i)
        if ((unsigned char) engr[i] >= 0x80)
            ascii = FALSE;
    if (ascii) {
        nhgodot_wipeout_bytes(engr, cnt, seed);
        return;
    }
    orig = dupstr(engr);
    flat = (char *) alloc((unsigned) lth + 1);
    width = (unsigned char *) alloc((unsigned) lth + 1);
    for (i = k = 0; i < lth; ++k) {
        int n = utf8_width(orig + i);

        width[k] = (unsigned char) n;
        flat[k] = n == 1 ? orig[i] : NHGODOT_PLACEHOLDER;
        i += (size_t) n;
    }
    flat[k] = '\0';
    before = dupstr(flat);
    nhgodot_wipeout_bytes(flat, cnt, seed);
    /* the original only replaces characters and trims trailing spaces, so
       character k of the result is character k of the text, worn or not */
    out = engr;
    for (i = k = 0; flat[k]; i += width[k], ++k) {
        if (flat[k] == before[k]) {
            memcpy(out, orig + i, width[k]);
            out += width[k];
        } else {
            *out++ = flat[k];
        }
    }
    *out = '\0';
    free((genericptr_t) orig);
    free((genericptr_t) flat);
    free((genericptr_t) width);
    free((genericptr_t) before);
}
