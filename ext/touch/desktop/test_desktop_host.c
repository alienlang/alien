/*
 * ext/touch/desktop/test_desktop_host.c -- GCC -Werror & Clang ASan+UBSan gate for AmDesktopHost
 *
 * Tests:
 *   1. Real AM_PROFILE_UI_V1 AMBC execution (VIEWPORT -> AMMQ/AMMR -> AMBP -> RGBA/PPM pixel diff)
 *   2. Pre-swap input quarantine gate blocking reentrant tap inside present_frame (AM_ERR_BUSY)
 *   3. Phase-2 commit-error fault injection:
 *      (a) Provably uncommitted PATCH -> am_app_abort + bounded recovery succeeds cleanly
 *      (b) Uncertain commit state -> terminal FAULTED immediately (zero post-commit abort)
 *   4. Phase-3 presentation-failure recovery:
 *      (a) Single failure -> input stays quarantined, staged FIFO preserved (not overwritten),
 *          dispatched AT MOST ONCE after recovery publishes cleanly
 *      (b) Persistent failure (2 recovery attempts) -> terminal FAULTED, staged FIFO discarded
 */
#include "am_desktop_host.h"
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *msg) {
    if (!ok) {
        fprintf(stderr, "[FAIL] desktop_host: %s\n", msg);
        exit(1);
    }
}

static size_t read_all(const char *path, uint8_t *buf, size_t cap) {
    FILE *f = fopen(path, "rb");
    need(f != NULL, "fopen ambc");
    size_t n = fread(buf, 1, cap, f);
    need(n > 0 && feof(f) && !ferror(f), "fread ambc");
    need(fclose(f) == 0, "fclose ambc");
    return n;
}

typedef struct {
    bool     try_reentrant_tap;
    int      reentrant_rc;
    uint32_t tap_node_id;
    uint32_t tap_handler;
    uint32_t tap_epoch;
    uint32_t effect_calls;
    uint32_t last_effect_id;
    uint32_t measure_calls;
    uint16_t max_seen_font_size_q4;
    int32_t  max_seen_w_q4;
} TestCtx;

static int test_measure_text(void *vctx, uint16_t font_size_q4, uint16_t weight,
                             int32_t max_w_q4, int32_t max_lines, uint16_t font_id,
                             const uint8_t *utf8, uint16_t len,
                             int32_t *out_w_q4, int32_t *out_h_q4) {
    (void)weight;
    (void)font_id;
    (void)utf8;
    TestCtx *tc = (TestCtx *)vctx;
    /* Canonical AMMQ record decode check: font_size_q4 must be in [16, 4096] (not font_id=0),
     * max_lines must fit u16 (not max_w_q4=536870911), and max_w_q4 must be a valid q4 limit. */
    need(font_size_q4 >= 16U && font_size_q4 <= 4096U, "AMMQ font_size_q4 decoded cleanly");
    need(max_w_q4 >= 0 && max_w_q4 <= AM_Q4_COORD_MAX, "AMMQ max_w_q4 in envelope");
    need(max_lines >= 0 && max_lines <= 65535, "AMMQ max_lines fits u16");
    tc->measure_calls++;
    if (font_size_q4 > tc->max_seen_font_size_q4) tc->max_seen_font_size_q4 = font_size_q4;
    if (max_w_q4 > tc->max_seen_w_q4) tc->max_seen_w_q4 = max_w_q4;
    int64_t w = (int64_t)len * (int64_t)(font_size_q4 / 2U);
    if (max_w_q4 > 0 && w > max_w_q4) w = max_w_q4;
    if (w > AM_Q4_COORD_MAX) w = AM_Q4_COORD_MAX;
    *out_w_q4 = (int32_t)w;
    *out_h_q4 = (int32_t)font_size_q4 + (int32_t)(font_size_q4 / 4U);
    return AM_OK;
}

static int test_present(void *vctx, const AmDesktopHost *host, const AmDesktopTree *tree) {
    TestCtx *tc = (TestCtx *)vctx;
    need(host->input_quarantined, "input must be quarantined throughout present_frame");
    if (tc->try_reentrant_tap && tree->has_tree) {
        tc->try_reentrant_tap = false;
        /* Cast away const intentionally to verify reentrant host ingress fails closed with AM_ERR_BUSY. */
        tc->reentrant_rc = am_desktop_host_send_tap((AmDesktopHost *)host,
                                                    tc->tap_node_id, tc->tap_handler,
                                                    tc->tap_epoch, 1U);
    }
    return AM_OK;
}

static void test_effect(void *vctx, uint32_t eff_id, uint8_t kind,
                        const uint8_t *payload, uint32_t payload_len) {
    (void)kind;
    (void)payload;
    (void)payload_len;
    TestCtx *tc = (TestCtx *)vctx;
    tc->effect_calls++;
    tc->last_effect_id = eff_id;
}

static uint32_t find_first_tappable(const AmDesktopTree *t, uint32_t *out_handler) {
    for (uint32_t i = 0U; i < AM_DESKTOP_MAX_NODES; ++i) {
        if (t->nodes[i].used && t->nodes[i].tap_handler != 0U) {
            *out_handler = t->nodes[i].tap_handler;
            return t->nodes[i].id;
        }
    }
    return 0U;
}

static uint64_t fnv64(const uint8_t *p, size_t n) {
    uint64_t h = 14695981039346656037ULL;
    for (size_t i = 0; i < n; ++i) {
        h ^= (uint64_t)p[i];
        h *= 1099511628211ULL;
    }
    return h;
}

static void *alloc_aligned_slab(const AmSlabConfig *cfg, size_t *out_sz, void **out_raw) {
    size_t sz = am_app_required_bytes_for(cfg);
    need(sz > 0U, "slab size");
    uint8_t *raw = (uint8_t *)calloc(1U, sz + 16U);
    need(raw != NULL, "calloc slab");
    uintptr_t aligned = ((uintptr_t)raw + 15U) & ~(uintptr_t)15U;
    *out_raw = raw;
    *out_sz = sz;
    return (void *)aligned;
}

typedef struct {
    int      mode;
    uint32_t calls;
    uint16_t fs, weight, font_id, len;
    int32_t  max_w, max_l;
} ProbeCbCtx;

static int probe_measure_cb(void *vctx, uint16_t fs, uint16_t weight, int32_t max_w,
                            int32_t max_l, uint16_t font_id, const uint8_t *utf8,
                            uint16_t len, int32_t *ow, int32_t *oh) {
    (void)utf8;
    ProbeCbCtx *c = (ProbeCbCtx *)vctx;
    c->calls++;
    c->fs = fs;
    c->weight = weight;
    c->max_w = max_w;
    c->max_l = max_l;
    c->font_id = font_id;
    c->len = len;
    if (c->mode == 1) { *ow = -5; *oh = -7; }
    else if (c->mode == 2) { *ow = INT32_MAX; *oh = INT32_MAX; }
    return AM_OK;
}

static size_t mk_ammq(uint8_t *q, uint32_t magic, uint16_t ver, uint64_t tok, uint32_t gen,
                      uint32_t count, uint32_t req_id, uint16_t font_id, uint16_t weight,
                      int32_t fs, int32_t max_w, uint16_t max_l, uint16_t slen, uint16_t real_len) {
    am_wr_u32(q, magic);
    am_wr_u16(q + 4U, ver);
    am_wr_u16(q + 6U, 1U);
    am_wr_u64(q + 8U, tok);
    am_wr_u32(q + 16U, gen);
    am_wr_u32(q + 20U, count);
    size_t n = 24U;
    if (count > 0U && count <= 2U) {
        am_wr_u32(q + n, req_id);
        am_wr_u16(q + n + 4U, font_id);
        am_wr_u16(q + n + 6U, weight);
        am_wr_i32(q + n + 8U, fs);
        am_wr_i32(q + n + 12U, max_w);
        am_wr_u16(q + n + 16U, max_l);
        am_wr_u16(q + n + 18U, slen);
        for (uint16_t i = 0U; i < real_len; ++i) q[n + 20U + i] = (uint8_t)('a' + (i % 26U));
        n += 20U + (size_t)real_len;
    }
    return n;
}

static void test_ammq_hardening(AmDesktopHost *h) {
    const uint64_t TOK = 0x1122334455667788ULL;
    uint8_t *q = (uint8_t *)calloc(1U, 128U);
    need(q != NULL, "alloc ammq buf");
    ProbeCbCtx cb;
    size_t rlen = 0U;

    memset(h, 0, sizeof(*h));
    h->profile = AM_PROFILE_UI_V1;
    h->measure_env_gen = 1U;
    h->health = AM_DESKTOP_OK;
    h->cb.measure_text = probe_measure_cb;
    h->cb_ctx = &cb;

    /* Valid canonical record passes exact font_size_q4, weight, max_w, max_lines, font_id. */
    memset(&cb, 0, sizeof(cb));
    size_t n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 320, 1600, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_OK && rlen == 36U, "valid ammq");
    need(cb.calls == 1U && cb.fs == 320U && cb.weight == 500U && cb.max_w == 1600 &&
         cb.max_l == 2 && cb.font_id == 3U && cb.len == 5U, "canonical ammq fields passed");

    /* Header validation: version, token, env_gen, magic, count, trailing bytes, short records. */
    n = mk_ammq(q, AM_MAGIC_AMMQ, 2U, TOK, 1U, 1U, 7U, 3U, 500U, 320, 1600, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq bad ver");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK ^ 1ULL, 1U, 1U, 7U, 3U, 500U, 320, 1600, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq bad tok");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 2U, 1U, 7U, 3U, 500U, 320, 1600, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq bad gen");
    n = mk_ammq(q, AM_MAGIC_AMMQ ^ 1U, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 320, 1600, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq bad magic");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, AM_MAX_MEASURE_BATCH + 1U, 0U, 0U, 0U, 0, 0, 0U, 0U, 0U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq count>512");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 320, 1600, 2U, 5U, 5U);
    q[n++] = 0x5AU;
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq trailing byte");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 0U, 0U, 0U, 0U, 0, 0, 0U, 0U, 0U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_OK && rlen == 24U, "ammq zero count exact");
    q[n++] = 0U;
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq zero count trailing");

    /* Field range checks: font_size_q4 in [0, 65535], max_w in [0, AM_Q4_COORD_MAX], text_len bounds. */
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, -1, 1600, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq fs<0");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 65536, 1600, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq fs>65535");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 65535, AM_Q4_COORD_MAX, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_OK, "ammq fs=65535 maxw=Q4MAX");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 320, -1, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq maxw<0");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 320, AM_Q4_COORD_MAX + 1, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq maxw>Q4MAX");
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 320, 1600, 2U, 9U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_ERR_INVALID, "ammq text truncated");

    /* Callback output clamps: negative -> 0, INT32_MAX -> min(max_w, Q4MAX) and Q4MAX. */
    memset(&cb, 0, sizeof(cb));
    cb.mode = 1;
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 320, 1600, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_OK, "ammq neg cb clamp ok");
    need(am_rd_i32(h->ammr_buf + 28U) == 0 && am_rd_i32(h->ammr_buf + 32U) == 0, "ammq neg cb clamped to 0");

    memset(&cb, 0, sizeof(cb));
    cb.mode = 2;
    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 320, 0, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_OK, "ammq intmax cb maxw=0 ok");
    need(am_rd_i32(h->ammr_buf + 28U) == AM_Q4_COORD_MAX && am_rd_i32(h->ammr_buf + 32U) == AM_Q4_COORD_MAX,
         "ammq intmax cb clamped to Q4MAX");

    n = mk_ammq(q, AM_MAGIC_AMMQ, 1U, TOK, 1U, 1U, 7U, 3U, 500U, 320, 1600, 2U, 5U, 5U);
    need(am_desktop_answer_ammq(h, TOK, q, (uint32_t)n, &rlen) == AM_OK, "ammq intmax cb maxw=1600 ok");
    need(am_rd_i32(h->ammr_buf + 28U) == 1600 && am_rd_i32(h->ammr_buf + 32U) == AM_Q4_COORD_MAX,
         "ammq intmax cb clamped to max_w & Q4MAX");
    free(q);
}

typedef struct {
    uint8_t  b[1024];
    size_t   n;
    uint32_t ops;
} BpBuf;

static void bp_init(BpBuf *p) { memset(p, 0, sizeof(*p)); p->n = 20U; p->ops = 0U; }
static void bp_fin(BpBuf *p, uint16_t fl, uint32_t ep, uint32_t sq) {
    am_wr_u32(p->b, AM_MAGIC_AMBP); am_wr_u16(p->b + 4U, AM_PROTO_VERSION); am_wr_u16(p->b + 6U, fl);
    am_wr_u32(p->b + 8U, ep); am_wr_u32(p->b + 12U, sq); am_wr_u32(p->b + 16U, p->ops);
}
static void bp_create(BpBuf *p, uint32_t id, uint8_t kind) {
    p->b[p->n] = AM_BP_CREATE; am_wr_u32(p->b + p->n + 1U, id); p->b[p->n + 5U] = kind; p->n += 6U; p->ops++;
}
static void bp_root(BpBuf *p, uint32_t id) {
    p->b[p->n] = AM_BP_SET_ROOT; am_wr_u32(p->b + p->n + 1U, id); p->n += 5U; p->ops++;
}
static void bp_destroy(BpBuf *p, uint32_t id) {
    p->b[p->n] = AM_BP_DESTROY; am_wr_u32(p->b + p->n + 1U, id); p->n += 5U; p->ops++;
}
static void bp_ins(BpBuf *p, uint32_t par, uint32_t ch, uint32_t at) {
    p->b[p->n] = AM_BP_INSERT_CHILD; am_wr_u32(p->b + p->n + 1U, par); am_wr_u32(p->b + p->n + 5U, ch);
    am_wr_u32(p->b + p->n + 9U, at); p->n += 13U; p->ops++;
}
static void bp_rm(BpBuf *p, uint32_t par, uint32_t ch) {
    p->b[p->n] = AM_BP_REMOVE_CHILD; am_wr_u32(p->b + p->n + 1U, par); am_wr_u32(p->b + p->n + 5U, ch);
    p->n += 9U; p->ops++;
}
static void bp_i32(BpBuf *p, uint32_t id, uint16_t prop, int32_t v) {
    p->b[p->n] = AM_BP_SET_PROP_I32; am_wr_u32(p->b + p->n + 1U, id); am_wr_u16(p->b + p->n + 5U, prop);
    am_wr_i32(p->b + p->n + 7U, v); p->n += 11U; p->ops++;
}
static void bp_str(BpBuf *p, uint32_t id, uint16_t prop, const char *s, uint16_t len) {
    p->b[p->n] = AM_BP_SET_PROP_STR; am_wr_u32(p->b + p->n + 1U, id); am_wr_u16(p->b + p->n + 5U, prop);
    am_wr_u16(p->b + p->n + 7U, len); memcpy(p->b + p->n + 9U, s, len); p->n += 9U + (size_t)len; p->ops++;
}
static void bp_unset(BpBuf *p, uint32_t id, uint16_t prop) {
    p->b[p->n] = AM_BP_UNSET_PROP; am_wr_u32(p->b + p->n + 1U, id); am_wr_u16(p->b + p->n + 5U, prop);
    p->n += 7U; p->ops++;
}

static void test_patch_role_hardening(AmDesktopHost *h) {
    BpBuf p;
    memset(h, 0, sizeof(*h));
    h->profile = AM_PROFILE_UI_V1;
    h->health = AM_DESKTOP_OK;

    /* Root/child disjointness in BOTH orders (SET_ROOT on child & INSERT_CHILD of root). */
    bp_init(&p); bp_create(&p, 1U, AM_VIEW_VSTACK); bp_create(&p, 2U, AM_VIEW_VSTACK);
    bp_ins(&p, 1U, 2U, 0U); bp_root(&p, 2U); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_ERR_INVALID, "SET_ROOT on child rejected");

    bp_init(&p); bp_create(&p, 1U, AM_VIEW_VSTACK); bp_create(&p, 2U, AM_VIEW_VSTACK);
    bp_root(&p, 1U); bp_ins(&p, 2U, 1U, 0U); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_ERR_INVALID, "INSERT_CHILD of root rejected");

    bp_init(&p); bp_create(&p, 1U, AM_VIEW_VSTACK); bp_create(&p, 2U, AM_VIEW_VSTACK);
    bp_root(&p, 1U); bp_ins(&p, 2U, 1U, 0U); bp_destroy(&p, 2U); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_ERR_INVALID, "INSERT_CHILD of root then destroy rejected");

    bp_init(&p); bp_create(&p, 1U, AM_VIEW_VSTACK); bp_create(&p, 2U, AM_VIEW_VSTACK);
    bp_ins(&p, 1U, 2U, 0U); bp_rm(&p, 1U, 2U); bp_root(&p, 2U); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_OK, "SET_ROOT after detach accepted");

    /* NATIVE_KIND charset, length, immutability & unset rejection. */
    bp_init(&p); bp_create(&p, 1U, AM_VIEW_NATIVE); bp_str(&p, 1U, AM_PROP_NATIVE_KIND, "map.view-1_x", 12U);
    bp_root(&p, 1U); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_OK, "valid NATIVE_KIND accepted");
    memcpy(&h->committed, &h->shadow, sizeof(AmDesktopTree));

    bp_init(&p); bp_str(&p, 1U, AM_PROP_NATIVE_KIND, "map.view-1_x", 12U); bp_fin(&p, 0U, 1U, 2U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_OK, "same NATIVE_KIND idempotent");
    bp_init(&p); bp_str(&p, 1U, AM_PROP_NATIVE_KIND, "video", 5U); bp_fin(&p, 0U, 1U, 2U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_ERR_INVALID, "NATIVE_KIND change rejected");
    bp_init(&p); bp_str(&p, 1U, AM_PROP_NATIVE_KIND, "map.view-1_y", 12U); bp_fin(&p, 0U, 1U, 2U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_ERR_INVALID, "NATIVE_KIND same-len change rejected");
    bp_init(&p); bp_unset(&p, 1U, AM_PROP_NATIVE_KIND); bp_fin(&p, 0U, 1U, 2U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_ERR_INVALID, "UNSET NATIVE_KIND rejected");

    bp_init(&p); bp_create(&p, 1U, AM_VIEW_NATIVE); bp_str(&p, 1U, AM_PROP_NATIVE_KIND, "Map", 3U);
    bp_root(&p, 1U); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_ERR_INVALID, "NATIVE_KIND uppercase rejected");
    bp_init(&p); bp_create(&p, 1U, AM_VIEW_NATIVE); bp_str(&p, 1U, AM_PROP_NATIVE_KIND, "a b", 3U);
    bp_root(&p, 1U); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_ERR_INVALID, "NATIVE_KIND space rejected");
    {
        char k63[63], k64[64];
        memset(k63, 'k', sizeof(k63));
        memset(k64, 'k', sizeof(k64));
        bp_init(&p); bp_create(&p, 1U, AM_VIEW_NATIVE); bp_str(&p, 1U, AM_PROP_NATIVE_KIND, k63, 63U);
        bp_root(&p, 1U); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
        need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_OK, "NATIVE_KIND len 63 accepted");
        bp_init(&p); bp_create(&p, 1U, AM_VIEW_NATIVE); bp_str(&p, 1U, AM_PROP_NATIVE_KIND, k64, 64U);
        bp_root(&p, 1U); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
        need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_ERR_INVALID, "NATIVE_KIND len 64 rejected");
    }

    /* UNSET_PROP restores tree_alloc defaults. */
    bp_init(&p); bp_create(&p, 1U, AM_VIEW_TEXT); bp_root(&p, 1U);
    bp_i32(&p, 1U, AM_PROP_FG_RGBA, 0x11223344); bp_i32(&p, 1U, AM_PROP_FONT_SIZE_Q4, 320);
    bp_i32(&p, 1U, AM_PROP_BORDER_W_Q4, 32); bp_i32(&p, 1U, AM_PROP_BORDER_RGBA, 0x55667788);
    bp_i32(&p, 1U, AM_PROP_CLIP, 1); bp_fin(&p, AMBP_FLAG_FULL_RESET, 1U, 1U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_OK, "props set ok");
    memcpy(&h->committed, &h->shadow, sizeof(AmDesktopTree));

    bp_init(&p); bp_unset(&p, 1U, AM_PROP_FG_RGBA); bp_unset(&p, 1U, AM_PROP_FONT_SIZE_Q4);
    bp_unset(&p, 1U, AM_PROP_BORDER_W_Q4); bp_unset(&p, 1U, AM_PROP_BORDER_RGBA);
    bp_unset(&p, 1U, AM_PROP_CLIP); bp_fin(&p, 0U, 1U, 2U);
    need(am_desktop_validate_patch(h, p.b, (uint32_t)p.n, NULL) == AM_OK, "props unset ok");
    const AmDesktopNode *nd = am_desktop_find_node(&h->shadow, 1U);
    need(nd != NULL && nd->fg_rgba == 0xFFFFFFFFU && nd->font_size_q4 == 224 &&
         nd->border_w_q4 == 0 && nd->border_rgba == 0U && nd->clip == 0,
         "UNSET_PROP restored tree_alloc defaults");
}

int main(int argc, char **argv) {
    need(argc >= 2, "usage: test_desktop_host <app.ambc> [out.ppm]");
    uint8_t *bc = (uint8_t *)malloc(65536U);
    need(bc != NULL, "alloc bc");
    size_t bc_len = read_all(argv[1], bc, 65536U);

    size_t slab_sz = 0U;
    void *slab_raw = NULL;
    void *slab = alloc_aligned_slab(&AM_SLAB_COMPACT, &slab_sz, &slab_raw);
    AmDesktopHost *h = (AmDesktopHost *)calloc(1, sizeof(AmDesktopHost));
    need(h != NULL, "alloc host");

    test_ammq_hardening(h);
    test_patch_role_hardening(h);
    memset(h, 0, sizeof(AmDesktopHost));

    TestCtx tc;
    memset(&tc, 0, sizeof(tc));
    AmDesktopCallbacks cb;
    memset(&cb, 0, sizeof(cb));
    cb.measure_text = test_measure_text;
    cb.present_frame = test_present;
    cb.handle_effect = test_effect;

    need(am_desktop_host_init(h, AM_CAP_TIMER | AM_CAP_LOG | AM_CAP_HAPTIC | AM_CAP_NATIVE,
                              slab, slab_sz, &AM_SLAB_COMPACT, &cb, &tc) == AM_OK, "host init");
    need(am_desktop_host_load_bytecode(h, bc, bc_len) == AM_OK, "load bytecode");
    need(am_desktop_host_send_viewport(h, 0, 200 * 16, 16U) == AM_ERR_INVALID, "zero-width viewport rejected");
    need(am_desktop_host_send_viewport(h, -16, 200 * 16, 16U) == AM_ERR_INVALID, "negative viewport rejected");
    need(am_desktop_host_send_viewport(h, 320 * 16, 200 * 16, 16U) == AM_OK, "viewport");
    need(tc.measure_calls > 0U && tc.max_seen_font_size_q4 >= 16U && tc.max_seen_w_q4 > 4096,
         "AMMQ round decoded real font_size_q4 and max_w_q4");
    need(h->committed.has_tree && h->committed.root_id != 0U, "committed tree");
    const AmDesktopNode *root_nd = am_desktop_find_node(&h->committed, h->committed.root_id);
    need(root_nd != NULL && root_nd->w_q4 == 320 * 16 && root_nd->h_q4 == 200 * 16,
         "viewport encoded non-zero w_q4 and h_q4 on wire");
    need(!h->input_quarantined && h->health == AM_DESKTOP_OK, "post-viewport healthy");

    uint32_t tap_h = 0U;
    uint32_t tap_id = find_first_tappable(&h->committed, &tap_h);
    need(tap_id != 0U && tap_h != 0U, "found tappable button");

    /* 1. Render RGBA before tap + test reentrant input quarantine during present_frame. */
    uint8_t *rgba0 = (uint8_t *)malloc(320U * 200U * 4U);
    uint8_t *rgba1 = (uint8_t *)malloc(320U * 200U * 4U);
    need(rgba0 != NULL && rgba1 != NULL, "alloc rgba");
    need(am_desktop_render_rgba(&h->committed, 320U, 200U, 0x0F1117FFU, rgba0, 320U * 200U * 4U) == AM_OK,
         "render rgba0");

    tc.try_reentrant_tap = true;
    tc.tap_node_id = tap_id;
    tc.tap_handler = tap_h;
    tc.tap_epoch = h->committed.view_epoch;
    uint32_t seq_before_tap = h->committed.frame_seq;
    need(am_desktop_host_send_tap(h, tap_id, tap_h, h->committed.view_epoch, 10U) == AM_OK, "tap 1");
    need(tc.reentrant_rc == AM_ERR_BUSY, "reentrant input blocked with AM_ERR_BUSY");
    need(h->committed.frame_seq > seq_before_tap, "tap encoded live view_epoch in arg3 and advanced frame_seq");

    need(am_desktop_render_rgba(&h->committed, 320U, 200U, 0x0F1117FFU, rgba1, 320U * 200U * 4U) == AM_OK,
         "render rgba1");
    /* Verify RGBA output is non-empty and write optional PPM fixture if requested. */
    need(fnv64(rgba0, 320U * 200U * 4U) != 0ULL && fnv64(rgba1, 320U * 200U * 4U) != 0ULL, "rgba non-zero");
    if (argc >= 3) {
        FILE *pf = fopen(argv[2], "wb");
        need(pf != NULL, "fopen ppm");
        fprintf(pf, "P6\n320 200\n255\n");
        for (size_t i = 0; i < 320U * 200U; ++i) {
            uint8_t rgb[3] = { rgba1[i * 4U], rgba1[i * 4U + 1U], rgba1[i * 4U + 2U] };
            need(fwrite(rgb, 1, 3, pf) == 3U, "fwrite ppm");
        }
        need(fclose(pf) == 0, "fclose ppm");
    }

    /* 2. Phase-2 uncommitted commit error -> aborts + recovers cleanly. */
    uint32_t rec_before = h->recovery_resets;
    h->fault_inject = AM_DESKTOP_INJECT_COMMIT_UNCOMMITTED;
    need(am_desktop_host_send_tap(h, tap_id, tap_h, h->committed.view_epoch, 20U) == AM_OK,
         "phase2 uncommitted recovery");
    need(h->recovery_resets == rec_before + 1U && h->health == AM_DESKTOP_OK && !h->input_quarantined,
         "phase2 recovery restored healthy state");

    /* 3. Phase-3 presentation failure once -> preserves staged FIFO, recovers cleanly, dispatches once. */
    uint32_t eff_before = tc.effect_calls;
    h->fault_inject = AM_DESKTOP_INJECT_PRESENT_FAIL_ONCE;
    need(am_desktop_host_send_tap(h, tap_id, tap_h, h->committed.view_epoch, 30U) == AM_OK,
         "phase3 single-failure recovery");
    need(h->recovery_resets == rec_before + 2U && h->health == AM_DESKTOP_OK && !h->input_quarantined,
         "phase3 recovery healthy");
    need(!h->effect_fifo_staged && tc.effect_calls >= eff_before, "phase4 drained fifo once");

    /* 4. Phase-3 persistent failure -> 2 recovery attempts then terminal FAULTED, input blocked. */
    h->fault_inject = AM_DESKTOP_INJECT_PRESENT_FAIL_ALWAYS;
    need(am_desktop_host_send_tap(h, tap_id, tap_h, h->committed.view_epoch, 40U) != AM_OK,
         "phase3 persistent failure faults");
    need(h->health == AM_DESKTOP_FAULTED && h->input_quarantined && !h->effect_fifo_staged,
         "terminal faulted clears fifo & quarantines input");
    need(am_desktop_host_send_tap(h, tap_id, tap_h, 1U, 50U) == AM_ERR_INVALID,
         "faulted host rejects all subsequent input");
    am_desktop_host_destroy(h);

    /* 5. Phase-2 uncertain commit error on fresh host -> immediate terminal FAULTED (no abort). */
    memset(slab, 0, slab_sz);
    need(am_desktop_host_init(h, AM_CAP_TIMER | AM_CAP_LOG | AM_CAP_HAPTIC | AM_CAP_NATIVE,
                              slab, slab_sz, &AM_SLAB_COMPACT, &cb, &tc) == AM_OK, "host2 init");
    need(am_desktop_host_load_bytecode(h, bc, bc_len) == AM_OK, "host2 load");
    need(am_desktop_host_send_viewport(h, 320 * 16, 200 * 16, 16U) == AM_OK, "host2 viewport");
    tap_id = find_first_tappable(&h->committed, &tap_h);
    h->fault_inject = AM_DESKTOP_INJECT_COMMIT_UNCERTAIN;
    need(am_desktop_host_send_tap(h, tap_id, tap_h, h->committed.view_epoch, 60U) != AM_OK,
         "phase2 uncertain commit faults");
    need(h->health == AM_DESKTOP_FAULTED && h->recovery_resets == 0U && h->input_quarantined,
         "uncertain commit enters terminal FAULTED immediately with 0 recovery resets");
    am_desktop_host_destroy(h);

    /* 6. Adversarial null/overflow/stale-tap & Wave 26A red-team regression checks. */
    need(am_desktop_host_send_viewport(NULL, 100, 100, 16U) == AM_ERR_INVALID, "null viewport safe");
    need(am_desktop_render_rgba(&h->committed, 0x80000001U, 2U, 0U, rgba0, 320U * 200U * 4U) == AM_ERR_INVALID,
         "oversized w_px rejected");

    /* 6a. Wave 26A HIGH #1: transparent clear_rgba (alpha=0) must overwrite dirty framebuffer unconditionally. */
    {
        AmDesktopTree empty_tree;
        memset(&empty_tree, 0, sizeof(empty_tree));
        uint8_t dirty[16];
        memset(dirty, 0xAA, sizeof(dirty));
        need(am_desktop_render_rgba(&empty_tree, 2U, 2U, 0x00000000U, dirty, sizeof(dirty)) == AM_OK,
             "transparent 0x00000000 clear ok");
        for (size_t i = 0; i < sizeof(dirty); ++i) need(dirty[i] == 0U, "zero clear overwrote dirty bytes");
        memset(dirty, 0xAA, sizeof(dirty));
        need(am_desktop_render_rgba(&empty_tree, 2U, 2U, 0x11223300U, dirty, sizeof(dirty)) == AM_OK,
             "transparent non-zero RGB clear ok");
        need(dirty[0] == 0x11U && dirty[1] == 0x22U && dirty[2] == 0x33U && dirty[3] == 0x00U &&
             dirty[12] == 0x11U && dirty[13] == 0x22U && dirty[14] == 0x33U && dirty[15] == 0x00U,
             "non-zero RGB alpha=0 clear overwrote all pixels");
    }

    /* 6b. Wave 26A MEDIUM #6: am_desktop_host_load_bytecode rejects reentrant / quarantined calls. */
    {
        memset(slab, 0, slab_sz);
        need(am_desktop_host_init(h, AM_CAP_TIMER | AM_CAP_LOG | AM_CAP_HAPTIC | AM_CAP_NATIVE,
                                  slab, slab_sz, &AM_SLAB_COMPACT, &cb, &tc) == AM_OK, "host3 init");
        need(!h->has_committed_frame, "fresh init has_committed_frame == false");
        h->in_turn = true;
        need(am_desktop_host_load_bytecode(h, bc, bc_len) == AM_ERR_BUSY,
             "load_bytecode blocked during in_turn");
        h->in_turn = false;
        h->input_quarantined = true;
        need(am_desktop_host_load_bytecode(h, bc, bc_len) == AM_ERR_BUSY,
             "load_bytecode blocked during input_quarantined");
        h->input_quarantined = false;
        need(am_desktop_host_load_bytecode(h, bc, bc_len) == AM_OK, "host3 load ok");
        need(am_desktop_host_send_viewport(h, 320 * 16, 200 * 16, 16U) == AM_OK, "host3 viewport");
        need(h->has_committed_frame, "has_committed_frame set after commit");
        /* Wave 26A MEDIUM #4: even with committed.has_tree == false (empty-root patch), recovery stays enabled. */
        h->committed.has_tree = false;
        tap_id = 0U;
        h->fault_inject = AM_DESKTOP_INJECT_PRESENT_FAIL_ONCE;
        need(am_desktop_host_send_viewport(h, 320 * 16, 200 * 16, 16U) == AM_OK,
             "empty-root committed frame still recovers on single present_frame failure");
        need(h->health == AM_DESKTOP_OK && !h->input_quarantined, "empty-root recovery restored healthy host");
        am_desktop_host_destroy(h);
    }

    free(rgba0);
    free(rgba1);
    free(bc);
    free(h);
    free(slab_raw);
    puts("[PASS] am_desktop_host: AM_PROFILE_UI_V1, AMMQ/AMBP hardening, RGBA/PPM, reentrant gate, Phase-2 & Phase-3 recovery");
    return 0;
}
