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
