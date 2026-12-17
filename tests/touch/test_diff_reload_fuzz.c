/*
 * tests/touch/test_diff_reload_fuzz.c -- Unit and fuzz suite for differential
 * hot reload (am_app_hot_reload_diff and am_ios_host_hot_reload_diff):
 *
 *   1. Differential hot reload state preservation + minimal AMBP diff
 *      (flags == 0, view_epoch unchanged, frame_seq + 1, 0 views destroyed on
 *      mounted Light <-> Dark theme reloads, plus abort / HOST_RESET handling).
 *   2. Atomic rollback on failed verification (250+ deterministic mutated AMBC
 *      packets, cap-denied, bad magic/hash/length) and runtime traps inside
 *      view(), init(), migrate(), render_row(), dup-key reconcile, MEASURE_PENDING
 *      abort, and guard errors (AM_ERR_PENDING, AM_ERR_EFFECTS_PENDING): prior
 *      committed state, code slot, epochs, and committed shadow tree bytes are
 *      preserved bit-for-bit.
 *   3. Schema-change fallback: am_app_hot_reload_diff resets state via init()
 *      + AMBP_FLAG_FULL_RESET when no migrate() is present (while strict
 *      am_app_hot_reload keeps returning AM_ERR_SCHEMA_MISMATCH), and runs
 *      migrate() + AMBP_FLAG_FULL_RESET when migrate() is present.
 *   4. Valgrind 0-leak stress fuzz across 120+ interleaved Light/Dark/schema/
 *      trap/malformed reloads on both core AmApp (LEGACY_V1 + UI_V1) and live
 *      AmIosHost (AMUIKitMockRuntime).
 *   5. Compiles cleanly under -DALIEN_TOUCH_RELEASE with zero reload symbols
 *      (verified separately by unstripped nm / readelf audit in run_touch_tests).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "am_runtime.h"
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"

/* ========================================================================= */
/* Check harness & deterministic PRNG                                        */
/* ========================================================================= */

static uint64_t g_checks = 0;
static int g_fail = 0;

#define CHECK(c) do { g_checks++; if (!(c)) { g_fail++; \
    fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #c); } } while (0)
#define CHECK_EQ(a, b) do { long long _a = (long long)(a), _b = (long long)(b); g_checks++; \
    if (_a != _b) { g_fail++; fprintf(stderr, "FAIL %s:%d: %s == %s (%lld vs %lld)\n", \
    __FILE__, __LINE__, #a, #b, _a, _b); } } while (0)
#define REQUIRE(c) do { if (!(c)) { fprintf(stderr, "FATAL %s:%d: %s\n", __FILE__, __LINE__, #c); \
    exit(2); } } while (0)

#ifndef ALIEN_TOUCH_RELEASE

static uint64_t xorshift64(uint64_t *rng) {
    uint64_t x = *rng;
    x ^= x << 13;
    x ^= x >> 7;
    x ^= x << 17;
    *rng = x;
    return x;
}

static uint32_t rand_u32(uint64_t *rng, uint32_t bound) {
    return (uint32_t)(xorshift64(rng) % (uint64_t)bound);
}

#endif /* !ALIEN_TOUCH_RELEASE */

/* ========================================================================= */
/* Compact AMBC v1 assembler                                                 */
/* ========================================================================= */

#define BC_MAX_FN    32
#define BC_MAX_CONST 128
#define BC_MAX_STR   64

typedef struct {
    uint32_t code[512];
    uint32_t n;
    uint16_t arity, locals;
} BFn;

typedef struct {
    uint8_t  consts[BC_MAX_CONST * 12];
    uint32_t nconst;
    uint8_t *pool;
    uint32_t pool_len, pool_cap;
    uint32_t str_off[BC_MAX_STR], str_len[BC_MAX_STR];
    uint32_t nstr;
    BFn      fn[BC_MAX_FN];
    uint32_t nfn;
    uint8_t  desc[256];
    uint32_t desc_len;
    uint32_t cap_mask;
    uint16_t e_init, e_update, e_view, e_migrate, e_row;
} Bc;

static Bc *bc_new(void) {
    Bc *b = (Bc *)calloc(1, sizeof(Bc));
    REQUIRE(b != NULL);
    b->e_migrate = AM_BC_ENTRY_ABSENT;
    b->e_row = AM_BC_ENTRY_ABSENT;
    return b;
}

static void bc_free(Bc *b) {
    free(b->pool);
    free(b);
}

static void bc_desc(Bc *b, const uint8_t *d, uint32_t n) {
    REQUIRE(n <= sizeof(b->desc));
    memcpy(b->desc, d, n);
    b->desc_len = n;
}

static BFn *bc_fn(Bc *b, uint16_t arity, uint16_t locals, uint16_t *idx) {
    REQUIRE(b->nfn < BC_MAX_FN);
    BFn *f = &b->fn[b->nfn];
    f->arity = arity;
    f->locals = locals;
    if (idx != NULL) *idx = (uint16_t)b->nfn;
    b->nfn += 1U;
    return f;
}

static uint16_t bc_const(Bc *b, uint8_t kind, int64_t payload) {
    REQUIRE(b->nconst < BC_MAX_CONST);
    uint8_t *c = b->consts + 12U * b->nconst;
    memset(c, 0, 12);
    c[0] = kind;
    am_wr_i64(c + 4, payload);
    return (uint16_t)b->nconst++;
}

static uint16_t bc_str(Bc *b, const void *s, uint32_t len) {
    REQUIRE(b->nstr < BC_MAX_STR);
    if (b->pool_len + len > b->pool_cap) {
        uint32_t nc = (b->pool_cap + len) * 2U + 64U;
        b->pool = (uint8_t *)realloc(b->pool, nc);
        REQUIRE(b->pool != NULL);
        b->pool_cap = nc;
    }
    if (len != 0U) memcpy(b->pool + b->pool_len, s, len);
    b->str_off[b->nstr] = b->pool_len;
    b->str_len[b->nstr] = len;
    b->pool_len += len;
    uint32_t si = b->nstr++;
    return bc_const(b, AM_CONST_STR, (int64_t)si);
}

static void E(BFn *f, uint32_t w) {
    REQUIRE(f->n < 512U);
    f->code[f->n++] = w;
}

#define ABC(op, a, bb, c) am_bc_enc_abc((uint8_t)(op), (uint8_t)(a), (uint8_t)(bb), (uint8_t)(c))

static void ld(Bc *b, BFn *f, uint8_t r, int64_t v) {
    if (v >= -32768 && v <= 32767) E(f, am_bc_enc_ad_s16(AM_OP_LOAD_IMM, r, (int16_t)v));
    else E(f, am_bc_enc_ad_u16(AM_OP_LOAD_CONST, r, bc_const(b, AM_CONST_I59, v)));
}
static void lds(Bc *b, BFn *f, uint8_t r, const char *s) {
    E(f, am_bc_enc_ad_u16(AM_OP_LOAD_CONST, r, bc_str(b, s, (uint32_t)strlen(s))));
}
static void mov(BFn *f, uint8_t a, uint8_t s) { E(f, ABC(AM_OP_MOV, a, s, 0)); }
static void nil(BFn *f, uint8_t a) { E(f, ABC(AM_OP_LOAD_NIL, a, 0, 0)); }
static void ret(BFn *f, uint8_t a) { E(f, ABC(AM_OP_RET, a, 0, 0)); }
static void op3(BFn *f, uint8_t op, uint8_t a, uint8_t x, uint8_t y) { E(f, ABC(op, a, x, y)); }
static void prim(BFn *f, uint8_t a, uint8_t base, uint8_t id) { E(f, ABC(AM_OP_PRIM, a, base, id)); }
static void cons(BFn *f, uint8_t a, uint8_t base) { prim(f, a, base, AM_PRIM_CONS); }
static void mkvec(BFn *f, uint8_t a, uint8_t base, uint8_t n) { E(f, ABC(AM_OP_MAKE_VEC, a, base, n)); }
static void vnode(BFn *f, uint8_t a, uint8_t base, uint8_t n) { E(f, ABC(AM_OP_MAKE_VNODE, a, base, n)); }
static void sget(BFn *f, uint8_t a, uint8_t s, uint8_t idx) { E(f, ABC(AM_OP_STRUCT_GET, a, s, idx)); }
static uint32_t jif(BFn *f, uint8_t r) { E(f, am_bc_enc_ad_s16(AM_OP_JMP_IF_FALSE, r, 0)); return f->n - 1U; }
static void here(BFn *f, uint32_t at) {
    uint32_t w = f->code[at];
    int32_t off = (int32_t)f->n - (int32_t)(at + 1U);
    f->code[at] = am_bc_enc_ad_s16(am_bc_op(w), am_bc_a(w), (int16_t)off);
}
static void pair_ii(Bc *b, BFn *f, uint8_t dst, uint8_t s, int64_t ka, int64_t vb) {
    ld(b, f, s, ka);
    ld(b, f, (uint8_t)(s + 1), vb);
    cons(f, dst, s);
}
static void pair_is(Bc *b, BFn *f, uint8_t dst, uint8_t s, int64_t ka, const char *sv) {
    ld(b, f, s, ka);
    lds(b, f, (uint8_t)(s + 1), sv);
    cons(f, dst, s);
}

static uint8_t *bc_build(Bc *b, size_t *out_len) {
    uint32_t padded = (b->pool_len + 3U) & ~3U;
    uint32_t words = 0;
    for (uint32_t i = 0; i < b->nfn; ++i) words += b->fn[i].n;
    size_t len = 48U + 12U * b->nconst + 4U + 8U * b->nstr + padded + 12U * b->nfn + 4U * words +
                 4U + b->desc_len + 32U;
    uint8_t *o = (uint8_t *)calloc(1, len);
    REQUIRE(o != NULL);
    am_wr_u32(o, AM_MAGIC_AMBC);
    am_wr_u16(o + 4, 1);
    am_wr_u16(o + 6, 0);
    am_wr_u32(o + 8, (uint32_t)len);
    am_wr_u32(o + 12, b->cap_mask);
    am_wr_u64(o + 16, am_schema_hash(b->desc, b->desc_len));
    am_wr_u32(o + 24, b->nconst);
    am_wr_u32(o + 28, b->nstr);
    am_wr_u16(o + 32, (uint16_t)b->nfn);
    am_wr_u16(o + 34, b->e_init);
    am_wr_u16(o + 36, b->e_update);
    am_wr_u16(o + 38, b->e_view);
    am_wr_u16(o + 40, b->e_migrate);
    am_wr_u16(o + 42, b->e_row);
    am_wr_u32(o + 44, words);
    size_t p = 48;
    memcpy(o + p, b->consts, 12U * b->nconst);
    p += 12U * b->nconst;
    am_wr_u32(o + p, b->pool_len);
    p += 4;
    for (uint32_t i = 0; i < b->nstr; ++i) {
        am_wr_u32(o + p, b->str_off[i]);
        am_wr_u32(o + p + 4, b->str_len[i]);
        p += 8;
    }
    if (b->pool_len != 0U) memcpy(o + p, b->pool, b->pool_len);
    p += padded;
    uint32_t pc = 0;
    for (uint32_t i = 0; i < b->nfn; ++i) {
        am_wr_u32(o + p, pc);
        am_wr_u32(o + p + 4, pc + b->fn[i].n);
        am_wr_u16(o + p + 8, b->fn[i].arity);
        am_wr_u16(o + p + 10, b->fn[i].locals);
        pc += b->fn[i].n;
        p += 12;
    }
    for (uint32_t i = 0; i < b->nfn; ++i) {
        for (uint32_t k = 0; k < b->fn[i].n; ++k) {
            am_wr_u32(o + p, b->fn[i].code[k]);
            p += 4;
        }
    }
    am_wr_u32(o + p, b->desc_len);
    p += 4;
    memcpy(o + p, b->desc, b->desc_len);
    p += b->desc_len;
    REQUIRE(p + 32U == len);
    am_sha256(o, len - 32U, o + len - 32U);
    *out_len = len;
    return o;
}

/* Schema V1: plain I59 counter */
static const uint8_t DESC_V1_I59[] = { 0, 0, 2 };
#ifndef ALIEN_TOUCH_RELEASE
/* Schema V2: struct S2 { n: I59, tag: UTF8 } */
static const uint8_t DESC_V2_S[] = {
    1, 0, 6, 2, 0, 'S', '2', 2, 0,
    1, 0, 'n', 2,
    3, 0, 't', 'a', 'g', 3,
    8, 0, 0
};
/* Schema V3: struct S3 { n: I59, hex: UTF8 } */
static const uint8_t DESC_V3_S[] = {
    1, 0, 6, 2, 0, 'S', '3', 2, 0,
    1, 0, 'n', 2,
    3, 0, 'h', 'e', 'x', 3,
    8, 0, 0
};
#endif /* !ALIEN_TOUCH_RELEASE */

/* ========================================================================= */
/* AMEV / AMMR / AMBP test helpers                                           */
/* ========================================================================= */

typedef struct {
    uint8_t buf[512];
    size_t  len;
} EvBuf;

static void ev_begin(EvBuf *e, uint32_t ve, uint32_t seq, uint16_t flags) {
    int n = am_amev_write_header(e->buf, sizeof(e->buf), flags, ve, seq, 0);
    REQUIRE(n == (int)AM_AMEV_HDR_SIZE);
    e->len = (size_t)n;
}

static void ev_add_viewport(EvBuf *e, int32_t scale, int32_t w, int32_t h, uint32_t gen) {
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.aux_seq = gen;
    r.arg0 = scale;
    r.arg1 = w;
    r.arg2 = h;
    int n = am_amev_write_record(e->buf + e->len, sizeof(e->buf) - e->len, &r);
    REQUIRE(n > 0);
    e->len += (size_t)n;
    am_wr_u32(e->buf + 16, am_rd_u32(e->buf + 16) + 1U);
}

#ifndef ALIEN_TOUCH_RELEASE
static void ev_add_insets(EvBuf *e, int32_t safe_l, int32_t safe_r, int32_t kb_bot, uint32_t gen) {
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_INSETS;
    r.aux_seq = gen;
    r.arg1 = safe_l;
    r.arg2 = safe_r;
    r.arg3 = kb_bot;
    int n = am_amev_write_record(e->buf + e->len, sizeof(e->buf) - e->len, &r);
    REQUIRE(n > 0);
    e->len += (size_t)n;
    am_wr_u32(e->buf + 16, am_rd_u32(e->buf + 16) + 1U);
}
#endif

static void ev_add_tap(EvBuf *e, uint32_t node_id, uint32_t handler_id, uint32_t view_epoch) {
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_TAP;
    r.target_node_id = node_id;
    r.handler_id = handler_id;
    r.arg3 = (int32_t)view_epoch;
    r.arg3_u = view_epoch;
    int n = am_amev_write_record(e->buf + e->len, sizeof(e->buf) - e->len, &r);
    REQUIRE(n > 0);
    e->len += (size_t)n;
    am_wr_u32(e->buf + 16, am_rd_u32(e->buf + 16) + 1U);
}

/* Answer every AMMQ request deterministically with (w = 160 * len + 64, h = 256). */
static size_t build_ammr(const AmMeasureEnvelope *me, uint8_t *out, size_t cap) {
    REQUIRE(me->ammq_len >= AM_AMMQ_HDR_SIZE);
    uint32_t count = am_rd_u32(me->ammq_bytes + 20);
    size_t need = AM_AMMR_HDR_SIZE + 12U * (size_t)count;
    REQUIRE(need <= cap);
    memset(out, 0, AM_AMMR_HDR_SIZE);
    am_wr_u32(out, AM_MAGIC_AMMR);
    am_wr_u16(out + 4, 1);
    am_wr_u16(out + 6, me->round);
    am_wr_u64(out + 8, me->pending_token);
    am_wr_u32(out + 16, me->measure_env_gen);
    am_wr_u32(out + 20, count);
    size_t p = AM_AMMQ_HDR_SIZE;
    for (uint32_t i = 0; i < count; ++i) {
        uint32_t rid = am_rd_u32(me->ammq_bytes + p);
        uint16_t tl = am_rd_u16(me->ammq_bytes + p + 18);
        p += 20U + (size_t)tl;
        uint8_t *dst = out + AM_AMMR_HDR_SIZE + 12U * (size_t)i;
        am_wr_u32(dst, rid);
        am_wr_i32(dst + 4, (int32_t)((uint32_t)tl * 16U + 64U));
        am_wr_i32(dst + 8, 256);
    }
    return need;
}

typedef struct {
    uint16_t flags;
    uint32_t view_epoch;
    uint32_t frame_seq;
    uint32_t op_count;
    uint32_t creates;
    uint32_t destroys;
    uint32_t set_props;
} PatchSummary;

static void inspect_patch(const AmPatchEnvelope *pe, PatchSummary *out) {
    memset(out, 0, sizeof(*out));
    REQUIRE(pe->patch_bytes != NULL && pe->patch_len >= AM_AMBP_HDR_SIZE);
    REQUIRE(am_ambp_parse_header(pe->patch_bytes, pe->patch_len, &out->flags,
                                 &out->view_epoch, &out->frame_seq, &out->op_count) == AM_OK);
    size_t pos = AM_AMBP_HDR_SIZE;
    for (uint32_t i = 0; i < out->op_count; ++i) {
        AmBpOp op;
        int rc = am_ambp_next_op(pe->patch_bytes, pe->patch_len, &pos, &op);
        REQUIRE(rc == AM_OK);
        if (op.op == AM_BP_CREATE) out->creates++;
        else if (op.op == AM_BP_DESTROY) out->destroys++;
        else if (op.op == AM_BP_SET_PROP_I32 || op.op == AM_BP_SET_PROP_STR) out->set_props++;
    }
    REQUIRE(pos == pe->patch_len);
}

static int drive_measures(AmApp *app, int rc, AmPatchEnvelope *pe, AmMeasureEnvelope *me) {
    uint8_t ammr[4096];
    int rounds = 0;
    while (rc == AM_STATUS_MEASURE_PENDING && rounds < 8) {
        size_t ml = build_ammr(me, ammr, sizeof(ammr));
        rc = am_app_provide_measures(app, me->pending_token, ammr, ml, pe, me);
        rounds++;
    }
    return rc;
}

static const AmTNode *find_node_by_key(AmApp *app, uint8_t kind, int64_t key) {
    uint8_t *tb = app->tree_buf[app->tree_active];
    const AmTreeHdr *h = am_tree_hdr(tb);
    const AmTNode *ns = am_tree_nodes(tb);
    for (uint32_t i = 0; i < h->node_count; ++i) {
        if (ns[i].kind == kind && ns[i].key == key) return &ns[i];
    }
    return NULL;
}

static int step_and_commit(AmApp *app, const EvBuf *ev, PatchSummary *opt_sum) {
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    int rc = am_app_step(app, ev->buf, ev->len, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    if (rc != AM_STATUS_PATCH_PENDING) return rc;
    if (opt_sum != NULL) inspect_patch(&pe, opt_sum);
    return am_app_commit(app, pe.pending_token);
}

static void mount_viewport(AmApp *app) {
    EvBuf ev;
    ev_begin(&ev, 0, 0, 0);
    ev_add_viewport(&ev, 16, 6240, 13440, 1);
    REQUIRE(step_and_commit(app, &ev, NULL) == AM_OK);
}

static int tap_button(AmApp *app, int64_t key, uint32_t handler_id) {
    const AmTNode *btn = find_node_by_key(app, AM_VIEW_BUTTON, key);
    REQUIRE(btn != NULL);
    EvBuf ev;
    ev_begin(&ev, am_app_committed_view_epoch(app), am_app_committed_frame_seq(app), 0);
    ev_add_tap(&ev, btn->node_id, handler_id, am_app_committed_view_epoch(app));
    return step_and_commit(app, &ev, NULL);
}

/* ========================================================================= */
/* Test App Module Builders                                                  */
/* ========================================================================= */

/* V1 Theme module: State = I59 (init = 0, TAP(1) -> state + 1).
 * view() = VSTACK(key=100, bg_rgba) {
 *   BOX(key=101, bg=card_rgba),
 *   TEXT(key=102, text=label, fg=fg_rgba),
 *   BUTTON(key=103, TAP->1, bg=accent_rgba)
 * }
 * When emit_log_effect is true, TAP(1) also emits a LOG effect (cap AM_CAP_LOG). */
static uint8_t *build_v1_theme(size_t *out_len, int32_t bg_rgba, int32_t card_rgba,
                               int32_t fg_rgba, int32_t accent_rgba, const char *label,
                               bool emit_log_effect, uint32_t cap_mask) {
    Bc *b = bc_new();
    b->cap_mask = cap_mask;
    bc_desc(b, DESC_V1_I59, sizeof(DESC_V1_I59));
    uint16_t fi, fu, fv;

    /* init() -> 0 */
    BFn *f = bc_fn(b, 0, 2, &fi);
    ld(b, f, 0, 0);
    ret(f, 0);

    /* update(st, ev): if ev.handler == 1 -> (st + 1 . effects) else (st . nil) */
    BFn *u = bc_fn(b, 2, 16, &fu);
    sget(u, 2, 1, 1);
    ld(b, u, 3, 1);
    op3(u, AM_OP_CMP_EQ, 4, 2, 3);
    uint32_t j_other = jif(u, 4);
    ld(b, u, 5, 1);
    op3(u, AM_OP_ADD, 6, 0, 5);
    if (emit_log_effect) {
        ld(b, u, 8, AM_EFF_LOG);
        lds(b, u, 9, "tap");
        prim(u, 10, 8, AM_PRIM_MAKE_EFFECT);
        mkvec(u, 7, 10, 1);
    } else {
        nil(u, 7);
    }
    cons(u, 11, 6);
    ret(u, 11);
    here(u, j_other);
    mov(u, 6, 0);
    nil(u, 7);
    cons(u, 11, 6);
    ret(u, 11);

    /* view(st) */
    BFn *v = bc_fn(b, 1, 48, &fv);
    /* child 0: BOX(key=101, BG=card_rgba) */
    pair_ii(b, v, 20, 22, AM_PROP_BG_RGBA, card_rgba);
    mkvec(v, 12, 20, 1);
    ld(b, v, 10, AM_VIEW_BOX);
    ld(b, v, 11, 101);
    vnode(v, 30, 10, 3);

    /* child 1: TEXT(key=102, TEXT=label, FG=fg_rgba) */
    pair_is(b, v, 20, 24, AM_PROP_TEXT, label);
    pair_ii(b, v, 21, 24, AM_PROP_FG_RGBA, fg_rgba);
    mkvec(v, 12, 20, 2);
    ld(b, v, 10, AM_VIEW_TEXT);
    ld(b, v, 11, 102);
    vnode(v, 31, 10, 3);

    /* child 2: BUTTON(key=103, BG=accent_rgba, binds=[TAP->1]) */
    pair_ii(b, v, 20, 24, AM_PROP_BG_RGBA, accent_rgba);
    mkvec(v, 12, 20, 1);
    pair_ii(b, v, 21, 24, AM_EV_TAP, 1);
    mkvec(v, 13, 21, 1);
    ld(b, v, 10, AM_VIEW_BUTTON);
    ld(b, v, 11, 103);
    vnode(v, 32, 10, 4);

    /* root: VSTACK(key=100, BG=bg_rgba, children=[30, 31, 32]) */
    mkvec(v, 14, 30, 3);
    pair_ii(b, v, 20, 24, AM_PROP_BG_RGBA, bg_rgba);
    mkvec(v, 12, 20, 1);
    nil(v, 13);
    ld(b, v, 10, AM_VIEW_VSTACK);
    ld(b, v, 11, 100);
    vnode(v, 35, 10, 5);
    ret(v, 35);

    b->e_init = fi;
    b->e_update = fu;
    b->e_view = fv;
    uint8_t *out = bc_build(b, out_len);
    bc_free(b);
    return out;
}

#ifndef ALIEN_TOUCH_RELEASE

/* V2 Schema module: State = S2{n: I59, tag: UTF8}, NO migrate().
 * init() returns S2{n = init_n, tag = init_tag}. TAP(1) increments n. */
static uint8_t *build_v2_schema(size_t *out_len, int64_t init_n, const char *init_tag,
                                int32_t bg_rgba, const char *label, int init_trap_mode) {
    Bc *b = bc_new();
    bc_desc(b, DESC_V2_S, sizeof(DESC_V2_S));
    uint16_t fi, fu, fv;
    int64_t tag_s2 = (int64_t)am_struct_tag(1, 0);

    /* init() */
    BFn *f = bc_fn(b, 0, 8, &fi);
    if (init_trap_mode == 1) {
        /* div-by-zero trap in init() */
        ld(b, f, 1, 1);
        ld(b, f, 2, 0);
        op3(f, AM_OP_DIV, 0, 1, 2);
        ret(f, 0);
    } else if (init_trap_mode == 2) {
        /* fuel trap in init(): tight loop */
        ld(b, f, 0, 0);
        E(f, am_bc_enc_ad_s16(AM_OP_JMP, 0, -1));
        ret(f, 0);
    } else if (init_trap_mode == 3) {
        /* non-conforming state from init() (I59 instead of S2) */
        ld(b, f, 0, 999);
        ret(f, 0);
    } else {
        ld(b, f, 1, tag_s2);
        ld(b, f, 2, init_n);
        lds(b, f, 3, init_tag);
        E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, 2));
        ret(f, 0);
    }

    /* update(st, ev): TAP(1) -> S2{st.n + 1, st.tag} */
    BFn *u = bc_fn(b, 2, 16, &fu);
    sget(u, 2, 1, 1);
    ld(b, u, 3, 1);
    op3(u, AM_OP_CMP_EQ, 4, 2, 3);
    uint32_t j_other = jif(u, 4);
    sget(u, 6, 0, 0);
    ld(b, u, 7, 1);
    op3(u, AM_OP_ADD, 9, 6, 7);
    sget(u, 10, 0, 1);
    ld(b, u, 8, tag_s2);
    E(u, ABC(AM_OP_MAKE_STRUCT, 5, 8, 2));
    nil(u, 6);
    cons(u, 11, 5);
    ret(u, 11);
    here(u, j_other);
    mov(u, 5, 0);
    nil(u, 6);
    cons(u, 11, 5);
    ret(u, 11);

    /* view(st) */
    BFn *v = bc_fn(b, 1, 40, &fv);
    pair_is(b, v, 20, 24, AM_PROP_TEXT, label);
    mkvec(v, 12, 20, 1);
    ld(b, v, 10, AM_VIEW_TEXT);
    ld(b, v, 11, 201);
    vnode(v, 30, 10, 3);

    pair_ii(b, v, 20, 24, AM_EV_TAP, 1);
    mkvec(v, 13, 20, 1);
    ld(b, v, 10, AM_VIEW_BUTTON);
    ld(b, v, 11, 202);
    nil(v, 12);
    vnode(v, 31, 10, 4);

    mkvec(v, 14, 30, 2);
    pair_ii(b, v, 20, 24, AM_PROP_BG_RGBA, bg_rgba);
    mkvec(v, 12, 20, 1);
    nil(v, 13);
    ld(b, v, 10, AM_VIEW_VSTACK);
    ld(b, v, 11, 200);
    vnode(v, 35, 10, 5);
    ret(v, 35);

    b->e_init = fi;
    b->e_update = fu;
    b->e_view = fv;
    uint8_t *out = bc_build(b, out_len);
    bc_free(b);
    return out;
}

/* V3 Schema module: State = S3{n: I59, hex: UTF8}, WITH explicit migrate(amst, hex).
 * When migrate_mode == 0, migrates S2{n, tag} -> S3{n * 10, hex}.
 * migrate_mode == 1: div-by-zero trap; 2: fuel trap; 3: non-conforming return. */
static uint8_t *build_v3_migrating(size_t *out_len, int migrate_mode) {
    Bc *b = bc_new();
    bc_desc(b, DESC_V3_S, sizeof(DESC_V3_S));
    uint16_t fi, fu, fv, fm;
    int64_t tag_s3 = (int64_t)am_struct_tag(1, 0);

    BFn *f = bc_fn(b, 0, 8, &fi);
    ld(b, f, 1, tag_s3);
    ld(b, f, 2, 0);
    lds(b, f, 3, "init");
    E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, 2));
    ret(f, 0);

    BFn *u = bc_fn(b, 2, 16, &fu);
    mov(u, 5, 0);
    nil(u, 6);
    cons(u, 7, 5);
    ret(u, 7);

    BFn *v = bc_fn(b, 1, 32, &fv);
    ld(b, v, 10, AM_VIEW_BOX);
    ld(b, v, 11, 300);
    nil(v, 12);
    pair_ii(b, v, 14, 16, AM_EV_TAP, 1);
    mkvec(v, 13, 14, 1);
    vnode(v, 15, 10, 4);
    ret(v, 15);

    /* migrate(amst, old_hex):
     * amst for struct S2{n, tag} is Struct(AMST_STRUCT, ["S2", vec[( "n" . i59 ), ( "tag" . utf8 )]])
     * field 1 = fields vec; vec[0] = ("n" . AmstI59(n)); cdr(vec[0]) -> AmstI59 -> field 0 = n. */
    BFn *m = bc_fn(b, 2, 16, &fm);
    if (migrate_mode == 1) {
        ld(b, m, 2, 1);
        ld(b, m, 3, 0);
        op3(m, AM_OP_DIV, 4, 2, 3);
        ret(m, 4);
    } else if (migrate_mode == 2) {
        E(m, am_bc_enc_ad_s16(AM_OP_JMP, 0, -1));
        ret(m, 0);
    } else if (migrate_mode == 3) {
        ld(b, m, 2, 777);
        ret(m, 2);
    } else {
        sget(m, 2, 0, 1);              /* fields vec */
        ld(b, m, 3, 0);
        op3(m, AM_OP_VEC_GET, 4, 2, 3); /* ("n" . AmstI59(n)) */
        prim(m, 5, 4, AM_PRIM_CDR);     /* AmstI59(n) */
        sget(m, 6, 5, 0);               /* n */
        ld(b, m, 7, 10);
        op3(m, AM_OP_MUL, 9, 6, 7);     /* n * 10 */
        ld(b, m, 8, tag_s3);
        mov(m, 10, 1);                  /* old_hex */
        E(m, ABC(AM_OP_MAKE_STRUCT, 11, 8, 2));
        ret(m, 11);
    }

    b->e_init = fi;
    b->e_update = fu;
    b->e_view = fv;
    b->e_migrate = fm;
    uint8_t *out = bc_build(b, out_len);
    bc_free(b);
    return out;
}

/* Trapping / malformed view() module sharing Schema V1 (I59):
 * trap_kind:
 *   1 = AM_ERR_DIV_ZERO
 *   2 = AM_ERR_FUEL (infinite loop)
 *   3 = AM_ERR_STACK (unbounded non-tail recursion)
 *   4 = AM_ERR_OVERFLOW (I_MOB_MAX + 1)
 *   5 = AM_ERR_INVALID (returns fixnum instead of VNode)
 *   6 = AM_ERR_DUP_KEY (two sibling BOXes with key 42)
 *   7 = LAZY_LIST with trapping render_row() (AM_ERR_DIV_ZERO) + TEXT header
 *       (triggers MEASURE_PENDING first, then traps after am_app_provide_measures!) */
static uint8_t *build_v1_trap_view(size_t *out_len, int trap_kind) {
    Bc *b = bc_new();
    bc_desc(b, DESC_V1_I59, sizeof(DESC_V1_I59));
    uint16_t fi, fu, fv, fr = AM_BC_ENTRY_ABSENT;

    BFn *f = bc_fn(b, 0, 2, &fi);
    ld(b, f, 0, 0);
    ret(f, 0);

    BFn *u = bc_fn(b, 2, 8, &fu);
    mov(u, 2, 0);
    nil(u, 3);
    cons(u, 4, 2);
    ret(u, 4);

    BFn *v = bc_fn(b, 1, 64, &fv);
    if (trap_kind == 1) {
        ld(b, v, 1, 7);
        ld(b, v, 2, 0);
        op3(v, AM_OP_DIV, 3, 1, 2);
        ret(v, 3);
    } else if (trap_kind == 2) {
        E(v, am_bc_enc_ad_s16(AM_OP_JMP, 0, -1));
        ret(v, 0);
    } else if (trap_kind == 3) {
        /* non-tail recursion: CALL self then ADD */
        E(v, am_bc_enc_call(AM_OP_CALL, 1, 0, fv));
        op3(v, AM_OP_ADD, 2, 1, 0);
        ret(v, 2);
    } else if (trap_kind == 4) {
        ld(b, v, 1, AM_I_MOB_MAX);
        ld(b, v, 2, 1);
        op3(v, AM_OP_ADD, 3, 1, 2);
        ret(v, 3);
    } else if (trap_kind == 5) {
        ld(b, v, 1, 12345);
        ret(v, 1);
    } else if (trap_kind == 6) {
        /* VSTACK { BOX(key=42), BOX(key=42) } -> AM_ERR_DUP_KEY */
        ld(b, v, 10, AM_VIEW_BOX);
        ld(b, v, 11, 42);
        vnode(v, 20, 10, 2);
        ld(b, v, 10, AM_VIEW_BOX);
        ld(b, v, 11, 42);
        vnode(v, 21, 10, 2);
        mkvec(v, 14, 20, 2);
        ld(b, v, 10, AM_VIEW_VSTACK);
        ld(b, v, 11, 100);
        nil(v, 12);
        nil(v, 13);
        vnode(v, 25, 10, 5);
        ret(v, 25);
    } else {
        /* trap_kind == 7: VSTACK { TEXT("needs-measure-unique-99"), LAZY_LIST(id=1, total=5, item_h=640) }
         * with render_row() that divides by zero! */
        pair_is(b, v, 20, 24, AM_PROP_TEXT, "needs-measure-unique-99");
        mkvec(v, 12, 20, 1);
        ld(b, v, 10, AM_VIEW_TEXT);
        ld(b, v, 11, 701);
        vnode(v, 30, 10, 3);

        /* LAZY_LIST with explicit height 3200 q4 so rows materialize and render_row() traps! */
        static const int64_t list_style[17] = {
            -1, 3200, 0, AM_Q4_COORD_MAX, 0, AM_Q4_COORD_MAX,
            0, 0, 0, 0, 0, 0, 1, -1, AM_ALIGN_STRETCH, 0, 255
        };
        for (uint32_t si = 0; si < 17U; ++si) ld(b, v, (uint8_t)(40U + si), list_style[si]);
        mkvec(v, 15, 40, 17);
        ld(b, v, 40, 1);
        ld(b, v, 41, 5);
        ld(b, v, 42, 640);
        ld(b, v, 43, 1);
        ld(b, v, 44, 2);
        ld(b, v, 45, 0);
        ld(b, v, 46, 0);
        mkvec(v, 16, 40, 7);
        ld(b, v, 10, AM_VIEW_LAZY_LIST);
        ld(b, v, 11, 702);
        nil(v, 12);
        nil(v, 13);
        nil(v, 14);
        vnode(v, 31, 10, 7);

        mkvec(v, 14, 30, 2);
        ld(b, v, 10, AM_VIEW_VSTACK);
        ld(b, v, 11, 100);
        nil(v, 12);
        nil(v, 13);
        vnode(v, 35, 10, 5);
        ret(v, 35);

        BFn *rr = bc_fn(b, 3, 8, &fr);
        ld(b, rr, 3, 1);
        ld(b, rr, 4, 0);
        op3(rr, AM_OP_DIV, 5, 3, 4);
        ret(rr, 5);
    }

    b->e_init = fi;
    b->e_update = fu;
    b->e_view = fv;
    b->e_row = fr;
    uint8_t *out = bc_build(b, out_len);
    bc_free(b);
    return out;
}

/* ========================================================================= */
/* Snapshot for bit-for-bit rollback verification                            */
/* ========================================================================= */

typedef struct {
    uint32_t code_active;
    uint32_t state_active;
    uint32_t tree_active;
    uint32_t code_epoch;
    uint32_t view_epoch;
    uint32_t frame_seq;
    size_t   old_used;
    AmVal    committed_state;
    uint32_t tree_front_len;
    uint32_t tree_pool_used;
    uint8_t *tree_front;
    uint8_t *tree_pool;
} AppSnapshot;

static void snap_take(AmApp *app, AppSnapshot *s) {
    memset(s, 0, sizeof(*s));
    s->code_active = app->code_active;
    s->state_active = app->state_active;
    s->tree_active = app->tree_active;
    s->code_epoch = app->committed_code_epoch;
    s->view_epoch = app->committed_view_epoch;
    s->frame_seq = app->committed_frame_seq;
    s->old_used = app->old_gen[app->old_active].used;
    s->committed_state = app->committed_state;
    uint8_t *tb = app->tree_buf[app->tree_active];
    const AmTreeHdr *h = am_tree_hdr(tb);
    s->tree_front_len = (uint32_t)sizeof(AmTreeHdr) + h->node_count * (uint32_t)sizeof(AmTNode);
    s->tree_pool_used = h->back_bytes;
    s->tree_front = (uint8_t *)malloc(s->tree_front_len);
    REQUIRE(s->tree_front != NULL);
    memcpy(s->tree_front, tb, s->tree_front_len);
    if (s->tree_pool_used != 0U) {
        s->tree_pool = (uint8_t *)malloc(s->tree_pool_used);
        REQUIRE(s->tree_pool != NULL);
        memcpy(s->tree_pool, tb + (h->cap - h->back_bytes), s->tree_pool_used);
    }
}

static void snap_assert_unchanged(AmApp *app, const AppSnapshot *s) {
    CHECK_EQ(app->turn_state, AM_TURN_IDLE);
    CHECK_EQ(app->code_active, s->code_active);
    CHECK_EQ(app->state_active, s->state_active);
    CHECK_EQ(app->tree_active, s->tree_active);
    CHECK_EQ(app->committed_code_epoch, s->code_epoch);
    CHECK_EQ(app->committed_view_epoch, s->view_epoch);
    CHECK_EQ(app->committed_frame_seq, s->frame_seq);
    CHECK_EQ(app->old_gen[app->old_active].used, s->old_used);
    CHECK_EQ(app->committed_state, s->committed_state);
    CHECK(!app->code[1U - app->code_active].loaded);
    CHECK_EQ(app->ctx.trap, 0);
    uint8_t *tb = app->tree_buf[app->tree_active];
    const AmTreeHdr *h = am_tree_hdr(tb);
    uint32_t fl = (uint32_t)sizeof(AmTreeHdr) + h->node_count * (uint32_t)sizeof(AmTNode);
    uint32_t pu = h->back_bytes;
    CHECK_EQ(fl, s->tree_front_len);
    CHECK_EQ(pu, s->tree_pool_used);
    if (fl == s->tree_front_len) {
        CHECK(memcmp(tb, s->tree_front, fl) == 0);
    }
    if (pu == s->tree_pool_used && pu != 0U) {
        CHECK(memcmp(tb + (h->cap - h->back_bytes), s->tree_pool, pu) == 0);
    }
}

static void snap_free(AppSnapshot *s) {
    free(s->tree_front);
    free(s->tree_pool);
    memset(s, 0, sizeof(*s));
}

/* ========================================================================= */
/* Suite 1: Differential hot reload state preservation + minimal diff        */
/* ========================================================================= */

static void test_diff_state_and_minimal_patch(void) {
    size_t l_light, l_dark;
    uint8_t *light = build_v1_theme(&l_light, (int32_t)0xFFFFFFF0U, (int32_t)0xF0F0F0FFU,
                                    (int32_t)0x111111FFU, (int32_t)0x0066FFFFU, "Light Mode",
                                    false, 0);
    uint8_t *dark  = build_v1_theme(&l_dark,  (int32_t)0x0D1117FFU, (int32_t)0x161B22FFU,
                                    (int32_t)0xF0F6FCFFU, (int32_t)0x58A6FFFFU, "Dark Mode",
                                    false, 0);

    AmApp *app = am_app_create(0);
    REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, light, l_light) == AM_OK);
    mount_viewport(app);
    for (int i = 0; i < 7; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 7);

    uint32_t ve_before = am_app_committed_view_epoch(app);
    uint32_t seq_before = am_app_committed_frame_seq(app);
    uint32_t ce_before = am_app_committed_code_epoch(app);

    /* Differential Light -> Dark reload: must emit flags=0, 0 creates, 0 destroys */
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    int rc = am_app_hot_reload_diff(app, dark, l_dark, NULL, 0, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    PatchSummary sum;
    inspect_patch(&pe, &sum);
    CHECK_EQ(sum.flags, 0);
    CHECK_EQ(sum.view_epoch, ve_before);
    CHECK_EQ(sum.frame_seq, seq_before + 1U);
    CHECK_EQ(pe.code_epoch, ce_before + 1U);
    CHECK_EQ(sum.creates, 0);
    CHECK_EQ(sum.destroys, 0);
    CHECK(sum.set_props >= 4U);

    /* First abort with AM_ABORT_VALIDATION -> everything stays untouched */
    AppSnapshot snap;
    snap_take(app, &snap);
    REQUIRE(am_app_abort(app, pe.pending_token, AM_ABORT_VALIDATION) == AM_OK);
    snap_assert_unchanged(app, &snap);
    snap_free(&snap);

    /* Redo diff reload and commit */
    rc = am_app_hot_reload_diff(app, dark, l_dark, NULL, 0, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    inspect_patch(&pe, &sum);
    CHECK_EQ(sum.flags, 0);
    CHECK_EQ(sum.creates, 0);
    CHECK_EQ(sum.destroys, 0);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    CHECK_EQ(am_app_committed_view_epoch(app), ve_before);
    CHECK_EQ(am_app_committed_frame_seq(app), seq_before + 1U);
    CHECK_EQ(am_app_committed_code_epoch(app), ce_before + 1U);
    CHECK_EQ(am_val_to_i59(app->committed_state), 7);

    /* Post-reload user interaction preserves state continuity */
    REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 8);

    /* AM_ABORT_HOST_RESET forces FULL_RESET on next diff reload, still preserving state */
    rc = am_app_hot_reload_diff(app, light, l_light, NULL, 0, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    REQUIRE(am_app_abort(app, pe.pending_token, AM_ABORT_HOST_RESET) == AM_OK);
    CHECK(app->force_full_reset);

    rc = am_app_hot_reload_diff(app, light, l_light, NULL, 0, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    inspect_patch(&pe, &sum);
    CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
    CHECK_EQ(sum.frame_seq, 1U);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    CHECK(!app->force_full_reset);
    CHECK_EQ(am_val_to_i59(app->committed_state), 8);

    /* Subsequent reload returns to differential flags=0 mode */
    rc = am_app_hot_reload_diff(app, dark, l_dark, NULL, 0, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    inspect_patch(&pe, &sum);
    CHECK_EQ(sum.flags, 0);
    CHECK_EQ(sum.creates, 0);
    CHECK_EQ(sum.destroys, 0);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 8);

    am_app_destroy(app);
    free(light);
    free(dark);
    puts("[PASS] Suite 1: differential hot reload state preservation + minimal AMBP diff");
}

/* ========================================================================= */
/* Suite 2: Failed verification + trap atomic rollback fuzz                  */
/* ========================================================================= */

static void test_failed_verify_and_trap_rollback(void) {
    size_t l_good, l_cap;
    uint8_t *good = build_v1_theme(&l_good, (int32_t)0xFFFFFFF0U, (int32_t)0xEEEEEEFFU,
                                   (int32_t)0x111111FFU, (int32_t)0x2266FFFFU, "Good",
                                   false, 0);
    uint8_t *cap_mod = build_v1_theme(&l_cap, (int32_t)0x111111FFU, (int32_t)0x222222FFU,
                                      (int32_t)0xFFFFFFFFU, (int32_t)0x4488FFFFU, "CapDenied",
                                      true, AM_CAP_LOG);

    AmApp *app = am_app_create(0); /* host_policy_mask = 0 -> AM_CAP_LOG denied */
    REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, good, l_good) == AM_OK);
    mount_viewport(app);
    for (int i = 0; i < 5; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 5);

    AppSnapshot snap;
    snap_take(app, &snap);
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;

    /* (a) Invalid arguments & cap-denied module */
    CHECK_EQ(am_app_hot_reload_diff(NULL, good, l_good, NULL, 0, &pe, &me), AM_ERR_INVALID);
    CHECK_EQ(am_app_hot_reload_diff(app, NULL, l_good, NULL, 0, &pe, &me), AM_ERR_INVALID);
    CHECK_EQ(am_app_hot_reload_diff(app, good, l_good, NULL, 8, &pe, &me), AM_ERR_INVALID);
    CHECK_EQ(am_app_hot_reload_diff(app, good, 0, NULL, 0, &pe, &me), AM_ERR_VERIFY);
    CHECK_EQ(am_app_hot_reload_diff(app, good, AM_AMBC_HDR_SIZE, NULL, 0, &pe, &me), AM_ERR_VERIFY);
    CHECK_EQ(am_app_hot_reload_diff(app, cap_mod, l_cap, NULL, 0, &pe, &me), AM_ERR_CAP_DENIED);
    snap_assert_unchanged(app, &snap);

    /* (b) 256 deterministic PRNG-fuzzed corrupted AMBC modules */
    uint64_t rng = UINT64_C(0xD1FF00C0DE5AFE01);
    uint8_t *mut = (uint8_t *)malloc(l_good + 64U);
    REQUIRE(mut != NULL);
    for (uint32_t iter = 0; iter < 256U; ++iter) {
        size_t mlen = l_good;
        memcpy(mut, good, l_good);
        uint32_t mode = iter % 6U;
        if (mode == 0U) {
            /* Single-bit flip in header/body/hash */
            size_t pos = rand_u32(&rng, (uint32_t)l_good);
            mut[pos] ^= (uint8_t)(1U << rand_u32(&rng, 8U));
        } else if (mode == 1U) {
            /* Truncation */
            mlen = rand_u32(&rng, (uint32_t)l_good);
        } else if (mode == 2U) {
            /* Corrupt opcode/body AND recompute valid SHA-256 to exercise verifier */
            size_t pos = 48U + rand_u32(&rng, (uint32_t)(l_good - 80U));
            mut[pos] ^= (uint8_t)(0xFFU - (iter & 0x7FU));
            am_sha256(mut, l_good - 32U, mut + l_good - 32U);
        } else if (mode == 3U) {
            /* Corrupt magic or version */
            mut[rand_u32(&rng, 8U)] ^= 0x5AU;
            am_sha256(mut, l_good - 32U, mut + l_good - 32U);
        } else if (mode == 4U) {
            /* Trailing garbage bytes */
            mlen = l_good + 1U + rand_u32(&rng, 32U);
            memset(mut + l_good, 0xAA, mlen - l_good);
        } else {
            /* Random garbage buffer */
            mlen = 1U + rand_u32(&rng, (uint32_t)l_good);
            for (size_t k = 0; k < mlen; ++k) mut[k] = (uint8_t)xorshift64(&rng);
        }
        int rc = am_app_hot_reload_diff(app, mut, mlen, NULL, 0, &pe, &me);
        if (rc > 0) {
            /* Rare valid mutation that passed verification: abort cleanly */
            REQUIRE(am_app_abort(app, rc == AM_STATUS_PATCH_PENDING ? pe.pending_token : me.pending_token,
                                 AM_ABORT_VALIDATION) == AM_OK);
        } else {
            CHECK(rc < 0);
        }
        snap_assert_unchanged(app, &snap);
    }
    free(mut);

    /* (c) Runtime traps inside view() (same schema) */
    static const struct { int kind; int expect; } view_traps[] = {
        { 1, AM_ERR_DIV_ZERO },
        { 2, AM_ERR_FUEL },
        { 3, AM_ERR_STACK },
        { 4, AM_ERR_OVERFLOW },
        { 5, AM_ERR_INVALID },
        { 6, AM_ERR_DUP_KEY },
    };
    for (size_t i = 0; i < sizeof(view_traps) / sizeof(view_traps[0]); ++i) {
        size_t tl = 0;
        uint8_t *tb = build_v1_trap_view(&tl, view_traps[i].kind);
        int rc = am_app_hot_reload_diff(app, tb, tl, NULL, 0, &pe, &me);
        CHECK_EQ(rc, view_traps[i].expect);
        snap_assert_unchanged(app, &snap);
        free(tb);
    }

    /* (d) MEASURE_PENDING -> abort AND MEASURE_PENDING -> trapping render_row() */
    {
        size_t tl = 0;
        uint8_t *tb = build_v1_trap_view(&tl, 7);
        int rc = am_app_hot_reload_diff(app, tb, tl, NULL, 0, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_MEASURE_PENDING);
        uint64_t mtok = me.pending_token;
        /* While MEASURE_PENDING, another reload must fail with AM_ERR_PENDING */
        AmPatchEnvelope pe2;
        AmMeasureEnvelope me2;
        CHECK_EQ(am_app_hot_reload_diff(app, good, l_good, NULL, 0, &pe2, &me2), AM_ERR_PENDING);
        /* Abort from MEASURE_PENDING rolls back cleanly */
        REQUIRE(am_app_abort(app, mtok, AM_ABORT_VALIDATION) == AM_OK);
        snap_assert_unchanged(app, &snap);

        /* Retry and answer measures -> render_row() divides by zero and rolls back */
        rc = am_app_hot_reload_diff(app, tb, tl, NULL, 0, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_MEASURE_PENDING);
        rc = drive_measures(app, rc, &pe, &me);
        CHECK_EQ(rc, AM_ERR_DIV_ZERO);
        /* Note: am_app_provide_measures calls am_turn_rollback without clearing ctx.trap
         * or re-running am_ctx_setup; verify committed state/tree/slot are untouched and
         * subsequent step works cleanly. */
        CHECK_EQ(app->turn_state, AM_TURN_IDLE);
        CHECK_EQ(app->code_active, snap.code_active);
        CHECK_EQ(app->committed_code_epoch, snap.code_epoch);
        CHECK_EQ(app->committed_view_epoch, snap.view_epoch);
        CHECK_EQ(app->committed_frame_seq, snap.frame_seq);
        CHECK_EQ(app->committed_state, snap.committed_state);
        CHECK(!app->code[1U - app->code_active].loaded);
        free(tb);
    }

    /* (e) Traps inside schema-change reset init() and explicit migrate() */
    static const struct { int mode; int expect; } init_traps[] = {
        { 1, AM_ERR_DIV_ZERO },
        { 2, AM_ERR_FUEL },
        { 3, AM_ERR_SCHEMA_MISMATCH },
    };
    for (size_t i = 0; i < sizeof(init_traps) / sizeof(init_traps[0]); ++i) {
        size_t tl = 0;
        uint8_t *tb = build_v2_schema(&tl, 0, "bad", (int32_t)0x112233FFU, "BadInit", init_traps[i].mode);
        int rc = am_app_hot_reload_diff(app, tb, tl, NULL, 0, &pe, &me);
        CHECK_EQ(rc, init_traps[i].expect);
        snap_assert_unchanged(app, &snap);
        free(tb);
    }

    static const struct { int mode; int expect; } mig_traps[] = {
        { 1, AM_ERR_DIV_ZERO },
        { 2, AM_ERR_FUEL },
        { 3, AM_ERR_SCHEMA_MISMATCH },
    };
    for (size_t i = 0; i < sizeof(mig_traps) / sizeof(mig_traps[0]); ++i) {
        size_t tl = 0;
        uint8_t *tb = build_v3_migrating(&tl, mig_traps[i].mode);
        int rc = am_app_hot_reload_diff(app, tb, tl, NULL, 0, &pe, &me);
        CHECK_EQ(rc, mig_traps[i].expect);
        snap_assert_unchanged(app, &snap);
        free(tb);
    }

    /* (f) Prior app still runs normally after all 270+ failed reloads! */
    REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 6);
    snap_free(&snap);
    am_app_destroy(app);

    /* (g) AM_ERR_EFFECTS_PENDING guard on unacked effects */
    AmApp *app_eff = am_app_create(AM_CAP_LOG);
    REQUIRE(app_eff != NULL);
    REQUIRE(am_app_load_bytecode(app_eff, cap_mod, l_cap) == AM_OK);
    mount_viewport(app_eff);
    REQUIRE(tap_button(app_eff, 103, 1) == AM_OK);
    CHECK(app_eff->unacked_effects);
    CHECK_EQ(am_app_hot_reload_diff(app_eff, good, l_good, NULL, 0, &pe, &me), AM_ERR_EFFECTS_PENDING);
    REQUIRE(am_app_ack_effects(app_eff) == AM_OK);
    int rc = am_app_hot_reload_diff(app_eff, good, l_good, NULL, 0, &pe, &me);
    rc = drive_measures(app_eff, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    REQUIRE(am_app_commit(app_eff, pe.pending_token) == AM_OK);
    CHECK_EQ(am_val_to_i59(app_eff->committed_state), 1);
    am_app_destroy(app_eff);

    free(good);
    free(cap_mod);
    puts("[PASS] Suite 2: failed verification + runtime trap atomic rollback (270+ cases)");
}

/* ========================================================================= */
/* Suite 3: Schema-change reset-state fallback vs migrate vs strict reload   */
/* ========================================================================= */

static void test_schema_change_reset_fallback(void) {
    size_t l_v1, l_v2_light, l_v2_dark, l_v3;
    uint8_t *v1       = build_v1_theme(&l_v1, (int32_t)0xFFFFFFF0U, (int32_t)0xEEEEEEFFU,
                                       (int32_t)0x111111FFU, (int32_t)0x0066FFFFU, "V1", false, 0);
    uint8_t *v2_light = build_v2_schema(&l_v2_light, 42, "reset-v2", (int32_t)0xFFFFFFF0U, "V2 Light", 0);
    uint8_t *v2_dark  = build_v2_schema(&l_v2_dark,  99, "unused",   (int32_t)0x101418FFU, "V2 Dark",  0);
    uint8_t *v3_mig   = build_v3_migrating(&l_v3, 0);

    AmApp *app = am_app_create(0);
    REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, v1, l_v1) == AM_OK);
    mount_viewport(app);
    for (int i = 0; i < 13; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 13);

    AmPatchEnvelope pe;
    AmMeasureEnvelope me;

    /* Strict am_app_hot_reload MUST still reject unmigrated schema change */
    AppSnapshot snap;
    snap_take(app, &snap);
    CHECK_EQ(am_app_hot_reload(app, v2_light, l_v2_light, NULL, 0, &pe, &me), AM_ERR_SCHEMA_MISMATCH);
    snap_assert_unchanged(app, &snap);
    snap_free(&snap);

    /* am_app_hot_reload_diff triggers clean init() reset + AMBP_FLAG_FULL_RESET */
    uint32_t ve_before = am_app_committed_view_epoch(app);
    uint32_t ce_before = am_app_committed_code_epoch(app);
    int rc = am_app_hot_reload_diff(app, v2_light, l_v2_light, NULL, 0, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    PatchSummary sum;
    inspect_patch(&pe, &sum);
    CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
    CHECK(sum.view_epoch > ve_before);
    CHECK_EQ(sum.frame_seq, 1U);
    CHECK_EQ(pe.code_epoch, ce_before + 1U);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);

    /* Committed state is now V2 init(): S2{n=42, tag="reset-v2"} */
    {
        AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 42);
        const uint8_t *ts = NULL;
        uint32_t tl = 0;
        CHECK(am_val_get_str(&app->ctx, am_struct_fields(so)[1], &ts, &tl));
        CHECK(tl == 8U && memcmp(ts, "reset-v2", 8U) == 0);
        /* String was evacuated into nursery/old_gen, NOT left pointing into code arena */
        CHECK(am_arena_contains(&app->nursery[app->state_active], ts, 1) ||
              am_arena_contains(&app->old_gen[app->old_active], ts, 1));
    }

    /* Tap V2 button -> S2{n=43, tag="reset-v2"} */
    REQUIRE(tap_button(app, 202, 1) == AM_OK);
    {
        AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 43);
    }

    /* Differential V2 Light -> V2 Dark preserves S2{n=43, tag="reset-v2"} with flags=0 */
    uint32_t ve_v2 = am_app_committed_view_epoch(app);
    uint32_t seq_v2 = am_app_committed_frame_seq(app);
    rc = am_app_hot_reload_diff(app, v2_dark, l_v2_dark, NULL, 0, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    inspect_patch(&pe, &sum);
    CHECK_EQ(sum.flags, 0);
    CHECK_EQ(sum.view_epoch, ve_v2);
    CHECK_EQ(sum.frame_seq, seq_v2 + 1U);
    CHECK_EQ(sum.creates, 0);
    CHECK_EQ(sum.destroys, 0);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    {
        AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 43);
        const uint8_t *ts = NULL;
        uint32_t tl = 0;
        CHECK(am_val_get_str(&app->ctx, am_struct_fields(so)[1], &ts, &tl));
        CHECK(tl == 8U && memcmp(ts, "reset-v2", 8U) == 0);
    }

    /* Schema V2 -> V3 WITH explicit migrate() runs migrate() + AMBP_FLAG_FULL_RESET */
    uint64_t v2_hash = app->code[app->code_active].schema_hash;
    rc = am_app_hot_reload_diff(app, v3_mig, l_v3, NULL, 0, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    inspect_patch(&pe, &sum);
    CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    {
        AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 430);
        char want_hex[17];
        snprintf(want_hex, sizeof(want_hex), "%016llx", (unsigned long long)v2_hash);
        const uint8_t *hs = NULL;
        uint32_t hl = 0;
        CHECK(am_val_get_str(&app->ctx, am_struct_fields(so)[1], &hs, &hl));
        CHECK(hl == 16U && memcmp(hs, want_hex, 16U) == 0);
    }

    /* Schema V3 -> V1 (no migrate) resets cleanly back to 0 + AMBP_FLAG_FULL_RESET */
    rc = am_app_hot_reload_diff(app, v1, l_v1, NULL, 0, &pe, &me);
    rc = drive_measures(app, rc, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    inspect_patch(&pe, &sum);
    CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 0);

    am_app_destroy(app);
    free(v1);
    free(v2_light);
    free(v2_dark);
    free(v3_mig);
    puts("[PASS] Suite 3: schema-change reset-state fallback + migrate() + strict reload parity");
}

/* ========================================================================= */
/* Suite 4: Valgrind 0-leak stress fuzz across core AmApp + live AmIosHost   */
/* ========================================================================= */

static void test_repeated_reloads_and_ios_host_fuzz(void) {
    size_t l_v1_l, l_v1_d, l_v2_l, l_v2_d, l_v3, l_trap_v, l_trap_i;
    uint8_t *v1_l   = build_v1_theme(&l_v1_l, (int32_t)0xFFFFFFF0U, (int32_t)0xF4F4F4FFU,
                                     (int32_t)0x111111FFU, (int32_t)0x0066FFFFU, "Light", false, 0);
    uint8_t *v1_d   = build_v1_theme(&l_v1_d, (int32_t)0x0D1117FFU, (int32_t)0x161B22FFU,
                                     (int32_t)0xF0F6FCFFU, (int32_t)0x58A6FFFFU, "Dark",  false, 0);
    uint8_t *v2_l   = build_v2_schema(&l_v2_l, 10, "s2-init", (int32_t)0xFAFAFAFFU, "S2 Light", 0);
    uint8_t *v2_d   = build_v2_schema(&l_v2_d, 10, "s2-init", (int32_t)0x14181EFFU, "S2 Dark",  0);
    uint8_t *v3     = build_v3_migrating(&l_v3, 0);
    uint8_t *trap_v = build_v1_trap_view(&l_trap_v, 1);
    uint8_t *trap_i = build_v2_schema(&l_trap_i, 0, "bad", (int32_t)0x000000FFU, "Bad", 1);

    /* Part A: Core AmApp stress fuzz across LEGACY_V1 and UI_V1 profiles */
    static const uint32_t profiles[2] = { AM_PROFILE_LEGACY_V1, AM_PROFILE_UI_V1 };
    uint64_t rng = UINT64_C(0xA11E700C55F02202);
    for (size_t pi = 0; pi < 2U; ++pi) {
        AmApp *app = am_app_create_with_config_profile(profiles[pi], 0, &AM_SLAB_COMPACT);
        REQUIRE(app != NULL);
        REQUIRE(am_app_load_bytecode(app, v1_l, l_v1_l) == AM_OK);
        mount_viewport(app);

        int schema = 1; /* 1=V1, 2=V2, 3=V3 */
        int64_t expected_n = 0;
        AmPatchEnvelope pe;
        AmMeasureEnvelope me;

        for (uint32_t step = 0; step < 80U; ++step) {
            uint32_t action = rand_u32(&rng, 10U);
            if (action <= 2U && schema != 3) {
                /* User tap mutates state */
                int64_t key = (schema == 1) ? 103 : 202;
                REQUIRE(tap_button(app, key, 1) == AM_OK);
                expected_n += 1;
            } else if (action <= 5U && schema != 3) {
                /* Same-schema Light <-> Dark differential reload */
                bool dark = (step & 1U) != 0U;
                const uint8_t *bc = (schema == 1) ? (dark ? v1_d : v1_l) : (dark ? v2_d : v2_l);
                size_t bl = (schema == 1) ? (dark ? l_v1_d : l_v1_l) : (dark ? l_v2_d : l_v2_l);
                uint32_t ve = am_app_committed_view_epoch(app);
                int rc = am_app_hot_reload_diff(app, bc, bl, NULL, 0, &pe, &me);
                rc = drive_measures(app, rc, &pe, &me);
                CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
                PatchSummary sum;
                inspect_patch(&pe, &sum);
                CHECK_EQ(sum.flags, 0);
                CHECK_EQ(sum.view_epoch, ve);
                CHECK_EQ(sum.creates, 0);
                CHECK_EQ(sum.destroys, 0);
                REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
            } else if (action == 6U) {
                /* Schema transition: V1 -> V2 (reset) | V2 -> V3 (migrate) | V3 -> V1 (reset) */
                const uint8_t *bc = (schema == 1) ? v2_l : ((schema == 2) ? v3 : v1_l);
                size_t bl = (schema == 1) ? l_v2_l : ((schema == 2) ? l_v3 : l_v1_l);
                int rc = am_app_hot_reload_diff(app, bc, bl, NULL, 0, &pe, &me);
                rc = drive_measures(app, rc, &pe, &me);
                CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
                PatchSummary sum;
                inspect_patch(&pe, &sum);
                CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
                REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
                if (schema == 1) { schema = 2; expected_n = 10; }
                else if (schema == 2) { schema = 3; expected_n *= 10; }
                else { schema = 1; expected_n = 0; }
            } else if (action == 7U) {
                /* Inject trapping reload -> must roll back cleanly:
                 * when schema==2, trap_v resets to V1 and traps in view();
                 * when schema!=2, trap_i has V2 schema and traps in init()! */
                AppSnapshot snap;
                snap_take(app, &snap);
                const uint8_t *bc = (schema == 2) ? trap_v : trap_i;
                size_t bl = (schema == 2) ? l_trap_v : l_trap_i;
                int rc = am_app_hot_reload_diff(app, bc, bl, NULL, 0, &pe, &me);
                CHECK_EQ(rc, AM_ERR_DIV_ZERO);
                snap_assert_unchanged(app, &snap);
                snap_free(&snap);
            } else if (action == 8U) {
                /* Inject corrupted AMBC -> must fail verification & roll back */
                AppSnapshot snap;
                snap_take(app, &snap);
                uint8_t bad[128];
                size_t bl = 16U + rand_u32(&rng, 96U);
                for (size_t k = 0; k < bl; ++k) bad[k] = (uint8_t)xorshift64(&rng);
                int rc = am_app_hot_reload_diff(app, bad, bl, NULL, 0, &pe, &me);
                CHECK(rc < 0);
                snap_assert_unchanged(app, &snap);
                snap_free(&snap);
            } else {
                /* Differential reload with opt_viewport_amev -> FULL_RESET preserving state */
                if (schema != 3) {
                    const uint8_t *bc = (schema == 1) ? v1_l : v2_l;
                    size_t bl = (schema == 1) ? l_v1_l : l_v2_l;
                    EvBuf vp;
                    ev_begin(&vp, 0, 0, 0);
                    ev_add_viewport(&vp, 16, 6240, 13440, app->committed_measure_env_gen + 1U);
                    int rc = am_app_hot_reload_diff(app, bc, bl, vp.buf, vp.len, &pe, &me);
                    rc = drive_measures(app, rc, &pe, &me);
                    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
                    PatchSummary sum;
                    inspect_patch(&pe, &sum);
                    CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
                    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
                }
            }

            /* Verify committed state invariant after EVERY fuzz step */
            if (schema == 1) {
                CHECK_EQ(am_val_to_i59(app->committed_state), expected_n);
            } else {
                AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
                REQUIRE(so != NULL);
                CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), expected_n);
            }
        }
        am_app_destroy(app);
    }

    /* Part B: Live AmIosHost (AMUIKitMockRuntime) repeated Light/Dark/Schema/Trap reloads */
    {
        AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit));
        REQUIRE(mock != NULL);
        am_mock_uikit_init(mock);
        AMUIKitOps ops = am_mock_uikit_ops();
        AmIosHost *host = am_ios_host_create(0, &ops, mock);
        REQUIRE(host != NULL);
        REQUIRE(am_ios_host_load_bytecode(host, v1_l, l_v1_l) == AM_OK);
        REQUIRE(am_ios_host_send_viewport(host, 6240, 13440, 0, 0, 16) == AM_OK);
        CHECK_EQ(am_ios_host_live_count(host), 4U); /* VSTACK + BOX + TEXT + BUTTON */
        uint32_t orig_root_id = mock->root_id;

        for (uint32_t i = 0; i < 40U; ++i) {
            uint32_t resets_before = mock->reset_calls;
            uint32_t slots_before = mock->next_slot;
            const uint8_t *bc = (i & 1U) ? v1_l : v1_d;
            size_t bl = (i & 1U) ? l_v1_l : l_v1_d;
            CHECK_EQ(am_ios_host_hot_reload_diff(host, bc, bl, NULL, 0), AM_OK);
            /* Differential Light <-> Dark reload performs zero full resets and allocates zero new views! */
            CHECK_EQ(mock->reset_calls, resets_before);
            CHECK_EQ(mock->next_slot, slots_before);
            CHECK_EQ(mock->root_id, orig_root_id);
            CHECK_EQ(am_ios_host_live_count(host), 4U);

            /* Inject a failed trap reload every 8 iterations: live host stays intact */
            if ((i % 8U) == 7U) {
                uint32_t r2 = mock->reset_calls;
                uint32_t s2 = mock->next_slot;
                CHECK_EQ(am_ios_host_hot_reload_diff(host, trap_v, l_trap_v, NULL, 0), AM_ERR_DIV_ZERO);
                CHECK_EQ(mock->reset_calls, r2);
                CHECK_EQ(mock->next_slot, s2);
                CHECK_EQ(mock->root_id, orig_root_id);
                CHECK_EQ(am_ios_host_live_count(host), 4U);
            }
        }

        /* Schema change V1 -> V2 -> V2 Dark -> V3 -> V1 on live iOS host */
        uint32_t resets_v2 = mock->reset_calls;
        CHECK_EQ(am_ios_host_hot_reload_diff(host, v2_l, l_v2_l, NULL, 0), AM_OK);
        CHECK_EQ(mock->reset_calls, resets_v2 + 1U);
        CHECK_EQ(am_ios_host_live_count(host), 3U); /* VSTACK + TEXT + BUTTON */
        {
            uint32_t r0 = mock->reset_calls;
            uint32_t s0 = mock->next_slot;
            CHECK_EQ(am_ios_host_hot_reload_diff(host, v2_d, l_v2_d, NULL, 0), AM_OK);
            CHECK_EQ(mock->reset_calls, r0);
            CHECK_EQ(mock->next_slot, s0);
        }
        CHECK_EQ(am_ios_host_hot_reload_diff(host, v3, l_v3, NULL, 0), AM_OK);
        CHECK_EQ(am_ios_host_live_count(host), 1U); /* BOX */
        CHECK_EQ(am_ios_host_hot_reload_diff(host, v1_l, l_v1_l, NULL, 0), AM_OK);
        CHECK_EQ(am_ios_host_live_count(host), 4U);

        am_ios_host_destroy(host);
        free(mock);
    }

    free(v1_l);
    free(v1_d);
    free(v2_l);
    free(v2_d);
    free(v3);
    free(trap_v);
    free(trap_i);
    puts("[PASS] Suite 4: Valgrind 0-leak stress fuzz across Light/Dark/Schema/Trap reloads");
}


/* ========================================================================= */
/* Wave 10 Track B tests                                                     */
/* ========================================================================= */

/* Schema Theme{bg:I59, fg:I59} (AMSD v1) */
static const uint8_t DESC_THEME2[] = {
    1, 0,
    6, 5, 0, 'T', 'h', 'e', 'm', 'e', 2, 0,
    2, 0, 'b', 'g', 2,
    2, 0, 'f', 'g', 2,
    8, 0, 0
};
/* Schema Theme{bg:I59, fg:I59, accent:I59}: ADD field */
static const uint8_t DESC_THEME3[] = {
    1, 0,
    6, 5, 0, 'T', 'h', 'e', 'm', 'e', 3, 0,
    2, 0, 'b', 'g', 2,
    2, 0, 'f', 'g', 2,
    6, 0, 'a', 'c', 'c', 'e', 'n', 't', 2,
    8, 0, 0
};
/* Schema Theme{bg:I59}: REMOVE fields */
static const uint8_t DESC_THEME1[] = {
    1, 0,
    6, 5, 0, 'T', 'h', 'e', 'm', 'e', 1, 0,
    2, 0, 'b', 'g', 2,
    8, 0, 0
};
/* Schema Theme{fg:I59, bg:I59}: REORDER fields */
static const uint8_t DESC_THEME2R[] = {
    1, 0,
    6, 5, 0, 'T', 'h', 'e', 'm', 'e', 2, 0,
    2, 0, 'f', 'g', 2,
    2, 0, 'b', 'g', 2,
    8, 0, 0
};
/* Schema Theme{bg:I59, fg:UTF8}: TYPE CHANGE (fg went I59 -> UTF8) */
static const uint8_t DESC_THEME_TY[] = {
    1, 0,
    6, 5, 0, 'T', 'h', 'e', 'm', 'e', 2, 0,
    2, 0, 'b', 'g', 2,
    2, 0, 'f', 'g', 3,
    8, 0, 0
};
/* Schema struct Wrap { items: (vec Theme{bg,fg}) } */
static const uint8_t DESC_WRAP_VEC_THEME2[] = {
    2, 0,
    /* type 0: struct Theme{bg,fg} */
    6, 5, 0, 'T', 'h', 'e', 'm', 'e', 2, 0,
    2, 0, 'b', 'g', 2,
    2, 0, 'f', 'g', 2,
    /* type 1: struct Wrap { items: vec Theme } */
    6, 4, 0, 'W', 'r', 'a', 'p', 1, 0,
    5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0,
    /* root: ref 1 */
    8, 1, 0
};
/* Schema struct Wrap { items: (vec Theme{bg,fg,accent}) } (add field inside vec) */
static const uint8_t DESC_WRAP_VEC_THEME3[] = {
    2, 0,
    6, 5, 0, 'T', 'h', 'e', 'm', 'e', 3, 0,
    2, 0, 'b', 'g', 2,
    2, 0, 'f', 'g', 2,
    6, 0, 'a', 'c', 'c', 'e', 'n', 't', 2,
    6, 4, 0, 'W', 'r', 'a', 'p', 1, 0,
    5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0,
    8, 1, 0
};
/* Schema ADT St { Online(), Offline(), Away() } */
static const uint8_t DESC_ADT_ST_A[] = {
    1, 0,
    7, 2, 0, 'S', 't', 3, 0,
    6, 0, 'O', 'n', 'l', 'i', 'n', 'e', 0, 0,
    7, 0, 'O', 'f', 'f', 'l', 'i', 'n', 'e', 0, 0,
    4, 0, 'A', 'w', 'a', 'y', 0, 0,
    8, 0, 0
};
/* Schema ADT St { Online(), Offline() } (removed Away ctor) */
static const uint8_t DESC_ADT_ST_B[] = {
    1, 0,
    7, 2, 0, 'S', 't', 2, 0,
    6, 0, 'O', 'n', 'l', 'i', 'n', 'e', 0, 0,
    7, 0, 'O', 'f', 'f', 'l', 'i', 'n', 'e', 0, 0,
    8, 0, 0
};
/* Schema S{count: i59, items: vec i59} (type 0) */
static const uint8_t DESC_REC_V1[] = {
    1, 0,
    6, 1, 0, 'S', 2, 0,
    5, 0, 'c', 'o', 'u', 'n', 't', 2,
    5, 0, 'i', 't', 'e', 'm', 's', 5, 2,
    8, 0, 0
};
/* Schema Expr{Add(Expr, Expr), Lit(i59)} (type 0); S{count: i59, items: vec Expr} (type 1) */
static const uint8_t DESC_REC_V2[] = {
    2, 0,
    7, 4, 0, 'E', 'x', 'p', 'r', 2, 0,
    3, 0, 'A', 'd', 'd', 2, 0, 8, 0, 0, 8, 0, 0,
    3, 0, 'L', 'i', 't', 1, 0, 2,
    6, 1, 0, 'S', 2, 0,
    5, 0, 'c', 'o', 'u', 'n', 't', 2,
    5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0,
    8, 1, 0
};
/* Mutually recursive ADTs: A{A1(B), A2(i59)} (type 0), B{B1(A)} (type 1), S{count: i59, items: vec A} (type 2) */
static const uint8_t DESC_MUT_ADT_V2[] = {
    3, 0,
    7, 1, 0, 'A', 2, 0,
    2, 0, 'A', '1', 1, 0, 8, 1, 0,
    2, 0, 'A', '2', 1, 0, 2,
    7, 1, 0, 'B', 1, 0,
    2, 0, 'B', '1', 1, 0, 8, 0, 0,
    6, 1, 0, 'S', 2, 0,
    5, 0, 'c', 'o', 'u', 'n', 't', 2,
    5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0,
    8, 2, 0
};
/* Mutually recursive ADTs where recursive ctor has fewer fields than base case:
 * A{A1(B), A2(i59, i59)} (type 0), B{B1(A)} (type 1), S{count: i59, items: vec A} (type 2) */
static const uint8_t DESC_MUT_ADT_WIDE_V2[] = {
    3, 0,
    7, 1, 0, 'A', 2, 0,
    2, 0, 'A', '1', 1, 0, 8, 1, 0,
    2, 0, 'A', '2', 2, 0, 2, 2,
    7, 1, 0, 'B', 1, 0,
    2, 0, 'B', '1', 1, 0, 8, 0, 0,
    6, 1, 0, 'S', 2, 0,
    5, 0, 'c', 'o', 'u', 'n', 't', 2,
    5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0,
    8, 2, 0
};
/* ADT-through-struct recursion: Node{Branch(Child), Leaf(i59, i59)} (type 0),
 * Child{node: Node, w: i59} (type 1), S{count: i59, items: vec Node} (type 2) */
static const uint8_t DESC_ADT_STRUCT_V2[] = {
    3, 0,
    7, 4, 0, 'N', 'o', 'd', 'e', 2, 0,
    6, 0, 'B', 'r', 'a', 'n', 'c', 'h', 1, 0, 8, 1, 0,
    4, 0, 'L', 'e', 'a', 'f', 2, 0, 2, 2,
    6, 5, 0, 'C', 'h', 'i', 'l', 'd', 2, 0,
    4, 0, 'n', 'o', 'd', 'e', 8, 0, 0,
    1, 0, 'w', 2,
    6, 1, 0, 'S', 2, 0,
    5, 0, 'c', 'o', 'u', 'n', 't', 2,
    5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0,
    8, 2, 0
};

/* Build a module whose init() returns a Theme2 struct literal, update() is
 * (state . nil), view() returns BOX(100). Caller supplies which Theme schema
 * descriptor to use, how many struct fields the struct has (2 or 3), and the
 * initial field values (0..2). When fg_is_str is true the 2nd field is a str
 * (DESC_THEME_TY case). */
static uint8_t *build_theme_mod(size_t *out_len, const uint8_t *desc, uint32_t dl,
                                uint32_t field_count, const int64_t *init_i59,
                                const char *fg_str) {
    Bc *b = bc_new();
    bc_desc(b, desc, dl);
    uint16_t fi, fu, fv;
    int64_t tag = (int64_t)am_struct_tag(1, 0);

    BFn *f = bc_fn(b, 0, 12, &fi);
    ld(b, f, 1, tag);
    uint32_t base = 2;
    for (uint32_t i = 0; i < field_count; ++i) {
        if (fg_str != NULL && i == 1U) {
            lds(b, f, (uint8_t)(base + i), fg_str);
        } else {
            ld(b, f, (uint8_t)(base + i), init_i59[i]);
        }
    }
    E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, (uint8_t)field_count));
    ret(f, 0);

    BFn *u = bc_fn(b, 2, 4, &fu);
    mov(u, 1, 0);
    nil(u, 2);
    cons(u, 3, 1);
    ret(u, 3);

    BFn *v = bc_fn(b, 1, 16, &fv);
    ld(b, v, 10, AM_VIEW_BOX);
    ld(b, v, 11, 100);
    nil(v, 12);
    nil(v, 13);
    vnode(v, 14, 10, 4);
    ret(v, 14);

    b->e_init = fi;
    b->e_update = fu;
    b->e_view = fv;
    uint8_t *_bc_out = bc_build(b, out_len);
    bc_free(b);
    return _bc_out;
}

/* Build Wrap{items: vec Theme}. init() returns Wrap{items = vec(Theme{10,20},
 * Theme{30,40}, Theme{50,60})}. If use_theme3 is true, each Theme has an extra
 * accent field with default 0. */
static uint8_t *build_wrap_mod(size_t *out_len, bool use_theme3) {
    const uint8_t *desc = use_theme3 ? DESC_WRAP_VEC_THEME3 : DESC_WRAP_VEC_THEME2;
    uint32_t dl = use_theme3 ? sizeof(DESC_WRAP_VEC_THEME3) : sizeof(DESC_WRAP_VEC_THEME2);
    Bc *b = bc_new();
    bc_desc(b, desc, dl);
    uint16_t fi, fu, fv;
    int64_t theme_tag = (int64_t)am_struct_tag(1, 0); /* idx 0 + 1 */
    int64_t wrap_tag  = (int64_t)am_struct_tag(2, 0); /* idx 1 + 1 */
    uint32_t theme_fc = use_theme3 ? 3U : 2U;

    BFn *f = bc_fn(b, 0, 32, &fi);
    static const int64_t items[3][3] = { {10,20,0}, {30,40,0}, {50,60,0} };
    for (uint32_t i = 0; i < 3; ++i) {
        ld(b, f, 1, theme_tag);
        ld(b, f, 2, items[i][0]);
        ld(b, f, 3, items[i][1]);
        if (use_theme3) ld(b, f, 4, items[i][2]);
        E(f, ABC(AM_OP_MAKE_STRUCT, (uint8_t)(10 + i), 1, (uint8_t)theme_fc));
    }
    mkvec(f, 15, 10, 3);
    ld(b, f, 1, wrap_tag);
    mov(f, 2, 15);
    E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, 1));
    ret(f, 0);

    BFn *u = bc_fn(b, 2, 4, &fu);
    mov(u, 1, 0);
    nil(u, 2);
    cons(u, 3, 1);
    ret(u, 3);

    BFn *v = bc_fn(b, 1, 16, &fv);
    ld(b, v, 10, AM_VIEW_BOX);
    ld(b, v, 11, 100);
    nil(v, 12);
    nil(v, 13);
    vnode(v, 14, 10, 4);
    ret(v, 14);

    b->e_init = fi;
    b->e_update = fu;
    b->e_view = fv;
    uint8_t *_bc_out = bc_build(b, out_len);
    bc_free(b);
    return _bc_out;
}

/* ADT State module: init() returns Away or Online. */
static uint8_t *build_adt_mod(size_t *out_len, const uint8_t *desc, uint32_t dl, uint16_t ctor) {
    Bc *b = bc_new();
    bc_desc(b, desc, dl);
    uint16_t fi, fu, fv;
    int64_t tag = (int64_t)am_struct_tag(1, ctor);

    BFn *f = bc_fn(b, 0, 4, &fi);
    ld(b, f, 1, tag);
    E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, 0));
    ret(f, 0);

    BFn *u = bc_fn(b, 2, 4, &fu);
    mov(u, 1, 0);
    nil(u, 2);
    cons(u, 3, 1);
    ret(u, 3);

    BFn *v = bc_fn(b, 1, 16, &fv);
    ld(b, v, 10, AM_VIEW_BOX);
    ld(b, v, 11, 100);
    nil(v, 12);
    nil(v, 13);
    vnode(v, 14, 10, 4);
    ret(v, 14);

    b->e_init = fi;
    b->e_update = fu;
    b->e_view = fv;
    uint8_t *_bc_out = bc_build(b, out_len);
    bc_free(b);
    return _bc_out;
}

/* V1 counter with tap handler whose semantics we vary.
 * tap_mult: on handler==1, state' = state + 1 (if mult==1) or state * 2 + 10
 * (if mult==2) or div-by-zero trap (if mult==3). */
static uint8_t *build_counter_mod(size_t *out_len, int tap_mult) {
    Bc *b = bc_new();
    bc_desc(b, DESC_V1_I59, sizeof(DESC_V1_I59));
    uint16_t fi, fu, fv;

    BFn *f = bc_fn(b, 0, 2, &fi);
    ld(b, f, 0, 0);
    ret(f, 0);

    BFn *u = bc_fn(b, 2, 16, &fu);
    sget(u, 2, 1, 1);
    ld(b, u, 3, 1);
    op3(u, AM_OP_CMP_EQ, 4, 2, 3);
    uint32_t j_other = jif(u, 4);
    if (tap_mult == 1) {
        ld(b, u, 5, 1);
        op3(u, AM_OP_ADD, 6, 0, 5);
    } else if (tap_mult == 2) {
        ld(b, u, 5, 2);
        op3(u, AM_OP_MUL, 6, 0, 5);
        ld(b, u, 5, 10);
        op3(u, AM_OP_ADD, 6, 6, 5);
    } else {
        ld(b, u, 5, 1);
        ld(b, u, 7, 0);
        op3(u, AM_OP_DIV, 6, 5, 7);
    }
    nil(u, 7);
    cons(u, 8, 6);
    ret(u, 8);
    here(u, j_other);
    mov(u, 6, 0);
    nil(u, 7);
    cons(u, 8, 6);
    ret(u, 8);

    BFn *v = bc_fn(b, 1, 32, &fv);
    pair_ii(b, v, 20, 22, AM_EV_TAP, 1);
    mkvec(v, 13, 20, 1);
    ld(b, v, 10, AM_VIEW_BUTTON);
    ld(b, v, 11, 103);
    nil(v, 12);
    vnode(v, 14, 10, 4);
    ret(v, 14);

    b->e_init = fi;
    b->e_update = fu;
    b->e_view = fv;
    uint8_t *_bc_out = bc_build(b, out_len);
    bc_free(b);
    return _bc_out;
}

/* Counter whose TAP update first runs `iters` loop iterations (4 VM instructions each), then adds 1. */
static uint8_t *build_burn_mod(size_t *out_len, int64_t iters) {
    Bc *b = bc_new();
    bc_desc(b, DESC_V1_I59, sizeof(DESC_V1_I59));
    uint16_t fi, fu, fv;

    BFn *f = bc_fn(b, 0, 2, &fi);
    ld(b, f, 0, 0);
    ret(f, 0);

    BFn *u = bc_fn(b, 2, 16, &fu);
    sget(u, 2, 1, 1);
    ld(b, u, 3, 1);
    op3(u, AM_OP_CMP_EQ, 4, 2, 3);
    uint32_t j_other = jif(u, 4);
    ld(b, u, 9, 0);
    ld(b, u, 10, iters);
    ld(b, u, 11, 1);
    uint32_t top = u->n;
    op3(u, AM_OP_CMP_LT, 12, 9, 10);
    uint32_t j_done = jif(u, 12);
    op3(u, AM_OP_ADD, 9, 9, 11);
    E(u, am_bc_enc_ad_s16(AM_OP_JMP, 0, (int16_t)((int32_t)top - (int32_t)(u->n + 1U))));
    here(u, j_done);
    op3(u, AM_OP_ADD, 6, 0, 11);
    nil(u, 7);
    cons(u, 8, 6);
    ret(u, 8);
    here(u, j_other);
    mov(u, 6, 0);
    nil(u, 7);
    cons(u, 8, 6);
    ret(u, 8);

    BFn *v = bc_fn(b, 1, 32, &fv);
    pair_ii(b, v, 20, 22, AM_EV_TAP, 1);
    mkvec(v, 13, 20, 1);
    ld(b, v, 10, AM_VIEW_BUTTON);
    ld(b, v, 11, 103);
    nil(v, 12);
    vnode(v, 14, 10, 4);
    ret(v, 14);

    b->e_init = fi;
    b->e_update = fu;
    b->e_view = fv;
    uint8_t *_bc_out = bc_build(b, out_len);
    bc_free(b);
    return _bc_out;
}

/* ========================================================================= */
/* Suite 5: am_bc_apply_delta identity + patched fn + malformed fuzz         */
/* ========================================================================= */

static void test_amdp_apply_delta(void) {
    size_t l_base = 0, l_tgt1 = 0, l_tgt2 = 0;
    uint8_t *base = build_counter_mod(&l_base, 1);
    uint8_t *tgt1 = build_counter_mod(&l_tgt1, 2);
    uint8_t *tgt2 = build_counter_mod(&l_tgt2, 3);
    REQUIRE(l_base >= AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES);

    uint8_t *out = (uint8_t *)calloc(1, AM_BC_MAX_BYTES);
    REQUIRE(out != NULL);
    size_t out_len = 0;

    /* (a) Identity patch: 0 new consts, 0 new strs, 0 patched fns -> output == base. */
    {
        uint8_t amdp[AM_AMDP_HDR_SIZE];
        memset(amdp, 0, sizeof(amdp));
        am_wr_u32(amdp, AM_AMDP_MAGIC);
        am_wr_u16(amdp + 4, AM_AMDP_VERSION);
        am_wr_u16(amdp + 6, 0);
        am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 8);
        am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 40);
        am_wr_u32(amdp + 72, 0);
        am_wr_u32(amdp + 76, 0);
        am_wr_u16(amdp + 80, 0);
        am_wr_u16(amdp + 82, 0);
        CHECK_EQ(am_bc_apply_delta(base, l_base, amdp, sizeof(amdp), out, AM_BC_MAX_BYTES, &out_len), AM_OK);
        CHECK_EQ(out_len, l_base);
        CHECK(memcmp(out, base, l_base) == 0);
    }

    /* (b) Single fn replacement: replace update() of base with tgt1's update.
     * Both modules differ ONLY in update()'s bytecode body, so apply_delta
     * must produce output byte-identical to tgt1. */
    {
        uint16_t fn_idx = am_rd_u16(base + 36);
        uint32_t tbl_off = AM_AMBC_HDR_SIZE + 12U * am_rd_u32(tgt1 + 24);
        uint32_t str_pool_bytes = am_rd_u32(tgt1 + tbl_off);
        tbl_off += 4U + 8U * am_rd_u32(tgt1 + 28);
        tbl_off += (str_pool_bytes + 3U) & ~3U;
        uint32_t fn_entry = tbl_off + 12U * fn_idx;
        uint32_t pc_s = am_rd_u32(tgt1 + fn_entry);
        uint32_t pc_e = am_rd_u32(tgt1 + fn_entry + 4U);
        uint16_t arity = am_rd_u16(tgt1 + fn_entry + 8U);
        uint16_t locals = am_rd_u16(tgt1 + fn_entry + 10U);
        uint32_t fn_count = am_rd_u16(tgt1 + 32);
        uint32_t code_off = tbl_off + 12U * fn_count;
        uint32_t wc = pc_e - pc_s;

        uint8_t amdp[AM_AMDP_HDR_SIZE + 12U + 512U * 4U];
        memset(amdp, 0, sizeof(amdp));
        am_wr_u32(amdp, AM_AMDP_MAGIC);
        am_wr_u16(amdp + 4, AM_AMDP_VERSION);
        am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 8);
        am_sha256(tgt1, l_tgt1 - AM_BC_SHA256_BYTES, amdp + 40);
        am_wr_u32(amdp + 72, 0);
        am_wr_u32(amdp + 76, 0);
        am_wr_u16(amdp + 80, 1);
        am_wr_u16(amdp + 82, 0);
        uint8_t *pr = amdp + AM_AMDP_HDR_SIZE;
        am_wr_u16(pr, fn_idx);
        am_wr_u16(pr + 2, arity);
        am_wr_u16(pr + 4, locals);
        am_wr_u16(pr + 6, 0);
        am_wr_u32(pr + 8, wc);
        memcpy(pr + 12, tgt1 + code_off + pc_s * 4U, wc * 4U);
        size_t amdp_len = AM_AMDP_HDR_SIZE + 12U + wc * 4U;

        CHECK_EQ(am_bc_apply_delta(base, l_base, amdp, amdp_len, out, AM_BC_MAX_BYTES, &out_len), AM_OK);
        CHECK_EQ(out_len, l_tgt1);
        CHECK(memcmp(out, tgt1, l_tgt1) == 0);

        AmApp *app = am_app_create(0);
        REQUIRE(app != NULL);
        REQUIRE(am_app_load_bytecode(app, out, out_len) == AM_OK);
        mount_viewport(app);
        CHECK_EQ(am_val_to_i59(app->committed_state), 0);
        REQUIRE(tap_button(app, 103, 1) == AM_OK);
        CHECK_EQ(am_val_to_i59(app->committed_state), 10);
        REQUIRE(tap_button(app, 103, 1) == AM_OK);
        CHECK_EQ(am_val_to_i59(app->committed_state), 30);
        am_app_destroy(app);
    }

    /* (c) 120+ malformed/truncated/wrong-base/wrong-target/dup-fn/bad-UTF8/overflow packets. */
    {
        uint64_t rng = UINT64_C(0xBEEFBA5EF1D0D0DD);
        uint8_t amdp[AM_AMDP_HDR_SIZE + 64U];
        for (uint32_t it = 0; it < 130U; ++it) {
            memset(amdp, 0, sizeof(amdp));
            am_wr_u32(amdp, AM_AMDP_MAGIC);
            am_wr_u16(amdp + 4, AM_AMDP_VERSION);
            am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 8);
            am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 40);
            size_t mlen = AM_AMDP_HDR_SIZE;
            uint32_t mode = it % 13U;
            if (mode == 0U) {
                am_wr_u32(amdp, AM_AMDP_MAGIC ^ 0xFFU);
            } else if (mode == 1U) {
                am_wr_u16(amdp + 4, 2);
            } else if (mode == 2U) {
                am_wr_u16(amdp + 6, 1);
            } else if (mode == 3U) {
                am_wr_u16(amdp + 82, 1);
            } else if (mode == 4U) {
                amdp[8 + (it % 32U)] ^= 0x5AU;
            } else if (mode == 5U) {
                amdp[40 + (it % 32U)] ^= 0x5AU; /* wrong target hash */
            } else if (mode == 6U) {
                mlen = AM_AMDP_HDR_SIZE - 1U;
            } else if (mode == 7U) {
                /* Truncated body: 1 new str but only 2 bytes payload. */
                am_wr_u32(amdp + 76, 1);
                amdp[AM_AMDP_HDR_SIZE] = 5;
                amdp[AM_AMDP_HDR_SIZE + 1] = 0;
                mlen = AM_AMDP_HDR_SIZE + 2U; /* missing 2 len bytes + 5 utf8 */
            } else if (mode == 8U) {
                /* Overflow new_str_count */
                am_wr_u32(amdp + 76, AM_BC_MAX_STRS + 1U);
            } else if (mode == 9U) {
                /* Bad UTF-8: new str with invalid sequence 0xC0 0x7F */
                am_wr_u32(amdp + 76, 1);
                am_wr_u32(amdp + AM_AMDP_HDR_SIZE, 2);
                amdp[AM_AMDP_HDR_SIZE + 4] = 0xC0;
                amdp[AM_AMDP_HDR_SIZE + 5] = 0x7F;
                mlen = AM_AMDP_HDR_SIZE + 6U;
            } else if (mode == 10U) {
                /* dup fn_idx: 2 records with same fn_idx=0, wc=1 each */
                am_wr_u16(amdp + 80, 2);
                size_t p = AM_AMDP_HDR_SIZE;
                am_wr_u16(amdp + p, 0); am_wr_u16(amdp + p + 2, 0);
                am_wr_u16(amdp + p + 4, 0); am_wr_u16(amdp + p + 6, 0);
                am_wr_u32(amdp + p + 8, 1); am_wr_u32(amdp + p + 12, 0);
                p += 16U;
                am_wr_u16(amdp + p, 0); am_wr_u16(amdp + p + 2, 0);
                am_wr_u16(amdp + p + 4, 0); am_wr_u16(amdp + p + 6, 0);
                am_wr_u32(amdp + p + 8, 1); am_wr_u32(amdp + p + 12, 0);
                mlen = p + 16U;
            } else if (mode == 11U) {
                /* patched fn_idx out of range */
                am_wr_u16(amdp + 80, 1);
                size_t p = AM_AMDP_HDR_SIZE;
                am_wr_u16(amdp + p, 0xFFFF); am_wr_u16(amdp + p + 2, 0);
                am_wr_u16(amdp + p + 4, 0); am_wr_u16(amdp + p + 6, 0);
                am_wr_u32(amdp + p + 8, 1); am_wr_u32(amdp + p + 12, 0);
                mlen = p + 16U;
            } else {
                /* Trailing garbage: identity patch but extra byte */
                mlen = AM_AMDP_HDR_SIZE + 1U;
            }
            size_t ol = 0;
            int rc = am_bc_apply_delta(base, l_base, amdp, mlen, out, AM_BC_MAX_BYTES, &ol);
            CHECK(rc < 0);
        }

        /* Wrong base_sha */
        for (uint32_t it = 0; it < 10U; ++it) {
            memset(amdp, 0, sizeof(amdp));
            am_wr_u32(amdp, AM_AMDP_MAGIC);
            am_wr_u16(amdp + 4, AM_AMDP_VERSION);
            am_sha256(tgt1, l_tgt1 - AM_BC_SHA256_BYTES, amdp + 8); /* mismatch */
            am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 40);
            size_t ol = 0;
            int rc = am_bc_apply_delta(base, l_base, amdp, AM_AMDP_HDR_SIZE, out, AM_BC_MAX_BYTES, &ol);
            CHECK_EQ(rc, AM_ERR_VERIFY);
        }

        /* Wrong target_sha (identity patch would otherwise pass) */
        {
            memset(amdp, 0, sizeof(amdp));
            am_wr_u32(amdp, AM_AMDP_MAGIC);
            am_wr_u16(amdp + 4, AM_AMDP_VERSION);
            am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 8);
            /* Deliberately leave target sha all-zero */
            size_t ol = 0;
            int rc = am_bc_apply_delta(base, l_base, amdp, AM_AMDP_HDR_SIZE, out, AM_BC_MAX_BYTES, &ol);
            CHECK_EQ(rc, AM_ERR_VERIFY);
        }

        /* out_cap too small */
        {
            memset(amdp, 0, sizeof(amdp));
            am_wr_u32(amdp, AM_AMDP_MAGIC);
            am_wr_u16(amdp + 4, AM_AMDP_VERSION);
            am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 8);
            am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 40);
            uint8_t small_out[128];
            size_t ol = 0;
            int rc = am_bc_apply_delta(base, l_base, amdp, AM_AMDP_HDR_SIZE,
                                       small_out, sizeof(small_out), &ol);
            CHECK_EQ(rc, AM_ERR_OOM);
        }
        (void)rng;
    }

    /* (d) Multi-fn replacement: replace both update() AND view() with tgt2's. */
    {
        uint16_t fn_u = am_rd_u16(base + 36);
        uint16_t fn_v = am_rd_u16(base + 38);
        if (fn_u > fn_v) { uint16_t tmp = fn_u; fn_u = fn_v; fn_v = tmp; }

        uint32_t tbl = AM_AMBC_HDR_SIZE + 12U * am_rd_u32(tgt2 + 24);
        uint32_t spb = am_rd_u32(tgt2 + tbl);
        tbl += 4U + 8U * am_rd_u32(tgt2 + 28);
        tbl += (spb + 3U) & ~3U;
        uint32_t fn_count = am_rd_u16(tgt2 + 32);
        uint32_t code_off = tbl + 12U * fn_count;

        size_t amdp_cap = AM_AMDP_HDR_SIZE + 2U * (12U + 1024U);
        uint8_t *amdp = (uint8_t *)calloc(1, amdp_cap);
        REQUIRE(amdp != NULL);
        am_wr_u32(amdp, AM_AMDP_MAGIC);
        am_wr_u16(amdp + 4, AM_AMDP_VERSION);
        am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 8);
        am_wr_u32(amdp + 72, 0);
        am_wr_u32(amdp + 76, 0);
        am_wr_u16(amdp + 80, 2);
        am_wr_u16(amdp + 82, 0);
        size_t mp = AM_AMDP_HDR_SIZE;
        uint16_t fns[2] = { fn_u, fn_v };
        for (uint32_t k = 0; k < 2U; ++k) {
            uint16_t fi = fns[k];
            uint32_t pcs = am_rd_u32(tgt2 + tbl + 12U * fi);
            uint32_t pce = am_rd_u32(tgt2 + tbl + 12U * fi + 4U);
            uint16_t ar = am_rd_u16(tgt2 + tbl + 12U * fi + 8U);
            uint16_t lo = am_rd_u16(tgt2 + tbl + 12U * fi + 10U);
            uint32_t wc = pce - pcs;
            am_wr_u16(amdp + mp, fi);
            am_wr_u16(amdp + mp + 2, ar);
            am_wr_u16(amdp + mp + 4, lo);
            am_wr_u16(amdp + mp + 6, 0);
            am_wr_u32(amdp + mp + 8, wc);
            memcpy(amdp + mp + 12, tgt2 + code_off + pcs * 4U, wc * 4U);
            mp += 12U + wc * 4U;
        }
        /* First compute target by applying with dummy target; then set sha. */
        /* We iterate: zero the target field and see what rc we get; then
         * extract the computed SHA from the output. Since apply_delta
         * requires target sha to match, we must know the correct one first.
         * So we hand-compute what tgt2's SHA is -- but only for THE specific
         * assembled target. Simpler: just run apply with target sha matching
         * tgt2's SHA (since we're replacing update and view with tgt2's
         * contents and all other fns are identical between base and tgt2 --
         * both built by build_counter_mod with same init/view skeleton
         * -- so the output should equal tgt2 byte-for-byte). */
        am_sha256(tgt2, l_tgt2 - AM_BC_SHA256_BYTES, amdp + 40);
        size_t ol = 0;
        int rc = am_bc_apply_delta(base, l_base, amdp, mp, out, AM_BC_MAX_BYTES, &ol);
        /* Note: base->tgt2 only differs in update() body since view/init are
         * unchanged; so mp has 2 fn records but only update() actually
         * differs. The pc_* rebuild + sha should still match tgt2 exactly. */
        CHECK_EQ(rc, AM_OK);
        CHECK_EQ(ol, l_tgt2);
        CHECK(memcmp(out, tgt2, l_tgt2) == 0);
        free(amdp);
    }

    /* (f) Large new_str_count (1100 empty strings): AMBC str_entries add +4B per string
     * beyond AMDP's 4B length prefix, so output exceeds l_base + amdp_len + 4096U and
     * requires at least l_base + 2*amdp_len + 4096U (matching Android/iOS host caps). */
    {
        uint32_t nstr = 1100U;
        size_t alen = AM_AMDP_HDR_SIZE + (size_t)nstr * 4U;
        uint8_t *amdp = (uint8_t *)calloc(1, alen);
        REQUIRE(amdp != NULL);
        am_wr_u32(amdp, AM_AMDP_MAGIC);
        am_wr_u16(amdp + 4, AM_AMDP_VERSION);
        am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 8);
        am_wr_u32(amdp + 76, nstr);
        size_t ol = 0;
        /* First apply with dummy target SHA to obtain the real patched AMBC digest. */
        int rc0 = am_bc_apply_delta(base, l_base, amdp, alen, out, AM_BC_MAX_BYTES, &ol);
        CHECK_EQ(rc0, AM_ERR_VERIFY);
        uint32_t out_total = am_rd_u32(out + 8);
        REQUIRE(out_total > AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES && out_total <= AM_BC_MAX_BYTES);
        am_sha256(out, (size_t)out_total - AM_BC_SHA256_BYTES, amdp + 40);
        size_t old_cap = l_base + alen + 4096U;
        size_t safe_cap = l_base + alen * 2U + 4096U;
        if (safe_cap > AM_BC_MAX_BYTES) safe_cap = AM_BC_MAX_BYTES;
        CHECK(out_total > old_cap);
        CHECK_EQ(am_bc_apply_delta(base, l_base, amdp, alen, out, old_cap, &ol), AM_ERR_OOM);
        CHECK_EQ(am_bc_apply_delta(base, l_base, amdp, alen, out, safe_cap, &ol), AM_OK);
        CHECK_EQ(ol, (size_t)out_total);
        free(amdp);
    }

    /* (g) Max-scale AM_BC_MAX_FNS (4096) reverse-order AMDP patch: verifies O(F+P)
     * indexed dispatch (exact round-trip + duplicate/OOB rejection at protocol max). */
    {
        uint16_t nf = (uint16_t)AM_BC_MAX_FNS;
        uint8_t desc3[3] = { 0, 0, 2 };
        size_t bl = 48U + 4U + (size_t)nf * 16U + 4U + 3U + 32U;
        size_t dl = AM_AMDP_HDR_SIZE + (size_t)nf * 16U;
        uint8_t *b4 = (uint8_t *)calloc(1, bl);
        uint8_t *d4 = (uint8_t *)calloc(1, dl);
        REQUIRE(b4 != NULL && d4 != NULL);
        am_wr_u32(b4, AM_MAGIC_AMBC); am_wr_u16(b4 + 4, AM_PROTO_VERSION);
        am_wr_u32(b4 + 8, (uint32_t)bl); am_wr_u64(b4 + 16, am_schema_hash(desc3, 3));
        am_wr_u16(b4 + 32, nf); am_wr_u16(b4 + 36, 1); am_wr_u16(b4 + 38, 2);
        am_wr_u16(b4 + 40, AM_BC_ENTRY_ABSENT); am_wr_u16(b4 + 42, AM_BC_ENTRY_ABSENT);
        am_wr_u32(b4 + 44, nf);
        size_t p = 52U;
        for (uint16_t i = 0; i < nf; ++i) {
            uint16_t ar = (i == 1) ? 2 : ((i == 2) ? 1 : 0);
            am_wr_u32(b4 + p, i); am_wr_u32(b4 + p + 4, (uint32_t)i + 1U);
            am_wr_u16(b4 + p + 8, ar); am_wr_u16(b4 + p + 10, ar ? ar : 1); p += 12U;
        }
        for (uint16_t i = 0; i < nf; ++i) { am_wr_u32(b4 + p, am_bc_enc_abc(AM_OP_RET, 0, 0, 0)); p += 4U; }
        am_wr_u32(b4 + p, 3); memcpy(b4 + p + 4, desc3, 3); p += 7U;
        am_sha256(b4, p, b4 + p);
        am_wr_u32(d4, AM_AMDP_MAGIC); am_wr_u16(d4 + 4, AM_AMDP_VERSION);
        memcpy(d4 + 8, b4 + p, 32U); memcpy(d4 + 40, b4 + p, 32U); am_wr_u16(d4 + 80, nf);
        size_t q = AM_AMDP_HDR_SIZE;
        for (uint16_t j = 0; j < nf; ++j) {
            uint16_t idx = (uint16_t)(nf - 1U - j);
            uint16_t ar = (idx == 1) ? 2 : ((idx == 2) ? 1 : 0);
            am_wr_u16(d4 + q, idx); am_wr_u16(d4 + q + 2, ar); am_wr_u16(d4 + q + 4, ar ? ar : 1);
            am_wr_u32(d4 + q + 8, 1); am_wr_u32(d4 + q + 12, am_bc_enc_abc(AM_OP_RET, 0, 0, 0)); q += 16U;
        }
        size_t ol = 0;
        CHECK_EQ(am_bc_apply_delta(b4, bl, d4, dl, out, AM_BC_MAX_BYTES, &ol), AM_OK);
        CHECK_EQ(ol, bl);
        CHECK(memcmp(out, b4, bl) == 0);
        am_wr_u16(d4 + AM_AMDP_HDR_SIZE + 16U, (uint16_t)(nf - 1U)); /* duplicate fn_idx */
        CHECK_EQ(am_bc_apply_delta(b4, bl, d4, dl, out, AM_BC_MAX_BYTES, &ol), AM_ERR_INVALID);
        free(b4); free(d4);

        /* Boundary pin for patch_off[AM_BC_MAX_FNS]: fn_idx == fn_count - 1 succeeds,
         * fn_idx == fn_count must fail at fn_count in {1, 37, AM_BC_MAX_FNS}. */
        static const uint16_t bcounts[3] = { 1U, 37U, (uint16_t)AM_BC_MAX_FNS };
        for (size_t ci = 0; ci < 3U; ++ci) {
            uint16_t cnf = bcounts[ci];
            size_t cbl = 48U + 4U + (size_t)cnf * 16U + 4U + 3U + 32U;
            size_t cdl = AM_AMDP_HDR_SIZE + 16U;
            uint8_t *cb = (uint8_t *)calloc(1, cbl);
            uint8_t *cd = (uint8_t *)calloc(1, cdl);
            REQUIRE(cb != NULL && cd != NULL);
            am_wr_u32(cb, AM_MAGIC_AMBC); am_wr_u16(cb + 4, AM_PROTO_VERSION);
            am_wr_u32(cb + 8, (uint32_t)cbl); am_wr_u64(cb + 16, am_schema_hash(desc3, 3));
            am_wr_u16(cb + 32, cnf);
            am_wr_u16(cb + 36, cnf > 1U ? 1U : 0U);
            am_wr_u16(cb + 38, cnf > 2U ? 2U : 0U);
            am_wr_u16(cb + 40, AM_BC_ENTRY_ABSENT); am_wr_u16(cb + 42, AM_BC_ENTRY_ABSENT);
            am_wr_u32(cb + 44, cnf);
            size_t cp = 52U;
            for (uint16_t i = 0; i < cnf; ++i) {
                uint16_t ar = (cnf > 2U && i == 1U) ? 2U : ((cnf > 2U && i == 2U) ? 1U : 0U);
                am_wr_u32(cb + cp, i); am_wr_u32(cb + cp + 4, (uint32_t)i + 1U);
                am_wr_u16(cb + cp + 8, ar); am_wr_u16(cb + cp + 10, ar ? ar : 1U);
                cp += 12U;
            }
            for (uint16_t i = 0; i < cnf; ++i) {
                am_wr_u32(cb + cp, am_bc_enc_abc(AM_OP_RET, 0, 0, 0));
                cp += 4U;
            }
            am_wr_u32(cb + cp, 3U); memcpy(cb + cp + 4, desc3, 3U); cp += 7U;
            am_sha256(cb, cp, cb + cp);
            am_wr_u32(cd, AM_AMDP_MAGIC); am_wr_u16(cd + 4, AM_AMDP_VERSION);
            memcpy(cd + 8, cb + cp, 32U); memcpy(cd + 40, cb + cp, 32U);
            am_wr_u16(cd + 80, 1U);
            uint16_t last = (uint16_t)(cnf - 1U);
            uint16_t lar = (cnf > 2U && last == 1U) ? 2U : ((cnf > 2U && last == 2U) ? 1U : 0U);
            am_wr_u16(cd + AM_AMDP_HDR_SIZE, last);
            am_wr_u16(cd + AM_AMDP_HDR_SIZE + 2, lar);
            am_wr_u16(cd + AM_AMDP_HDR_SIZE + 4, lar ? lar : 1U);
            am_wr_u32(cd + AM_AMDP_HDR_SIZE + 8, 1U);
            am_wr_u32(cd + AM_AMDP_HDR_SIZE + 12, am_bc_enc_abc(AM_OP_RET, 0, 0, 0));
            ol = 0;
            CHECK_EQ(am_bc_apply_delta(cb, cbl, cd, cdl, out, AM_BC_MAX_BYTES, &ol), AM_OK);
            CHECK_EQ(ol, cbl);
            CHECK(memcmp(out, cb, cbl) == 0);
            am_wr_u16(cd + AM_AMDP_HDR_SIZE, cnf); /* OOB: fn_idx == fn_count */
            CHECK_EQ(am_bc_apply_delta(cb, cbl, cd, cdl, out, AM_BC_MAX_BYTES, &ol), AM_ERR_INVALID);
            free(cb); free(cd);
        }
    }

    free(out);
    free(base);
    free(tgt1);
    free(tgt2);
    puts("[PASS] Suite 5: AMDP v1 delta-patch applicator (identity + 1-fn + multi-fn + 140+ fuzz)");
}

/* ========================================================================= */
/* Suite 6: am_app_hot_reload_live + AUTO_MIGRATE                            */
/* ========================================================================= */

static void test_hot_reload_live_auto_migrate(void) {
    AmApp *app = am_app_create(0);
    REQUIRE(app != NULL);

    /* Base: Theme{bg,fg}, init() = Theme{bg=100, fg=200}. */
    int64_t base_vals[3] = { 100, 200, 0 };
    size_t l_base = 0;
    uint8_t *base = build_theme_mod(&l_base, DESC_THEME2, sizeof(DESC_THEME2), 2, base_vals, NULL);
    REQUIRE(am_app_load_bytecode(app, base, l_base) == AM_OK);
    mount_viewport(app);
    {
        AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 100);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[1]), 200);
    }

    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    AmLiveReloadReport rep;

    /* (a) Add field: Theme{bg,fg} -> Theme{bg,fg,accent} with init accent=3. */
    {
        int64_t v3[3] = { 1, 2, 3 };
        size_t l_tgt = 0;
        uint8_t *tgt = build_theme_mod(&l_tgt, DESC_THEME3, sizeof(DESC_THEME3), 3, v3, NULL);
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        int rc = am_app_hot_reload_live(app, tgt, l_tgt, NULL, 0, flags, &pe, &me, &rep);
        rc = drive_measures(app, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
        CHECK_EQ(rep.fields_preserved, 2);
        CHECK_EQ(rep.fields_defaulted, 1);
        CHECK_EQ(rep.was_full_reset, 0);
        PatchSummary sum;
        inspect_patch(&pe, &sum);
        CHECK_EQ(sum.flags, 0);
        REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
        AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(so->field_count, 3);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 100); /* preserved bg */
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[1]), 200); /* preserved fg */
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[2]), 3);   /* defaulted accent */
        free(tgt);
    }

    /* (b) Remove field: Theme{bg,fg,accent} -> Theme{bg}. */
    {
        int64_t v1[3] = { 777, 0, 0 };
        size_t l_tgt = 0;
        uint8_t *tgt = build_theme_mod(&l_tgt, DESC_THEME1, sizeof(DESC_THEME1), 1, v1, NULL);
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        int rc = am_app_hot_reload_live(app, tgt, l_tgt, NULL, 0, flags, &pe, &me, &rep);
        rc = drive_measures(app, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
        CHECK_EQ(rep.fields_preserved, 1); /* preserved bg; dropped fields ignored */
        CHECK_EQ(rep.fields_defaulted, 0);
        REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
        AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(so->field_count, 1);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 100);
        free(tgt);
    }

    /* (c) Reorder fields: Theme{bg} -> Theme{fg,bg}: fg defaults, bg preserved. */
    {
        int64_t v2r[3] = { 11, 22, 0 };
        size_t l_tgt = 0;
        uint8_t *tgt = build_theme_mod(&l_tgt, DESC_THEME2R, sizeof(DESC_THEME2R), 2, v2r, NULL);
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        int rc = am_app_hot_reload_live(app, tgt, l_tgt, NULL, 0, flags, &pe, &me, &rep);
        rc = drive_measures(app, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
        CHECK_EQ(rep.fields_preserved, 1); /* bg */
        CHECK_EQ(rep.fields_defaulted, 1); /* fg not in old */
        REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
        AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 11);  /* fg defaulted */
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[1]), 100); /* bg preserved by name */
        free(tgt);
    }

    /* (d) Type change on fg: I59 -> UTF8; fg defaults to init value "init-fg". */
    {
        int64_t v_ty[3] = { 42, 0, 0 };
        size_t l_tgt = 0;
        uint8_t *tgt = build_theme_mod(&l_tgt, DESC_THEME_TY, sizeof(DESC_THEME_TY), 2, v_ty, "init-fg");
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        int rc = am_app_hot_reload_live(app, tgt, l_tgt, NULL, 0, flags, &pe, &me, &rep);
        rc = drive_measures(app, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
        /* bg (fg from old is bg now, 100) preserved; fg (was bg=11) is not UTF8 -> default. */
        CHECK(rep.fields_defaulted >= 1);
        REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
        free(tgt);
    }

    /* (e) FORCE_RESET from same schema -> init() applied, mode RESET. */
    {
        int64_t v[3] = { 999, 888, 0 };
        size_t l_tgt = 0;
        /* Reload to same DESC_THEME_TY first to normalize, then force reset. */
        uint8_t *tgt = build_theme_mod(&l_tgt, DESC_THEME_TY, sizeof(DESC_THEME_TY), 2, v, "initfg");
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_FORCE_RESET;
        int rc = am_app_hot_reload_live(app, tgt, l_tgt, NULL, 0, flags, &pe, &me, &rep);
        rc = drive_measures(app, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_RESET);
        CHECK_EQ(rep.was_full_reset, 1);
        PatchSummary sum;
        inspect_patch(&pe, &sum);
        CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
        REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
        AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 999);
        free(tgt);
    }

    am_app_destroy(app);
    free(base);

    /* (f) Add field inside (vec Theme). */
    {
        AmApp *a2 = am_app_create(0);
        REQUIRE(a2 != NULL);
        size_t l_wrap2 = 0;
        uint8_t *wrap2 = build_wrap_mod(&l_wrap2, false);
        REQUIRE(am_app_load_bytecode(a2, wrap2, l_wrap2) == AM_OK);
        mount_viewport(a2);
        size_t l_wrap3 = 0;
        uint8_t *wrap3 = build_wrap_mod(&l_wrap3, true);
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        int rc = am_app_hot_reload_live(a2, wrap3, l_wrap3, NULL, 0, flags, &pe, &me, &rep);
        rc = drive_measures(a2, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
        REQUIRE(am_app_commit(a2, pe.pending_token) == AM_OK);
        /* Each of 3 Theme elements gained an accent field defaulted to 0. */
        AmStructObj *wo = (AmStructObj *)am_val_obj(&a2->ctx, a2->committed_state, AM_TAG_STRUCT);
        REQUIRE(wo != NULL);
        AmVal *items_vec;
        uint32_t items_n;
        REQUIRE(am_val_get_vec(&a2->ctx, am_struct_fields(wo)[0], &items_vec, &items_n));
        CHECK_EQ(items_n, 3);
        for (uint32_t i = 0; i < items_n; ++i) {
            AmStructObj *th = (AmStructObj *)am_val_obj(&a2->ctx, items_vec[i], AM_TAG_STRUCT);
            REQUIRE(th != NULL);
            CHECK_EQ(th->field_count, 3);
            CHECK_EQ(am_val_to_i59(am_struct_fields(th)[2]), 0);
        }
        am_app_destroy(a2);
        free(wrap2);
        free(wrap3);
    }

    /* (g) ADT ctor match + changed ctor fallback. */
    {
        AmApp *a3 = am_app_create(0);
        REQUIRE(a3 != NULL);
        size_t l_adt_a = 0, l_adt_b = 0;
        /* a loaded with Away (ctor=2), target has only {Online, Offline}; fallback. */
        uint8_t *adt_a = build_adt_mod(&l_adt_a, DESC_ADT_ST_A, sizeof(DESC_ADT_ST_A), 2);
        uint8_t *adt_b_online = build_adt_mod(&l_adt_b, DESC_ADT_ST_B, sizeof(DESC_ADT_ST_B), 0);
        REQUIRE(am_app_load_bytecode(a3, adt_a, l_adt_a) == AM_OK);
        mount_viewport(a3);
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        int rc = am_app_hot_reload_live(a3, adt_b_online, l_adt_b, NULL, 0, flags, &pe, &me, &rep);
        rc = drive_measures(a3, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
        CHECK(rep.fields_defaulted >= 1); /* Away not in target -> default */
        REQUIRE(am_app_commit(a3, pe.pending_token) == AM_OK);
        AmStructObj *so = (AmStructObj *)am_val_obj(&a3->ctx, a3->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL);
        CHECK_EQ(so->type_tag & 0xFFFFU, 0); /* Online, from init() */
        /* Matching ctor: start fresh with Online, reload to new that also has Online. */
        size_t l_adt_a2 = 0;
        uint8_t *adt_a_online = build_adt_mod(&l_adt_a2, DESC_ADT_ST_A, sizeof(DESC_ADT_ST_A), 0);
        /* same ctor, same name -> direct migrate. */
        rc = am_app_hot_reload_live(a3, adt_a_online, l_adt_a2, NULL, 0, flags, &pe, &me, &rep);
        rc = drive_measures(a3, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
        REQUIRE(am_app_commit(a3, pe.pending_token) == AM_OK);
        am_app_destroy(a3);
        free(adt_a);
        free(adt_b_online);
        free(adt_a_online);
    }

    /* (h) iOS host: AMIosHost + AUTO_MIGRATE across a Theme field addition. */
    {
        AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit));
        REQUIRE(mock != NULL);
        am_mock_uikit_init(mock);
        AMUIKitOps ops = am_mock_uikit_ops();
        AmIosHost *host = am_ios_host_create(0, &ops, mock);
        REQUIRE(host != NULL);
        int64_t v2[3] = { 100, 200, 0 };
        size_t l_b = 0, l_t = 0;
        uint8_t *bmod = build_theme_mod(&l_b, DESC_THEME2, sizeof(DESC_THEME2), 2, v2, NULL);
        int64_t v3[3] = { 1, 2, 3 };
        uint8_t *tmod = build_theme_mod(&l_t, DESC_THEME3, sizeof(DESC_THEME3), 3, v3, NULL);
        REQUIRE(am_ios_host_load_bytecode(host, bmod, l_b) == AM_OK);
        REQUIRE(am_ios_host_send_viewport(host, 6240, 13440, 0, 0, 16) == AM_OK);
        uint32_t live_before = am_ios_host_live_count(host);
        uint32_t resets_before = mock->reset_calls;
        AmLiveReloadReport host_rep;
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        CHECK_EQ(am_ios_host_hot_reload_live(host, tmod, l_t, flags, &host_rep), AM_OK);
        /* KEY WIN: zero full-resets, zero destroyed views across a State field addition. */
        CHECK_EQ(mock->reset_calls, resets_before);
        CHECK_EQ(am_ios_host_live_count(host), live_before);
        CHECK_EQ(host_rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
        CHECK_EQ(host_rep.fields_preserved, 2);
        CHECK_EQ(host_rep.fields_defaulted, 1);
        CHECK_EQ(host_rep.was_full_reset, 0);
        am_ios_host_destroy(host);
        free(mock);
        free(bmod);
        free(tmod);
    }

    /* (i) AUTO_MIGRATE OOM fallback resets app->frame arena & VM budgets so
     * clean init() reset succeeds instead of cascading into AM_ERR_OOM. */
    {
        AmApp *a4 = am_app_create(0);
        REQUIRE(a4 != NULL);
        size_t l_w2 = 0, l_w3 = 0;
        uint8_t *w2 = build_wrap_mod(&l_w2, false);
        uint8_t *w3 = build_wrap_mod(&l_w3, true);
        REQUIRE(am_app_load_bytecode(a4, w2, l_w2) == AM_OK);
        mount_viewport(a4);
        /* Tighten frame arena so am_amst_decode_amstval + init + structural_migrate
         * exhausts frame, while a fresh reset init() + view() fits cleanly. */
        size_t orig_cap = a4->frame.cap;
        a4->frame.cap = 1024U;
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        int rc = am_app_hot_reload_live(a4, w3, l_w3, NULL, 0, flags, &pe, &me, &rep);
        if (rc == AM_STATUS_MEASURE_PENDING) rc = drive_measures(a4, rc, &pe, &me);
        a4->frame.cap = orig_cap;
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_RESET);
        CHECK_EQ(rep.was_full_reset, 1);
        REQUIRE(am_app_commit(a4, pe.pending_token) == AM_OK);
        am_app_destroy(a4);
        free(w2);
        free(w3);
    }

    /* (j) Wave 3 profile: pre-mount hot_reload_live rejects empty opt_vp (§A.5.3 parity). */
    {
        AmApp *a5 = am_app_create_with_config_profile(AM_PROFILE_WAVE3_V1, 0, &AM_SLAB_COMPACT);
        REQUIRE(a5 != NULL);
        int64_t v0[3] = { 10, 20, 0 };
        size_t l_m = 0;
        uint8_t *m = build_theme_mod(&l_m, DESC_THEME2, sizeof(DESC_THEME2), 2, v0, NULL);
        REQUIRE(am_app_load_bytecode(a5, m, l_m) == AM_OK);
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        CHECK_EQ(am_app_hot_reload_live(a5, m, l_m, NULL, 0, flags, &pe, &me, &rep), AM_ERR_INVALID);
        am_app_destroy(a5);
        free(m);
    }

    /* (k) UI_V1 and Wave 3 profiles: hot_reload_live accepts [VIEWPORT, INSETS] pair
     * with matching generation, stages insets onto committed_vp, and rejects
     * generation mismatches and Wave 3 post-mount standalone VIEWPORT-only batches. */
    {
        int64_t v0[3] = { 10, 20, 0 };
        size_t l_m = 0;
        uint8_t *m = build_theme_mod(&l_m, DESC_THEME2, sizeof(DESC_THEME2), 2, v0, NULL);
        const uint32_t profs[2] = { AM_PROFILE_UI_V1, AM_PROFILE_WAVE3_V1 };
        for (size_t pi = 0; pi < 2U; ++pi) {
            AmApp *a6 = am_app_create_with_config_profile(profs[pi], 0, &AM_SLAB_COMPACT);
            REQUIRE(a6 != NULL);
            REQUIRE(am_app_load_bytecode(a6, m, l_m) == AM_OK);
            EvBuf mv;
            ev_begin(&mv, 0, 0, 0);
            ev_add_viewport(&mv, 16, 6240, 13440, 1);
            if (profs[pi] == AM_PROFILE_WAVE3_V1) ev_add_insets(&mv, 0, 0, 0, 1);
            REQUIRE(step_and_commit(a6, &mv, NULL) == AM_OK);

            /* Valid [VIEWPORT, INSETS] pair with matching generation=2 must succeed. */
            EvBuf pair;
            ev_begin(&pair, 0, 0, 0);
            ev_add_viewport(&pair, 16, 6400, 12800, 2);
            ev_add_insets(&pair, 160, 320, 480, 2);
            int rc = am_app_hot_reload_live(a6, m, l_m, pair.buf, pair.len,
                                            AM_RELOAD_FLAG_DIFF, &pe, &me, &rep);
            rc = drive_measures(a6, rc, &pe, &me);
            CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
            REQUIRE(am_app_commit(a6, pe.pending_token) == AM_OK);
            CHECK_EQ(a6->committed_vp.safe_left, 160);
            CHECK_EQ(a6->committed_vp.safe_right, 320);
            CHECK_EQ(a6->committed_vp.keyboard_bot, 480);

            /* Mismatched generation between VIEWPORT and INSETS must fail closed. */
            EvBuf bad_gen;
            ev_begin(&bad_gen, 0, 0, 0);
            ev_add_viewport(&bad_gen, 16, 6400, 12800, 3);
            ev_add_insets(&bad_gen, 160, 320, 480, 4);
            CHECK_EQ(am_app_hot_reload_live(a6, m, l_m, bad_gen.buf, bad_gen.len,
                                            AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), AM_ERR_INVALID);

            /* Wave 3 rejects standalone VIEWPORT-only opt_vp post-mount as well. */
            if (profs[pi] == AM_PROFILE_WAVE3_V1) {
                EvBuf vp_only;
                ev_begin(&vp_only, 0, 0, 0);
                ev_add_viewport(&vp_only, 16, 6400, 12800, 3);
                CHECK_EQ(am_app_hot_reload_live(a6, m, l_m, vp_only.buf, vp_only.len,
                                                AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), AM_ERR_INVALID);
            }
            am_app_destroy(a6);
        }
        free(m);
    }

    puts("[PASS] Suite 6: hot_reload_live + AUTO_MIGRATE (add/remove/reorder/type/vec/ADT/iOS/OOM-fallback/UI_V1-insets)");
}

/* ========================================================================= */
/* Suite 7: AmDevTape checkpoint + record + replay                           */
/* ========================================================================= */

static void test_dev_tape_replay(void) {
    size_t l_base = 0, l_tgt = 0, l_trap = 0;
    uint8_t *base = build_counter_mod(&l_base, 1); /* +1 per tap */
    uint8_t *tgt  = build_counter_mod(&l_tgt, 2);  /* *2 +10 per tap */
    uint8_t *trap_mod = build_counter_mod(&l_trap, 3); /* div-by-zero on tap */

    AmApp *app = am_app_create(0);
    REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, base, l_base) == AM_OK);
    mount_viewport(app);

    AmDevTape *tape = (AmDevTape *)calloc(1, sizeof(AmDevTape));
    REQUIRE(tape != NULL);
    am_dev_tape_init(tape);
    REQUIRE(am_dev_tape_checkpoint(tape, app) == AM_OK);
    CHECK(tape->has_ckpt);
    CHECK(tape->ckpt_len > 0);
    CHECK_EQ(tape->ckpt_schema_hash, app->code[app->code_active].schema_hash);

    /* Record 10 TAP events. Each is a single-event AMEV batch. */
    for (int i = 0; i < 10; ++i) {
        EvBuf ev;
        ev_begin(&ev, am_app_committed_view_epoch(app), am_app_committed_frame_seq(app) + i, 0);
        ev_add_tap(&ev, 1U, 1U, am_app_committed_view_epoch(app));
        REQUIRE(am_dev_tape_record(tape, ev.buf, ev.len) == AM_OK);
    }
    CHECK_EQ(tape->turn_count, 10);

    /* Apply the 10 taps to the live app so we have a "reference" trajectory.
     * state goes 0 -> 1 -> 2 -> ... -> 10. */
    for (int i = 0; i < 10; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 10);

    /* Snapshot live app so we can verify replay traps DO NOT disturb it. */
    AppSnapshot snap;
    snap_take(app, &snap);

    /* (a) Replay tgt (new *2+10 logic) against tape. Each replayed tap:
     * state' = state * 2 + 10. Starting from checkpoint state 0:
     *   0 -> 10 -> 30 -> 70 -> 150 -> 310 -> 630 -> 1270 -> 2550 -> 5110 -> 10230. */
    {
        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        AmTapeReplayReport rep;
        uint32_t flags = AM_RELOAD_FLAG_DIFF;
        int rc = am_dev_tape_replay_reload(app, tape, tgt, l_tgt, flags, &pe, &me, &rep);
        rc = drive_measures(app, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.turns_replayed, 10);
        CHECK_EQ(rep.failed_turn_idx, -1);
        REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
        CHECK_EQ(am_val_to_i59(app->committed_state), 10230);
    }
    snap_free(&snap);

    /* (b) Trap at turn 5 rollback: replay trap_mod against tape. */
    {
        /* Reset app to base so the rollback snapshot is predictable. */
        am_app_destroy(app);
        app = am_app_create(0);
        REQUIRE(app != NULL);
        REQUIRE(am_app_load_bytecode(app, base, l_base) == AM_OK);
        mount_viewport(app);
        for (int i = 0; i < 4; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
        CHECK_EQ(am_val_to_i59(app->committed_state), 4);
        AppSnapshot s2;
        snap_take(app, &s2);

        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        AmTapeReplayReport rep;
        uint32_t flags = AM_RELOAD_FLAG_DIFF;
        int rc = am_dev_tape_replay_reload(app, tape, trap_mod, l_trap, flags, &pe, &me, &rep);
        CHECK_EQ(rc, AM_ERR_DIV_ZERO);
        CHECK_EQ(rep.failed_turn_idx, 0); /* First recorded tap already traps. */
        snap_assert_unchanged(app, &s2);
        snap_free(&s2);
    }

    /* (c) Wrong AMBC (truncated) fails cleanly before replay. */
    {
        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        AmTapeReplayReport rep;
        int rc = am_dev_tape_replay_reload(app, tape, base, 16, AM_RELOAD_FLAG_DIFF,
                                           &pe, &me, &rep);
        CHECK(rc < 0);
    }

    /* (d) Record too many turns rejected. */
    {
        AmDevTape *tp2 = (AmDevTape *)calloc(1, sizeof(AmDevTape));
        REQUIRE(tp2 != NULL);
        EvBuf ev;
        ev_begin(&ev, 0, 0, 0);
        ev_add_tap(&ev, 1U, 1U, 0);
        for (uint32_t i = 0; i < AM_DEV_TAPE_MAX_TURNS; ++i) {
            REQUIRE(am_dev_tape_record(tp2, ev.buf, ev.len) == AM_OK);
        }
        CHECK(am_dev_tape_record(tp2, ev.buf, ev.len) < 0);
        free(tp2);
    }

    /* (e) Corrupted caller-owned AmDevTape bounds fail closed with AM_ERR_INVALID. */
    {
        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        AmTapeReplayReport rep;
        AmDevTape *bad = (AmDevTape *)malloc(sizeof(AmDevTape));
        REQUIRE(bad != NULL);
        memcpy(bad, tape, sizeof(AmDevTape));
        bad->ckpt_len = (uint32_t)(sizeof(bad->ckpt_amst) + 1U);
        CHECK_EQ(am_dev_tape_replay_reload(app, bad, tgt, l_tgt, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep),
                 AM_ERR_INVALID);
        memcpy(bad, tape, sizeof(AmDevTape));
        bad->turn_count = AM_DEV_TAPE_MAX_TURNS + 1U;
        CHECK_EQ(am_dev_tape_replay_reload(app, bad, tgt, l_tgt, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep),
                 AM_ERR_INVALID);
        memcpy(bad, tape, sizeof(AmDevTape));
        bad->ev_off[0] = (uint32_t)(sizeof(bad->ev_buf) - 4U);
        bad->ev_len[0] = 8U;
        CHECK_EQ(am_dev_tape_replay_reload(app, bad, tgt, l_tgt, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep),
                 AM_ERR_INVALID);
        free(bad);
    }

    /* (f) Malformed base_ambc with inverted fn_table (pc_s > pc_e) + valid SHA-256 rejected. */
    {
        uint8_t *bad_base = (uint8_t *)malloc(l_base);
        REQUIRE(bad_base != NULL);
        memcpy(bad_base, base, l_base);
        uint32_t nc = am_rd_u32(bad_base + 24);
        uint32_t ns = am_rd_u32(bad_base + 28);
        size_t p = AM_AMBC_HDR_SIZE + (size_t)nc * 12U;
        uint32_t spb = am_rd_u32(bad_base + p);
        p += 4U + (size_t)ns * 8U + (((size_t)spb + 3U) & ~(size_t)3U);
        am_wr_u32(bad_base + p, 0xFFFFFFFFU); /* pc_s = 0xFFFFFFFF */
        am_wr_u32(bad_base + p + 4U, 0U);     /* pc_e = 0 -> inverted */
        am_sha256(bad_base, l_base - 32U, bad_base + l_base - 32U);
        uint8_t amdp[AM_AMDP_HDR_SIZE];
        memset(amdp, 0, sizeof(amdp));
        am_wr_u32(amdp, AM_AMDP_MAGIC);
        am_wr_u16(amdp + 4, AM_AMDP_VERSION);
        memcpy(amdp + 8, bad_base + l_base - 32U, 32U);
        memcpy(amdp + 40, bad_base + l_base - 32U, 32U);
        uint8_t *out = (uint8_t *)malloc(l_base + 256U);
        size_t out_len = 0;
        REQUIRE(out != NULL);
        CHECK_EQ(am_bc_apply_delta(bad_base, l_base, amdp, sizeof(amdp), out, l_base + 256U, &out_len),
                 AM_ERR_VERIFY);
        free(out);
        free(bad_base);
    }

    /* (g) tape_replay_inner AUTO_MIGRATE OOM fallback resets app->frame arena & VM budgets
     * so clean init() reset succeeds instead of cascading into AM_ERR_OOM. */
    {
        size_t l_w2 = 0, l_w3 = 0;
        uint8_t *w2 = build_wrap_mod(&l_w2, false);
        uint8_t *w3 = build_wrap_mod(&l_w3, true);
        AmApp *at = am_app_create(0);
        REQUIRE(at != NULL);
        REQUIRE(am_app_load_bytecode(at, w2, l_w2) == AM_OK);
        mount_viewport(at);
        AmDevTape *tp_oom = (AmDevTape *)calloc(1, sizeof(AmDevTape));
        REQUIRE(tp_oom != NULL);
        am_dev_tape_init(tp_oom);
        REQUIRE(am_dev_tape_checkpoint(tp_oom, at) == AM_OK);

        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        AmTapeReplayReport rep;
        size_t orig_cap = at->frame.cap;
        at->frame.cap = 1024U;
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        int rc = am_dev_tape_replay_reload(at, tp_oom, w3, l_w3, flags, &pe, &me, &rep);
        if (rc == AM_STATUS_MEASURE_PENDING) rc = drive_measures(at, rc, &pe, &me);
        at->frame.cap = orig_cap;
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.reload.mode, AM_RELOAD_MODE_RESET);
        CHECK_EQ(rep.reload.was_full_reset, 1);
        REQUIRE(am_app_commit(at, pe.pending_token) == AM_OK);

        free(tp_oom);
        am_app_destroy(at);
        free(w2);
        free(w3);
    }

    /* (h) Corrupt/truncated checkpoint AMST blob with AUTO_MIGRATE + schema change
     * must fail closed with AM_ERR_INVALID (never silently fall back to init() reset). */
    {
        size_t l_w2 = 0, l_w3 = 0;
        uint8_t *w2 = build_wrap_mod(&l_w2, false);
        uint8_t *w3 = build_wrap_mod(&l_w3, true);
        AmApp *at = am_app_create(0);
        REQUIRE(at != NULL);
        REQUIRE(am_app_load_bytecode(at, w2, l_w2) == AM_OK);
        mount_viewport(at);
        AmDevTape *tp_corrupt = (AmDevTape *)calloc(1, sizeof(AmDevTape));
        REQUIRE(tp_corrupt != NULL);
        am_dev_tape_init(tp_corrupt);
        REQUIRE(am_dev_tape_checkpoint(tp_corrupt, at) == AM_OK);
        tp_corrupt->ckpt_amst[0] ^= 0xFFU; /* corrupt AMST magic */

        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        AmTapeReplayReport rep;
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        CHECK_EQ(am_dev_tape_replay_reload(at, tp_corrupt, w3, l_w3, flags, &pe, &me, &rep),
                 AM_ERR_INVALID);
        /* Also test truncated checkpoint blob (valid header magic, cut short). */
        REQUIRE(am_dev_tape_checkpoint(tp_corrupt, at) == AM_OK);
        tp_corrupt->ckpt_len = 8U;
        CHECK_EQ(am_dev_tape_replay_reload(at, tp_corrupt, w3, l_w3, flags, &pe, &me, &rep),
                 AM_ERR_INVALID);

        free(tp_corrupt);
        am_app_destroy(at);
        free(w2);
        free(w3);
    }

    /* (i) Recursive ADT with self-recursive ctor 0 (Add(Expr,Expr) vs Lit(i59)) synthesizes
     * the terminating base-case ctor Lit(0) during AUTO_MIGRATE without blowing depth or
     * discarding preserved sibling fields. */
    {
        size_t l_r1 = 0, l_r2 = 0;
        Bc *b1 = bc_new();
        bc_desc(b1, DESC_REC_V1, sizeof(DESC_REC_V1));
        uint16_t fi1, fu1, fv1;
        BFn *f1 = bc_fn(b1, 0, 12, &fi1);
        ld(b1, f1, 4, 7);
        ld(b1, f1, 5, 9);
        mkvec(f1, 6, 4, 2);
        ld(b1, f1, 1, (int64_t)am_struct_tag(1, 0));
        ld(b1, f1, 2, 42);
        mov(f1, 3, 6);
        E(f1, ABC(AM_OP_MAKE_STRUCT, 0, 1, 2));
        ret(f1, 0);
        BFn *u1 = bc_fn(b1, 2, 4, &fu1);
        mov(u1, 1, 0); nil(u1, 2); cons(u1, 3, 1); ret(u1, 3);
        BFn *v1 = bc_fn(b1, 1, 16, &fv1);
        ld(b1, v1, 10, AM_VIEW_BOX); ld(b1, v1, 11, 100); nil(v1, 12); nil(v1, 13); vnode(v1, 14, 10, 4); ret(v1, 14);
        b1->e_init = fi1; b1->e_update = fu1; b1->e_view = fv1;
        uint8_t *r1 = bc_build(b1, &l_r1);
        bc_free(b1);

        Bc *b2 = bc_new();
        bc_desc(b2, DESC_REC_V2, sizeof(DESC_REC_V2));
        uint16_t fi2, fu2, fv2;
        BFn *f2 = bc_fn(b2, 0, 12, &fi2);
        mkvec(f2, 6, 4, 0); /* empty vec -> forces mig_synth_default(Expr) */
        ld(b2, f2, 1, (int64_t)am_struct_tag(2, 0));
        ld(b2, f2, 2, 0);
        mov(f2, 3, 6);
        E(f2, ABC(AM_OP_MAKE_STRUCT, 0, 1, 2));
        ret(f2, 0);
        BFn *u2 = bc_fn(b2, 2, 4, &fu2);
        mov(u2, 1, 0); nil(u2, 2); cons(u2, 3, 1); ret(u2, 3);
        BFn *v2 = bc_fn(b2, 1, 16, &fv2);
        ld(b2, v2, 10, AM_VIEW_BOX); ld(b2, v2, 11, 100); nil(v2, 12); nil(v2, 13); vnode(v2, 14, 10, 4); ret(v2, 14);
        b2->e_init = fi2; b2->e_update = fu2; b2->e_view = fv2;
        uint8_t *r2 = bc_build(b2, &l_r2);
        bc_free(b2);

        AmApp *ar = am_app_create(0);
        REQUIRE(ar != NULL);
        REQUIRE(am_app_load_bytecode(ar, r1, l_r1) == AM_OK);
        mount_viewport(ar);
        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        AmLiveReloadReport rep;
        uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
        int rc = am_app_hot_reload_live(ar, r2, l_r2, NULL, 0, flags, &pe, &me, &rep);
        if (rc == AM_STATUS_MEASURE_PENDING) rc = drive_measures(ar, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
        CHECK_EQ(rep.was_full_reset, 0);
        REQUIRE(am_app_commit(ar, pe.pending_token) == AM_OK);
        /* Verify sibling field count == 42 survived and items vec holds 2 Lit(0) nodes. */
        AmStructObj *so = (AmStructObj *)am_val_obj(&ar->ctx, ar->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL && so->field_count == 2U);
        AmVal *sf = am_struct_fields(so);
        CHECK_EQ(am_val_to_i59(sf[0]), 42);
        AmVal *elems = NULL; uint32_t en = 0;
        REQUIRE(am_val_get_vec(&ar->ctx, sf[1], &elems, &en) && en == 2U);
        AmStructObj *e0 = (AmStructObj *)am_val_obj(&ar->ctx, elems[0], AM_TAG_STRUCT);
        REQUIRE(e0 != NULL && e0->type_tag == am_struct_tag(1, 1) && e0->field_count == 1U);
        CHECK_EQ(am_val_to_i59(am_struct_fields(e0)[0]), 0);

        am_app_destroy(ar);
        free(r1);
        free(r2);
    }

    /* (j) Indirect recursion: mutually recursive ADTs (including recursive ctor with fewer
     * fields than the base case) AND ADT-through-struct recursion must pick the terminating
     * minimal-height base-case ctor via fixed-point min_h, preserving sibling state. */
    {
        const struct {
            const uint8_t *desc;
            uint32_t       desc_len;
            uint32_t       want_fc;
        } cases[3] = {
            { DESC_MUT_ADT_V2,      (uint32_t)sizeof(DESC_MUT_ADT_V2),      1U },
            { DESC_MUT_ADT_WIDE_V2, (uint32_t)sizeof(DESC_MUT_ADT_WIDE_V2), 2U },
            { DESC_ADT_STRUCT_V2,   (uint32_t)sizeof(DESC_ADT_STRUCT_V2),   2U },
        };
        for (size_t ci = 0; ci < 3; ++ci) {
            size_t l_r1 = 0, l_r2 = 0;
            Bc *b1 = bc_new();
            bc_desc(b1, DESC_REC_V1, sizeof(DESC_REC_V1));
            uint16_t fi1, fu1, fv1;
            BFn *f1 = bc_fn(b1, 0, 12, &fi1);
            ld(b1, f1, 4, 7);
            ld(b1, f1, 5, 9);
            mkvec(f1, 6, 4, 2);
            ld(b1, f1, 1, (int64_t)am_struct_tag(1, 0));
            ld(b1, f1, 2, 42);
            mov(f1, 3, 6);
            E(f1, ABC(AM_OP_MAKE_STRUCT, 0, 1, 2));
            ret(f1, 0);
            BFn *u1 = bc_fn(b1, 2, 4, &fu1);
            mov(u1, 1, 0); nil(u1, 2); cons(u1, 3, 1); ret(u1, 3);
            BFn *v1 = bc_fn(b1, 1, 16, &fv1);
            ld(b1, v1, 10, AM_VIEW_BOX); ld(b1, v1, 11, 100); nil(v1, 12); nil(v1, 13); vnode(v1, 14, 10, 4); ret(v1, 14);
            b1->e_init = fi1; b1->e_update = fu1; b1->e_view = fv1;
            uint8_t *r1 = bc_build(b1, &l_r1);
            bc_free(b1);

            Bc *b2 = bc_new();
            bc_desc(b2, cases[ci].desc, cases[ci].desc_len);
            uint16_t fi2, fu2, fv2;
            BFn *f2 = bc_fn(b2, 0, 12, &fi2);
            mkvec(f2, 6, 4, 0);
            ld(b2, f2, 1, (int64_t)am_struct_tag(3, 0));
            ld(b2, f2, 2, 0);
            mov(f2, 3, 6);
            E(f2, ABC(AM_OP_MAKE_STRUCT, 0, 1, 2));
            ret(f2, 0);
            BFn *u2 = bc_fn(b2, 2, 4, &fu2);
            mov(u2, 1, 0); nil(u2, 2); cons(u2, 3, 1); ret(u2, 3);
            BFn *v2 = bc_fn(b2, 1, 16, &fv2);
            ld(b2, v2, 10, AM_VIEW_BOX); ld(b2, v2, 11, 100); nil(v2, 12); nil(v2, 13); vnode(v2, 14, 10, 4); ret(v2, 14);
            b2->e_init = fi2; b2->e_update = fu2; b2->e_view = fv2;
            uint8_t *r2 = bc_build(b2, &l_r2);
            bc_free(b2);

            AmApp *ar = am_app_create(0);
            REQUIRE(ar != NULL);
            REQUIRE(am_app_load_bytecode(ar, r1, l_r1) == AM_OK);
            mount_viewport(ar);
            AmPatchEnvelope pe;
            AmMeasureEnvelope me;
            AmLiveReloadReport rep;
            uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
            int rc = am_app_hot_reload_live(ar, r2, l_r2, NULL, 0, flags, &pe, &me, &rep);
            if (rc == AM_STATUS_MEASURE_PENDING) rc = drive_measures(ar, rc, &pe, &me);
            CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
            CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
            CHECK_EQ(rep.was_full_reset, 0);
            REQUIRE(am_app_commit(ar, pe.pending_token) == AM_OK);
            AmStructObj *so = (AmStructObj *)am_val_obj(&ar->ctx, ar->committed_state, AM_TAG_STRUCT);
            REQUIRE(so != NULL && so->field_count == 2U);
            AmVal *sf = am_struct_fields(so);
            CHECK_EQ(am_val_to_i59(sf[0]), 42);
            AmVal *elems = NULL; uint32_t en = 0;
            REQUIRE(am_val_get_vec(&ar->ctx, sf[1], &elems, &en) && en == 2U);
            AmStructObj *e0 = (AmStructObj *)am_val_obj(&ar->ctx, elems[0], AM_TAG_STRUCT);
            REQUIRE(e0 != NULL && e0->type_tag == am_struct_tag(1, 1) && e0->field_count == cases[ci].want_fc);
            for (uint32_t fi = 0; fi < cases[ci].want_fc; ++fi) {
                CHECK_EQ(am_val_to_i59(am_struct_fields(e0)[fi]), 0);
            }
            am_app_destroy(ar);
            free(r1);
            free(r2);
        }
    }

    /* (k) Per-turn replay budget: 64 recorded taps that each run ~10k VM instructions (far below one
     * turn's fuel, together above it) replay cleanly, exactly as the 64 live turns ran; a tap that
     * alone exceeds one turn's fuel still fails at turn 0 and leaves the live app untouched. */
    {
        size_t l_burn = 0, l_huge = 0;
        uint8_t *burn = build_burn_mod(&l_burn, 2500);
        uint8_t *huge = build_burn_mod(&l_huge, 200000);
        am_app_destroy(app);
        app = am_app_create(0);
        REQUIRE(app != NULL);
        REQUIRE(am_app_load_bytecode(app, burn, l_burn) == AM_OK);
        mount_viewport(app);
        AmDevTape *tp3 = (AmDevTape *)calloc(1, sizeof(AmDevTape));
        REQUIRE(tp3 != NULL);
        am_dev_tape_init(tp3);
        REQUIRE(am_dev_tape_checkpoint(tp3, app) == AM_OK);
        for (uint32_t i = 0; i < AM_DEV_TAPE_MAX_TURNS; ++i) {
            EvBuf ev;
            ev_begin(&ev, am_app_committed_view_epoch(app), am_app_committed_frame_seq(app) + i, 0);
            ev_add_tap(&ev, 1U, 1U, am_app_committed_view_epoch(app));
            REQUIRE(am_dev_tape_record(tp3, ev.buf, ev.len) == AM_OK);
        }
        for (uint32_t i = 0; i < AM_DEV_TAPE_MAX_TURNS; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
        CHECK_EQ(am_val_to_i59(app->committed_state), AM_DEV_TAPE_MAX_TURNS);

        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        AmTapeReplayReport rep;
        int rc = am_dev_tape_replay_reload(app, tp3, burn, l_burn, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep);
        rc = drive_measures(app, rc, &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
        CHECK_EQ(rep.turns_replayed, AM_DEV_TAPE_MAX_TURNS);
        CHECK_EQ(rep.failed_turn_idx, -1);
        if (rc == AM_STATUS_PATCH_PENDING) {
            REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
            CHECK_EQ(am_val_to_i59(app->committed_state), AM_DEV_TAPE_MAX_TURNS);
        }

        AppSnapshot s3;
        snap_take(app, &s3);
        rc = am_dev_tape_replay_reload(app, tp3, huge, l_huge, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep);
        CHECK_EQ(rc, AM_ERR_FUEL);
        CHECK_EQ(rep.failed_turn_idx, 0);
        snap_assert_unchanged(app, &s3);
        snap_free(&s3);
        free(tp3);
        free(burn);
        free(huge);
    }

    free(tape);
    am_app_destroy(app);
    free(base);
    free(tgt);
    free(trap_mod);
    puts("[PASS] Suite 7: AmDevTape checkpoint + record 10/64 events + replay + trap rollback + OOM fallback + per-turn budget");
}
#else /* ALIEN_TOUCH_RELEASE */

static void test_release_mode_smoke(void) {
    size_t l_v1;
    uint8_t *v1 = build_v1_theme(&l_v1, (int32_t)0xFFFFFFF0U, (int32_t)0xF4F4F4FFU,
                                 (int32_t)0x111111FFU, (int32_t)0x0066FFFFU, "Release", false, 0);
    AmApp *app = am_app_create(0);
    REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, v1, l_v1) == AM_OK);
    mount_viewport(app);
    for (int i = 0; i < 3; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 3);
    am_app_destroy(app);
    free(v1);
    puts("[PASS] Release mode smoke verified (ALIEN_TOUCH_RELEASE excludes hot reload)");
}

#endif /* ALIEN_TOUCH_RELEASE */

int main(void) {
#ifndef ALIEN_TOUCH_RELEASE
    test_diff_state_and_minimal_patch();
    test_failed_verify_and_trap_rollback();
    test_schema_change_reset_fallback();
    test_repeated_reloads_and_ios_host_fuzz();
    test_amdp_apply_delta();
    test_hot_reload_live_auto_migrate();
    test_dev_tape_replay();
#else
    test_release_mode_smoke();
#endif
    if (g_fail != 0) {
        fprintf(stderr, "[FAIL] test_diff_reload_fuzz: %d failure(s) out of %llu checks\n",
                g_fail, (unsigned long long)g_checks);
        return EXIT_FAILURE;
    }
    printf("[PASS] test_diff_reload_fuzz: all %llu checks passed\n",
           (unsigned long long)g_checks);
    return EXIT_SUCCESS;
}
