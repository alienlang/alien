/*
 * tests/touch/test_touch_layout_v2.c -- Unit + 10K Fenwick LazyList + differential
 * parity harness for live C11 ext/touch/core/am_layout_v2.c (AmVarList) vs lib/touch/layout_v2.aln.
 * (Multi-line flex-wrap and RTL/Bidi mirroring are verified purely in test_touch_layout_v2.aln.)
 */
#include "am_layout_v2.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static uint64_t lcg_next(uint64_t s) {
    return (s * 48271ULL + 12345ULL) % 2147483647ULL;
}

static void print_window(const char *tag, int rc, const AmVarListWindow *w) {
    if (rc != AM_OK) {
        printf("%s ERR %d %lld %lld\n", tag, rc, (long long)w->clamped_scroll_q4, (long long)w->max_scroll_q4);
        return;
    }
    printf("%s %u %u %lld %lld\n", tag, w->first_idx, w->end_idx,
           (long long)w->window_origin_y_q4, (long long)w->clamped_scroll_q4);
}

#define BIG_I60 INT64_C(1152921504606846975) /* 2^60 - 1, the largest Alien i64 */

static void emit_dense(void) {
    static int32_t hbuf[1000];
    static int64_t bbuf[1001];
    AmVarList vl;
    if (am_varlist_init(&vl, hbuf, bbuf, 1000U, 1000U, NULL, 16) != AM_OK) exit(2);
    AmVarListWindow w;
    print_window("VW3", am_varlist_window(&vl, 1600, 3200, 64U, &w), &w);
    print_window("VW4", am_varlist_window(&vl, 1600, 4112, 0U, &w), &w);
    print_window("VW5", am_varlist_window(&vl, 999999, 3200, 64U, &w), &w);
    printf("ANCX %lld %lld\n",
           (long long)am_varlist_anchor_scroll(BIG_I60, -1 - BIG_I60, BIG_I60, BIG_I60, 0),
           (long long)am_varlist_anchor_scroll(-1 - BIG_I60, BIG_I60, -1 - BIG_I60, 100, 0));
}

static void emit_parity(void) {
    int32_t init_h[16] = {320, 480, 160, 960, 640, 240, 1280, 400,
                          800, 512, 10, 99999, 720, 352, 608, 448};
    int32_t hbuf[16];
    int64_t bbuf[17];
    AmVarList vl;
    if (am_varlist_init(&vl, hbuf, bbuf, 16U, 16U, init_h, 320) != AM_OK) exit(2);
    int64_t anc_old = am_varlist_prefix(&vl, 8U);
    if (am_varlist_set_height(&vl, 3U, 1440, NULL) != AM_OK) exit(2);
    if (am_varlist_set_height(&vl, 11U, 2048, NULL) != AM_OK) exit(2);
    int64_t anc_new = am_varlist_prefix(&vl, 8U);
    int64_t tot = am_varlist_total_height(&vl);
    int64_t anc = am_varlist_anchor_scroll(1850, anc_old, anc_new, tot, 1400);

    AmVarListWindow w0, w1, w2;
    int rw0 = am_varlist_window(&vl, 0, 1200, 2U, &w0);
    int rw1 = am_varlist_window(&vl, 1850, 1400, 1U, &w1);
    int rw2 = am_varlist_window(&vl, 999999, 1000, 3U, &w2);

    printf("VL tot=%lld p0=%lld p5=%lld p16=%lld f0=%u f999=%u f3500=%u anc=%lld\n",
           (long long)tot,
           (long long)am_varlist_prefix(&vl, 0U),
           (long long)am_varlist_prefix(&vl, 5U),
           (long long)am_varlist_prefix(&vl, 16U),
           am_varlist_find_offset(&vl, 0),
           am_varlist_find_offset(&vl, 999),
           am_varlist_find_offset(&vl, 3500),
           (long long)anc);
    print_window("VW0", rw0, &w0);
    print_window("VW1", rw1, &w1);
    print_window("VW2", rw2, &w2);
    emit_dense();
}

static void check_stress_10k(void) {
    static int32_t hbuf[10000];
    static int64_t bbuf[10001];
    static int32_t init_h[10000];
    for (uint32_t i = 0; i < 10000U; ++i) {
        init_h[i] = 320 + (int32_t)(((i * 37U) % 17U) * 64U);
    }
    AmVarList vl;
    if (am_varlist_init(&vl, hbuf, bbuf, 10000U, 10000U, init_h, 320) != AM_OK) exit(4);
    int64_t p5000 = am_varlist_prefix(&vl, 5000U);
    if (am_varlist_find_offset(&vl, p5000) != 5000U) exit(5);
    int64_t delta = 0;
    if (am_varlist_set_height(&vl, 100U, 1920, &delta) != AM_OK) exit(6);
    int64_t p5000_new = am_varlist_prefix(&vl, 5000U);
    if (p5000_new - p5000 != delta) exit(7);
    if (am_varlist_set_height(&vl, 10000U, 320, NULL) != AM_ERR_OOM) exit(9);
}

/* Every row intersecting the viewport lies inside [first_idx, end_idx) whenever the visible rows fit
 * AM_MAX_LAZY_ROWS (the overscan only spends the leftover budget), else the window fails closed with
 * AM_ERR_VIEWPORT_ROWS; randomized over dense and mixed row heights. */
static void check_window_coverage(void) {
    static int32_t hbuf[3000];
    static int64_t bbuf[3001];
    uint64_t s = 777ULL;
    for (int trial = 0; trial < 1500; ++trial) {
        s = lcg_next(s);
        uint32_t n = 1U + (uint32_t)(s % 3000ULL);
        for (uint32_t i = 0; i < n; ++i) {
            s = lcg_next(s);
            hbuf[i] = (trial % 3 == 0) ? 16 : 16 + (int32_t)(s % (trial % 3 == 1 ? 48ULL : 2000ULL));
        }
        AmVarList vl;
        if (am_varlist_init(&vl, hbuf, bbuf, n, n, hbuf, 16) != AM_OK) exit(10);
        int64_t tot = am_varlist_total_height(&vl);
        s = lcg_next(s);
        int64_t vp = 1 + (int64_t)(s % 6000ULL);
        s = lcg_next(s);
        int64_t sc = (int64_t)(s % (uint64_t)(tot + 1));
        s = lcg_next(s);
        uint32_t ov = (uint32_t)(s % 80ULL);
        AmVarListWindow w;
        int rc = am_varlist_window(&vl, sc, vp, ov, &w);
        int64_t cs = w.clamped_scroll_q4;
        uint32_t vf = n, ve = 0U;
        for (uint32_t i = 0; i < n; ++i) {
            if (am_varlist_prefix(&vl, i) < cs + vp && am_varlist_prefix(&vl, i + 1U) > cs) {
                if (i < vf) vf = i;
                ve = i + 1U;
            }
        }
        if (vf == n) exit(11);
        if (ve - vf > AM_MAX_LAZY_ROWS) {
            if (rc != AM_ERR_VIEWPORT_ROWS) exit(12);
            continue;
        }
        if (rc != AM_OK || w.first_idx > vf || w.end_idx < ve || w.end_idx > n ||
            w.end_idx - w.first_idx > AM_MAX_LAZY_ROWS ||
            vf - w.first_idx > ov || w.end_idx - ve > ov ||
            w.window_origin_y_q4 != am_varlist_prefix(&vl, w.first_idx)) {
            exit(13);
        }
    }
}

/* int64 extremes in anchor_scroll stay well defined (no signed overflow under UBSan). */
static void check_extreme_inputs(void) {
    static const int64_t vals[6] = {INT64_MIN, INT64_MIN + 1, -1, 0, BIG_I60, INT64_MAX};
    uint64_t s = 5ULL;
    for (int trial = 0; trial < 3000; ++trial) {
        uint64_t f = lcg_next(s), g = lcg_next(f), h = lcg_next(g), q = lcg_next(h);
        s = q;
        int64_t a0 = vals[f % 6ULL], a1 = vals[g % 6ULL], a2 = vals[h % 6ULL], a3 = vals[q % 6ULL];
        int64_t sc = am_varlist_anchor_scroll(a0, a1, a2, a3, vals[(q >> 11) % 6ULL]);
        if (sc < 0 || (a3 >= 0 && sc > a3)) exit(20);
    }
    if (am_varlist_anchor_scroll(INT64_MAX - 5, INT64_MIN + 5, INT64_MAX, 100, 10) != 90) exit(21);
}

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "--parity") == 0) {
        emit_parity();
        return 0;
    }
    check_stress_10k();
    check_window_coverage();
    check_extreme_inputs();
    puts("[PASS] C11 am_layout_v2 (AmVarList): 10,000-item Fenwick + scroll anchor + fail-closed limits");
    return 0;
}
