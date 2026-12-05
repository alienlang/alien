/*
 * bench/mobile/compile/pulse_feed_bench.c -- Matched Plain C11 `pulse_feed`
 * implementation used for docs/EXP-MOBILE.md §7.2 compile & iteration suite.
 *
 * Same functional surface as the matched Alien, C++, ObjC, Java, and Go
 * implementations: 10,000 virtualized rows, header title with running like
 * count, filter toggle, search query, row 0 tap-bump counter.
 *
 * Build:
 *   clang -std=c11 -O2 -Wall -Wextra -Werror -o pulse_feed_bench_c \
 *       bench/mobile/compile/pulse_feed_bench.c
 *
 * Run:
 *   ./pulse_feed_bench_c <frames>
 *   prints a JSON line: {"impl":"c11","frames":N,"state_fnv":"...",
 *                        "visible_hash":"..."}.
 */
#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef struct {
    int64_t bumped;
    int     filter_on;
    char    query[64];
} State;

static State g_state;

static void state_init(State *s) {
    s->bumped = 0;
    s->filter_on = 1;
    s->query[0] = '\0';
}

static void state_bump(State *s)          { s->bumped += 1; }
static void state_toggle(State *s, int v) { s->filter_on = v ? 1 : 0; }
static void state_set_query(State *s, const char *q) {
    size_t n = strnlen(q, sizeof(s->query) - 1);
    memcpy(s->query, q, n);
    s->query[n] = '\0';
}

/* Row text: row 0 is the "Likes: N" counter; others are stable labels. */
static int row_text(const State *s, int64_t idx, char *out, size_t cap) {
    if (idx == 0) return snprintf(out, cap, "Likes: %" PRId64, s->bumped);
    return snprintf(out, cap, "Pulse %" PRId64, idx);
}

/* Deterministic FNV-1a over all visible rows + header + search text. */
static uint64_t visible_hash(const State *s) {
    uint64_t h = 0xcbf29ce484222325ULL;
    char buf[64];
    int n = snprintf(buf, sizeof(buf), "Pulse Feed (%" PRId64 " likes)", s->bumped);
    for (int i = 0; i < n; i++) h = (h ^ (uint8_t)buf[i]) * 0x100000001b3ULL;
    h = (h ^ (uint8_t)s->filter_on) * 0x100000001b3ULL;
    for (const char *p = s->query; *p; p++) h = (h ^ (uint8_t)*p) * 0x100000001b3ULL;
    for (int64_t row = 0; row < 16; row++) {
        int m = row_text(s, row, buf, sizeof(buf));
        for (int i = 0; i < m; i++) h = (h ^ (uint8_t)buf[i]) * 0x100000001b3ULL;
    }
    return h;
}

int main(int argc, char **argv) {
    int frames = argc >= 2 ? atoi(argv[1]) : 200;
    state_init(&g_state);
    /* Drive a deterministic event trace. */
    for (int t = 0; t < frames; t++) {
        if (t % 3 == 0) state_bump(&g_state);
        else if (t % 5 == 0) state_toggle(&g_state, t & 1);
        else {
            char q[8];
            snprintf(q, sizeof(q), "q%03d", t);
            state_set_query(&g_state, q);
        }
    }
    uint64_t h = visible_hash(&g_state);
    printf("{\"impl\":\"c11\",\"frames\":%d,\"bumped\":%" PRId64
           ",\"filter_on\":%d,\"visible_hash\":\"%016" PRIx64 "\"}\n",
           frames, g_state.bumped, g_state.filter_on, h);
    return 0;
}
