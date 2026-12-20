/* tests/touch/test_r60_view_order_regress.c -- BugSwarm R60 (Opus-3) C core side of
 * tests/touch/test_r60_view_order_regress.aln (whole-view admission order parity). */
#include "test_touch_bc_helper.h"

enum { NCASES = 84 };
typedef struct { int64_t sid, pk; const char *title; int root; } Scr;

static int g_case, g_frame, g_nscr;
static Scr g_scr[9];
static char g_cfg[8192];

#define N(a) ((uint32_t)(sizeof(a) / sizeof((a)[0])))
#define S(id, lit) {(id), (lit), (uint32_t)(sizeof(lit) - 1U)}
#define num(x) am_val_from_i59(x)

static AmTestSty sty_set(AmTestSty s, int alien_field, int64_t v) {
    static const int k_slot[17] = {0, 1, 2, 4, 3, 5, 11, 12, 13, 10, 6, 7, 8, 9, 14, 15, 16};
    s.f[k_slot[alien_field]] = v;
    return s;
}

static AmVal box_st(AmExecCtx *ctx, int *err, int64_t key, AmTestSty st, const AmVal *kids, uint32_t nk) {
    return am_test_mk_vnode(ctx, err, AM_VIEW_BOX, key, st, NULL, 0, NULL, 0, NULL, 0, kids, nk, AM_NIL);
}
static AmVal box(AmExecCtx *ctx, int *err, int64_t key) { return box_st(ctx, err, key, am_test_sty(1600, 800), NULL, 0); }
static AmVal vstack(AmExecCtx *ctx, int *err, int64_t key, const AmVal *kids, uint32_t nk) {
    return am_test_mk_vnode(ctx, err, AM_VIEW_VSTACK, key, am_test_sty(1600, 800), NULL, 0, NULL, 0, NULL, 0, kids, nk, AM_NIL);
}
static AmVal text(AmExecCtx *ctx, int *err, int64_t key, AmTestSty st, const char *t, const AmVal *kids, uint32_t nk) {
    const AmTestStrProp ss[] = {{AM_PROP_TEXT, t, (uint32_t)strlen(t)}};
    return am_test_mk_vnode(ctx, err, AM_VIEW_TEXT, key, st, NULL, 0, ss, 1, NULL, 0, kids, nk, AM_NIL);
}
static AmVal bad_text(AmExecCtx *ctx, int *err, int64_t key) { return text(ctx, err, key, am_test_sty(1600, 640), "\xff", NULL, 0); }

static AmVal chain_leaf(AmExecCtx *ctx, int *err, int d, AmVal leaf) {
    AmVal cur = leaf != AM_NIL ? leaf : box(ctx, err, 1000 + d);
    for (int i = d - 1; i >= 1; --i) cur = box_st(ctx, err, 1000 + i, am_test_sty(1600, 800), &cur, 1);
    return cur;
}

static AmVal natives(AmExecCtx *ctx, int *err, int64_t key, int n) {
    AmVal kids[9];
    for (int i = 0; i < n; ++i) {
        const AmTestStrProp ss[] = {S(AM_PROP_NATIVE_KIND, "map.view"), {AM_PROP_NATIVE_CONFIG, g_cfg, 8192}};
        kids[i] = am_test_mk_vnode(ctx, err, AM_VIEW_NATIVE, key * 100 + i + 1, am_test_sty(1600, 800),
                                   NULL, 0, ss, 2, NULL, 0, NULL, 0, AM_NIL);
    }
    return vstack(ctx, err, key, kids, (uint32_t)n);
}

static AmVal lazy_full(AmExecCtx *ctx, int *err, int64_t key, int64_t lid, int64_t total, int64_t ih,
                       int64_t jt, int64_t js, AmTestSty st, const AmVal *kids, uint32_t nk) {
    AmVal ex[] = {num(lid), num(total), num(ih), num(2), num(4), num(jt), num(js)};
    return am_test_mk_vnode(ctx, err, AM_VIEW_LAZY_LIST, key, st, NULL, 0, NULL, 0, NULL, 0, kids, nk,
                            am_test_mk_vec(ctx, ex, 7, err));
}

static AmVal scr_root(AmExecCtx *ctx, int *err, int r, int64_t key) {
    switch (r) {
        case 0: return box(ctx, err, key);
        case 1: return chain_leaf(ctx, err, 256, AM_NIL);
        case 2: return chain_leaf(ctx, err, 257, AM_NIL);
        case 3: return natives(ctx, err, key, 9);
        case 4: return natives(ctx, err, key, 1);
        case 5: return bad_text(ctx, err, key);
        case 6: return box_st(ctx, err, key, am_test_sty(-2, 800), NULL, 0);
        default: return am_test_overflow_box(ctx, err, NULL, 0);
    }
}

static void screens(int n, const Scr *s) { g_nscr = n; for (int i = 0; i < n; ++i) g_scr[i] = s[i]; }
static void scr1(int64_t sid, int64_t pk, const char *t, int r) { Scr s = {sid, pk, t, r}; screens(1, &s); }
static void scr2(Scr a, Scr b) { Scr s[2] = {a, b}; screens(2, s); }
static void nine(int bad_title, int bad_root, int r) {
    g_nscr = 9;
    for (int i = 0; i < 9; ++i) g_scr[i] = (Scr){10 + i, AM_PRES_NAV, i == bad_title ? "\xff" : "t", i == bad_root ? 5 : r};
}

static AmVal case_build(AmExecCtx *ctx, int *err) {
    static const AmTestScalar k_dup_bg[] = {{AM_PROP_BG_RGBA, 1}, {AM_PROP_BG_RGBA, 2}};
    static const AmTestScalar k_dup_z[] = {{AM_PROP_Z_INDEX, 1}, {AM_PROP_Z_INDEX, 2}};
    AmVal k[2];
    switch (g_case) {
        case 0: return text(ctx, err, 1, am_test_sty(-2, 640), "\xff", NULL, 0);
        case 1: return text(ctx, err, 1, am_test_sty(536870912, 640), "\xff", NULL, 0);
        case 2: return text(ctx, err, 1, sty_set(am_test_sty(1600, 640), 14, 4), "\xff", NULL, 0);
        case 3: k[0] = box(ctx, err, 2); return text(ctx, err, 1, am_test_sty(1600, 640), "\xff", k, 1);
        case 4: k[0] = bad_text(ctx, err, 2); return text(ctx, err, 1, am_test_sty(1600, 640), "ok", k, 1);
        case 5: k[0] = bad_text(ctx, err, 2);
                return am_test_mk_vnode(ctx, err, AM_VIEW_VSTACK, 1, am_test_sty(1600, 800), k_dup_bg, 2, NULL, 0, NULL, 0, k, 1, AM_NIL);
        case 6: { const AmTestStrProp ss[] = {S(AM_PROP_TEXT, "\xff")};
                  return am_test_mk_vnode(ctx, err, AM_VIEW_TEXT, 1, am_test_sty(1600, 640), k_dup_z, 2, ss, 1, NULL, 0, NULL, 0, AM_NIL); }
        case 7: { const AmTestStrProp ss[] = {S(AM_PROP_TEXT, "\xff"), S(AM_PROP_A11Y_LABEL, "a"), S(AM_PROP_A11Y_LABEL, "b")};
                  return am_test_mk_vnode(ctx, err, AM_VIEW_TEXT, 1, am_test_sty(1600, 640), NULL, 0, ss, 3, NULL, 0, NULL, 0, AM_NIL); }
        case 8: { AmTestBind bs[17]; const AmTestStrProp ss[] = {S(AM_PROP_TEXT, "\xff")};
                  for (uint32_t i = 0; i < N(bs); ++i) bs[i] = (AmTestBind){AM_EV_TAP, 5};
                  return am_test_mk_vnode(ctx, err, AM_VIEW_BUTTON, 1, am_test_sty(1600, 640), NULL, 0, ss, 1, bs, N(bs), NULL, 0, AM_NIL); }
        case 9: { AmTestScalar ps[65]; const AmTestStrProp ss[] = {S(AM_PROP_TEXT, "\xff")};
                  for (uint32_t i = 0; i < N(ps); ++i) ps[i] = (AmTestScalar){(int32_t)(1000 + i), 0};
                  return am_test_mk_vnode(ctx, err, AM_VIEW_TEXT, 1, am_test_sty(1600, 640), ps, N(ps), ss, 1, NULL, 0, NULL, 0, AM_NIL); }
        case 10: return chain_leaf(ctx, err, 257, bad_text(ctx, err, 1257));
        case 11: nine(0, -1, 0); return box(ctx, err, 1);
        case 12: k[0] = box_st(ctx, err, 2, am_test_sty(536870912, 800), NULL, 0); k[1] = bad_text(ctx, err, 3); return vstack(ctx, err, 1, k, 2);
        case 13: k[0] = bad_text(ctx, err, 3); k[1] = box_st(ctx, err, 2, am_test_sty(536870912, 800), NULL, 0); return vstack(ctx, err, 1, k, 2);
        case 14: scr1(10, AM_PRES_NAV, "t", 5); return am_test_overflow_box(ctx, err, NULL, 0);
        case 15: scr1(10, AM_PRES_NAV, "\xff", 0); return am_test_overflow_box(ctx, err, NULL, 0);
        case 16: nine(-1, 8, 0); return box(ctx, err, 1);
        case 17: scr1(10, AM_PRES_NAV, "t", 5); return chain_leaf(ctx, err, 257, AM_NIL);
        case 18: scr1(10, AM_PRES_NAV, "\xff", 6); return box(ctx, err, 1);
        default: scr2((Scr){10, AM_PRES_NAV, "t", 0}, (Scr){11, AM_PRES_NAV, "\xff", 0}); return am_test_overflow_box(ctx, err, NULL, 0);
    }
}

static AmVal case_shape(AmExecCtx *ctx, int *err) {
    AmVal k[2];
    const AmTestStrProp lbl[] = {S(AM_PROP_TEXT, "b")};
    switch (g_case) {
        case 20: { AmTestSty cs = am_test_sty(-1, 640); cs.f[9] = cs.f[7] = 500000000;
                   k[0] = box_st(ctx, err, 2, cs, NULL, 0); return text(ctx, err, 1, am_test_sty(1600, 640), "t", k, 1); }
        case 21: return lazy_full(ctx, err, 2, 7, 10, 64, -1, 0, am_test_sty(1600, 800), NULL, 0);
        case 22: return lazy_full(ctx, err, 2, 7, 300, 16, 0, INT64_C(4294967296), am_test_sty(1600, 9600), NULL, 0);
        case 23: k[0] = box(ctx, err, 3); return lazy_full(ctx, err, 2, 7, 10, 64, 0, 0, am_test_sty(1600, 800), k, 1);
        case 24: { uint32_t n = 65537; AmVal *kids = malloc(sizeof(AmVal) * n);
                   AmVal kid = box_st(ctx, err, 2, am_test_sty(16000, 800), NULL, 0), r;
                   REQUIRE(kids != NULL);
                   for (uint32_t i = 0; i < n; ++i) kids[i] = kid;
                   r = am_test_mk_vnode(ctx, err, AM_VIEW_HSTACK, 1, am_test_sty(-1, 800), NULL, 0, NULL, 0, NULL, 0, kids, n, AM_NIL);
                   free(kids); return r; }
        case 25: { const AmTestBind bs[] = {{AM_EV_TAP, 0}, {AM_EV_TAP, 5}};
                   return am_test_mk_vnode(ctx, err, AM_VIEW_BUTTON, 1, am_test_sty(1600, 640), NULL, 0, lbl, 1, bs, 2, NULL, 0, AM_NIL); }
        case 26: { const AmTestBind bs[] = {{AM_EV_TAP, 5}, {AM_EV_LONG_PRESS, 0}};
                   return am_test_mk_vnode(ctx, err, AM_VIEW_BUTTON, 1, am_test_sty(1600, 640), NULL, 0, lbl, 1, bs, 2, NULL, 0, AM_NIL); }
        case 27: { const AmTestBind b0[] = {{AM_EV_TAP, 5}, {AM_EV_LONG_PRESS, 0}}, b1[] = {{AM_EV_TAP, 0}, {AM_EV_LONG_PRESS, 7}};
                   const AmTestBind b2[] = {{AM_EV_LONG_PRESS, 0}, {AM_EV_TAP, 5}, {AM_EV_TAP, 0}};
                   return am_test_mk_vnode(ctx, err, AM_VIEW_BUTTON, 1, am_test_sty(1600, 640), NULL, 0, lbl, 1,
                                           g_frame == 0 ? b0 : g_frame == 1 ? b1 : b2, g_frame == 2 ? 3 : 2, NULL, 0, AM_NIL); }
        case 28: return lazy_full(ctx, err, 2, 7, 2, 640, 0, 0, am_test_sty(1600, 2560), NULL, 0);
        case 29: { const AmTestScalar ps[] = {{AM_PROP_SCROLL_CONTENT_H, 5}};
                   return am_test_mk_vnode(ctx, err, AM_VIEW_SCROLL_VIEW, 1, am_test_sty(1600, 800), ps, 1, NULL, 0, NULL, 0, NULL, 0, AM_NIL); }
        case 30: case 31: case 32: return chain_leaf(ctx, err, 256 + (g_case - 30), AM_NIL);
        case 33: return chain_leaf(ctx, err, 1000, AM_NIL);
        case 34: scr1(10, AM_PRES_NAV, "t", 1); k[0] = box(ctx, err, 2); k[1] = chain_leaf(ctx, err, 256, AM_NIL); return vstack(ctx, err, 1, k, 2);
        case 35: scr1(10, AM_PRES_NAV, "t", 2); return box(ctx, err, 1);
        case 36: return chain_leaf(ctx, err, 257, box_st(ctx, err, 1257, am_test_sty(-2, 800), NULL, 0));
        case 37: case 38: return chain_leaf(ctx, err, 250, lazy_full(ctx, err, 2, 7, 2, 640, 0, 0, am_test_sty(1600, 2560), NULL, 0));
        default: return chain_leaf(ctx, err, 256, lazy_full(ctx, err, 2, 7, 1, 640, 0, 0, am_test_sty(1600, 2560), NULL, 0));
    }
}

static AmVal case_fill(AmExecCtx *ctx, int *err) {
    AmVal k[2];
    switch (g_case) {
        case 40: nine(-1, -1, 4); return box(ctx, err, 1);
        case 41: scr1(10, 0, "t", 0); return natives(ctx, err, 1, 9);
        case 42: scr2((Scr){10, 0, "t", 0}, (Scr){11, AM_PRES_NAV, "t", 3}); return box(ctx, err, 1);
        case 43: scr2((Scr){10, AM_PRES_NAV, "t", 0}, (Scr){10, AM_PRES_NAV, "t", 3}); return box(ctx, err, 1);
        case 44: scr2((Scr){INT64_C(4294967296), AM_PRES_NAV, "t", 0}, (Scr){11, AM_PRES_NAV, "t", 3}); return box(ctx, err, 1);
        case 45: scr2((Scr){10, AM_PRES_NAV, "t", 3}, (Scr){10, AM_PRES_NAV, "t", 0}); return box(ctx, err, 1);
        case 46: k[0] = chain_leaf(ctx, err, 257, AM_NIL); k[1] = natives(ctx, err, 5, 9); return vstack(ctx, err, 1, k, 2);
        case 47: k[0] = natives(ctx, err, 5, 9); k[1] = chain_leaf(ctx, err, 257, AM_NIL); return vstack(ctx, err, 1, k, 2);
        case 48: return am_test_overflow_box(ctx, err, NULL, 0);
        case 49: scr1(10, AM_PRES_NAV, "t", 2); return am_test_overflow_box(ctx, err, NULL, 0);
        case 50: scr1(10, 0, "t", 0); return am_test_overflow_box(ctx, err, NULL, 0);
        case 51: scr2((Scr){10, AM_PRES_NAV, "t", 0}, (Scr){11, AM_PRES_NAV, "t", 5}); return natives(ctx, err, 1, 9);
        case 52: scr1(10, 0, "t", 0); return chain_leaf(ctx, err, 257, AM_NIL);
        case 53: k[0] = am_test_overflow_box(ctx, err, NULL, 0); k[1] = chain_leaf(ctx, err, 256, AM_NIL); return vstack(ctx, err, 1, k, 2);
        case 54: scr1(10, AM_PRES_NAV, "t", 3); return natives(ctx, err, 1, 1);
        default: scr2((Scr){10, AM_PRES_NAV, "t", 4}, (Scr){11, AM_PRES_NAV, "t", 2}); return natives(ctx, err, 1, 7);
    }
}

static AmVal case_lists(AmExecCtx *ctx, int *err) {
    AmVal k[2], inner;
    switch (g_case) {
        case 78: scr1(10, AM_PRES_NAV, "t", 7); return lazy_full(ctx, err, 2, 7, 1, 640, 0, 0, am_test_sty(1600, 2560), NULL, 0);
        case 79: inner = lazy_full(ctx, err, 4, 9, 1, 640, 0, 0, am_test_sty(1600, 2560), NULL, 0);
                 k[0] = box_st(ctx, err, 3, am_test_sty(1600, 2560), &inner, 1);
                 k[1] = lazy_full(ctx, err, 5, 10, 1, 640, 0, 0, am_test_sty(1600, 2560), NULL, 0);
                 return vstack(ctx, err, 1, k, 2);
        case 80: k[0] = lazy_full(ctx, err, 4, 9, 1, 640, 0, 0, am_test_sty(1600, 2560), NULL, 0);
                 k[1] = lazy_full(ctx, err, 5, 10, 1, 640, 0, 0, am_test_sty(1600, 2560), NULL, 0);
                 return vstack(ctx, err, 1, k, 2);
        case 81: scr1(10, AM_PRES_NAV, "t", 7); return lazy_full(ctx, err, 2, 7, 1000, 16, 0, 0, am_test_sty(1600, 9600), NULL, 0);
        case 82: scr1(10, AM_PRES_NAV, "t", 7); return lazy_full(ctx, err, 2, 7, 2, 640, 0, 0, am_test_sty(1600, 2560), NULL, 0);
        default: return lazy_full(ctx, err, 2, 7, 1000, 16, 0, 0, am_test_sty(1600, 9600), NULL, 0);
    }
}

static const int64_t k_style[22][2] = {
    {0, -2}, {0, 536870912}, {1, -2}, {2, -1}, {3, 536870912}, {4, -1}, {5, 536870912}, {6, -1}, {6, 4097},
    {7, -1}, {7, 4097}, {8, -2}, {8, 536870912}, {9, -1}, {10, -1}, {11, -1}, {12, 536870912}, {13, 536870912},
    {14, 4}, {15, 6}, {16, 4}, {16, 255}};

static int app_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    AmVal el[10];
    int err = AM_OK;
    (void)st;
    g_nscr = 0;
    if (g_case < 20) el[0] = case_build(ctx, &err);
    else if (g_case < 40) el[0] = case_shape(ctx, &err);
    else if (g_case < 56) el[0] = case_fill(ctx, &err);
    else if (g_case < 78) {
        AmVal kid = box_st(ctx, &err, 2, sty_set(am_test_sty(1600, 800), (int)k_style[g_case - 56][0], k_style[g_case - 56][1]), NULL, 0);
        el[0] = vstack(ctx, &err, 1, &kid, 1);
    } else el[0] = case_lists(ctx, &err);
    for (int i = 0; i < g_nscr && err == AM_OK; ++i) {
        AmVal title = am_test_mk_str(ctx, g_scr[i].title, (uint32_t)strlen(g_scr[i].title), &err);
        AmVal root = err == AM_OK ? scr_root(ctx, &err, g_scr[i].root, 100 + i) : AM_NIL;
        AmVal e[] = {num(g_scr[i].sid), num(g_scr[i].pk), title, root};
        if (err == AM_OK) el[1 + i] = am_test_mk_vec(ctx, e, 4, &err);
    }
    if (err != AM_OK) return err;
    *out = am_test_mk_vec(ctx, el, 1U + (uint32_t)g_nscr, &err);
    return err;
}

static int app_row(AmExecCtx *ctx, AmVal st, int64_t lid, int64_t idx, AmVal *out) {
    int err = AM_OK;
    (void)st;
    if (g_case == 78) *out = lazy_full(ctx, &err, 0, 8, 0, 640, 0, 0, am_test_sty(-1, -1), NULL, 0);
    else if ((g_case == 79 || g_case == 80) && lid == 10) *out = bad_text(ctx, &err, 5);
    else if (g_case == 79) *out = chain_leaf(ctx, &err, 260, AM_NIL);
    else if (g_case == 80) *out = am_test_overflow_box(ctx, &err, NULL, 0);
    else if ((g_case == 37 || g_case == 38) && idx == 1) *out = bad_text(ctx, &err, 5);
    else if (g_case == 37 || g_case == 38) {
        AmVal cur = box_st(ctx, &err, 9, am_test_sty(-1, -1), NULL, 0);
        for (int i = 0; i < (g_case == 37 ? 9 : 5); ++i) cur = box_st(ctx, &err, 9, am_test_sty(-1, -1), &cur, 1);
        *out = cur;
    } else if (g_case == 28) {
        const AmTestBind bs[] = {{AM_EV_TAP, 0}, {AM_EV_TAP, 9}, {AM_EV_LONG_PRESS, 0}};
        *out = am_test_mk_vnode(ctx, &err, AM_VIEW_BOX, idx, am_test_sty(-1, -1), NULL, 0, NULL, 0, bs, 3, NULL, 0, AM_NIL);
    } else *out = box_st(ctx, &err, 0, am_test_sty(-1, -1), NULL, 0);
    return err;
}

static const int8_t k_exp_rc[NCASES] = {
    -24, -24, -24, -24, -24, -24, -24, -24, -24, -24, -24, -24,  -1, -24, -24, -24, -24, -24, -24, -24,
     -1,  -1,  -1,  -1,  -1,   0,   0,   0,   0,  -1,   0,  -1,  -1,  -1,  -1,  -1,  -1,  -1, -24,  -1,
     -1,  -7,  -1, -13,  -1,  -7,  -1,  -7,  -2,  -1,  -1, -24,  -1,  -1,  -7,  -1,  -1,  -1,  -1,  -1,
     -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,  -1,   0,  -2, -24,
    -24,  -2,  -2, -11
};

static const char *expected_str(int c, int f, char tmp[16]) {
    static const char *k_btn = "0 414d42500100010001000000010000000600000001010000000502010000000300090100000064000100620b0100000002050000000c0100000000000000000000000019000080250000";
    if (k_exp_rc[c] != 0) { snprintf(tmp, 16, "%d ", (int)k_exp_rc[c]); return tmp; }
    if (c == 25 || c == 26 || (c == 27 && f == 0)) return k_btn;
    if (c == 27 && f == 1) return "0 414d4250010000000100000002000000020000000b0100000002000000000b010000000307000000";
    if (c == 27 && f == 2) return "0 414d4250010000000100000003000000020000000b0100000002050000000b010000000300000000";
    if (c == 28) return "0 414d42500100010001000000010000000d0000000101000000090102000000000103000000000201000000030007010000000200000000000000070100000003000000010000000b0200000002090000000b0300000002090000000c01000000000000000000000000190000802500000c02000000000000000000000000190000800200000c03000000000000008002000000190000800200000d0100000007000000020000000000000002000000800200000005000000000000000000000000000000000000000000000000000000000000";
    if (c == 30) return "0 #10254:54d2e639";
    if (c == 77) return "0 414d42500100010001000000010000000700000001010000000101020000000002010000000300070100000002000000000000000c01000000000000000000000000190000802500000c0200000000000000000000004006000020030000";
    return NULL;
}

static void patch_text(char *out, const uint8_t *p, size_t n) {
    if (n > 256U) {
        uint32_t h = 2166136261U;
        for (size_t i = 0; i < n; ++i) h = (h ^ p[i]) * 16777619U;
        snprintf(out, 32, "#%zu:%08x", n, (unsigned)h);
    } else am_test_to_hex(out, p, n);
}

int main(void) {
    static const uint8_t nil_schema[] = {0, 0, 0};
    AmAotVTable vt = {.abi_version = 1, .schema_desc = nil_schema, .schema_desc_len = sizeof(nil_schema),
                      .schema_hash = am_schema_hash(nil_schema, sizeof(nil_schema)),
                      .fn_init = am_test_aot_init_nil, .fn_update = am_test_aot_update_invalid,
                      .fn_view = app_view, .fn_render_row = app_row};
    size_t slab_size = am_app_required_bytes();
    void *slab = malloc(slab_size);
    char line[1024], want_tmp[16];
    bool print = getenv("R60_PRINT") != NULL;
    int fails = 0;
    REQUIRE(slab != NULL);
    memset(g_cfg, 'x', sizeof(g_cfg));
    for (g_case = 0; g_case < NCASES; ++g_case) {
        vt.fn_render_row = (g_case == 21 || g_case == 23 || g_case == 82) ? NULL : app_row;
        AmApp *app = am_app_init_with_config_profile(AM_PROFILE_UI_V1, 0, slab, slab_size, &AM_SLAB_MAX);
        REQUIRE(app != NULL && am_app_register_aot(app, &vt) == AM_OK);
        for (g_frame = 0; g_frame < (g_case == 27 ? 3 : 1); ++g_frame) {
            REQUIRE(am_turn_begin(app, AM_TK_STEP) == AM_OK);
            app->turn.vp.w = 6400; app->turn.vp.h = 9600; app->turn.vp.scale = 32;
            app->turn.measure_env_gen = (uint32_t)g_frame + 1U;
            AmPatchEnvelope patch;
            int rc = am_test_run_cell_turn(app, AM_NIL, false, false, &patch);
            bool ok = rc == AM_STATUS_PATCH_PENDING;
            int n = snprintf(line, 32, "%d ", ok ? AM_OK : rc);
            if (ok) {
                patch_text(line + n, patch.patch_bytes, patch.patch_len);
                REQUIRE(am_app_commit(app, patch.pending_token) == AM_OK);
            }
            if (print) printf("    /* %2d */ \"%s\",\n", g_case, line);
            const char *want = expected_str(g_case, g_frame, want_tmp);
            if (!print && (want == NULL || strcmp(want, line) != 0)) {
                fprintf(stderr, "[FAIL] R60 case %d frame %d\n  want %s\n  got  %s\n", g_case, g_frame,
                        want ? want : "(none)", line);
                fails += 1;
            }
        }
        am_app_destroy(app);
    }
    free(slab);
    if (print) return EXIT_SUCCESS;
    printf("[%s] R60 C core whole-view admission order: %d cases, %d mismatches\n", fails == 0 ? "PASS" : "FAIL",
           NCASES, fails);
    return fails == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
