/* tests/mobile/test_r60_view_order_regress.c -- BugSwarm R60 (Opus-3) C core side of the whole-view admission order
 * regressions in tests/mobile/test_r60_view_order_regress.aln.
 *
 * The C core builds a view in three phases and the first error of the earliest phase wins:
 *   1. construction: the view function builds every VNode and string (am_rt_mk_str: AM_ERR_UTF8; am_rt_mk_vnode,
 *      including vn_parse_style: AM_ERR_INVALID), children before their parent, the main tree first and then each
 *      presentation entry's title and root tree (make-present's argument order);
 *   2. am_layout.c lay_build_roots: more than AM_MAX_PRESENT_DEPTH screens is INVALID, then lay_fill fills the main
 *      tree (pre-order: a node deeper than AM_MAX_TREE_DEPTH, roots being depth 1, is INVALID; the aggregate
 *      NATIVE_CONFIG bytes past the 64 KiB AM_SLAB_MAX cap is OOM), then each entry is checked (u32 id, kind, title
 *      length: INVALID; a repeated id: DUP_KEY) right before its own tree is filled;
 *   3. lay_subtrees lays every root out (AM_ERR_OVERFLOW and the like), then lay_lists windows each lazy list
 *      (AM_ERR_VIEWPORT_ROWS, AM_ERR_NO_ROW_RENDERER) and renders, builds and fills its rows in turn (a row deeper than
 *      AM_MAX_TREE_DEPTH is INVALID before the next row is rendered), list by list in node index order (lay_fill
 *      numbers a node's children as one block before filling each of them), and only then lay_rows lays rows out.
 * The pure exp.mobile engine checked styles nowhere, reported a 257-level view as mounted or AM_ERR_STACK, admitted
 * presentation screens and checked the screen count only around laying out the main tree, charged NATIVE_CONFIG
 * bytes and screen entries after every layout pass, and windowed, rendered and filled each lazy list while laying
 * out its depth-first position, so a layout error in one root masked a construction or fill error in another (R58
 * HIGH-1 A12 and the R57 residuals) and a list or row error masked a later layout error or an earlier list's. The
 * table also pins the R58 MED-1 shapes, the R58 HIGH-2 handler-0 binds (dropped, never an OP_BIND_EVENT) and LOW-1
 * (an app-set SCROLL_CONTENT_H is INVALID). Every case runs through am_turn_view_and_pipeline under
 * AM_PROFILE_UI_V1 on a 400 x 600 pt viewport at 2x and pins the status and AMBP hex (a patch over 256 bytes as
 * "#<bytes>:<FNV-1a 32>"); the Alien test pins the same strings for the pure engine. Build and run from the
 * repository root (R60_PRINT=1 prints the table):
 *   d=$(mktemp -d) && clang -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -fno-sanitize-recover=all \
 *     -O1 -Iext/mobile/core tests/mobile/test_r60_view_order_regress.c ext/mobile/core/am_*.c -o "$d/r60" && "$d/r60"
 */
#include "am_runtime.h"
#include "am_aot_rt.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { W, H, MIN_W, MAX_W, MIN_H, MAX_H, TOP, RIGHT, BOTTOM, LEFT, GAP, GROW, SHRINK, BASIS, ALIGN, JUSTIFY, SELF };

typedef struct { int32_t id; int64_t value; } Scalar;
typedef struct { int32_t id; const char *text; uint32_t len; } StrProp;
typedef struct { int32_t ev; int64_t handler; } Bind;
typedef struct { int64_t f[17]; } Sty;
typedef struct { int64_t sid; int64_t pk; const char *title; int root; } Scr;

/* Fails the whole test with a labelled message. */
static void require(bool ok, const char *what) {
    if (!ok) {
        fprintf(stderr, "[FAIL] R60 view order harness: %s\n", what);
        exit(EXIT_FAILURE);
    }
}

static int g_case, g_frame, g_nscr;
static Scr g_scr[9];
static char g_cfg[8192];

/* Encodes a small integer as an immediate AmVal. */
static AmVal num(int64_t n) { return am_val_from_i59(n); }

/* Builds a vec, recording the first constructor error in *err. */
static AmVal mk_vec(AmExecCtx *ctx, const AmVal *v, uint32_t n, int *err) {
    int e = AM_OK;
    AmVal r = am_rt_mk_vec(ctx, v, n, &e);
    if (*err == AM_OK) *err = e;
    return r;
}

/* Builds a pair, recording the first constructor error in *err. */
static AmVal mk_pair(AmExecCtx *ctx, AmVal a, AmVal b, int *err) {
    int e = AM_OK;
    AmVal r = am_rt_mk_pair(ctx, a, b, &e);
    if (*err == AM_OK) *err = e;
    return r;
}

/* Builds a string, recording the first constructor error (AM_ERR_UTF8) in *err. */
static AmVal mk_str(AmExecCtx *ctx, const char *s, uint32_t l, int *err) {
    int e = AM_OK;
    AmVal r = am_rt_mk_str(ctx, (const uint8_t *)s, l, &e);
    if (*err == AM_OK) *err = e;
    return r;
}

/* The vn_default_style vector with an explicit size (q4; -1 is auto). */
static Sty sty(int64_t w, int64_t h) {
    Sty s;
    memset(&s, 0, sizeof(s));
    s.f[W] = w;
    s.f[H] = h;
    s.f[MAX_W] = AM_Q4_COORD_MAX;
    s.f[MAX_H] = AM_Q4_COORD_MAX;
    s.f[SHRINK] = 1;
    s.f[BASIS] = -1;
    s.f[ALIGN] = AM_ALIGN_STRETCH;
    s.f[SELF] = 255;
    return s;
}

/* s with one field set, the field numbered in the Alien ui/Style order (w h min-w min-h max-w max-h grow shrink
 * basis gap pad-top pad-right pad-bot pad-left align-items justify align-self). */
static Sty sty_set(Sty s, int alien_field, int64_t v) {
    static const int k_slot[17] = {W, H, MIN_W, MIN_H, MAX_W, MAX_H, GROW, SHRINK, BASIS, GAP, TOP, RIGHT, BOTTOM,
                                   LEFT, ALIGN, JUSTIFY, SELF};
    s.f[k_slot[alien_field]] = v;
    return s;
}

/* Builds one VNode through am_rt_mk_vnode (props: scalars, then strings made right here; extra: a LAZY_LIST or
 * SCROLL_VIEW spec). kids are already built, so a child's constructor error is recorded before this node's. */
static AmVal node(AmExecCtx *ctx, int *err, int kind, int64_t key, Sty st, const Scalar *ps, uint32_t np,
                  const StrProp *ss, uint32_t ns, const Bind *bs, uint32_t nb, const AmVal *kids, uint32_t nk,
                  AmVal extra) {
    AmVal pv[80], bv[24], sv[17], a[AM_VN_ARGC_MAX];
    require(np + ns <= 80 && nb <= 24, "case table bound");
    for (uint32_t i = 0; i < np; ++i) pv[i] = mk_pair(ctx, num(ps[i].id), num(ps[i].value), err);
    for (uint32_t i = 0; i < ns; ++i) pv[np + i] = mk_pair(ctx, num(ss[i].id), mk_str(ctx, ss[i].text, ss[i].len, err), err);
    for (uint32_t i = 0; i < nb; ++i) bv[i] = mk_pair(ctx, num(bs[i].ev), num(bs[i].handler), err);
    for (uint32_t i = 0; i < 17; ++i) sv[i] = num(st.f[i]);
    a[AM_VN_ARG_KIND] = num(kind);
    a[AM_VN_ARG_KEY] = num(key);
    a[AM_VN_ARG_PROPS] = mk_vec(ctx, pv, np + ns, err);
    a[AM_VN_ARG_BINDS] = mk_vec(ctx, bv, nb, err);
    a[AM_VN_ARG_CHILDREN] = mk_vec(ctx, kids, nk, err);
    a[AM_VN_ARG_STYLE] = mk_vec(ctx, sv, 17, err);
    a[AM_VN_ARG_EXTRA] = extra;
    if (*err != AM_OK) return AM_NIL;
    return am_rt_mk_vnode(ctx, a, AM_VN_ARGC_MAX, err);
}

#define N(a) ((uint32_t)(sizeof(a) / sizeof((a)[0])))
#define S(id, lit) {(id), (lit), (uint32_t)(sizeof(lit) - 1U)}

/* A fixed 100 x 50 pt BOX. */
static AmVal box(AmExecCtx *ctx, int *err, int64_t key) {
    return node(ctx, err, AM_VIEW_BOX, key, sty(1600, 800), NULL, 0, NULL, 0, NULL, 0, NULL, 0, AM_NIL);
}

/* A BOX with style st and the given children. */
static AmVal box_st(AmExecCtx *ctx, int *err, int64_t key, Sty st, const AmVal *kids, uint32_t nk) {
    return node(ctx, err, AM_VIEW_BOX, key, st, NULL, 0, NULL, 0, NULL, 0, kids, nk, AM_NIL);
}

/* A TEXT of style st holding text t (possibly not UTF-8) and the given children. */
static AmVal text(AmExecCtx *ctx, int *err, int64_t key, Sty st, const char *t, const AmVal *kids, uint32_t nk) {
    const StrProp ss[] = {{AM_PROP_TEXT, t, (uint32_t)strlen(t)}};
    return node(ctx, err, AM_VIEW_TEXT, key, st, NULL, 0, ss, 1, NULL, 0, kids, nk, AM_NIL);
}

/* A fixed 100 x 40 pt TEXT holding the non-UTF-8 text "\xff". */
static AmVal bad_text(AmExecCtx *ctx, int *err, int64_t key) { return text(ctx, err, key, sty(1600, 640), "\xff", NULL, 0); }

/* A fixed 100 x 50 pt VSTACK holding kids. */
static AmVal vstack(AmExecCtx *ctx, int *err, int64_t key, const AmVal *kids, uint32_t nk) {
    return node(ctx, err, AM_VIEW_VSTACK, key, sty(1600, 800), NULL, 0, NULL, 0, NULL, 0, kids, nk, AM_NIL);
}

/* d nested fixed BOXes keyed 1001.. outermost first; leaf (if not AM_NIL) replaces the innermost one. */
static AmVal chain_leaf(AmExecCtx *ctx, int *err, int d, AmVal leaf) {
    AmVal cur = leaf != AM_NIL ? leaf : box(ctx, err, 1000 + d);
    for (int i = d - 1; i >= 1; --i) cur = box_st(ctx, err, 1000 + i, sty(1600, 800), &cur, 1);
    return cur;
}

/* A VSTACK (key) of n AM_VIEW_NATIVE leaves, each with an 8,192 B NATIVE_CONFIG. */
static AmVal natives(AmExecCtx *ctx, int *err, int64_t key, int n) {
    AmVal kids[9];
    for (int i = 0; i < n; ++i) {
        const StrProp ss[] = {S(AM_PROP_NATIVE_KIND, "map.view"), {AM_PROP_NATIVE_CONFIG, g_cfg, 8192}};
        kids[i] = node(ctx, err, AM_VIEW_NATIVE, key * 100 + i + 1, sty(1600, 800), NULL, 0, ss, 2, NULL, 0, NULL, 0,
                       AM_NIL);
    }
    return vstack(ctx, err, key, kids, (uint32_t)n);
}

/* A valid tree whose layout overflows: an auto-width BOX padded 1 q4 left of a full-range BOX. */
static AmVal overflow_box(AmExecCtx *ctx, int *err) {
    Sty s = sty(-1, 640);
    AmVal wide = box_st(ctx, err, 2, sty(AM_Q4_COORD_MAX, 640), NULL, 0);
    s.f[LEFT] = 16;
    return box_st(ctx, err, 1, s, &wide, 1);
}

/* A LAZY_LIST (key 2, list 7, overscan 2 + 4) of total rows of ih q4 with jump (jt, js), style st and kids. */
static AmVal lazy(AmExecCtx *ctx, int *err, int64_t total, int64_t ih, int64_t jt, int64_t js, Sty st,
                  const AmVal *kids, uint32_t nk) {
    AmVal ex[] = {num(7), num(total), num(ih), num(2), num(4), num(jt), num(js)};
    AmVal extra = mk_vec(ctx, ex, 7, err);
    return node(ctx, err, AM_VIEW_LAZY_LIST, 2, st, NULL, 0, NULL, 0, NULL, 0, kids, nk, extra);
}

/* A VSTACK holding one fixed BOX with one style field set (case 56..77). */
static AmVal style_case(AmExecCtx *ctx, int *err, int field, int64_t v) {
    AmVal kid = box_st(ctx, err, 2, sty_set(sty(1600, 800), field, v), NULL, 0);
    return vstack(ctx, err, 1, &kid, 1);
}

/* Root tree kind r of a presentation screen: 0 BOX, 1 256 and 2 257 levels, 3 nine and 4 one 8 KiB natives,
 * 5 a non-UTF-8 TEXT, 6 a BOX of width -2 (INVALID), 7 an overflowing tree. */
static AmVal scr_root(AmExecCtx *ctx, int *err, int r, int64_t key) {
    switch (r) {
        case 0: return box(ctx, err, key);
        case 1: return chain_leaf(ctx, err, 256, AM_NIL);
        case 2: return chain_leaf(ctx, err, 257, AM_NIL);
        case 3: return natives(ctx, err, key, 9);
        case 4: return natives(ctx, err, key, 1);
        case 5: return bad_text(ctx, err, key);
        case 6: return box_st(ctx, err, key, sty(-2, 800), NULL, 0);
        default: return overflow_box(ctx, err);
    }
}

/* Sets the case's presentation entries. */
static void screens(int n, const Scr *s) {
    g_nscr = n;
    for (int i = 0; i < n; ++i) g_scr[i] = s[i];
}

/* n NAV screens (ids 10..) of root kind r, with screen bad_title titled "\xff" and screen bad_root of kind 5. */
static void nine(int bad_title, int bad_root, int r) {
    g_nscr = 9;
    for (int i = 0; i < 9; ++i) g_scr[i] = (Scr){10 + i, AM_PRES_NAV, i == bad_title ? "\xff" : "t", i == bad_root ? 5 : r};
}

/* A LAZY_LIST keyed key with list id lid (overscan 2 + 4, no jump) of total rows of ih q4 and style st. */
static AmVal lazy_id(AmExecCtx *ctx, int *err, int64_t key, int64_t lid, int64_t total, int64_t ih, Sty st) {
    AmVal ex[] = {num(lid), num(total), num(ih), num(2), num(4), num(0), num(0)};
    AmVal extra = mk_vec(ctx, ex, 7, err);
    return node(ctx, err, AM_VIEW_LAZY_LIST, key, st, NULL, 0, NULL, 0, NULL, 0, NULL, 0, extra);
}

/* Cases 78..83 (lay_subtrees lays out every root before lay_lists windows any list and renders its rows, list by
 * list in node index order, and lay_rows lays rows out only after every list's rows are built and filled). */
static AmVal case_lists(AmExecCtx *ctx, int *err) {
    AmVal k[2], inner;
    const Scr over[] = {{10, AM_PRES_NAV, "t", 7}};
    switch (g_case) {
        case 78: screens(1, over); return lazy_id(ctx, err, 2, 7, 1, 640, sty(1600, 2560));
        case 79: inner = lazy_id(ctx, err, 4, 9, 1, 640, sty(1600, 2560));
                 k[0] = box_st(ctx, err, 3, sty(1600, 2560), &inner, 1);
                 k[1] = lazy_id(ctx, err, 5, 10, 1, 640, sty(1600, 2560));
                 return vstack(ctx, err, 1, k, 2);
        case 80: k[0] = lazy_id(ctx, err, 4, 9, 1, 640, sty(1600, 2560));
                 k[1] = lazy_id(ctx, err, 5, 10, 1, 640, sty(1600, 2560));
                 return vstack(ctx, err, 1, k, 2);
        case 81: screens(1, over); return lazy_id(ctx, err, 2, 7, 1000, 16, sty(1600, 9600));
        case 82: screens(1, over); return lazy_id(ctx, err, 2, 7, 2, 640, sty(1600, 2560));
        default: return lazy_id(ctx, err, 2, 7, 1000, 16, sty(1600, 9600));
    }
}

static const Scalar k_dup_bg[] = {{AM_PROP_BG_RGBA, 1}, {AM_PROP_BG_RGBA, 2}};
static const Scalar k_dup_z[] = {{AM_PROP_Z_INDEX, 1}, {AM_PROP_Z_INDEX, 2}};

/* Cases 0..19 (R58 HIGH-1: construction order, UTF-8 first, children and every root before any layout). */
static AmVal case_build(AmExecCtx *ctx, int *err) {
    AmVal k[2];
    switch (g_case) {
        case 0: return text(ctx, err, 1, sty(-2, 640), "\xff", NULL, 0);
        case 1: return text(ctx, err, 1, sty(536870912, 640), "\xff", NULL, 0);
        case 2: return text(ctx, err, 1, sty_set(sty(1600, 640), 14, 4), "\xff", NULL, 0);
        case 3: k[0] = box(ctx, err, 2); return text(ctx, err, 1, sty(1600, 640), "\xff", k, 1);
        case 4: k[0] = bad_text(ctx, err, 2); return text(ctx, err, 1, sty(1600, 640), "ok", k, 1);
        case 5: k[0] = bad_text(ctx, err, 2);
                return node(ctx, err, AM_VIEW_VSTACK, 1, sty(1600, 800), k_dup_bg, 2, NULL, 0, NULL, 0, k, 1, AM_NIL);
        case 6: { const StrProp ss[] = {S(AM_PROP_TEXT, "\xff")};
                  return node(ctx, err, AM_VIEW_TEXT, 1, sty(1600, 640), k_dup_z, 2, ss, 1, NULL, 0, NULL, 0, AM_NIL); }
        case 7: { const StrProp ss[] = {S(AM_PROP_TEXT, "\xff"), S(AM_PROP_A11Y_LABEL, "a"), S(AM_PROP_A11Y_LABEL, "b")};
                  return node(ctx, err, AM_VIEW_TEXT, 1, sty(1600, 640), NULL, 0, ss, 3, NULL, 0, NULL, 0, AM_NIL); }
        case 8: { Bind bs[17];
                  const StrProp ss[] = {S(AM_PROP_TEXT, "\xff")};
                  for (uint32_t i = 0; i < N(bs); ++i) bs[i] = (Bind){AM_EV_TAP, 5};
                  return node(ctx, err, AM_VIEW_BUTTON, 1, sty(1600, 640), NULL, 0, ss, 1, bs, N(bs), NULL, 0, AM_NIL); }
        case 9: { Scalar ps[65];
                  const StrProp ss[] = {S(AM_PROP_TEXT, "\xff")};
                  for (uint32_t i = 0; i < N(ps); ++i) ps[i] = (Scalar){(int32_t)(1000 + i), 0};
                  return node(ctx, err, AM_VIEW_TEXT, 1, sty(1600, 640), ps, N(ps), ss, 1, NULL, 0, NULL, 0, AM_NIL); }
        case 10: return chain_leaf(ctx, err, 257, bad_text(ctx, err, 1257));
        case 11: nine(0, -1, 0); return box(ctx, err, 1);
        case 12: k[0] = box_st(ctx, err, 2, sty(536870912, 800), NULL, 0); k[1] = bad_text(ctx, err, 3);
                 return vstack(ctx, err, 1, k, 2);
        case 13: k[0] = bad_text(ctx, err, 3); k[1] = box_st(ctx, err, 2, sty(536870912, 800), NULL, 0);
                 return vstack(ctx, err, 1, k, 2);
        case 14: { const Scr s[] = {{10, AM_PRES_NAV, "t", 5}}; screens(1, s); return overflow_box(ctx, err); }
        case 15: { const Scr s[] = {{10, AM_PRES_NAV, "\xff", 0}}; screens(1, s); return overflow_box(ctx, err); }
        case 16: nine(-1, 8, 0); return box(ctx, err, 1);
        case 17: { const Scr s[] = {{10, AM_PRES_NAV, "t", 5}}; screens(1, s); return chain_leaf(ctx, err, 257, AM_NIL); }
        case 18: { const Scr s[] = {{10, AM_PRES_NAV, "\xff", 6}}; screens(1, s); return box(ctx, err, 1); }
        default: { const Scr s[] = {{10, AM_PRES_NAV, "t", 0}, {11, AM_PRES_NAV, "\xff", 0}}; screens(2, s);
                   return overflow_box(ctx, err); }
    }
}

/* Cases 20..39 (R58 MED-1 shapes, R58 HIGH-2 handler-0 binds and LOW-1, R57-1 depth with roots at depth 1). */
static AmVal case_shape(AmExecCtx *ctx, int *err) {
    AmVal k[2];
    const StrProp lbl[] = {S(AM_PROP_TEXT, "b")};
    switch (g_case) {
        case 20: { Sty cs = sty(-1, 640);
                   cs.f[LEFT] = 500000000;
                   cs.f[RIGHT] = 500000000;
                   k[0] = box_st(ctx, err, 2, cs, NULL, 0);
                   return text(ctx, err, 1, sty(1600, 640), "t", k, 1); }
        case 21: return lazy(ctx, err, 10, 64, -1, 0, sty(1600, 800), NULL, 0);
        case 22: return lazy(ctx, err, 300, 16, 0, INT64_C(4294967296), sty(1600, 9600), NULL, 0);
        case 23: k[0] = box(ctx, err, 3); return lazy(ctx, err, 10, 64, 0, 0, sty(1600, 800), k, 1);
        case 24: { uint32_t n = 65537;
                   AmVal *kids = malloc(sizeof(AmVal) * n);
                   AmVal kid = box_st(ctx, err, 2, sty(16000, 800), NULL, 0), r;
                   require(kids != NULL, "allocate 65,537 children");
                   for (uint32_t i = 0; i < n; ++i) kids[i] = kid;
                   r = node(ctx, err, AM_VIEW_HSTACK, 1, sty(-1, 800), NULL, 0, NULL, 0, NULL, 0, kids, n, AM_NIL);
                   free(kids);
                   return r; }
        case 25: { const Bind bs[] = {{AM_EV_TAP, 0}, {AM_EV_TAP, 5}};
                   return node(ctx, err, AM_VIEW_BUTTON, 1, sty(1600, 640), NULL, 0, lbl, 1, bs, 2, NULL, 0, AM_NIL); }
        case 26: { const Bind bs[] = {{AM_EV_TAP, 5}, {AM_EV_LONG_PRESS, 0}};
                   return node(ctx, err, AM_VIEW_BUTTON, 1, sty(1600, 640), NULL, 0, lbl, 1, bs, 2, NULL, 0, AM_NIL); }
        case 27: { const Bind b0[] = {{AM_EV_TAP, 5}, {AM_EV_LONG_PRESS, 0}}, b1[] = {{AM_EV_TAP, 0}, {AM_EV_LONG_PRESS, 7}};
                   const Bind b2[] = {{AM_EV_LONG_PRESS, 0}, {AM_EV_TAP, 5}, {AM_EV_TAP, 0}};
                   const Bind *bs = g_frame == 0 ? b0 : g_frame == 1 ? b1 : b2;
                   return node(ctx, err, AM_VIEW_BUTTON, 1, sty(1600, 640), NULL, 0, lbl, 1, bs, g_frame == 2 ? 3 : 2,
                               NULL, 0, AM_NIL); }
        case 28: return lazy(ctx, err, 2, 640, 0, 0, sty(1600, 2560), NULL, 0);
        case 29: { const Scalar ps[] = {{AM_PROP_SCROLL_CONTENT_H, 5}};
                   return node(ctx, err, AM_VIEW_SCROLL_VIEW, 1, sty(1600, 800), ps, 1, NULL, 0, NULL, 0, NULL, 0, AM_NIL); }
        case 30: return chain_leaf(ctx, err, 256, AM_NIL);
        case 31: return chain_leaf(ctx, err, 257, AM_NIL);
        case 32: return chain_leaf(ctx, err, 258, AM_NIL);
        case 33: return chain_leaf(ctx, err, 1000, AM_NIL);
        case 34: { const Scr s[] = {{10, AM_PRES_NAV, "t", 1}};
                   screens(1, s);
                   k[0] = box(ctx, err, 2);
                   k[1] = chain_leaf(ctx, err, 256, AM_NIL);
                   return vstack(ctx, err, 1, k, 2); }
        case 35: { const Scr s[] = {{10, AM_PRES_NAV, "t", 2}}; screens(1, s); return box(ctx, err, 1); }
        case 36: return chain_leaf(ctx, err, 257, box_st(ctx, err, 1257, sty(-2, 800), NULL, 0));
        case 37: case 38: return chain_leaf(ctx, err, 250, lazy(ctx, err, 2, 640, 0, 0, sty(1600, 2560), NULL, 0));
        default: return chain_leaf(ctx, err, 256, lazy(ctx, err, 1, 640, 0, 0, sty(1600, 2560), NULL, 0));
    }
}

/* Cases 40..55 (R57-2 and lay_build_roots: the screen count, then each root's entry checks and fill, all before
 * any root is laid out). */
static AmVal case_fill(AmExecCtx *ctx, int *err) {
    AmVal k[2];
    switch (g_case) {
        case 40: nine(-1, -1, 4); return box(ctx, err, 1);
        case 41: { const Scr s[] = {{10, 0, "t", 0}}; screens(1, s); return natives(ctx, err, 1, 9); }
        case 42: { const Scr s[] = {{10, 0, "t", 0}, {11, AM_PRES_NAV, "t", 3}}; screens(2, s); return box(ctx, err, 1); }
        case 43: { const Scr s[] = {{10, AM_PRES_NAV, "t", 0}, {10, AM_PRES_NAV, "t", 3}}; screens(2, s);
                   return box(ctx, err, 1); }
        case 44: { const Scr s[] = {{INT64_C(4294967296), AM_PRES_NAV, "t", 0}, {11, AM_PRES_NAV, "t", 3}};
                   screens(2, s);
                   return box(ctx, err, 1); }
        case 45: { const Scr s[] = {{10, AM_PRES_NAV, "t", 3}, {10, AM_PRES_NAV, "t", 0}}; screens(2, s);
                   return box(ctx, err, 1); }
        case 46: k[0] = chain_leaf(ctx, err, 257, AM_NIL); k[1] = natives(ctx, err, 5, 9); return vstack(ctx, err, 1, k, 2);
        case 47: k[0] = natives(ctx, err, 5, 9); k[1] = chain_leaf(ctx, err, 257, AM_NIL); return vstack(ctx, err, 1, k, 2);
        case 48: return overflow_box(ctx, err);
        case 49: { const Scr s[] = {{10, AM_PRES_NAV, "t", 2}}; screens(1, s); return overflow_box(ctx, err); }
        case 50: { const Scr s[] = {{10, 0, "t", 0}}; screens(1, s); return overflow_box(ctx, err); }
        case 51: { const Scr s[] = {{10, AM_PRES_NAV, "t", 0}, {11, AM_PRES_NAV, "t", 5}}; screens(2, s);
                   return natives(ctx, err, 1, 9); }
        case 52: { const Scr s[] = {{10, 0, "t", 0}}; screens(1, s); return chain_leaf(ctx, err, 257, AM_NIL); }
        case 53: k[0] = overflow_box(ctx, err); k[1] = chain_leaf(ctx, err, 256, AM_NIL); return vstack(ctx, err, 1, k, 2);
        case 54: { const Scr s[] = {{10, AM_PRES_NAV, "t", 3}}; screens(1, s); return natives(ctx, err, 1, 1); }
        default: { const Scr s[] = {{10, AM_PRES_NAV, "t", 4}, {11, AM_PRES_NAV, "t", 2}}; screens(2, s);
                   return natives(ctx, err, 1, 7); }
    }
}

/* Cases 56..77 (R57-3: one vn_parse_style field out of range per case, or the two auto spellings of align-self). */
static const int64_t k_style[22][2] = {
    {0, -2}, {0, 536870912}, {1, -2}, {2, -1}, {3, 536870912}, {4, -1}, {5, 536870912}, {6, -1}, {6, 4097},
    {7, -1}, {7, 4097}, {8, -2}, {8, 536870912}, {9, -1}, {10, -1}, {11, -1}, {12, 536870912}, {13, 536870912},
    {14, 4}, {15, 6}, {16, 4}, {16, 255}};

/* The main root of the case (setting its presentation entries). */
static AmVal case_main(AmExecCtx *ctx, int *err) {
    g_nscr = 0;
    if (g_case < 20) return case_build(ctx, err);
    if (g_case < 40) return case_shape(ctx, err);
    if (g_case < 56) return case_fill(ctx, err);
    if (g_case < 78) return style_case(ctx, err, (int)k_style[g_case - 56][0], k_style[g_case - 56][1]);
    return case_lists(ctx, err);
}

/* Row idx of list lid: in cases 37 and 38 row 0 is 10 or 6 nested auto BOXes (reaching depth 260 or 256 under a list
 * at depth 250) and row 1 a non-UTF-8 TEXT; in case 28 a BOX with two handler-0 binds and one live bind; in case 78
 * a nested LAZY_LIST (INVALID in a row); in case 79 list 9's row is 260 nested auto BOXes and in case 80 an
 * overflowing tree, while list 10's row is a non-UTF-8 TEXT. */
static AmVal case_row(AmExecCtx *ctx, int *err, int64_t lid, int64_t idx) {
    if (g_case == 78) return lazy_id(ctx, err, 0, 8, 0, 640, sty(-1, -1));
    if ((g_case == 79 || g_case == 80) && lid == 10) return bad_text(ctx, err, 5);
    if (g_case == 79) return chain_leaf(ctx, err, 260, AM_NIL);
    if (g_case == 80) return overflow_box(ctx, err);
    if ((g_case == 37 || g_case == 38) && idx == 1) return bad_text(ctx, err, 5);
    if (g_case == 37 || g_case == 38) {
        AmVal cur = box_st(ctx, err, 9, sty(-1, -1), NULL, 0);
        for (int i = 0; i < (g_case == 37 ? 9 : 5); ++i) cur = box_st(ctx, err, 9, sty(-1, -1), &cur, 1);
        return cur;
    }
    if (g_case == 28) {
        const Bind bs[] = {{AM_EV_TAP, 0}, {AM_EV_TAP, 9}, {AM_EV_LONG_PRESS, 0}};
        return node(ctx, err, AM_VIEW_BOX, idx, sty(-1, -1), NULL, 0, NULL, 0, bs, 3, NULL, 0, AM_NIL);
    }
    return box_st(ctx, err, 0, sty(-1, -1), NULL, 0);
}

/* Expected "<status> <AMBP hex or #bytes:fnv>" per frame, generated by this C engine (R60_PRINT=1). */
enum { NCASES = 84 };
static const char *const expected[NCASES][3] = {
    /*  0 */ {"-24 "},
    /*  1 */ {"-24 "},
    /*  2 */ {"-24 "},
    /*  3 */ {"-24 "},
    /*  4 */ {"-24 "},
    /*  5 */ {"-24 "},
    /*  6 */ {"-24 "},
    /*  7 */ {"-24 "},
    /*  8 */ {"-24 "},
    /*  9 */ {"-24 "},
    /* 10 */ {"-24 "},
    /* 11 */ {"-24 "},
    /* 12 */ {"-1 "},
    /* 13 */ {"-24 "},
    /* 14 */ {"-24 "},
    /* 15 */ {"-24 "},
    /* 16 */ {"-24 "},
    /* 17 */ {"-24 "},
    /* 18 */ {"-24 "},
    /* 19 */ {"-24 "},
    /* 20 */ {"-1 "},
    /* 21 */ {"-1 "},
    /* 22 */ {"-1 "},
    /* 23 */ {"-1 "},
    /* 24 */ {"-1 "},
    /* 25 */ {"0 414d42500100010001000000010000000600000001010000000502010000000300090100000064000100620b0100000002050000000c0100000000000000000000000019000080250000"},
    /* 26 */ {"0 414d42500100010001000000010000000600000001010000000502010000000300090100000064000100620b0100000002050000000c0100000000000000000000000019000080250000"},
    /* 27 */ {"0 414d42500100010001000000010000000600000001010000000502010000000300090100000064000100620b0100000002050000000c0100000000000000000000000019000080250000",
              "0 414d4250010000000100000002000000020000000b0100000002000000000b010000000307000000",
              "0 414d4250010000000100000003000000020000000b0100000002050000000b010000000300000000"},
    /* 28 */ {"0 414d42500100010001000000010000000d0000000101000000090102000000000103000000000201000000030007010000000200000000000000070100000003000000010000000b0200000002090000000b0300000002090000000c01000000000000000000000000190000802500000c02000000000000000000000000190000800200000c03000000000000008002000000190000800200000d0100000007000000020000000000000002000000800200000005000000000000000000000000000000000000000000000000000000000000"},
    /* 29 */ {"-1 "},
    /* 30 */ {"0 #10254:54d2e639"},
    /* 31 */ {"-1 "},
    /* 32 */ {"-1 "},
    /* 33 */ {"-1 "},
    /* 34 */ {"-1 "},
    /* 35 */ {"-1 "},
    /* 36 */ {"-1 "},
    /* 37 */ {"-1 "},
    /* 38 */ {"-24 "},
    /* 39 */ {"-1 "},
    /* 40 */ {"-1 "},
    /* 41 */ {"-7 "},
    /* 42 */ {"-1 "},
    /* 43 */ {"-13 "},
    /* 44 */ {"-1 "},
    /* 45 */ {"-7 "},
    /* 46 */ {"-1 "},
    /* 47 */ {"-7 "},
    /* 48 */ {"-2 "},
    /* 49 */ {"-1 "},
    /* 50 */ {"-1 "},
    /* 51 */ {"-24 "},
    /* 52 */ {"-1 "},
    /* 53 */ {"-1 "},
    /* 54 */ {"-7 "},
    /* 55 */ {"-1 "},
    /* 56 */ {"-1 "},
    /* 57 */ {"-1 "},
    /* 58 */ {"-1 "},
    /* 59 */ {"-1 "},
    /* 60 */ {"-1 "},
    /* 61 */ {"-1 "},
    /* 62 */ {"-1 "},
    /* 63 */ {"-1 "},
    /* 64 */ {"-1 "},
    /* 65 */ {"-1 "},
    /* 66 */ {"-1 "},
    /* 67 */ {"-1 "},
    /* 68 */ {"-1 "},
    /* 69 */ {"-1 "},
    /* 70 */ {"-1 "},
    /* 71 */ {"-1 "},
    /* 72 */ {"-1 "},
    /* 73 */ {"-1 "},
    /* 74 */ {"-1 "},
    /* 75 */ {"-1 "},
    /* 76 */ {"-1 "},
    /* 77 */ {"0 414d42500100010001000000010000000700000001010000000101020000000002010000000300070100000002000000000000000c01000000000000000000000000190000802500000c0200000000000000000000004006000020030000"},
    /* 78 */ {"-2 "},
    /* 79 */ {"-24 "},
    /* 80 */ {"-24 "},
    /* 81 */ {"-2 "},
    /* 82 */ {"-2 "},
    /* 83 */ {"-11 "},
};

static int app_init(AmExecCtx *ctx, AmVal *out) { (void)ctx; *out = AM_NIL; return AM_OK; }

static int app_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out) {
    (void)ctx; (void)st; (void)ev; (void)out;
    return AM_ERR_INVALID; /* Kernel-only harness never admits app events. */
}

/* Returns the view vec [main, entry...] (entry = [screen id, kind, title, root]), built main tree first and then
 * each entry's title and root, propagating the first constructor error as the view status. */
static int app_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    AmVal el[10];
    int err = AM_OK;
    (void)st;
    el[0] = case_main(ctx, &err);
    for (int i = 0; i < g_nscr && err == AM_OK; ++i) {
        AmVal title = mk_str(ctx, g_scr[i].title, (uint32_t)strlen(g_scr[i].title), &err);
        AmVal root = err == AM_OK ? scr_root(ctx, &err, g_scr[i].root, 100 + i) : AM_NIL;
        AmVal e[] = {num(g_scr[i].sid), num(g_scr[i].pk), title, root};
        if (err == AM_OK) el[1 + i] = mk_vec(ctx, e, 4, &err);
    }
    if (err != AM_OK) return err;
    *out = mk_vec(ctx, el, 1U + (uint32_t)g_nscr, &err);
    return err;
}

/* Renders case_row. */
static int app_row(AmExecCtx *ctx, AmVal st, int64_t list, int64_t idx, AmVal *out) {
    int err = AM_OK;
    (void)st;
    *out = case_row(ctx, &err, list, idx);
    return err;
}

/* Answers an AMMQ batch like the Alien test's measure-text: a cell of font/2 per Unicode scalar, lines of
 * font * 5/4, wrapped at the requested width hint. */
static int measure(AmApp *app, AmPatchEnvelope *patch, AmMeasureEnvelope *mq) {
    static uint8_t mr[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    const uint8_t *q = mq->ammq_bytes;
    require(mq->ammq_len >= AM_AMMQ_HDR_SIZE, "AMMQ header size");
    uint32_t n = am_rd_u32(q + 20);
    require(n > 0 && n <= AM_MAX_MEASURE_BATCH, "AMMQ count");
    require(am_ammr_write_header(mr, sizeof(mr), mq->round, mq->pending_token, mq->measure_env_gen, n) ==
                AM_AMMR_HDR_SIZE, "AMMR header");
    for (size_t pos = AM_AMMQ_HDR_SIZE, i = 0; i < n; ++i) {
        require(pos + 20 <= mq->ammq_len, "AMMQ fixed record");
        int64_t font = am_rd_i32(q + pos + 8);
        uint16_t bytes = am_rd_u16(q + pos + 18);
        require(pos + 20 + bytes <= mq->ammq_len, "AMMQ text");
        int64_t cps = 0;
        for (uint16_t j = 0; j < bytes; ++j) cps += (q[pos + 20 + j] & 0xc0U) != 0x80U;
        uint8_t *p = mr + AM_AMMR_HDR_SIZE + 12U * i;
        am_wr_u32(p, am_rd_u32(q + pos));
        int64_t cell = font / 2, width = cps * cell, height = font * 5 / 4, hint = am_rd_i32(q + pos + 12);
        if (cell != 0 && width > hint) {
            int64_t cols = hint < cell ? 1 : hint / cell;
            width = hint;
            height *= (cps + cols - 1) / cols;
        }
        am_wr_i32(p + 4, (int32_t)width);
        am_wr_i32(p + 8, (int32_t)height);
        pos += 20U + bytes;
    }
    return am_app_provide_measures(app, mq->pending_token, mr, AM_AMMR_HDR_SIZE + 12U * n, patch, mq);
}

/* Lowercase hex of the patch into out, or "#<bytes>:<FNV-1a 32 hex>" for a patch over 256 bytes. */
static void patch_text(char *out, const uint8_t *p, size_t n) {
    static const char hex[] = "0123456789abcdef";
    if (n > 256U) {
        uint32_t h = 2166136261U;
        for (size_t i = 0; i < n; ++i) h = (h ^ p[i]) * 16777619U;
        snprintf(out, 32, "#%zu:%08x", n, (unsigned)h);
        return;
    }
    for (size_t i = 0; i < n; ++i) {
        out[2 * i] = hex[p[i] >> 4];
        out[2 * i + 1] = hex[p[i] & 15];
    }
    out[2 * n] = '\0';
}

/* Frames per case: case 27 checks what the incremental frames emit after each commit. */
static int frames_in_case(int c) { return c == 27 ? 3 : 1; }

int main(void) {
    static const uint8_t nil_schema[] = {0, 0, 0};
    AmAotVTable vt = {.abi_version = 1, .schema_desc = nil_schema, .schema_desc_len = sizeof(nil_schema),
                      .schema_hash = am_schema_hash(nil_schema, sizeof(nil_schema)),
                      .fn_init = app_init, .fn_update = app_update, .fn_view = app_view, .fn_render_row = app_row};
    size_t slab_size = am_app_required_bytes();
    void *slab = malloc(slab_size);
    char line[1024];
    bool print = getenv("R60_PRINT") != NULL;
    int fails = 0;
    require(slab != NULL, "allocate the slab");
    memset(g_cfg, 'x', sizeof(g_cfg));
    for (g_case = 0; g_case < NCASES; ++g_case) {
        /* Cases 21 and 23 have no row renderer, so a LAZY_LIST spec or shape error must win over NO_ROW_RENDERER, and
         * case 82 none, so a later root's layout error must win over it too. */
        vt.fn_render_row = (g_case == 21 || g_case == 23 || g_case == 82) ? NULL : app_row;
        AmApp *app = am_app_init_with_config_profile(AM_PROFILE_UI_V1, 0, slab, slab_size, &AM_SLAB_MAX);
        require(app != NULL && am_app_register_aot(app, &vt) == AM_OK, "register AOT test app");
        for (g_frame = 0; g_frame < frames_in_case(g_case); ++g_frame) {
            require(am_turn_begin(app, AM_TK_STEP) == AM_OK, "begin turn");
            app->turn.vp.w = 6400;
            app->turn.vp.h = 9600;
            app->turn.vp.scale = 32;
            app->turn.measure_env_gen = (uint32_t)g_frame + 1U;
            AmPatchEnvelope patch;
            AmMeasureEnvelope mq;
            int rc = am_turn_view_and_pipeline(app, AM_NIL, false, &patch, &mq);
            for (int round = 0; rc == AM_STATUS_MEASURE_PENDING; ++round) {
                require(round < 16, "unexpected measurement retry loop");
                rc = measure(app, &patch, &mq);
            }
            bool ok = rc == AM_STATUS_PATCH_PENDING;
            int n = snprintf(line, 32, "%d ", ok ? AM_OK : rc);
            if (ok) {
                patch_text(line + n, patch.patch_bytes, patch.patch_len);
                require(am_app_commit(app, patch.pending_token) == AM_OK, "commit turn");
            }
            if (print) printf("    /* %2d */ \"%s\",\n", g_case, line);
            const char *want = expected[g_case][g_frame];
            if (!print && (want == NULL || strcmp(want, line) != 0)) {
                fprintf(stderr, "[FAIL] R60 case %d frame %d\n  want %s\n  got  %s\n", g_case, g_frame,
                        want == NULL ? "(none)" : want, line);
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
