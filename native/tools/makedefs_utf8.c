/*
 * makedefs_utf8.c - NetHack's makedefs without its non-ASCII filter.
 *
 * config.h defines MAKEDEFS_FILTER_NONASCII, which makes makedefs replace
 * every byte above 126 with '#'.  Translated data files (i18n/dat, compiled
 * by tools/i18n_dat.py) are UTF-8, so SConstruct builds this second makedefs
 * for them: config.h is read first (its include guard keeps makedefs.c from
 * reading it again), the filter is switched off, and makedefs.c is compiled
 * unchanged.  The English data files still go through the stock makedefs.
 *
 * NetHack may be freely redistributed.  See license for details.
 */
#define MAKEDEFS_C
#define OLD_MAKEDEFS_OPTIONS
#include "config.h"
#undef MAKEDEFS_FILTER_NONASCII

#include "../../thirdparty/NetHack/util/makedefs.c"
