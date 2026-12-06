/* tests/mobile/test_r79_vnode_admission.c -- BugSwarm R79 (Opus-Rev2) C core side of the VNode admission parity
 * regressions in tests/mobile/test_r79_vnode_admission.aln.
 *
 * am_vm.c am_rt_mk_vnode is the normative VNode admission (the am_vm and aot_c11 legs share it). The pure
 * exp.mobile mirror (native_alien leg) skipped seven of its rules, so the same view diverged:
 *   R79-1 duplicate prop ids or duplicate nonzero-handler event kinds on one node are AM_ERR_INVALID;
 *   R79-2 a handler-0 bind is dropped before that check (it never emits OP_BIND_EVENT), and more than 16 binds
 *         or 64 props are AM_ERR_INVALID even when they would be dropped;
 *   R79-3 an app-set core-managed prop (SCROLL_CONTENT_H, TEXT_REV) is AM_ERR_INVALID on every kind, so an
 *         app value can never be silently overwritten by the extent layout injects on a SCROLL_VIEW;
 *   R79-4 FIELD_ID and the RGBA props carry raw u32 bits: -5 and 4294967291 are one value (one field identity,
 *         no SET_PROP_I32 when only the spelling changes) and two live fields spelling it both ways collide;
 *   R79-5 a non-container kind (TEXT, BUTTON, TEXT_FIELD, IMAGE, LAZY_LIST, TOGGLE, SPACER, NATIVE) with
 *         children is AM_ERR_INVALID instead of mounting with its children silently dropped;
 *   R79-6 a jump spec needs a non-negative target and a u32 jump seq (SCROLL_VIEW and LAZY_LIST alike), and a
 *         kind other than SCROLL_VIEW / LAZY_LIST takes no spec at all.
 * R80-H1 (cases 35..58): the view builds every VNode, children before their parent and each node's strings
 * (am_rt_mk_str, AM_ERR_UTF8) right before its am_rt_mk_vnode, before am_layout_run sees the tree, and a lazy
 * row the same way when lay_lists renders it. So the first construction error in that order wins over every
 * layout error, however deep: a non-UTF-8 string beats a later sibling's or its own node's INVALID shape, spec,
 * kind or row placement and any later OVERFLOW (cases 35..43, 47, 48, 54), while an earlier child's INVALID
 * (shape or profile rule) beats its parent's non-UTF-8 string (44..46, 49..53). Rows likewise: lay_lists builds
 * and fills every row before lay_rows lays any out, so a later row's construction error beats an earlier row's
 * OVERFLOW (57), while an earlier row's lay_fill error comes first (58). The UI_V1 cases (37, 38, 42, 55) run
 * under AM_PROFILE_UI_V1.
 * Each case replays the same frames through the production pipeline (am_turn_view_and_pipeline, LEGACY_V1
 * unless noted, 400 x 200 pt at 2x) and pins status plus exact AMBP hex; the Alien test pins the same strings
 * for the pure engine, so the two engines are byte-identical on every case. Build and run from the repository
 * root:
 *   d=$(mktemp -d) && clang -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined \
 *     -fno-sanitize-recover=all -O1 -Iext/mobile/core tests/mobile/test_r79_vnode_admission.c \
 *     ext/mobile/core/am_*.c -o "$d/r79" && "$d/r79"
 */
#include "am_runtime.h"
#include "am_aot_rt.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { W, H, MIN_W, MAX_W, MIN_H, MAX_H, TOP, RIGHT, BOTTOM, LEFT, GAP,
       GROW, SHRINK, BASIS, ALIGN, JUSTIFY, SELF };

typedef struct { int32_t id; int64_t value; } Scalar;
typedef struct { int32_t id; const char *text; uint32_t len; } StrProp;
typedef struct { int32_t ev; int64_t handler; } Bind;

/* Fails the whole test with a labelled message. */
static void require(bool ok, const char *what) {
    if (!ok) {
        fprintf(stderr, "[FAIL] R79 VNode admission harness: %s\n", what);
        exit(EXIT_FAILURE);
    }
}

static int g_case, g_frame;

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

/* The vn_default_style vector with an explicit size (w, h in q4; -1 is auto) and left padding. */
static AmVal style(AmExecCtx *ctx, int32_t w, int32_t h, int32_t pad_left, int *err) {
    int32_t f[AM_VN_STYLE_FIELDS] = {[W] = w, [H] = h, [MAX_W] = AM_Q4_COORD_MAX, [MAX_H] = AM_Q4_COORD_MAX,
                                     [LEFT] = pad_left, [SHRINK] = 1, [BASIS] = -1, [ALIGN] = AM_ALIGN_STRETCH,
                                     [SELF] = 255};
    AmVal v[AM_VN_STYLE_FIELDS];
    for (uint32_t i = 0; i < AM_VN_STYLE_FIELDS; ++i) v[i] = num(f[i]);
    return mk_vec(ctx, v, AM_VN_STYLE_FIELDS, err);
}

/* Builds one VNode through am_rt_mk_vnode (props: scalars then strings; extra: LAZY_LIST/SCROLL_VIEW spec);
 * kids are already built, so a child's constructor error is recorded before this node's strings are made. */
static AmVal node_pad(AmExecCtx *ctx, int *err, int kind, int64_t key, int32_t w, int32_t h, int32_t pad_left,
                      const Scalar *ps, uint32_t np, const StrProp *ss, uint32_t ns,
                      const Bind *bs, uint32_t nb, const AmVal *kids, uint32_t nk, AmVal extra) {
    AmVal pv[80], bv[24];
    require(np + ns <= 80 && nb <= 24, "case table bound");
    for (uint32_t i = 0; i < np; ++i) pv[i] = mk_pair(ctx, num(ps[i].id), num(ps[i].value), err);
    for (uint32_t i = 0; i < ns; ++i) {
        int e = AM_OK;
        AmVal s = am_rt_mk_str(ctx, (const uint8_t *)ss[i].text, ss[i].len, &e);
        if (*err == AM_OK) *err = e;
        pv[np + i] = mk_pair(ctx, num(ss[i].id), s, err);
    }
    for (uint32_t i = 0; i < nb; ++i) bv[i] = mk_pair(ctx, num(bs[i].ev), num(bs[i].handler), err);
    AmVal args[AM_VN_ARGC_MAX];
    args[AM_VN_ARG_KIND] = num(kind);
    args[AM_VN_ARG_KEY] = num(key);
    args[AM_VN_ARG_PROPS] = mk_vec(ctx, pv, np + ns, err);
    args[AM_VN_ARG_BINDS] = mk_vec(ctx, bv, nb, err);
    args[AM_VN_ARG_CHILDREN] = mk_vec(ctx, kids, nk, err);
    args[AM_VN_ARG_STYLE] = style(ctx, w, h, pad_left, err);
    args[AM_VN_ARG_EXTRA] = extra;
    if (*err != AM_OK) return AM_NIL;
    return am_rt_mk_vnode(ctx, args, AM_VN_ARGC_MAX, err);
}

/* node_pad without padding. */
static AmVal node(AmExecCtx *ctx, int *err, int kind, int64_t key, int32_t w, int32_t h,
                  const Scalar *ps, uint32_t np, const StrProp *ss, uint32_t ns,
                  const Bind *bs, uint32_t nb, const AmVal *kids, uint32_t nk, AmVal extra) {
    return node_pad(ctx, err, kind, key, w, h, 0, ps, np, ss, ns, bs, nb, kids, nk, extra);
}

#define N(a) ((uint32_t)(sizeof(a) / sizeof((a)[0])))
#define S(id, lit) {(id), (lit), (uint32_t)(sizeof(lit) - 1U)}

/* A fixed 160 x 40 pt BUTTON labelled "b" with the given binds. */
static AmVal button(AmExecCtx *ctx, int *err, const Bind *bs, uint32_t nb) {
    const StrProp label[] = {S(AM_PROP_TEXT, "b")};
    return node(ctx, err, AM_VIEW_BUTTON, 1, 2560, 640, NULL, 0, label, 1, bs, nb, NULL, 0, AM_NIL);
}

/* A fixed 320 x 160 pt BOX with the given scalar props. */
static AmVal box(AmExecCtx *ctx, int *err, int64_t key, const Scalar *ps, uint32_t np) {
    return node(ctx, err, AM_VIEW_BOX, key, 5120, 2560, ps, np, NULL, 0, NULL, 0, NULL, 0, AM_NIL);
}

/* A fixed 160 x 40 pt TEXT_FIELD with text "x" and the given raw FIELD_ID. */
static AmVal field(AmExecCtx *ctx, int *err, int64_t key, int64_t fid) {
    const Scalar ps[] = {{AM_PROP_FIELD_ID, fid}};
    const StrProp ss[] = {S(AM_PROP_TEXT, "x")};
    return node(ctx, err, AM_VIEW_TEXT_FIELD, key, 2560, 640, ps, 1, ss, 1, NULL, 0, NULL, 0, AM_NIL);
}

/* A fixed 320 x 160 pt SCROLL_VIEW (no jump) with the given scalar and string props and no children. */
static AmVal scroll(AmExecCtx *ctx, int *err, const Scalar *ps, uint32_t np, const StrProp *ss, uint32_t ns) {
    AmVal ex[] = {num(0), num(0)};
    AmVal extra = mk_vec(ctx, ex, 2, err);
    return node(ctx, err, AM_VIEW_SCROLL_VIEW, 1, 5120, 2560, ps, np, ss, ns, NULL, 0, NULL, 0, extra);
}

/* A fixed 320 x 160 pt SCROLL_VIEW (no props or children) whose extra is the jump spec (target_y_q4, jump_seq). */
static AmVal scroll_jump(AmExecCtx *ctx, int *err, int64_t target, int64_t seq) {
    AmVal ex[] = {num(target), num(seq)};
    AmVal extra = mk_vec(ctx, ex, 2, err);
    return node(ctx, err, AM_VIEW_SCROLL_VIEW, 1, 5120, 2560, NULL, 0, NULL, 0, NULL, 0, NULL, 0, extra);
}

/* A fixed 320 x 160 pt LAZY_LIST of kind kind (list 7, 0 rows, 40 pt items) with the given jump target and seq. */
static AmVal lazy_jump(AmExecCtx *ctx, int *err, int kind, int64_t target, int64_t seq) {
    AmVal ex[] = {num(7), num(0), num(640), num(0), num(0), num(target), num(seq)};
    AmVal extra = mk_vec(ctx, ex, 7, err);
    return node(ctx, err, kind, 1, 5120, 2560, NULL, 0, NULL, 0, NULL, 0, NULL, 0, extra);
}

/* A fixed 160 x 40 pt TEXT holding the given (possibly non-UTF-8) text and children. */
static AmVal text_kids(AmExecCtx *ctx, int *err, const char *t, uint32_t tl, const AmVal *kids, uint32_t nk) {
    const StrProp ss[] = {{AM_PROP_TEXT, t, tl}};
    return node(ctx, err, AM_VIEW_TEXT, 1, 2560, 640, NULL, 0, ss, 1, NULL, 0, kids, nk, AM_NIL);
}

/* A valid subtree whose layout overflows: an auto-width BOX padded 1 q4 unit left of a full-range BOX
 * (am_layout_run fails it with AM_ERR_OVERFLOW once construction succeeds); scalars ps go on the outer BOX. */
static AmVal overflow_box(AmExecCtx *ctx, int *err, const Scalar *ps, uint32_t np) {
    AmVal wide = node(ctx, err, AM_VIEW_BOX, 2, AM_Q4_COORD_MAX, 640, NULL, 0, NULL, 0, NULL, 0, NULL, 0, AM_NIL);
    return node_pad(ctx, err, AM_VIEW_BOX, 1, -1, 640, 16, ps, np, NULL, 0, NULL, 0, &wide, 1, AM_NIL);
}

/* A fixed 320 x 160 pt VSTACK with the given scalar and string props and children. */
static AmVal vstack_p(AmExecCtx *ctx, int *err, const Scalar *ps, uint32_t np, const StrProp *ss, uint32_t ns,
                      const AmVal *kids, uint32_t nk) {
    return node(ctx, err, AM_VIEW_VSTACK, 1, 5120, 2560, ps, np, ss, ns, NULL, 0, kids, nk, AM_NIL);
}

/* A fixed 320 x 160 pt LAZY_LIST (list 7) of rows 40 pt rows, all visible, so lay_lists renders each through
 * app_row. */
static AmVal rows_list(AmExecCtx *ctx, int *err, int64_t rows) {
    AmVal ex[] = {num(7), num(rows), num(640), num(0), num(0), num(0), num(0)};
    AmVal extra = mk_vec(ctx, ex, 7, err);
    return node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, NULL, 0, NULL, 0, NULL, 0, NULL, 0, extra);
}

static const Scalar k_dup_bg[] = {{AM_PROP_BG_RGBA, 1}, {AM_PROP_BG_RGBA, 2}};
static const Scalar k_wide_z[] = {{AM_PROP_Z_INDEX, INT64_C(2147483648)}}; /* outside i32: INVALID */
static const StrProp k_bad_label[] = {S(AM_PROP_A11Y_LABEL, "\xff")};

/* A VSTACK whose non-UTF-8 label waits for its one child, a BOX with a repeated BG_RGBA (INVALID first). */
static AmVal label_over_dup(AmExecCtx *ctx, int *err) {
    AmVal kid = box(ctx, err, 1, k_dup_bg, 2);
    return vstack_p(ctx, err, NULL, 0, k_bad_label, 1, &kid, 1);
}

/* A VSTACK of a BOX with an out-of-range Z_INDEX (INVALID) and then a non-UTF-8 TEXT. */
static AmVal wide_z_then_bad_text(AmExecCtx *ctx, int *err) {
    AmVal kids[2];
    kids[0] = box(ctx, err, 1, k_wide_z, 1);
    kids[1] = text_kids(ctx, err, "\xff", 1, NULL, 0);
    return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2);
}

/* Row idx app_row renders for list 7 in the R80 row cases (an empty BOX otherwise). In cases 57 and 58 row 0 is
 * valid but fails layout (OVERFLOW) or lay_fill (a LAZY_LIST in a row) and row 1 is a non-UTF-8 TEXT: lay_lists
 * builds and fills row 0, then builds row 1, before lay_rows lays any row out. */
static AmVal case_row(AmExecCtx *ctx, int *err, int64_t idx) {
    if ((g_case == 57 || g_case == 58) && idx == 1) return text_kids(ctx, err, "\xff", 1, NULL, 0);
    switch (g_case) {
        case 41: { AmVal ex[] = {num(8), num(0), num(640), num(0), num(0), num(0), num(0)};
                   AmVal extra = mk_vec(ctx, ex, 7, err);
                   return node(ctx, err, AM_VIEW_LAZY_LIST, 0, -1, -1, NULL, 0, k_bad_label, 1, NULL, 0, NULL, 0,
                               extra); }
        case 42: { const StrProp ss[] = {S(AM_PROP_A11Y_LABEL, "\xff"), S(AM_PROP_NATIVE_KIND, "map")};
                   return node(ctx, err, AM_VIEW_NATIVE, 0, -1, -1, NULL, 0, ss, N(ss), NULL, 0, NULL, 0, AM_NIL); }
        case 52: return label_over_dup(ctx, err);
        case 53: return wide_z_then_bad_text(ctx, err);
        case 57: return overflow_box(ctx, err, NULL, 0);
        case 58: { AmVal ex[] = {num(8), num(0), num(640), num(0), num(0), num(0), num(0)};
                   AmVal extra = mk_vec(ctx, ex, 7, err);
                   return node(ctx, err, AM_VIEW_LAZY_LIST, 0, -1, -1, NULL, 0, NULL, 0, NULL, 0, NULL, 0, extra); }
        default: return node(ctx, err, AM_VIEW_BOX, 0, -1, -1, NULL, 0, NULL, 0, NULL, 0, NULL, 0, AM_NIL);
    }
}

/* Builds one main root from the R80 cases 35..58 (the same table as test_r79_vnode_admission.aln); case 56
 * pins that overflow_box alone really fails layout, so cases 40 and 48..51 order construction before layout. */
static AmVal case_root_r80(AmExecCtx *ctx, int *err) {
    switch (g_case) {
        case 35: { AmVal ex[] = {num(0), num(0), num(640), num(0), num(0), num(0), num(0)};
                   AmVal extra = mk_vec(ctx, ex, 7, err);
                   return node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, NULL, 0, k_bad_label, 1, NULL, 0, NULL, 0,
                               extra); }
        case 36: return node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, NULL, 0, k_bad_label, 1, NULL, 0, NULL, 0,
                             AM_NIL);
        case 37: return node(ctx, err, AM_VIEW_NATIVE, 1, 5120, 2560, NULL, 0, k_bad_label, 1, NULL, 0, NULL, 0,
                             AM_NIL);
        case 38: { AmVal kid = box(ctx, err, 2, NULL, 0);
                   const StrProp ss[] = {S(AM_PROP_NATIVE_KIND, "\xff")};
                   return node(ctx, err, AM_VIEW_NATIVE, 1, 5120, 2560, NULL, 0, ss, 1, NULL, 0, &kid, 1, AM_NIL); }
        case 39: { AmVal kids[2];
                   kids[0] = text_kids(ctx, err, "\xff", 1, NULL, 0);
                   kids[1] = box(ctx, err, 1, k_dup_bg, 2);
                   return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2); }
        case 40: { AmVal kid = overflow_box(ctx, err, NULL, 0);
                   return text_kids(ctx, err, "\xff", 1, &kid, 1); }
        case 41: case 42: case 52: case 53: return rows_list(ctx, err, 1);
        case 43: { const StrProp ss[] = {S(AM_PROP_TEXT, "\xff")};
                   return node(ctx, err, AM_VIEW_TEXT, 1, -1, -1, NULL, 0, ss, 1, NULL, 0, NULL, 0, AM_NIL); }
        case 44: return label_over_dup(ctx, err);
        case 45: return wide_z_then_bad_text(ctx, err);
        case 46: { AmVal kid = box(ctx, err, 1, k_wide_z, 1);
                   return vstack_p(ctx, err, NULL, 0, k_bad_label, 1, &kid, 1); }
        case 47: { AmVal kid = text_kids(ctx, err, "\xff", 1, NULL, 0);
                   return vstack_p(ctx, err, k_wide_z, 1, NULL, 0, &kid, 1); }
        case 48: { AmVal kids[2];
                   kids[0] = overflow_box(ctx, err, NULL, 0);
                   kids[1] = text_kids(ctx, err, "\xff", 1, NULL, 0);
                   return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2); }
        case 49: { AmVal kids[2];
                   kids[0] = overflow_box(ctx, err, NULL, 0);
                   kids[1] = box(ctx, err, 1, k_dup_bg, 2);
                   return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2); }
        case 50: { AmVal kids[2];
                   kids[0] = overflow_box(ctx, err, NULL, 0);
                   kids[1] = box(ctx, err, 1, k_wide_z, 1);
                   return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2); }
        case 51: return overflow_box(ctx, err, k_wide_z, 1);
        case 54: { AmVal cur = text_kids(ctx, err, "\xff", 1, NULL, 0);
                   for (int i = 0; i < 300; ++i) {
                       cur = node(ctx, err, AM_VIEW_BOX, 1, -1, -1, NULL, 0, NULL, 0, NULL, 0, &cur, 1, AM_NIL);
                   }
                   return cur; }
        case 55: { const StrProp ss[] = {S(AM_PROP_NATIVE_KIND, "map")};
                   return node(ctx, err, AM_VIEW_NATIVE, 1, 5120, 2560, NULL, 0, ss, 1, NULL, 0, NULL, 0, AM_NIL); }
        case 56: return overflow_box(ctx, err, NULL, 0);
        case 57: case 58: return rows_list(ctx, err, 2);
        default: require(false, "unknown case"); return AM_NIL;
    }
}

/* Builds one main root from cases 0..34 (see test_r79_vnode_admission.aln for the same table). */
static AmVal case_root(AmExecCtx *ctx, int *err) {
    const Bind tap5[] = {{AM_EV_TAP, 5}}, tap0[] = {{AM_EV_TAP, 0}}, tap56[] = {{AM_EV_TAP, 5}, {AM_EV_TAP, 6}};
    const Bind tap05[] = {{AM_EV_TAP, 0}, {AM_EV_TAP, 5}}, tap00[] = {{AM_EV_TAP, 0}, {AM_EV_TAP, 0}};
    switch (g_case) {
        case 0: { const Scalar ps[] = {{AM_PROP_BG_RGBA, 5}, {AM_PROP_Z_INDEX, 2}};
                  return box(ctx, err, 1, ps, N(ps)); }
        case 1: { const Scalar ps[] = {{AM_PROP_BG_RGBA, 5}, {AM_PROP_BG_RGBA, 6}};
                  return box(ctx, err, 1, ps, N(ps)); }
        case 2: { const StrProp ss[] = {S(AM_PROP_TEXT, "a"), S(AM_PROP_TEXT, "b")};
                  return node(ctx, err, AM_VIEW_TEXT, 1, 2560, 640, NULL, 0, ss, N(ss), NULL, 0, NULL, 0, AM_NIL); }
        case 3: return button(ctx, err, tap56, N(tap56));
        case 4: return button(ctx, err, tap05, N(tap05));
        case 5: return button(ctx, err, tap0, N(tap0));
        case 6: return button(ctx, err, tap00, N(tap00));
        case 7: return g_frame == 0 ? button(ctx, err, tap5, 1) : g_frame == 1 ? button(ctx, err, tap0, 1)
                                                                               : button(ctx, err, NULL, 0);
        case 8: { Bind bs[17];
                  for (uint32_t i = 0; i < N(bs); ++i) bs[i] = (Bind){AM_EV_TAP, 0};
                  return button(ctx, err, bs, N(bs)); }
        case 9: { Scalar ps[65];
                  for (uint32_t i = 0; i < N(ps); ++i) ps[i] = (Scalar){(int32_t)(1000 + i), 0};
                  return box(ctx, err, 1, ps, N(ps)); }
        case 10: { const Scalar ps[] = {{AM_PROP_SCROLL_CONTENT_H, 999}}; return scroll(ctx, err, ps, 1, NULL, 0); }
        case 11: { const Scalar ps[] = {{AM_PROP_SCROLL_CONTENT_H, 0}}; return scroll(ctx, err, ps, 1, NULL, 0); }
        case 12: { const Scalar ps[] = {{AM_PROP_SCROLL_CONTENT_H, 5}};
                   const StrProp ss[] = {S(AM_PROP_A11Y_LABEL, "\xff")};
                   return scroll(ctx, err, ps, 1, ss, 1); }
        case 13: { const Scalar ps[] = {{AM_PROP_TEXT_REV, 3}}; return box(ctx, err, 1, ps, 1); }
        case 14: return field(ctx, err, 1, -5);
        case 15: return field(ctx, err, 1, g_frame == 0 ? -5 : INT64_C(4294967291));
        case 16: { AmVal kids[2];
                   kids[0] = field(ctx, err, 1, -5);
                   kids[1] = field(ctx, err, 2, INT64_C(4294967291));
                   return node(ctx, err, AM_VIEW_VSTACK, 1, 5120, 2560, NULL, 0, NULL, 0, NULL, 0, kids, 2, AM_NIL); }
        case 17: return field(ctx, err, 1, INT64_C(-2147483649));
        case 18: { const Scalar ps[] = {{AM_PROP_BG_RGBA, g_frame == 0 ? -1 : INT64_C(4294967295)},
                                        {AM_PROP_BORDER_RGBA, g_frame == 0 ? INT64_C(4278190335) : -16776961}};
                   return box(ctx, err, 1, ps, N(ps)); }
        case 19: { AmVal kid = box(ctx, err, 2, NULL, 0);
                   const StrProp ss[] = {S(AM_PROP_TEXT, "t")};
                   return node(ctx, err, AM_VIEW_TEXT, 1, 2560, 640, NULL, 0, ss, 1, NULL, 0, &kid, 1, AM_NIL); }
        case 20: { AmVal kid = box(ctx, err, 2, NULL, 0);
                   AmVal ex[] = {num(7), num(0), num(640), num(0), num(0), num(0), num(0)};
                   AmVal extra = mk_vec(ctx, ex, 7, err);
                   return node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, NULL, 0, NULL, 0, NULL, 0, &kid, 1, extra); }
        case 21: { AmVal kids[2];
                   const Scalar ps[] = {{AM_PROP_BG_RGBA, 1}, {AM_PROP_BG_RGBA, 2}};
                   kids[0] = box(ctx, err, 1, ps, N(ps));
                   kids[1] = box(ctx, err, 1, NULL, 0);
                   return node(ctx, err, AM_VIEW_VSTACK, 1, 5120, 2560, NULL, 0, NULL, 0, NULL, 0, kids, 2, AM_NIL); }
        case 22: { Bind bs[16];
                   for (uint32_t i = 0; i < N(bs); ++i) bs[i] = (Bind){AM_EV_TAP, 0};
                   return button(ctx, err, bs, N(bs)); }
        case 23: return field(ctx, err, 1, INT64_C(-2147483648));
        case 24: return field(ctx, err, 1, INT64_C(4294967296));
        case 25: { AmVal kid = box(ctx, err, 2, NULL, 0);
                   return node(ctx, err, AM_VIEW_SPACER, 1, -1, -1, NULL, 0, NULL, 0, NULL, 0, &kid, 1, AM_NIL); }
        case 26: return scroll_jump(ctx, err, -16, 0);
        case 27: return scroll_jump(ctx, err, 0, INT64_C(4294967296));
        case 28: return scroll_jump(ctx, err, 32, INT64_C(4294967295));
        case 29: return lazy_jump(ctx, err, AM_VIEW_LAZY_LIST, -1, 0);
        case 30: return lazy_jump(ctx, err, AM_VIEW_LAZY_LIST, 0, INT64_C(4294967296));
        case 31: return lazy_jump(ctx, err, AM_VIEW_LAZY_LIST, 32, INT64_C(4294967295));
        case 32: return lazy_jump(ctx, err, AM_VIEW_BOX, 0, 0);
        case 33: { AmVal ex[] = {num(0), num(0)};
                   AmVal extra = mk_vec(ctx, ex, 2, err);
                   return node(ctx, err, AM_VIEW_BOX, 1, 5120, 2560, NULL, 0, NULL, 0, NULL, 0, NULL, 0, extra); }
        case 34: { const StrProp ss[] = {S(AM_PROP_TEXT, "a"), S(AM_PROP_TEXT, "\xff")};
                   return node(ctx, err, AM_VIEW_TEXT, 1, 2560, 640, NULL, 0, ss, N(ss), NULL, 0, NULL, 0, AM_NIL); }
        default: return case_root_r80(ctx, err);
    }
}

/* Frames per case: the multi-frame cases check what an incremental frame emits after a commit. */
static int frames_in_case(int id) { return id == 7 ? 3 : (id == 15 || id == 18) ? 2 : 1; }

/* The profile a case runs under: the R80 AM_VIEW_NATIVE cases need AM_PROFILE_UI_V1. */
static uint32_t case_profile(int id) {
    return (id == 37 || id == 38 || id == 42 || id == 55) ? (uint32_t)AM_PROFILE_UI_V1
                                                          : (uint32_t)AM_PROFILE_LEGACY_V1;
}

/* Expected "<status> <AMBP hex>" per frame, generated by this C engine (the same strings pin the pure engine). */
enum { NCASES = 59 };
static const char *const expected[NCASES][3] = {
    /*  0 */ {"0 414d42500100010001000000010000000600000001010000000002010000000300080100000001000500000008010000000900020000000c01000000000000000000000000190000800c0000"},
    /*  1 */ {"-1 "},
    /*  2 */ {"-1 "},
    /*  3 */ {"-1 "},
    /*  4 */ {"0 414d42500100010001000000010000000600000001010000000502010000000300090100000064000100620b0100000002050000000c01000000000000000000000000190000800c0000"},
    /*  5 */ {"0 414d42500100010001000000010000000500000001010000000502010000000300090100000064000100620c01000000000000000000000000190000800c0000"},
    /*  6 */ {"0 414d42500100010001000000010000000500000001010000000502010000000300090100000064000100620c01000000000000000000000000190000800c0000"},
    /*  7 */ {"0 414d42500100010001000000010000000600000001010000000502010000000300090100000064000100620b0100000002050000000c01000000000000000000000000190000800c0000",
              "0 414d4250010000000100000002000000010000000b010000000200000000",
              "0 414d425001000000010000000300000000000000"},
    /*  8 */ {"-1 "},
    /*  9 */ {"-1 "},
    /* 10 */ {"-1 "},
    /* 11 */ {"-1 "},
    /* 12 */ {"-24 "},
    /* 13 */ {"-1 "},
    /* 14 */ {"0 414d4250010001000100000001000000070000000101000000060201000000030008010000000d000100000008010000001000fbffffff090100000064000100780c01000000000000000000000000190000800c0000"},
    /* 15 */ {"0 414d4250010001000100000001000000070000000101000000060201000000030008010000000d000100000008010000001000fbffffff090100000064000100780c01000000000000000000000000190000800c0000",
              "0 414d425001000000010000000200000000000000"},
    /* 16 */ {"-13 "},
    /* 17 */ {"-1 "},
    /* 18 */ {"0 414d4250010001000100000001000000060000000101000000000201000000030008010000000100ffffffff08010000000700ff0000ff0c01000000000000000000000000190000800c0000",
              "0 414d425001000000010000000200000000000000"},
    /* 19 */ {"-1 "},
    /* 20 */ {"-1 "},
    /* 21 */ {"-1 "},
    /* 22 */ {"0 414d42500100010001000000010000000500000001010000000502010000000300090100000064000100620c01000000000000000000000000190000800c0000"},
    /* 23 */ {"0 414d4250010001000100000001000000070000000101000000060201000000030008010000000d00010000000801000000100000000080090100000064000100780c01000000000000000000000000190000800c0000"},
    /* 24 */ {"-1 "},
    /* 25 */ {"-1 "},
    /* 26 */ {"-1 "},
    /* 27 */ {"-1 "},
    /* 28 */ {"0 414d4250010001000100000001000000060000000101000000080201000000030008010000001100000000000c01000000000000000000000000190000800c00000f010000000000000000000000ffffffff"},
    /* 29 */ {"-1 "},
    /* 30 */ {"-1 "},
    /* 31 */ {"0 414d425001000100010000000100000005000000010100000009020100000003000c01000000000000000000000000190000800c00000d01000000070000000000000000000000000000008002000000000000000000000000000000000000000000000000000000000000ffffffff"},
    /* 32 */ {"-1 "},
    /* 33 */ {"-1 "},
    /* 34 */ {"-24 "},
    /* 35 */ {"-24 "},
    /* 36 */ {"-24 "},
    /* 37 */ {"-24 "},
    /* 38 */ {"-24 "},
    /* 39 */ {"-24 "},
    /* 40 */ {"-24 "},
    /* 41 */ {"-24 "},
    /* 42 */ {"-24 "},
    /* 43 */ {"-24 "},
    /* 44 */ {"-1 "},
    /* 45 */ {"-1 "},
    /* 46 */ {"-1 "},
    /* 47 */ {"-24 "},
    /* 48 */ {"-24 "},
    /* 49 */ {"-1 "},
    /* 50 */ {"-1 "},
    /* 51 */ {"-1 "},
    /* 52 */ {"-1 "},
    /* 53 */ {"-1 "},
    /* 54 */ {"-24 "},
    /* 55 */ {"0 414d42500100010001000000010000000500000001010000000c0201000000030009010000006c0003006d61700c01000000000000000000000000190000800c0000"},
    /* 56 */ {"-2 "},
    /* 57 */ {"-24 "},
    /* 58 */ {"-1 "},
};

static int app_init(AmExecCtx *ctx, AmVal *out) { (void)ctx; *out = AM_NIL; return AM_OK; }

static int app_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out) {
    (void)ctx; (void)st; (void)ev; (void)out;
    return AM_ERR_INVALID; /* Kernel-only harness never admits app events. */
}

/* Returns the view vec [main_root], propagating the first VNode constructor error as the view status. */
static int app_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    (void)st;
    int err = AM_OK;
    AmVal root = case_root(ctx, &err);
    if (err != AM_OK) return err;
    *out = mk_vec(ctx, &root, 1, &err);
    return err;
}

/* Renders case_row (case 20 never materializes one: it fails admission first). */
static int app_row(AmExecCtx *ctx, AmVal st, int64_t list, int64_t idx, AmVal *out) {
    (void)st; (void)list;
    int err = AM_OK;
    *out = case_row(ctx, &err, idx);
    return err;
}

/* Answers an AMMQ batch like the Alien test's measure-text: a cell of font/2 per Unicode scalar, lines of
 * font * 5/4, wrapped at the requested width hint. */
static int measure(AmApp *app, AmPatchEnvelope *patch, AmMeasureEnvelope *mq) {
    uint8_t mr[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    const uint8_t *q = mq->ammq_bytes;
    require(mq->ammq_len >= AM_AMMQ_HDR_SIZE, "AMMQ header size");
    uint32_t n = am_rd_u32(q + 20);
    require(n > 0 && n <= AM_MAX_MEASURE_BATCH, "AMMQ count");
    require(am_ammr_write_header(mr, sizeof(mr), mq->round, mq->pending_token,
                                 mq->measure_env_gen, n) == AM_AMMR_HDR_SIZE, "AMMR header");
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

/* Lowercase hex of n bytes into out (2n + 1 bytes). */
static void to_hex(char *out, const uint8_t *p, size_t n) {
    static const char hex[] = "0123456789abcdef";
    for (size_t i = 0; i < n; ++i) {
        out[2 * i] = hex[p[i] >> 4];
        out[2 * i + 1] = hex[p[i] & 15];
    }
    out[2 * n] = '\0';
}

int main(void) {
    static const uint8_t nil_schema[] = {0, 0, 0};
    const AmAotVTable vt = {.abi_version = 1, .schema_desc = nil_schema, .schema_desc_len = sizeof(nil_schema),
                            .schema_hash = am_schema_hash(nil_schema, sizeof(nil_schema)),
                            .fn_init = app_init, .fn_update = app_update, .fn_view = app_view,
                            .fn_render_row = app_row};
    size_t slab_size = am_app_required_bytes();
    void *slab = malloc(slab_size);
    char *line = malloc(2U * AM_PATCH_BUF_BYTES + 32U);
    require(slab != NULL && line != NULL, "allocate harness buffers");
    bool print = getenv("R79_PRINT") != NULL;
    int ncases = NCASES, fails = 0;
    for (g_case = 0; g_case < ncases; ++g_case) {
        AmApp *app = am_app_init_with_config_profile(case_profile(g_case), 0, slab, slab_size, &AM_SLAB_MAX);
        require(app != NULL && am_app_register_aot(app, &vt) == AM_OK, "register AOT test app");
        for (g_frame = 0; g_frame < frames_in_case(g_case); ++g_frame) {
            require(am_turn_begin(app, AM_TK_STEP) == AM_OK, "begin turn");
            app->turn.vp.w = 6400;
            app->turn.vp.h = 3200;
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
            if (ok) to_hex(line + n, patch.patch_bytes, patch.patch_len);
            if (ok) require(am_app_commit(app, patch.pending_token) == AM_OK, "commit turn");
            if (print) printf("    \"%s\",\n", line);
            const char *want = expected[g_case][g_frame];
            if (!print && (want == NULL || strcmp(want, line) != 0)) {
                fprintf(stderr, "[FAIL] R79 case %d frame %d\n  want %s\n  got  %s\n", g_case, g_frame,
                        want == NULL ? "(none)" : want, line);
                fails += 1;
            }
        }
        am_app_destroy(app);
    }
    free(line);
    free(slab);
    if (print) return EXIT_SUCCESS;
    printf("[%s] R79 C core VNode admission: %d cases, %d mismatches\n", fails == 0 ? "PASS" : "FAIL", ncases, fails);
    return fails == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
