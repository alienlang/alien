/*
 * tests/touch/test_touch_layout_v2.c -- Unit + 10K Fenwick LazyList + differential
 * parity harness for ext/touch/core/am_layout_v2.c vs lib/touch/layout_v2.aln.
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

static void print_rects(const AmFlexWrapRect *r, uint32_t n) {
    for (uint32_t k = 0; k < n; ++k) {
        printf(" [%lld,%lld,%lld,%lld,L%u]", (long long)r[k].x, (long long)r[k].y,
               (long long)r[k].w, (long long)r[k].h, r[k].line_idx);
    }
}

#define BIG_I60 INT64_C(1152921504606846975) /* 2^60 - 1, the largest Alien i64 */

/* Out-of-envelope lengths, gaps and weights (mirrors clamp-case in test_touch_layout_v2.aln). */
static int clamp_case(AmFlexWrapRect *r, AmFlexWrapResult *res) {
    AmFlexWrapItem it[3] = {{-50, -100, 100, BIG_I60, 4294967295U, 1U},
                            {BIG_I60, 0, BIG_I60, -7, 1U, 4294967295U},
                            {80, 0, 100, 10, 0U, 1U}};
    AmFlexWrapCfg cfg = {BIG_I60, -5, BIG_I60, -BIG_I60, 0, AM_WRAP_WRAP, 0, 0};
    return am_flex_wrap_layout(&cfg, it, 3U, r, res, NULL);
}

/* Envelope boundary: lengths at exactly AM_Q4_COORD_MAX and weights at exactly AM_FLEX_WEIGHT_MAX
 * (boundary-case in the .aln). */
static int boundary_case(AmFlexWrapRect *r, AmFlexWrapResult *res) {
    const int64_t mx = AM_Q4_COORD_MAX;
    AmFlexWrapItem it[3] = {{1000, 0, mx, mx, 4096U, 4096U}, {0, mx, 0, 0, 4096U, 0U}, {7, 3, 5, 1, 0U, 4096U}};
    AmFlexWrapCfg cfg = {mx, mx, 0, mx, 1, AM_WRAP_WRAP_REVERSE, AM_JUSTIFY_AROUND, AM_ALIGN_CONTENT_SPACE_AROUND};
    return am_flex_wrap_layout(&cfg, it, 3U, r, res, NULL);
}

/* NOWRAP row of four fixed 10-unit items in a 101-unit container (justify-row in the .aln). */
static int justify_row(uint8_t mode, AmFlexWrapRect *r) {
    AmFlexWrapItem it[4];
    for (int k = 0; k < 4; ++k) {
        it[k].main_base = 10; it[k].main_min = 10; it[k].main_max = 10;
        it[k].cross_size = 10; it[k].grow = 0U; it[k].shrink = 0U;
    }
    AmFlexWrapCfg cfg = {101, 40, 0, 0, 0, AM_WRAP_NOWRAP, mode, AM_ALIGN_CONTENT_START};
    AmFlexWrapResult res;
    return am_flex_wrap_layout(&cfg, it, 4U, r, &res, NULL);
}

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
    printf("FWJ");
    for (uint8_t m = 3U; m <= 5U; ++m) {
        AmFlexWrapRect r[4];
        if (justify_row(m, r) != AM_OK) exit(3);
        print_rects(r, 4U);
    }
    putchar('\n');
    AmFlexWrapRect r[3];
    AmFlexWrapResult res;
    if (clamp_case(r, &res) != AM_OK) exit(3);
    printf("FWX lc=%u cw=%lld ch=%lld", res.line_count, (long long)res.content_w, (long long)res.content_h);
    print_rects(r, 3U);
    putchar('\n');
    if (boundary_case(r, &res) != AM_OK) exit(3);
    printf("FWB lc=%u cw=%lld ch=%lld", res.line_count, (long long)res.content_w, (long long)res.content_h);
    print_rects(r, 3U);
    putchar('\n');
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

    AmPhysicalInsets il, ir;
    am_insets_logical_to_physical(AM_DIR_LTR, 128, 256, 64, 96, &il);
    am_insets_logical_to_physical(AM_DIR_RTL, 128, 256, 64, 96, &ir);
    AmLayoutRect rs[3] = {{16, 10, 120, 40}, {160, 10, 200, 40}, {400, 10, 224, 40}};
    am_layout_mirror_rtl(640, rs, 3U);
    printf("RTL L=%lld,%lld R=%lld,%lld M=%lld,%lld,%lld\n",
           (long long)il.left, (long long)il.right,
           (long long)ir.left, (long long)ir.right,
           (long long)rs[0].x, (long long)rs[1].x, (long long)rs[2].x);

    uint64_t seed = 424242ULL;
    for (int ci = 0; ci < 48; ++ci) {
        uint64_t s1 = lcg_next(seed);
        uint32_t n = (uint32_t)(1ULL + (s1 % 10ULL));
        uint64_t s2 = lcg_next(s1);
        int64_t cw = 240 + (int64_t)(s2 % 7ULL) * 80;
        uint64_t s3 = lcg_next(s2);
        int64_t ch = 200 + (int64_t)(s3 % 7ULL) * 80;
        AmFlexWrapItem its[16];
        uint64_t sc = s3;
        for (uint32_t k = 0; k < n; ++k) {
            uint64_t a = lcg_next(sc);
            int64_t base = 40 + (int64_t)(a % 12ULL) * 20;
            uint64_t b = lcg_next(a);
            int64_t mn = (b % 4ULL == 0ULL) ? (20 + (int64_t)(b % 3ULL) * 20) : 0;
            uint64_t c = lcg_next(b);
            int64_t mx = base + (int64_t)(c % 5ULL) * 60;
            uint64_t d = lcg_next(c);
            int64_t cross = 32 + (int64_t)(d % 6ULL) * 16;
            uint64_t e = lcg_next(d);
            uint32_t gr = (uint32_t)(e % 4ULL);
            uint64_t f = lcg_next(e);
            uint32_t sh = (uint32_t)(f % 3ULL);
            its[k].main_base = base;
            its[k].main_min = mn;
            its[k].main_max = mx;
            its[k].cross_size = cross;
            its[k].grow = gr;
            its[k].shrink = sh;
            sc = f;
        }
        seed = sc;
        AmFlexWrapCfg cfg;
        cfg.container_w = cw;
        cfg.container_h = ch;
        cfg.main_gap = (int64_t)(ci % 4) * 12;
        cfg.cross_gap = (int64_t)((ci / 4) % 4) * 16;
        cfg.is_column = (uint8_t)(ci % 2);
        cfg.wrap_mode = (uint8_t)(ci % 3);
        cfg.justify_content = (uint8_t)(ci % 6);
        cfg.align_content = (uint8_t)((ci / 3) % 6);
        AmFlexWrapRect rects[16];
        AmFlexWrapResult res;
        int64_t work = 1000000;
        if (am_flex_wrap_layout(&cfg, its, n, rects, &res, &work) != AM_OK) exit(3);
        printf("FW %d lc=%u cw=%lld ch=%lld", ci, res.line_count,
               (long long)res.content_w, (long long)res.content_h);
        for (uint32_t k = 0; k < n; ++k) {
            printf(" [%lld,%lld,%lld,%lld,L%u]",
                   (long long)rects[k].x, (long long)rects[k].y,
                   (long long)rects[k].w, (long long)rects[k].h, rects[k].line_idx);
        }
        putchar('\n');
    }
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
    /* Fail-closed cap tests */
    AmFlexWrapCfg cfg = {400, 400, 0, 0, 0, 1, 0, 0};
    AmFlexWrapResult res;
    if (am_flex_wrap_layout(&cfg, NULL, AM_FLEX_WRAP_MAX_ITEMS + 1U, NULL, &res, NULL) != AM_ERR_OOM) exit(8);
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

/* A NOWRAP line places items exactly like the TOUCH 4.1 kernels (am_flex_resolve + am_flex_positions),
 * and a space-between line ends flush with the container. */
static void check_nowrap_matches_v1(void) {
    uint64_t s = 99ULL;
    for (int trial = 0; trial < 4000; ++trial) {
        AmFlexWrapItem it[12];
        AmFlexItem fx[12];
        s = lcg_next(s);
        uint32_t n = 1U + (uint32_t)(s % 12ULL);
        for (uint32_t k = 0; k < n; ++k) {
            uint64_t a = lcg_next(s), b = lcg_next(a), c = lcg_next(b), d = lcg_next(c);
            s = d;
            it[k].main_base = (int64_t)(a % 300ULL);
            it[k].main_min = (int64_t)(b % 40ULL);
            it[k].main_max = it[k].main_base + (int64_t)(c % 200ULL);
            it[k].cross_size = 10;
            it[k].grow = (uint32_t)(d % 3ULL);
            it[k].shrink = (uint32_t)((d >> 4) % 3ULL);
            fx[k].base = it[k].main_base;
            fx[k].min = it[k].main_min;
            fx[k].max = it[k].main_max;
            fx[k].grow = (int32_t)it[k].grow;
            fx[k].shrink = (int32_t)it[k].shrink;
        }
        s = lcg_next(s);
        AmFlexWrapCfg cfg = {(int64_t)(s % 4000ULL), 100, (int64_t)((s >> 12) % 20ULL), 0,
                             (uint8_t)((s >> 20) & 1ULL), AM_WRAP_NOWRAP, (uint8_t)((s >> 24) % 6ULL),
                             AM_ALIGN_CONTENT_START};
        if (cfg.is_column) cfg.container_h = cfg.container_w;
        AmFlexWrapRect r[12];
        AmFlexWrapResult res;
        if (am_flex_wrap_layout(&cfg, it, n, r, &res, NULL) != AM_OK) exit(14);
        int64_t inner = cfg.is_column ? cfg.container_h : cfg.container_w;
        int64_t sizes[12], pos[12];
        uint8_t fl[12];
        uint32_t un[12];
        if (am_flex_resolve(fx, n, inner, (int64_t)(n - 1U) * cfg.main_gap, sizes, fl, un, NULL) != AM_OK) exit(15);
        am_flex_positions(sizes, n, inner, cfg.main_gap, cfg.justify_content, pos);
        for (uint32_t k = 0; k < n; ++k) {
            int64_t m = cfg.is_column ? r[k].y : r[k].x;
            int64_t sz = cfg.is_column ? r[k].h : r[k].w;
            if (m != pos[k] || sz != sizes[k]) exit(16);
        }
    }
    AmFlexWrapRect r[4];
    if (justify_row(AM_JUSTIFY_BETWEEN, r) != AM_OK || r[3].x + r[3].w != 101) exit(17);
}

/* int64 extremes in every field stay well defined (no signed overflow under UBSan) and every solved size
 * lies in the TOUCH 4.1 envelope [0, AM_Q4_COORD_MAX]. */
static void check_extreme_inputs(void) {
    static const int64_t vals[6] = {INT64_MIN, INT64_MIN + 1, -1, 0, BIG_I60, INT64_MAX};
    uint64_t s = 5ULL;
    for (int trial = 0; trial < 3000; ++trial) {
        AmFlexWrapItem it[8];
        s = lcg_next(s);
        uint32_t n = 1U + (uint32_t)(s % 8ULL);
        for (uint32_t k = 0; k < n; ++k) {
            uint64_t a = lcg_next(s), b = lcg_next(a), c = lcg_next(b), d = lcg_next(c), e = lcg_next(d);
            s = e;
            it[k].main_base = vals[a % 6ULL];
            it[k].main_min = vals[b % 6ULL];
            it[k].main_max = vals[c % 6ULL];
            it[k].cross_size = vals[d % 6ULL];
            it[k].grow = (e & 1ULL) ? 0xFFFFFFFFU : (uint32_t)(e % 5000ULL);
            it[k].shrink = (e & 2ULL) ? 0x80000000U : (uint32_t)((e >> 8) % 5000ULL);
        }
        uint64_t f = lcg_next(s), g = lcg_next(f), h = lcg_next(g), q = lcg_next(h);
        s = q;
        AmFlexWrapCfg cfg = {vals[f % 6ULL], vals[g % 6ULL], vals[h % 6ULL], vals[q % 6ULL],
                             (uint8_t)(q & 1ULL), (uint8_t)((q >> 3) % 4ULL), (uint8_t)((q >> 5) % 7ULL),
                             (uint8_t)((q >> 8) % 7ULL)};
        AmFlexWrapRect r[8];
        AmFlexWrapResult res;
        if (am_flex_wrap_layout(&cfg, it, n, r, &res, NULL) != AM_OK) exit(18);
        for (uint32_t k = 0; k < n; ++k) {
            if (r[k].w < 0 || r[k].h < 0 || r[k].w > AM_Q4_COORD_MAX || r[k].h > AM_Q4_COORD_MAX) exit(19);
        }
        int64_t a0 = vals[f % 6ULL], a1 = vals[g % 6ULL], a2 = vals[h % 6ULL], a3 = vals[q % 6ULL];
        int64_t sc = am_varlist_anchor_scroll(a0, a1, a2, a3, vals[(q >> 11) % 6ULL]);
        if (sc < 0 || (a3 >= 0 && sc > a3)) exit(20);
        (void)am_layout_mirror_rtl_x(a0, a1, a2);
    }
    if (am_varlist_anchor_scroll(INT64_MAX - 5, INT64_MIN + 5, INT64_MAX, 100, 10) != 90) exit(21);
    if (am_layout_mirror_rtl_x(INT64_MIN, INT64_MAX, 1) != 0 ||
        am_layout_mirror_rtl_x(BIG_I60, -1 - BIG_I60, BIG_I60) != BIG_I60 + 1) exit(22);
    AmFlexWrapRect r[3];
    AmFlexWrapResult res;
    if (clamp_case(r, &res) != AM_OK || res.line_count != 3U || r[0].w != 100 || r[1].w != AM_Q4_COORD_MAX ||
        r[2].w != 80) {
        exit(23);
    }
}

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "--parity") == 0) {
        emit_parity();
        return 0;
    }
    check_stress_10k();
    check_window_coverage();
    check_nowrap_matches_v1();
    check_extreme_inputs();
    puts("[PASS] C11 am_layout_v2: 10,000-item Fenwick + scroll anchor + flex-wrap + RTL + fail-closed limits");
    return 0;
}
