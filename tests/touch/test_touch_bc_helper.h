/*
 * tests/touch/test_touch_bc_helper.h -- Shared test-only AMBC v1 assembler,
 * AMEV builder, PRNG, and assertion helpers for AlienTouch C11 core suites.
 */
#ifndef AM_TEST_TOUCH_BC_HELPER_H
#define AM_TEST_TOUCH_BC_HELPER_H

#include "am_runtime.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(__GNUC__) || defined(__clang__)
#define AM_TEST_MAYBE_UNUSED __attribute__((unused))
#else
#define AM_TEST_MAYBE_UNUSED
#endif
static AM_TEST_MAYBE_UNUSED uint64_t g_checks = 0;
static AM_TEST_MAYBE_UNUSED int g_fail = 0;

#define CHECK(c) do { g_checks++; if (!(c)) { g_fail++; \
    fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #c); } } while (0)
#define CHECK_EQ(a, b) do { long long _a = (long long)(a), _b = (long long)(b); g_checks++; \
    if (_a != _b) { g_fail++; fprintf(stderr, "FAIL %s:%d: %s == %s (%lld vs %lld)\n", \
    __FILE__, __LINE__, #a, #b, _a, _b); } } while (0)
#define REQUIRE(c) do { if (!(c)) { fprintf(stderr, "FATAL %s:%d: %s\n", __FILE__, __LINE__, #c); \
    exit(2); } } while (0)

static inline uint64_t xorshift64(uint64_t *rng) {
    uint64_t x = *rng;
    x ^= x << 13;
    x ^= x >> 7;
    x ^= x << 17;
    *rng = x;
    return x;
}

static inline uint32_t rand_u32(uint64_t *rng, uint32_t bound) {
    REQUIRE(bound != 0U);
    return (uint32_t)(xorshift64(rng) % (uint64_t)bound);
}

#define BC_MAX_FN    64
#define BC_MAX_CONST 256
#define BC_MAX_STR   128
#define ABC(op, a, bb, c) am_bc_enc_abc((uint8_t)(op), (uint8_t)(a), (uint8_t)(bb), (uint8_t)(c))

typedef struct { uint32_t code[1024]; uint32_t n; uint16_t arity, locals; } BFn;

typedef struct {
    uint8_t  consts[BC_MAX_CONST * 12];
    uint32_t nconst;
    uint8_t *pool;
    uint32_t pool_len, pool_cap;
    uint32_t str_off[BC_MAX_STR], str_len[BC_MAX_STR];
    uint32_t nstr;
    BFn      fn[BC_MAX_FN];
    uint32_t nfn;
    uint8_t  desc[512];
    uint32_t desc_len;
    uint32_t cap_mask;
    uint16_t e_init, e_update, e_view, e_migrate, e_row;
} Bc;

static inline Bc *bc_new(void) {
    Bc *b = (Bc *)calloc(1, sizeof(Bc));
    REQUIRE(b != NULL);
    b->e_migrate = AM_BC_ENTRY_ABSENT;
    b->e_row = AM_BC_ENTRY_ABSENT;
    return b;
}

static inline void bc_free(Bc *b) { free(b->pool); free(b); }

static inline void bc_desc(Bc *b, const uint8_t *d, uint32_t n) {
    REQUIRE(n <= sizeof(b->desc));
    memcpy(b->desc, d, n);
    b->desc_len = n;
}

static inline BFn *bc_fn(Bc *b, uint16_t arity, uint16_t locals, uint16_t *idx) {
    REQUIRE(b->nfn < BC_MAX_FN);
    BFn *f = &b->fn[b->nfn];
    f->arity = arity;
    f->locals = locals;
    if (idx != NULL) *idx = (uint16_t)b->nfn;
    b->nfn += 1U;
    return f;
}

static inline uint16_t bc_const(Bc *b, uint8_t kind, int64_t payload) {
    REQUIRE(b->nconst < BC_MAX_CONST);
    uint8_t *c = b->consts + 12U * b->nconst;
    memset(c, 0, 12);
    c[0] = kind;
    am_wr_i64(c + 4, payload);
    return (uint16_t)b->nconst++;
}

static inline uint16_t bc_str(Bc *b, const void *s, uint32_t len) {
    REQUIRE(b->nstr < BC_MAX_STR);
    REQUIRE(len <= UINT32_MAX - b->pool_len);
    uint32_t need = b->pool_len + len;
    if (need > b->pool_cap) {
        REQUIRE(need <= (UINT32_MAX - 64U) / 2U);
        uint32_t nc = need * 2U + 64U;
        uint8_t *np = (uint8_t *)realloc(b->pool, nc);
        REQUIRE(np != NULL);
        b->pool = np;
        b->pool_cap = nc;
    }
    if (len != 0U) { REQUIRE(s != NULL); memcpy(b->pool + b->pool_len, s, len); }
    b->str_off[b->nstr] = b->pool_len;
    b->str_len[b->nstr] = len;
    b->pool_len = need;
    return bc_const(b, AM_CONST_STR, (int64_t)(b->nstr++));
}

static inline void E(BFn *f, uint32_t w) { REQUIRE(f->n < 1024U); f->code[f->n++] = w; }
static inline void ld(Bc *b, BFn *f, uint8_t r, int64_t v) {
    if (v >= -32768 && v <= 32767) E(f, am_bc_enc_ad_s16(AM_OP_LOAD_IMM, r, (int16_t)v));
    else E(f, am_bc_enc_ad_u16(AM_OP_LOAD_CONST, r, bc_const(b, AM_CONST_I59, v)));
}
static inline void lds(Bc *b, BFn *f, uint8_t r, const char *s) {
    E(f, am_bc_enc_ad_u16(AM_OP_LOAD_CONST, r, bc_str(b, s, (uint32_t)strlen(s))));
}
static inline void ldc(BFn *f, uint8_t r, uint16_t c) { E(f, am_bc_enc_ad_u16(AM_OP_LOAD_CONST, r, c)); }
static inline void mov(BFn *f, uint8_t a, uint8_t s) { E(f, ABC(AM_OP_MOV, a, s, 0)); }
static inline void nil(BFn *f, uint8_t a) { E(f, ABC(AM_OP_LOAD_NIL, a, 0, 0)); }
static inline void ret(BFn *f, uint8_t a) { E(f, ABC(AM_OP_RET, a, 0, 0)); }
static inline void op3(BFn *f, uint8_t op, uint8_t a, uint8_t x, uint8_t y) { E(f, ABC(op, a, x, y)); }
static inline void prim(BFn *f, uint8_t a, uint8_t base, uint8_t id) { E(f, ABC(AM_OP_PRIM, a, base, id)); }
static inline void cons(BFn *f, uint8_t a, uint8_t base) { prim(f, a, base, AM_PRIM_CONS); }
static inline void mkvec(BFn *f, uint8_t a, uint8_t base, uint8_t n) { E(f, ABC(AM_OP_MAKE_VEC, a, base, n)); }
static inline void vnode(BFn *f, uint8_t a, uint8_t base, uint8_t n) { E(f, ABC(AM_OP_MAKE_VNODE, a, base, n)); }
static inline void sget(BFn *f, uint8_t a, uint8_t s, uint8_t idx) { E(f, ABC(AM_OP_STRUCT_GET, a, s, idx)); }
static inline void call(BFn *f, uint8_t dst, uint8_t base, uint16_t fn) { E(f, am_bc_enc_call(AM_OP_CALL, dst, base, fn)); }
static inline void tcall(BFn *f, uint8_t base, uint16_t fn) { E(f, am_bc_enc_call(AM_OP_TAIL_CALL, 0, base, fn)); }
static inline uint32_t jif(BFn *f, uint8_t r) { E(f, am_bc_enc_ad_s16(AM_OP_JMP_IF_FALSE, r, 0)); return f->n - 1U; }
static inline void here(BFn *f, uint32_t at) {
    REQUIRE(at < f->n);
    int32_t rel = (int32_t)f->n - (int32_t)(at + 1U);
    REQUIRE(rel >= INT16_MIN && rel <= INT16_MAX);
    uint32_t w = f->code[at];
    f->code[at] = am_bc_enc_ad_s16(am_bc_op(w), am_bc_a(w), (int16_t)rel);
}
static inline void pair_ii(Bc *b, BFn *f, uint8_t dst, uint8_t s, int64_t ka, int64_t vb) {
    ld(b, f, s, ka); ld(b, f, (uint8_t)(s + 1), vb); cons(f, dst, s);
}
static inline void pair_is(Bc *b, BFn *f, uint8_t dst, uint8_t s, int64_t ka, const char *sv) {
    ld(b, f, s, ka); lds(b, f, (uint8_t)(s + 1), sv); cons(f, dst, s);
}
static inline void style(Bc *b, BFn *f, uint8_t dst, uint8_t s, const int64_t v[17], int h_reg) {
    for (uint32_t i = 0; i < 17U; ++i) {
        if (i == 1U && h_reg >= 0) mov(f, (uint8_t)(s + 1), (uint8_t)h_reg);
        else ld(b, f, (uint8_t)(s + i), v[i]);
    }
    mkvec(f, dst, s, 17);
}
static inline void emit_update_identity(BFn *f) { mov(f, 5, 0); nil(f, 6); cons(f, 7, 5); ret(f, 7); }
static inline void emit_box_view(Bc *b, BFn *v, int64_t key) {
    ld(b, v, 10, AM_VIEW_BOX); ld(b, v, 11, key); nil(v, 12); nil(v, 13); vnode(v, 14, 10, 4); ret(v, 14);
}
static inline void bc_rehash(uint8_t *buf, size_t len) {
    REQUIRE(buf != NULL && len >= 32U);
    am_sha256(buf, len - 32U, buf + len - 32U);
}

static inline uint8_t *bc_build(Bc *b, size_t *out_len) {
    REQUIRE(b->pool_len <= UINT32_MAX - 3U);
    uint32_t padded = (b->pool_len + 3U) & ~3U, words = 0, pc = 0;
    for (uint32_t i = 0; i < b->nfn; ++i) {
        REQUIRE(b->fn[i].n <= UINT32_MAX - words);
        words += b->fn[i].n;
    }
    uint64_t len64 = 48ULL + 12ULL * b->nconst + 4ULL + 8ULL * b->nstr + padded +
                     12ULL * b->nfn + 4ULL * words + 4ULL + b->desc_len + 32ULL;
    REQUIRE(len64 <= (uint64_t)UINT32_MAX && len64 <= (uint64_t)SIZE_MAX);
    size_t len = (size_t)len64;
    uint8_t *o = (uint8_t *)calloc(1, len);
    REQUIRE(o != NULL);
    am_wr_u32(o, AM_MAGIC_AMBC); am_wr_u16(o + 4, 1); am_wr_u16(o + 6, 0);
    am_wr_u32(o + 8, (uint32_t)len); am_wr_u32(o + 12, b->cap_mask);
    am_wr_u64(o + 16, am_schema_hash(b->desc, b->desc_len));
    am_wr_u32(o + 24, b->nconst); am_wr_u32(o + 28, b->nstr);
    am_wr_u16(o + 32, (uint16_t)b->nfn); am_wr_u16(o + 34, b->e_init);
    am_wr_u16(o + 36, b->e_update); am_wr_u16(o + 38, b->e_view);
    am_wr_u16(o + 40, b->e_migrate); am_wr_u16(o + 42, b->e_row); am_wr_u32(o + 44, words);
    size_t p = 48;
    memcpy(o + p, b->consts, 12U * b->nconst); p += 12U * b->nconst;
    am_wr_u32(o + p, b->pool_len); p += 4;
    for (uint32_t i = 0; i < b->nstr; ++i) {
        am_wr_u32(o + p, b->str_off[i]); am_wr_u32(o + p + 4, b->str_len[i]); p += 8;
    }
    if (b->pool_len != 0U) memcpy(o + p, b->pool, b->pool_len);
    p += padded;
    for (uint32_t i = 0; i < b->nfn; ++i) {
        am_wr_u32(o + p, pc); am_wr_u32(o + p + 4, pc + b->fn[i].n);
        am_wr_u16(o + p + 8, b->fn[i].arity); am_wr_u16(o + p + 10, b->fn[i].locals);
        pc += b->fn[i].n; p += 12;
    }
    for (uint32_t i = 0; i < b->nfn; ++i)
        for (uint32_t k = 0; k < b->fn[i].n; ++k) { am_wr_u32(o + p, b->fn[i].code[k]); p += 4; }
    am_wr_u32(o + p, b->desc_len); p += 4;
    memcpy(o + p, b->desc, b->desc_len); p += b->desc_len;
    REQUIRE(p + 32U == len);
    bc_rehash(o, len);
    *out_len = len;
    return o;
}

#ifndef AM_TEST_EV_BUF_CAP
#define AM_TEST_EV_BUF_CAP 4096
#endif
typedef struct { uint8_t buf[AM_TEST_EV_BUF_CAP]; size_t len; uint32_t count; } Ev;

static inline void ev_begin(Ev *e, uint16_t flags, uint32_t epoch, uint32_t seq) {
    int n = am_amev_write_header(e->buf, sizeof(e->buf), flags, epoch, seq, 0);
    REQUIRE(n == (int)AM_AMEV_HDR_SIZE);
    e->len = (size_t)n;
    e->count = 0;
}
static inline void ev_sync(Ev *e, const AmApp *app, uint16_t flags) {
    ev_begin(e, flags, am_app_committed_view_epoch(app), am_app_committed_frame_seq(app));
}
static inline void ev_add(Ev *e, const AmEvRec *r) {
    int n = am_amev_write_record(e->buf + e->len, sizeof(e->buf) - e->len, r);
    REQUIRE(n > 0);
    e->len += (size_t)n;
    e->count++;
    am_wr_u32(e->buf + 16, e->count);
}
static inline void ev_viewport(Ev *e, int32_t scale, int32_t w, int32_t h, uint32_t gen) {
    AmEvRec r; memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT; r.aux_seq = gen; r.arg0 = scale; r.arg1 = w; r.arg2 = h;
    ev_add(e, &r);
}
static inline void ev_insets(Ev *e, int32_t safe_l, int32_t safe_r, int32_t kb_bot, uint32_t gen) {
    AmEvRec r; memset(&r, 0, sizeof(r));
    r.kind = AM_EV_INSETS; r.aux_seq = gen; r.arg1 = safe_l; r.arg2 = safe_r; r.arg3 = kb_bot;
    ev_add(e, &r);
}
static inline void ev_ui(Ev *e, uint8_t kind, uint32_t node, uint32_t handler, int64_t arg0,
                         int32_t arg1, uint32_t epoch) {
    AmEvRec r; memset(&r, 0, sizeof(r));
    r.kind = kind; r.target_node_id = node; r.handler_id = handler;
    r.arg0 = arg0; r.arg1 = arg1; r.arg3 = am_u32_to_i32(epoch); r.arg3_u = epoch;
    ev_add(e, &r);
}
static inline void ev_text(Ev *e, uint32_t node, uint32_t handler, uint32_t rev, const char *s,
                           uint32_t epoch) {
    REQUIRE(s != NULL);
    size_t sl = strlen(s);
    REQUIRE(sl <= UINT16_MAX);
    AmEvRec r; memset(&r, 0, sizeof(r));
    r.kind = AM_EV_TEXT_CHANGE; r.target_node_id = node; r.handler_id = handler;
    r.arg1 = am_u32_to_i32(rev); r.arg3 = am_u32_to_i32(epoch);
    r.str = (const uint8_t *)s; r.str_len = (uint16_t)sl;
    ev_add(e, &r);
}
static inline void ev_async(Ev *e, uint8_t kind, uint32_t id, uint32_t code_epoch) {
    AmEvRec r; memset(&r, 0, sizeof(r));
    r.kind = kind; r.arg1 = am_u32_to_i32(id); r.arg3 = am_u32_to_i32(code_epoch);
    ev_add(e, &r);
}
static inline void ev_scroll_lazy_h(Ev *e, uint32_t nid, uint32_t hid, int64_t y,
                                    uint32_t ep, uint32_t gen, uint32_t sseq) {
    AmEvRec r; memset(&r, 0, sizeof(r));
    r.kind = AM_EV_SCROLL; r.target_node_id = nid; r.handler_id = hid;
    r.arg0 = y; r.arg1 = 1600; r.arg3 = am_u32_to_i32(ep);
    r.arg4 = am_u32_to_i32(gen); r.aux_seq = sseq;
    ev_add(e, &r);
}

static inline const AmTNode *find_node(AmApp *app, uint8_t kind, int64_t key) {
    uint8_t *tb = app->tree_buf[app->tree_active];
    const AmTreeHdr *h = am_tree_hdr(tb);
    const AmTNode *n = am_tree_nodes(tb);
    for (uint32_t i = 0; i < h->node_count; ++i)
        if (n[i].kind == kind && n[i].key == key && (n[i].flags & AM_TN_ROW) == 0U) return &n[i];
    return NULL;
}

static inline uint8_t *am_test_slurp(const char *path, size_t max_bytes, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
    long n = ftell(f);
    if (n < 0 || (uint64_t)n > (uint64_t)max_bytes || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return NULL; }
    uint8_t *b = (uint8_t *)malloc((size_t)n + 1U);
    if (!b) { fclose(f); return NULL; }
    if (n > 0 && fread(b, 1, (size_t)n, f) != (size_t)n) { free(b); fclose(f); return NULL; }
    int extra = fgetc(f);
    int rc = fclose(f);
    if (extra != EOF || rc != 0) { free(b); return NULL; }
    b[n] = 0;
    if (out_len) *out_len = (size_t)n;
    return b;
}

static inline void am_test_to_hex(char *out, const uint8_t *p, size_t n) {
    static const char hex[] = "0123456789abcdef";
    for (size_t i = 0; i < n; ++i) { out[2 * i] = hex[p[i] >> 4]; out[2 * i + 1] = hex[p[i] & 15]; }
    out[2 * n] = '\0';
}

static inline int am_test_measure_cell(AmApp *app, AmPatchEnvelope *patch, AmMeasureEnvelope *mq, bool check_eof) {
    uint8_t mr[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    const uint8_t *q = mq->ammq_bytes;
    REQUIRE(mq->ammq_len >= AM_AMMQ_HDR_SIZE);
    uint32_t n = am_rd_u32(q + 20);
    REQUIRE(n > 0U && n <= AM_MAX_MEASURE_BATCH);
    REQUIRE(am_ammr_write_header(mr, sizeof(mr), mq->round, mq->pending_token, mq->measure_env_gen, n) ==
            (int)AM_AMMR_HDR_SIZE);
    for (size_t pos = AM_AMMQ_HDR_SIZE, i = 0; i < n; ++i) {
        REQUIRE(pos + 20U <= mq->ammq_len);
        int64_t font = am_rd_i32(q + pos + 8);
        uint16_t bytes = am_rd_u16(q + pos + 18);
        REQUIRE(pos + 20U + bytes <= mq->ammq_len);
        int64_t cps = 0;
        for (uint16_t j = 0; j < bytes; ++j) cps += (q[pos + 20U + j] & 0xc0U) != 0x80U;
        uint8_t *p = mr + AM_AMMR_HDR_SIZE + 12U * i;
        am_wr_u32(p, am_rd_u32(q + pos));
        int64_t cell = font / 2, w = cps * cell, h = font * 5 / 4, hint = am_rd_i32(q + pos + 12);
        if (cell != 0 && w > hint) {
            int64_t cols = hint < cell ? 1 : hint / cell;
            w = hint;
            h *= (cps + cols - 1) / cols;
        }
        am_wr_i32(p + 4, (int32_t)w);
        am_wr_i32(p + 8, (int32_t)h);
        pos += 20U + bytes;
        if (check_eof && i + 1U == n) REQUIRE(pos == mq->ammq_len);
    }
    return am_app_provide_measures(app, mq->pending_token, mr, AM_AMMR_HDR_SIZE + 12U * n, patch, mq);
}

static inline int am_test_run_cell_turn(AmApp *app, AmVal st, bool force_reset, bool check_eof,
                                        AmPatchEnvelope *patch) {
    AmMeasureEnvelope mq;
    int rc = am_turn_view_and_pipeline(app, st, force_reset, patch, &mq);
    for (int round = 0; rc == AM_STATUS_MEASURE_PENDING; ++round) {
        REQUIRE(round < 16);
        rc = am_test_measure_cell(app, patch, &mq, check_eof);
    }
    return rc;
}

typedef struct { int32_t id; int64_t value; } AmTestScalar;
typedef struct { int32_t id; const char *text; uint32_t len; } AmTestStrProp;
typedef struct { int32_t ev; int64_t handler; } AmTestBind;
typedef struct { int64_t f[AM_VN_STYLE_FIELDS]; } AmTestSty;

static inline AmVal am_test_mk_vec(AmExecCtx *ctx, const AmVal *v, uint32_t n, int *err) {
    int e = AM_OK;
    AmVal r = am_rt_mk_vec(ctx, v, n, &e);
    if (*err == AM_OK) *err = e;
    return r;
}
static inline AmVal am_test_mk_pair(AmExecCtx *ctx, AmVal a, AmVal b, int *err) {
    int e = AM_OK;
    AmVal r = am_rt_mk_pair(ctx, a, b, &e);
    if (*err == AM_OK) *err = e;
    return r;
}
static inline AmVal am_test_mk_str(AmExecCtx *ctx, const char *s, uint32_t l, int *err) {
    int e = AM_OK;
    AmVal r = am_rt_mk_str(ctx, (const uint8_t *)s, l, &e);
    if (*err == AM_OK) *err = e;
    return r;
}
static inline AmTestSty am_test_sty(int64_t w, int64_t h) {
    AmTestSty s;
    memset(&s, 0, sizeof(s));
    s.f[0] = w; s.f[1] = h; s.f[3] = AM_Q4_COORD_MAX; s.f[5] = AM_Q4_COORD_MAX;
    s.f[12] = 1; s.f[13] = -1; s.f[14] = AM_ALIGN_STRETCH; s.f[16] = 255;
    return s;
}
static inline AmVal am_test_mk_vnode(AmExecCtx *ctx, int *err, int kind, int64_t key, AmTestSty st,
                                     const AmTestScalar *ps, uint32_t np, const AmTestStrProp *ss, uint32_t ns,
                                     const AmTestBind *bs, uint32_t nb, const AmVal *kids, uint32_t nk, AmVal extra) {
    AmVal pv[80], bv[24], sv[AM_VN_STYLE_FIELDS], a[AM_VN_ARGC_MAX];
    REQUIRE(np <= 80U && ns <= 80U - np && nb <= 24U);
    for (uint32_t i = 0; i < np; ++i)
        pv[i] = am_test_mk_pair(ctx, am_val_from_i59(ps[i].id), am_val_from_i59(ps[i].value), err);
    for (uint32_t i = 0; i < ns; ++i)
        pv[np + i] = am_test_mk_pair(ctx, am_val_from_i59(ss[i].id), am_test_mk_str(ctx, ss[i].text, ss[i].len, err), err);
    for (uint32_t i = 0; i < nb; ++i)
        bv[i] = am_test_mk_pair(ctx, am_val_from_i59(bs[i].ev), am_val_from_i59(bs[i].handler), err);
    for (uint32_t i = 0; i < AM_VN_STYLE_FIELDS; ++i) sv[i] = am_val_from_i59(st.f[i]);
    a[AM_VN_ARG_KIND] = am_val_from_i59(kind); a[AM_VN_ARG_KEY] = am_val_from_i59(key);
    a[AM_VN_ARG_PROPS] = am_test_mk_vec(ctx, pv, np + ns, err);
    a[AM_VN_ARG_BINDS] = am_test_mk_vec(ctx, bv, nb, err);
    a[AM_VN_ARG_CHILDREN] = am_test_mk_vec(ctx, kids, nk, err);
    a[AM_VN_ARG_STYLE] = am_test_mk_vec(ctx, sv, AM_VN_STYLE_FIELDS, err);
    a[AM_VN_ARG_EXTRA] = extra;
    if (*err != AM_OK) return AM_NIL;
    return am_rt_mk_vnode(ctx, a, AM_VN_ARGC_MAX, err);
}
static inline AmVal am_test_overflow_box(AmExecCtx *ctx, int *err, const AmTestScalar *ps, uint32_t np) {
    AmVal wide = am_test_mk_vnode(ctx, err, AM_VIEW_BOX, 2, am_test_sty(AM_Q4_COORD_MAX, 640),
                                  NULL, 0, NULL, 0, NULL, 0, NULL, 0, AM_NIL);
    AmTestSty s = am_test_sty(-1, 640); s.f[9] = 16;
    return am_test_mk_vnode(ctx, err, AM_VIEW_BOX, 1, s, ps, np, NULL, 0, NULL, 0, &wide, 1, AM_NIL);
}
static inline int am_test_aot_init_nil(AmExecCtx *ctx, AmVal *out) { (void)ctx; *out = AM_NIL; return AM_OK; }
static inline int am_test_aot_update_invalid(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out) {
    (void)ctx; (void)st; (void)ev; (void)out; return AM_ERR_INVALID;
}

static inline int am_test_step_rec_fixed(AmApp *app, const AmEvRec *rec, AmPatchEnvelope *p) {
    uint8_t ev[256];
    int h = am_amev_write_header(ev, sizeof(ev), 0U, app->committed_view_epoch, app->committed_frame_seq, 1U);
    if (h < 0) return h;
    int r = am_amev_write_record(ev + (size_t)h, sizeof(ev) - (size_t)h, rec);
    if (r < 0) return r;
    AmMeasureEnvelope m;
    memset(p, 0, sizeof(*p)); memset(&m, 0, sizeof(m));
    int rc = am_app_step(app, ev, (size_t)(h + r), p, &m);
    for (int round = 0; rc == AM_STATUS_MEASURE_PENDING && round < 16; ++round) {
        if (!m.ammq_bytes || m.ammq_len < AM_AMMQ_HDR_SIZE) return AM_ERR_INVALID;
        uint32_t n = am_rd_u32(m.ammq_bytes + 20U);
        uint8_t mr[AM_AMMR_HDR_SIZE + 12U * 32U];
        if (n == 0U || n > 32U) return AM_ERR_INVALID;
        int mh = am_ammr_write_header(mr, sizeof(mr), m.round, m.pending_token, m.measure_env_gen, n);
        if (mh < 0) return mh;
        size_t q = AM_AMMQ_HDR_SIZE;
        for (uint32_t i = 0; i < n; ++i) {
            if (q + 20U > m.ammq_len) return AM_ERR_INVALID;
            uint16_t tl = am_rd_u16(m.ammq_bytes + q + 18U);
            if ((size_t)tl > m.ammq_len - q - 20U) return AM_ERR_INVALID;
            am_wr_u32(mr + AM_AMMR_HDR_SIZE + i * 12U, am_rd_u32(m.ammq_bytes + q));
            am_wr_i32(mr + AM_AMMR_HDR_SIZE + i * 12U + 4U, (int32_t)(tl * 128U));
            am_wr_i32(mr + AM_AMMR_HDR_SIZE + i * 12U + 8U, 280);
            q += 20U + (size_t)tl;
        }
        if (q != m.ammq_len) return AM_ERR_INVALID;
        rc = am_app_provide_measures(app, m.pending_token, mr, AM_AMMR_HDR_SIZE + 12U * n, p, &m);
    }
    return rc == AM_STATUS_PATCH_PENDING ? am_app_commit(app, p->pending_token) : rc;
}

#endif /* AM_TEST_TOUCH_BC_HELPER_H */
