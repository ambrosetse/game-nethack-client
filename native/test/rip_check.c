/* Part of nethack_native_test: compares the window port's tombstone
 * (nhgodot_rip_lines) with the core's genl_outrip for one cause of death,
 * with no language set.  C, because it reaches the core's globals.
 *
 * NetHack may be freely redistributed.  See license for details.
 */
#include "hack.h"

int nhgodot_rip_lines(int how, time_t when, char lines[][BUFSZ]);
int nhgodot_rip_check(const char *name, const char *killer, int format, long gold,
                      char *why, size_t whysize);

static char rip_seen[24][BUFSZ];
static int rip_count;

static void
rip_capture(winid window UNUSED, int attr UNUSED, const char *s)
{
    if (rip_count < (int) SIZE(rip_seen))
        Snprintf(rip_seen[rip_count], BUFSZ, "%s", s);
    rip_count++;
}

/* 0 when both draw the same stone; otherwise 1 and the first difference in
 * `why`.  genl_outrip writes an empty line, the stone, then two more. */
int
nhgodot_rip_check(const char *name, const char *killer, int format, long gold,
                  char *why, size_t whysize)
{
    void (*saved)(winid, int, const char *) = windowprocs.win_putstr;
    char mine[16][BUFSZ];
    time_t when = (time_t) 1700000000;
    int n, i;

    Snprintf(svp.plname, sizeof svp.plname, "%s", name);
    gd.done_money = gold;
    svk.killer.format = format;
    Snprintf(svk.killer.name, sizeof svk.killer.name, "%s", killer);

    rip_count = 0;
    windowprocs.win_putstr = rip_capture;
    genl_outrip((winid) 1, DIED, when);
    windowprocs.win_putstr = saved;

    n = nhgodot_rip_lines(DIED, when, mine);
    if (rip_count != n + 3) {
        Snprintf(why, whysize, "%s: genl_outrip wrote %d lines, the port %d", killer,
                 rip_count, n + 3);
        return 1;
    }
    for (i = 0; i < n; i++)
        if (strcmp(rip_seen[i + 1], mine[i])) {
            Snprintf(why, whysize, "%s: line %d\n  genl  [%s]\n  port  [%s]", killer, i,
                     rip_seen[i + 1], mine[i]);
            return 1;
        }
    return 0;
}
