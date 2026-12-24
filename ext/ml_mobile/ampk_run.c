/* AMPK freestanding core: 6-region slab layout, streaming XXH64, token/text/speech/VAD/vision state machines. */
#include "ampk_rt_internal.h"
#if defined(__clang__)
#define RUN_MINSIZE __attribute__((minsize))
#define RUN_COLD static __attribute__((noinline, minsize))
#else
#define RUN_MINSIZE
#define RUN_COLD static __attribute__((noinline))
#endif
RUN_COLD int run_err(ampk_err *e, int code, const char *msg) { return ampk_set_err(e, code, msg); }
#define run_fmt(e, m) run_err((e), AMPK_ERR_FORMAT, (m))
#define run_arg(e, m) run_err((e), AMPK_ERR_ARG, (m))
#define XXH64_P1 11400714785074694791ull
#define XXH64_P2 14029467366897019727ull
#define XXH64_P3 1609587929392839161ull
#define XXH64_P4 9650029242287828579ull
#define XXH64_P5 2870177450012600261ull
static inline uint64_t xxh_rotl(uint64_t x, int r) { return (x << r) | (x >> (64 - r)); }
static inline uint64_t xxh_round(uint64_t acc, uint64_t in) { return xxh_rotl(acc + in * XXH64_P2, 31) * XXH64_P1; }
static inline uint64_t xxh_merge(uint64_t acc, uint64_t v) { return (acc ^ xxh_round(0u, v)) * XXH64_P1 + XXH64_P4; }
static inline void xxh_stripe(ampk_xxh64_state *s, const uint8_t *p) {
    s->v1 = xxh_round(s->v1, ampk_le64(p)); s->v2 = xxh_round(s->v2, ampk_le64(p + 8));
    s->v3 = xxh_round(s->v3, ampk_le64(p + 16)); s->v4 = xxh_round(s->v4, ampk_le64(p + 24));
}
void ampk_xxh64_init(ampk_xxh64_state *s) { s->v1 = XXH64_P1 + XXH64_P2; s->v2 = XXH64_P2; s->v3 = 0u; s->v4 = 0u - XXH64_P1; s->total = 0u; s->memsize = 0u; }
void ampk_xxh64_update(ampk_xxh64_state *s, const uint8_t *data, size_t len) {
    if (len == 0u) return;
    s->total += len; const uint8_t *p = data; size_t rem = len;
    if (s->memsize + rem < 32u) { AMPK_MEMCPY(s->mem + s->memsize, p, rem); s->memsize += (uint32_t)rem; return; }
    if (s->memsize > 0u) { size_t fill = 32u - s->memsize; AMPK_MEMCPY(s->mem + s->memsize, p, fill); xxh_stripe(s, s->mem); p += fill; rem -= fill; s->memsize = 0u; }
    for (; rem >= 32u; p += 32u, rem -= 32u) xxh_stripe(s, p);
    if (rem > 0u) { s->memsize = (uint32_t)rem; AMPK_MEMCPY(s->mem, p, rem); }
}
uint64_t ampk_xxh64_final(const ampk_xxh64_state *s) {
    uint64_t h = XXH64_P5;
    if (s->total >= 32u) {
        h = xxh_rotl(s->v1, 1) + xxh_rotl(s->v2, 7) + xxh_rotl(s->v3, 12) + xxh_rotl(s->v4, 18);
        h = xxh_merge(xxh_merge(xxh_merge(xxh_merge(h, s->v1), s->v2), s->v3), s->v4);
    }
    h += s->total; const uint8_t *p = s->mem; size_t rem = s->memsize;
    for (; rem >= 8u; p += 8u, rem -= 8u) h = xxh_rotl(h ^ xxh_round(0u, ampk_le64(p)), 27) * XXH64_P1 + XXH64_P4;
    if (rem >= 4u) { h = xxh_rotl(h ^ ((uint64_t)ampk_le32(p) * XXH64_P1), 23) * XXH64_P2 + XXH64_P3; p += 4u; rem -= 4u; }
    for (; rem > 0u; p++, rem--) h = xxh_rotl(h ^ ((uint64_t)(*p) * XXH64_P5), 11) * XXH64_P1;
    h ^= h >> 33; h *= XXH64_P2; h ^= h >> 29; h *= XXH64_P3; return h ^ (h >> 32);
}
static inline int reader_read_once(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n, size_t *got) {
    return r->read_at ? r->read_at(r->ctx, off, dst, n, got) : r->read_seq(r->ctx, dst, n, got);
}
static int reader_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n) {
    for (size_t done = 0u, got = 0u; done < n; done += got)
        if (reader_read_once(r, off + done, dst + done, n - done, &got) != 0 || got == 0u || got > n - done) return 0;
    return 1;
}
RUN_MINSIZE int ampk_verify_hash(const ampk_reader *r, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq)) return run_arg(e, "invalid reader");
    uint64_t fsize = 0u;
    if (r->size(r->ctx, &fsize) != 0 || fsize < AMPK_PREFIX_BYTES || fsize >= AMPK_FILE_LIMIT) return run_fmt(e, "invalid package size");
    uint8_t buf[4096], b = 0u; ampk_prefix_info pi; ampk_diag diag;
    if (!reader_read_exact(r, 0u, buf, AMPK_PREFIX_BYTES)) return run_fmt(e, "short prefix read");
    if (ampk_validate_prefix(buf, fsize, 0, &pi, &diag) != AMPK_OK) return run_fmt(e, "prefix validation failed");
    uint64_t expected = ampk_le64(buf + 56u); AMPK_MEMSET(buf + 56u, 0, 8u);
    ampk_xxh64_state st; ampk_xxh64_init(&st); ampk_xxh64_update(&st, buf, AMPK_PREFIX_BYTES);
    for (uint64_t pos = AMPK_PREFIX_BYTES; pos < fsize;) {
        size_t want = (fsize - pos > sizeof(buf)) ? sizeof(buf) : (size_t)(fsize - pos);
        if (!reader_read_exact(r, pos, buf, want)) return run_fmt(e, "short read during hash verification");
        ampk_xxh64_update(&st, buf, want); pos += want;
    }
    size_t extra = 0u;
    if (reader_read_once(r, fsize, &b, 1u, &extra) != 0 || extra != 0u) return run_fmt(e, "trailing bytes past file size");
    return (ampk_xxh64_final(&st) == expected) ? AMPK_OK : run_fmt(e, "XXH64 hash mismatch");
}
/* The layout leaf consumes the validated prefix, not raw section headers. */
#define L(f,o) (offsetof(ampk_layout,f)==(o))
_Static_assert(sizeof(ampk_layout)==296 && L(r0_off,0) && L(r0_size,8) && L(r0_gpu_off,16) && L(r1_off,24) &&
    L(r1_size,32) && L(r2_off,40) && L(r2_size,48) && L(r3_off,56) && L(r3_size,64) && L(r4_off,72) &&
    L(r4_size,80) && L(r5_off,88) && L(r5_size,96) && L(slab_size,104) && L(per_thread_scratch,112) &&
    L(kv_row_bytes,120) && L(kv_head_stride,128) && L(kv_side_stride,136) && L(kv_layer_stride,144) &&
    L(plan_work_off,152) && L(plan_work_size,160) && L(rank_bmp_off,168) && L(rank_bmp_size,176) &&
    L(trie_off,184) && L(trie_size,192) && L(vocab_idx_off,200) && L(vocab_idx_size,208) && L(meta_off,216) &&
    L(tensors_off,224) && L(plan_off,232) && L(memplan_off,240) && L(tok_off,248) && L(wasm_ingress_off,256) &&
    L(wasm_ingress_size,264) && L(vis_ws_off,272) && L(vis_ws_size,280) && L(eff_ctx,288) && L(eff_threads,292),
    "ampk_open_layout ABI");
#define O(f,n) (offsetof(ampk_open_opts,f)==(n))
_Static_assert(O(weights,0) && O(max_ctx,4) && O(threads,8) && O(margin_bytes,24) && O(max_input,40) &&
    AMPK_SEC_META==1 && AMPK_SEC_TENSORS==2 && AMPK_SEC_WEIGHTS==3 && AMPK_SEC_PLAN==4 && AMPK_SEC_MEMPLAN==5 &&
    AMPK_SEC_TOKENIZER==6 && AMPK_M_STATIC_REGION==8 && AMPK_M_LAYERS==36 && AMPK_M_T_MAX==68 &&
    AMPK_M_MERGES==164 && AMPK_M_SPECIAL_BYTES==168 && AMPK_M_MAX_THREADS==172 && AMPK_BOUNCE_BYTES==65536 &&
    AMPK_WEIGHTS_COPY==0 && AMPK_WEIGHTS_MAP==1 && AMPK_KIND_VISION==4 && AMPK_M_MODEL_KIND==0 &&
    AMPK_M_KV_HEADS==56 && AMPK_M_HEAD_DIM==60 && AMPK_M_KV_FORMAT==76 && AMPK_DT_F16==1, "ampk_open_layout inputs");
#define B(f,n) (offsetof(ampk_budget_info,f)==(n))
_Static_assert(sizeof(ampk_budget_info)==88 && B(total_bytes,0) && B(owned_bytes,8) && B(measured_bytes,16) &&
    B(cgroup_bytes,24) && B(margin_bytes,32) && B(slab_bytes,40) && B(worker_stack_bytes,48) &&
    B(mapped_weights_bytes,56) && B(eff_ctx,64) && B(eff_threads,68) && B(wasm_initial_extent,72) &&
    B(wasm_retained_bytes,80), "ampk_budget_info ABI");
AMPK_INTERNAL int64_t ampk_open_layout(uint8_t *l_base, int64_t l_len, const uint8_t *s_base, int64_t s_len,
    const uint8_t *m_base, int64_t m_len, const uint8_t *o_base, int64_t o_len, uint8_t *b_base, int64_t b_len);
RUN_MINSIZE int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *o, uint64_t base,
                                    uint64_t stack, ampk_layout *lay, ampk_budget_info *bi, ampk_err *e) {
    static const char msg[][30] = {"", "invalid weights mode", "eff_ctx must be >= 1",
        "vision max_input exceeds 4096", "layout overflow", "budget overflow"};
    uint64_t sizes[13];
    for (unsigned k = 1; k <= 6; ++k) sizes[k-1] = pi->idx[k] < 0 ? 0 : pi->sec[pi->idx[k]].size;
    sizes[6] = base;
    sizes[7] = ampk_per_thread_scratch(pi);
    sizes[8] = ampk_plan_work_bytes(pi);
    sizes[9] = sizes[5] ? ampk_tok_vocab_idx_bytes(ampk_meta32(pi, AMPK_M_ARCH), ampk_meta32(pi, AMPK_M_VOCAB),
                                                  ampk_meta32(pi, AMPK_M_MERGES)) : 0;
    ampk_vis_ws_layout vw = {0};
    if (ampk_meta32(pi, AMPK_M_MODEL_KIND) == AMPK_KIND_VISION) ampk_vis_ws(ampk_meta32(pi, AMPK_M_IMAGE_SIZE), &vw);
    sizes[10] = vw.size;
    sizes[11] = 0;
#if defined(__wasm__)
    sizes[11] = 1;
#endif
    sizes[12] = stack;
    AMPK_MEMSET(lay, 0, sizeof(*lay));
    int64_t r = ampk_open_layout((uint8_t *)lay, sizeof(*lay), (const uint8_t *)sizes, sizeof(sizes), pi->meta,
        AMPK_META_PREFIX_BYTES, (const uint8_t *)(o ? o : &(ampk_open_opts){0}), sizeof(*o),
        (uint8_t *)bi, bi ? sizeof(*bi) : 0);
    return r ? run_err(e, r <= 3 ? AMPK_ERR_ARG : AMPK_ERR_FORMAT, msg[r]) : AMPK_OK;
}
static inline void wpg_reset(ampk_model *m) { AMPK_MEMSET(&m->wpg, 0, sizeof(m->wpg)); m->wpg.valid = 1; m->wpg_tent.valid = 0; }
RUN_COLD uint32_t wpg_advance_one(const ampk_whisper_meta *wm, ampk_wpg_cache *c, int32_t tok, uint32_t idx) {
    uint32_t next_st = ampk_whisper_grammar_step(wm, c->st, tok, idx, &c->hdr_len, &c->has_nots);
    if (next_st == UINT32_MAX) return UINT32_MAX;
    if (next_st == AMPK_WPG_SAMPLED && idx >= c->hdr_len && (uint32_t)tok > wm->first_ts) c->last_ts = (uint32_t)tok;
    c->st = next_st; c->len = idx + 1u; return next_st;
}
RUN_COLD uint32_t wpg_sync(ampk_model *m) {
    if (m->wpg.valid && m->wpg.len == m->committed_pos) return m->wpg.st;
    wpg_reset(m); const int32_t *hist = (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
    if (m->committed_pos > 0u && !hist) return (m->wpg.st = UINT32_MAX);
    for (uint32_t i = 0u; i < m->committed_pos; i++)
        if (wpg_advance_one(&m->wm, &m->wpg, hist[i], i) == UINT32_MAX) return (m->wpg.st = UINT32_MAX);
    return m->wpg.st;
}
RUN_MINSIZE int ampk_init_roles(ampk_model *m, ampk_err *e) {
    AMPK_MEMSET(m->role_ptr, 0, sizeof(m->role_ptr)); AMPK_MEMSET(m->role_size, 0, sizeof(m->role_size));
    uint32_t nb = ampk_le16(m->memplan_sec + AMPK_MP_BUFFERS), nr = ampk_le16(m->memplan_sec + AMPK_MP_ROLES);
    const uint8_t *bufs = m->memplan_sec + AMPK_MEMPLAN_HEADER, *roles = bufs + 32ull * nb;
    for (uint32_t i = 0; i < nr; i++) {
        uint32_t r = ampk_le16(roles + 8ull * i + AMPK_R_ROLE), bid = ampk_le32(roles + 8ull * i + AMPK_R_BUFFER);
        if (r >= 1u && r <= AMPK_ROLE_MAX && bid < nb) {
            const uint8_t *b = bufs + 32ull * bid;
            m->role_ptr[r] = m->r2_static + ampk_le64(b + AMPK_B_OFFSET); m->role_size[r] = ampk_le64(b + AMPK_B_SIZE);
        }
    }
    _Static_assert(AMPK_PROG_STEP == 1u && AMPK_PROG_AUDIO_ENCODE == 2u && AMPK_PROG_VAD_STEP == 3u && AMPK_PROG_IMAGE_ENCODE == 4u, "program kind table index pin");
    uint32_t *pfirst[4] = {&m->step_first_op, &m->audio_first_op, &m->vad_first_op, &m->image_first_op};
    uint32_t *pcnt[4] = {&m->step_op_count, &m->audio_op_count, &m->vad_op_count, &m->image_op_count};
    for (uint32_t i = 0; i < 4u; i++) *pfirst[i] = *pcnt[i] = 0u;
    m->enc_state = AMPK_ENC_NONE; wpg_reset(m);
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS), kind = ampk_meta32(&m->pi, AMPK_M_MODEL_KIND);
    const uint8_t *pgs = m->plan_sec + AMPK_PLAN_HEADER;
    for (uint32_t i = 0; i < np; i++) {
        uint32_t pk = ampk_le32(pgs + 16ull * i + AMPK_PG_KIND);
        if (pk >= AMPK_PROG_STEP && pk <= AMPK_PROG_IMAGE_ENCODE) {
            *pfirst[pk - 1u] = ampk_le32(pgs + 16ull * i + AMPK_PG_FIRST); *pcnt[pk - 1u] = ampk_le32(pgs + 16ull * i + AMPK_PG_COUNT);
        }
    }
    static const uint8_t k_req[4] = {(1u << AMPK_KIND_TEXT) | (1u << AMPK_KIND_WHISPER), (1u << AMPK_KIND_WHISPER), (1u << AMPK_KIND_VAD), (1u << AMPK_KIND_VISION)};
    for (int i = 0; i < 4; i++) if (kind < 8u && (k_req[i] & (1u << kind)) && *pcnt[i] == 0u) return run_fmt(e, "missing required program");
    return AMPK_OK;
}
#define AMPK_WEAK __attribute__((weak, noinline))
#if !defined(AMPK_SPEECH_STRONG)
AMPK_WEAK int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *t, uint64_t l, ampk_err *e) { (void)m; (void)t; (void)l; return run_err(e, AMPK_ERR_UNSUPPORTED, "Whisper runtime not linked"); }
AMPK_WEAK uint32_t ampk_whisper_grammar_step(const ampk_whisper_meta *w, uint32_t s, int32_t t, uint32_t i, uint32_t *oh, int *on) { (void)w; (void)s; (void)t; (void)i; (void)oh; (void)on; return UINT32_MAX; }
AMPK_WEAK uint32_t ampk_whisper_grammar_state(const ampk_whisper_meta *w, const int32_t *h, uint32_t l, uint32_t *oh, int *on) { (void)w; (void)h; (void)l; if (oh) *oh = 0u; if (on) *on = 0; return UINT32_MAX; }
AMPK_WEAK int ampk_whisper_grammar_accept(const ampk_whisper_meta *w, const int32_t *h, uint32_t c, const int32_t *a, uint32_t n) { (void)w; (void)h; (void)c; (void)a; (void)n; return 0; }
AMPK_WEAK int ampk_exec_logit_rules(ampk_model *m, uint32_t t) { (void)m; (void)t; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t l, float s, uint32_t n) { (void)m; (void)v; (void)l; (void)s; (void)n; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_audio_encode(ampk_model *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_vad_step(ampk_model *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
#endif
#if !defined(AMPK_VISION_STRONG)
AMPK_WEAK int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb, size_t l, int32_t w, int32_t h, int32_t s, const float **oe, int32_t *od, ampk_err *e) { (void)m; (void)rgb; (void)l; (void)w; (void)h; (void)s; (void)oe; (void)od; return run_err(e, AMPK_ERR_UNSUPPORTED, "vision runtime not linked"); }
AMPK_WEAK int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn r, void *c, int32_t w, int32_t h, const float **oe, int32_t *od, ampk_err *e) { (void)m; (void)r; (void)c; (void)w; (void)h; (void)oe; (void)od; return run_err(e, AMPK_ERR_UNSUPPORTED, "vision runtime not linked"); }
#endif
static inline void zero_roles(ampk_model *m, const uint8_t *roles, size_t n) {
    for (size_t i = 0; i < n; i++) if (m->role_ptr[roles[i]] && m->role_size[roles[i]]) AMPK_MEMSET(m->role_ptr[roles[i]], 0, (size_t)m->role_size[roles[i]]);
}
static void reset_decoder_empty(ampk_model *m) {
    static const uint8_t r[6] = {AMPK_ROLE_TOKENS_IN, AMPK_ROLE_LOGITS_OUT, AMPK_ROLE_TOKEN_HISTORY, AMPK_ROLE_SAMPLER_SCRATCH, AMPK_ROLE_TOKENIZER_SCRATCH, AMPK_ROLE_LOGIT_MASK};
    zero_roles(m, r, sizeof(r));
    if (m->r3_kv && m->lay.r3_size > 0u) AMPK_MEMSET(m->r3_kv, 0, (size_t)m->lay.r3_size);
    m->committed_pos = 0u; m->state = AMPK_STATE_EMPTY; wpg_reset(m);
}
typedef struct { ampk_model *m; ampk_tok_iter_fn iter; const void *iter_ctx; uint32_t n; } prefill_fenv_ctx;
static int array_tok_iter(const void *ctx, uint32_t idx, int32_t *out) { *out = ((const int32_t *)ctx)[idx]; return 1; }
static int prefill_fenv_body(void *p) {
    prefill_fenv_ctx *c = (prefill_fenv_ctx *)p; ampk_model *m = c->m;
    uint32_t p_cap = ampk_meta32(&m->pi, AMPK_M_P), cur_pos = m->committed_pos;
    int32_t *hist = (int32_t *)(void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY], *tok_in = (int32_t *)(void *)m->role_ptr[AMPK_ROLE_TOKENS_IN];
    for (uint32_t done = 0u; done < c->n;) {
        uint32_t chunk = (c->n - done > p_cap) ? p_cap : (c->n - done); int is_last = (done + chunk == c->n);
        for (uint32_t i = 0; i < chunk; i++) {
            int32_t t = 0; if (!c->iter(c->iter_ctx, done + i, &t)) return AMPK_ERR_ARG;
            tok_in[i] = hist[cur_pos + i] = t;
        }
#if !defined(__wasm__)
        int rc = (m->metal_active && m->metal_exec_step) ? m->metal_exec_step(m, cur_pos, chunk, is_last) : ampk_exec_step(m, cur_pos, chunk, is_last);
#else
        int rc = ampk_exec_step(m, cur_pos, chunk, is_last);
#endif
        if (rc != AMPK_OK) return rc;
        cur_pos += chunk; done += chunk;
    }
    return AMPK_OK;
}
RUN_COLD int check_text_ready(const ampk_model *m, int check_wm, int *out_whisper, ampk_err *e) {
    if (!m) return run_arg(e, "null model");
    uint32_t kind = ampk_meta32(&m->pi, AMPK_M_MODEL_KIND);
    if ((kind != AMPK_KIND_TEXT && kind != AMPK_KIND_WHISPER) || m->step_op_count == 0u) return run_err(e, AMPK_ERR_UNSUPPORTED, "model lacks text STEP program");
    int is_w = (kind == AMPK_KIND_WHISPER);
    if (is_w && (m->enc_state != AMPK_ENC_VALID || (check_wm && !m->wm.valid))) return run_arg(e, "Whisper encoder state not valid");
    if (out_whisper) *out_whisper = is_w;
    return AMPK_OK;
}
RUN_MINSIZE int ampk_prefill_iter(ampk_model *m, int32_t n, ampk_tok_iter_fn iter, const void *ctx, ampk_err *e) {
    int is_w = 0, rc = check_text_ready(m, 1, &is_w, e); if (rc != AMPK_OK) return rc;
    if (m->state == AMPK_STATE_POISONED || !iter || n <= 0 || (uint32_t)n > m->eff_ctx - m->committed_pos)
        return run_arg(e, "invalid prefill state or token count");
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    for (uint32_t i = 0; i < (uint32_t)n; i++) {
        int32_t t = 0; if (!iter(ctx, i, &t) || t < 0 || (uint32_t)t >= vocab) return run_arg(e, "token id out of vocab range");
    }
    ampk_wpg_cache tent = {0};
    if (is_w) {
        if (wpg_sync(m) == UINT32_MAX) return run_arg(e, "invalid Whisper history");
        tent = m->wpg;
        for (uint32_t i = 0; i < (uint32_t)n; i++) {
            int32_t t = 0; if (!iter(ctx, i, &t)) return run_arg(e, "token iterator failed");
            if (wpg_advance_one(&m->wm, &tent, t, m->committed_pos + i) == UINT32_MAX) return run_arg(e, "token violates Whisper prompt grammar");
        }
        m->wpg_tent = tent; m->wpg_tent.valid = 1;
    }
    prefill_fenv_ctx pctx = {m, iter, ctx, (uint32_t)n};
    rc = ampk_fenv_call(prefill_fenv_body, &pctx); m->wpg_tent.valid = 0;
    if (rc != AMPK_OK) { m->state = AMPK_STATE_POISONED; return run_err(e, rc, "STEP execution failed"); }
    if (is_w) { m->wpg = tent; m->wpg.valid = 1; }
    m->committed_pos += (uint32_t)n; m->state = AMPK_STATE_READY; return AMPK_OK;
}
int ampk_prefill(ampk_model *m, const int32_t *tokens, int32_t n, ampk_err *e) {
    return tokens ? ampk_prefill_iter(m, n, array_tok_iter, tokens, e) : run_arg(e, "invalid prefill state or token count");
}
int ampk_append(ampk_model *m, int32_t token, ampk_err *e) { return ampk_prefill(m, &token, 1, e); }
typedef struct { ampk_model *m; const ampk_sampling *s; int32_t *out_token; ampk_err *e; } sample_fenv_ctx;
static int sample_fenv_body(void *p) {
    sample_fenv_ctx *c = (sample_fenv_ctx *)p; ampk_model *m = c->m; uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
#if !defined(__wasm__)
    if (m->metal_active && m->metal_sample_argmax) {
        if (!ampk_validate_sampling_params(c->s, vocab)) return run_arg(c->e, "invalid sampling arguments");
        if (c->s->temperature == 0.0 && c->s->repetition_penalty == 1.0 && !m->role_ptr[AMPK_ROLE_LOGIT_MASK]) {
            int rc = m->metal_sample_argmax(m, c->out_token);
            return (rc == AMPK_OK) ? AMPK_OK : run_err(c->e, rc, rc == AMPK_ERR_BACKEND ? "Metal argmax command buffer failed" : "Metal argmax failed");
        }
    }
#endif
    return ampk_sample_core((const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT], vocab, m->role_ptr[AMPK_ROLE_LOGIT_MASK],
                            (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY], m->committed_pos, (uint64_t)m->committed_pos,
                            m->role_ptr[AMPK_ROLE_SAMPLER_SCRATCH], m->role_size[AMPK_ROLE_SAMPLER_SCRATCH], c->s, c->out_token, c->e);
}
RUN_COLD int sample_ready(ampk_model *m, const ampk_sampling *s, int32_t *out_token, int for_dec, ampk_err *e) {
    int is_w = 0, rc = check_text_ready(m, 0, &is_w, e); if (rc != AMPK_OK) return rc;
    if (m->state != AMPK_STATE_READY || !s || !out_token || (for_dec && m->committed_pos >= m->eff_ctx))
        return run_arg(e, for_dec ? "invalid decode state or context full" : "model not in READY state or null output");
    if (is_w) {
        uint32_t gst = wpg_sync(m);
        if (gst == UINT32_MAX || gst < AMPK_WPG_HDR_DONE || (for_dec && gst == AMPK_WPG_AFTER_EOT))
            return run_arg(e, for_dec ? "Whisper header incomplete or already at end of text" : "Whisper header incomplete");
    }
    sample_fenv_ctx ctx = {m, s, out_token, e}; return ampk_fenv_call(sample_fenv_body, &ctx);
}
int ampk_sample(ampk_model *m, const ampk_sampling *s, int32_t *out, ampk_err *e) { return sample_ready(m, s, out, 0, e); }
int ampk_decode(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    int32_t tok = -1; int rc = sample_ready(m, s, out_token ? &tok : NULL, 1, e);
    if (rc != AMPK_OK || (rc = ampk_append(m, tok, e)) != AMPK_OK) return rc;
    *out_token = tok; return AMPK_OK;
}
RUN_MINSIZE int ampk_reset(ampk_model *m, int32_t keep_pos, ampk_err *e) {
    int rc = check_text_ready(m, 0, NULL, e); if (rc != AMPK_OK) return rc;
    if (keep_pos < 0 || (uint32_t)keep_pos > m->committed_pos) return run_arg(e, "keep_pos out of range");
    if (keep_pos == 0) reset_decoder_empty(m);
    else { if ((uint32_t)keep_pos < m->committed_pos) { m->wpg.valid = 0; m->wpg_tent.valid = 0; } m->committed_pos = (uint32_t)keep_pos; m->state = AMPK_STATE_NO_LOGITS; }
    return AMPK_OK;
}
const float *ampk_logits(const ampk_model *m, int32_t *out_vocab) {
    if (!m || m->state != AMPK_STATE_READY || !m->role_ptr[AMPK_ROLE_LOGITS_OUT]) { if (out_vocab) *out_vocab = 0; return NULL; }
    if (out_vocab) *out_vocab = (int32_t)ampk_meta32(&m->pi, AMPK_M_VOCAB);
    return (const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT];
}
RUN_MINSIZE uint64_t ampk_test_model_kv_hash(const ampk_model *m) {
    if (!m || !m->r3_kv || m->committed_pos == 0u) return 0u;
    uint32_t layers = ampk_meta32(&m->pi, AMPK_M_LAYERS), kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    ampk_xxh64_state st; ampk_xxh64_init(&st);
    for (uint32_t l = 0; l < layers; l++) for (uint32_t s = 0; s < 2u; s++) for (uint32_t h = 0; h < kvh; h++)
        ampk_xxh64_update(&st, m->r3_kv + (uint64_t)l * m->lay.kv_layer_stride + (uint64_t)s * m->lay.kv_side_stride + (uint64_t)h * m->lay.kv_head_stride, (size_t)(m->committed_pos * m->lay.kv_row_bytes));
    return ampk_xxh64_final(&st);
}
static int audio_encode_fenv_body(void *p) { return ampk_exec_audio_encode((ampk_model *)p); }
static int vad_step_fenv_body(void *p) { return ampk_exec_vad_step((ampk_model *)p); }
RUN_COLD int check_model_kind(const ampk_model *m, uint32_t want_kind, uint32_t op_cnt, int need_ops, const char *unsup_msg, ampk_err *e) {
    if (!m) return run_arg(e, "null model");
    return (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != want_kind || (need_ops && op_cnt == 0u)) ? run_err(e, AMPK_ERR_UNSUPPORTED, unsup_msg) : AMPK_OK;
}
RUN_COLD int fail_audio_encode(ampk_model *m, ampk_err *e, int rc, const char *msg) {
    static const uint8_t enc_role[1] = {AMPK_ROLE_ENCODER_KV};
    zero_roles(m, enc_role, 1u); m->enc_state = AMPK_ENC_NONE; reset_decoder_empty(m); return run_err(e, rc, msg);
}
RUN_MINSIZE int ampk_audio_encode(ampk_model *m, const float *pcm_16k, int32_t n_samples, ampk_err *e) {
    int rc = check_model_kind(m, AMPK_KIND_WHISPER, m ? m->audio_op_count : 0u, 1, "model lacks Whisper AUDIO_ENCODE program", e);
    if (rc != AMPK_OK) return rc;
    uint32_t win = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
    if (!pcm_16k || n_samples <= 0 || (uint32_t)n_samples > win) return run_arg(e, "invalid PCM input or sample count");
    if (ampk_check_finite_f32(pcm_16k, (size_t)(uint32_t)n_samples) != AMPK_OK) return fail_audio_encode(m, e, AMPK_ERR_NONFINITE, "non-finite PCM sample in audio_encode");
    float *pcm_dst = (float *)(void *)m->role_ptr[AMPK_ROLE_PCM_IN];
    if (!pcm_dst) return fail_audio_encode(m, e, AMPK_ERR_BACKEND, "PCM_IN role unavailable");
    if (pcm_dst != pcm_16k) AMPK_MEMCPY(pcm_dst, pcm_16k, (size_t)(uint32_t)n_samples * sizeof(float));
    if ((uint32_t)n_samples < win) AMPK_MEMSET(pcm_dst + (uint32_t)n_samples, 0, (size_t)(win - (uint32_t)n_samples) * sizeof(float));
    if ((rc = ampk_fenv_call(audio_encode_fenv_body, m)) != AMPK_OK) return fail_audio_encode(m, e, rc, "AUDIO_ENCODE execution failed");
    m->enc_state = AMPK_ENC_VALID; reset_decoder_empty(m); return AMPK_OK;
}
RUN_MINSIZE int ampk_vad_step(ampk_model *m, const float *pcm_512, float *out_prob, ampk_err *e) {
    int rc = check_model_kind(m, AMPK_KIND_VAD, m ? m->vad_op_count : 0u, 1, "model lacks VAD_STEP program", e);
    if (rc != AMPK_OK) return rc;
    if (!pcm_512 || !out_prob) return run_arg(e, "null pcm_512 or out_prob");
    if (ampk_check_finite_f32(pcm_512, 512u) != AMPK_OK) return run_err(e, AMPK_ERR_NONFINITE, "non-finite PCM sample in vad_step");
    if (!m->role_ptr[AMPK_ROLE_PCM_IN] || !m->role_ptr[AMPK_ROLE_VAD_PROB_OUT] || !m->role_ptr[AMPK_ROLE_VAD_STATE] || !m->role_ptr[AMPK_ROLE_VAD_STAGE])
        return run_err(e, AMPK_ERR_BACKEND, "VAD roles unavailable");
    AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_PCM_IN], pcm_512, 512u * sizeof(float));
    if ((rc = ampk_fenv_call(vad_step_fenv_body, m)) != AMPK_OK) return run_err(e, rc, "VAD_STEP execution failed");
    float prob = 0.0f; AMPK_MEMCPY(&prob, m->role_ptr[AMPK_ROLE_VAD_PROB_OUT], sizeof(float));
    if (!ampk_is_finite(prob) || ampk_check_finite_f32((const float *)(const void *)m->role_ptr[AMPK_ROLE_VAD_STAGE], (size_t)(m->role_size[AMPK_ROLE_VAD_STAGE] / sizeof(float))) != AMPK_OK)
        return run_err(e, AMPK_ERR_NONFINITE, "non-finite VAD output or state");
    AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_VAD_STATE], m->role_ptr[AMPK_ROLE_VAD_STAGE], (size_t)m->role_size[AMPK_ROLE_VAD_STATE]);
    *out_prob = prob; return AMPK_OK;
}
RUN_MINSIZE int ampk_vad_reset(ampk_model *m, ampk_err *e) {
    int rc = check_model_kind(m, AMPK_KIND_VAD, 0u, 0, "model is not a VAD model", e); if (rc != AMPK_OK) return rc;
    static const uint8_t r[4] = {AMPK_ROLE_VAD_STATE, AMPK_ROLE_VAD_STAGE, AMPK_ROLE_VAD_PROB_OUT, AMPK_ROLE_PCM_IN};
    zero_roles(m, r, sizeof(r)); return AMPK_OK;
}
int ampk_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h, int32_t stride, const float **out_emb, int32_t *out_dim, ampk_err *e) {
    return m ? ampk_exec_image_embed(m, rgb8, len, w, h, stride, out_emb, out_dim, e) : run_arg(e, "null model");
}
uint32_t ampk_metal_active_profile(const ampk_model *m) {
#if defined(__wasm__)
    (void)m; return AMPK_MTL_PROF_NONE;
#else
    return (m && m->metal_active && m->metal_stats.profile <= AMPK_MTL_PROF_FTZ_V1) ? m->metal_stats.profile : AMPK_MTL_PROF_NONE;
#endif
}
