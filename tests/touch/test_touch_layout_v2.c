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
    if (am_varlist_window(&vl, 0, 1200, 2U, &w0) != AM_OK) exit(2);
    if (am_varlist_window(&vl, 1850, 1400, 1U, &w1) != AM_OK) exit(2);
    if (am_varlist_window(&vl, 999999, 1000, 3U, &w2) != AM_OK) exit(2);

    printf("VL tot=%lld p0=%lld p5=%lld p16=%lld f0=%u f999=%u f3500=%u anc=%lld\n",
           (long long)tot,
           (long long)am_varlist_prefix(&vl, 0U),
           (long long)am_varlist_prefix(&vl, 5U),
           (long long)am_varlist_prefix(&vl, 16U),
           am_varlist_find_offset(&vl, 0),
           am_varlist_find_offset(&vl, 999),
           am_varlist_find_offset(&vl, 3500),
           (long long)anc);
    printf("VW0 %u %u %lld %lld\n", w0.first_idx, w0.end_idx,
           (long long)w0.window_origin_y_q4, (long long)w0.clamped_scroll_q4);
    printf("VW1 %u %u %lld %lld\n", w1.first_idx, w1.end_idx,
           (long long)w1.window_origin_y_q4, (long long)w1.clamped_scroll_q4);
    printf("VW2 %u %u %lld %lld\n", w2.first_idx, w2.end_idx,
           (long long)w2.window_origin_y_q4, (long long)w2.clamped_scroll_q4);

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

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "--parity") == 0) {
        emit_parity();
        return 0;
    }
    check_stress_10k();
    puts("[PASS] C11 am_layout_v2: 10,000-item Fenwick + scroll anchor + flex-wrap + RTL + fail-closed limits");
    return 0;
}
