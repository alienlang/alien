/* AMPK freestanding core: 6-region slab layout, streaming XXH64 verification, TOKENIZER validation,
 * token byte decoding and the text state machine (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.2,
 * 6.3, 7.2, 7.4 and Appendix A.8). Zero OS headers, zero heap allocations. */
#include "ampk_rt_internal.h"

/* Out-of-line cold error setter & cold-section attributes shared across ampk_run.c. */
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

/* ---- Streaming XXH64 (seed 0, Appendix A.1) ---- */
#define XXH64_P1 11400714785074694791ull
#define XXH64_P2 14029467366897019727ull
#define XXH64_P3 1609587929392839161ull
#define XXH64_P4 9650029242287828579ull
#define XXH64_P5 2870177450012600261ull

static inline uint64_t xxh_rotl(uint64_t x, int r) { return (x << r) | (x >> (64 - r)); }
static inline uint64_t xxh_round(uint64_t acc, uint64_t in) { return xxh_rotl(acc + in * XXH64_P2, 31) * XXH64_P1; }
static inline uint64_t xxh_merge(uint64_t acc, uint64_t v) { return (acc ^ xxh_round(0u, v)) * XXH64_P1 + XXH64_P4; }

void ampk_xxh64_init(ampk_xxh64_state *s) {
    s->v1 = XXH64_P1 + XXH64_P2; s->v2 = XXH64_P2; s->v3 = 0u; s->v4 = 0u - XXH64_P1;
    s->total = 0u; s->memsize = 0u;
}

static inline void xxh_stripe(ampk_xxh64_state *s, const uint8_t *p) {
    s->v1 = xxh_round(s->v1, ampk_le64(p));      s->v2 = xxh_round(s->v2, ampk_le64(p + 8));
    s->v3 = xxh_round(s->v3, ampk_le64(p + 16)); s->v4 = xxh_round(s->v4, ampk_le64(p + 24));
}

void ampk_xxh64_update(ampk_xxh64_state *s, const uint8_t *data, size_t len) {
    if (len == 0u) return;
    s->total += len;
    const uint8_t *p = data; size_t rem = len;
    if (s->memsize + rem < 32u) { AMPK_MEMCPY(s->mem + s->memsize, p, rem); s->memsize += (uint32_t)rem; return; }
    if (s->memsize > 0u) {
        size_t fill = 32u - s->memsize;
        AMPK_MEMCPY(s->mem + s->memsize, p, fill); xxh_stripe(s, s->mem);
        p += fill; rem -= fill; s->memsize = 0u;
    }
    for (; rem >= 32u; p += 32u, rem -= 32u) xxh_stripe(s, p);
    if (rem > 0u) { s->memsize = (uint32_t)rem; AMPK_MEMCPY(s->mem, p, rem); }
}

uint64_t ampk_xxh64_final(const ampk_xxh64_state *s) {
    uint64_t h = XXH64_P5;
    if (s->total >= 32u) {
        h = xxh_rotl(s->v1, 1) + xxh_rotl(s->v2, 7) + xxh_rotl(s->v3, 12) + xxh_rotl(s->v4, 18);
        h = xxh_merge(xxh_merge(xxh_merge(xxh_merge(h, s->v1), s->v2), s->v3), s->v4);
    }
    h += s->total;
    const uint8_t *p = s->mem; size_t rem = s->memsize;
    for (; rem >= 8u; p += 8u, rem -= 8u) h = xxh_rotl(h ^ xxh_round(0u, ampk_le64(p)), 27) * XXH64_P1 + XXH64_P4;
    if (rem >= 4u) {
        h = xxh_rotl(h ^ ((uint64_t)ampk_le32(p) * XXH64_P1), 23) * XXH64_P2 + XXH64_P3; p += 4u; rem -= 4u;
    }
    for (; rem > 0u; p++, rem--) h = xxh_rotl(h ^ ((uint64_t)(*p) * XXH64_P5), 11) * XXH64_P1;
    h ^= h >> 33; h *= XXH64_P2; h ^= h >> 29; h *= XXH64_P3;
    return h ^ (h >> 32);
}

static inline int reader_read_once(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n, size_t *got) {
    return r->read_at ? r->read_at(r->ctx, off, dst, n, got) : r->read_seq(r->ctx, dst, n, got);
}

static int reader_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n) {
    for (size_t done = 0u, got = 0u; done < n; done += got)
        if (reader_read_once(r, off + done, dst + done, n - done, &got) != 0 || got == 0u || got > n - done) return 0;
    return 1;
}

RUN_MINSIZE
int ampk_verify_hash(const ampk_reader *r, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq)) return run_arg(e, "invalid reader");
    uint64_t fsize = 0u;
    if (r->size(r->ctx, &fsize) != 0 || fsize < AMPK_PREFIX_BYTES || fsize >= AMPK_FILE_LIMIT)
        return run_fmt(e, "invalid package size");
    uint8_t buf[4096], b = 0u; ampk_prefix_info pi; ampk_diag diag;
    if (!reader_read_exact(r, 0u, buf, AMPK_PREFIX_BYTES)) return run_fmt(e, "short prefix read");
    if (ampk_validate_prefix(buf, fsize, 0, &pi, &diag) != AMPK_OK) return run_fmt(e, "prefix validation failed");
    uint64_t expected = ampk_le64(buf + 56u);
    AMPK_MEMSET(buf + 56u, 0, 8u);
    ampk_xxh64_state st; ampk_xxh64_init(&st); ampk_xxh64_update(&st, buf, AMPK_PREFIX_BYTES);
    for (uint64_t pos = AMPK_PREFIX_BYTES; pos < fsize;) {
        size_t want = (fsize - pos > sizeof(buf)) ? sizeof(buf) : (size_t)(fsize - pos);
        if (!reader_read_exact(r, pos, buf, want)) return run_fmt(e, "short read during hash verification");
        ampk_xxh64_update(&st, buf, want); pos += want;
    }
    size_t extra = 0u;
    if (reader_read_once(r, fsize, &b, 1u, &extra) != 0 || extra != 0u)
        return run_fmt(e, "trailing bytes past file size");
    return (ampk_xxh64_final(&st) == expected) ? AMPK_OK : run_fmt(e, "XXH64 hash mismatch");
}

/* ---- Section 6.3 6-region slab layout & Section 7.4 budget calculation ---- */
static uint64_t sec_size_of(const ampk_prefix_info *pi, uint32_t kind) {
    int slot = pi->idx[kind]; return (slot >= 0) ? pi->sec[slot].size : 0u;
}
static inline int mul48_ok(uint64_t a, uint64_t b, uint64_t *out) {
    uint64_t v = ampk_mul48(a, b); if (v == UINT64_MAX) return 0; *out = v; return 1;
}
RUN_COLD int next_region_off(uint64_t prev_off, uint64_t prev_sz, uint64_t align, uint64_t *out) {
    uint64_t sz = 0u; return ampk_add48(prev_off, prev_sz, &sz) && ampk_align_up_checked(sz, align, out);
}
static inline int r1_alloc(uint64_t *c, uint64_t sz, uint64_t *out_off) {
    *out_off = *c; return next_region_off(*c, sz, 64u, c);
}
static int append_aligned(uint64_t *cur, uint64_t align, uint64_t sz, uint64_t *out_off) {
    return ampk_align_up_checked(*cur, align, out_off) && ampk_add48(*out_off, sz, cur);
}

/* Populate Section 7.4 budget breakdown from computed 6-region slab layout. */
static int fill_budget_info(const ampk_open_opts *opts, uint32_t wmode, uint64_t w_sz, uint64_t worker_stack_bytes,
                            const ampk_layout *lay, ampk_budget_info *binfo, ampk_err *e) {
    uint64_t spawned = (lay->eff_threads > 1u) ? (uint64_t)(lay->eff_threads - 1u) : 0u;
    uint64_t stacks = 0u, owned = 0u, total_b = 0u, b_cg = 0u;
    if (!mul48_ok(spawned, worker_stack_bytes, &stacks) ||
        !ampk_add48(lay->slab_size, 65536u, &owned) || !ampk_add48(owned, stacks, &owned))
        return run_fmt(e, "owned budget overflow");
    uint64_t mapped_w = (wmode == AMPK_WEIGHTS_MAP) ? w_sz : 0u;
    uint64_t measured = 131072u + (uint64_t)lay->eff_threads * 16384u + ((lay->slab_size + mapped_w + 511u) / 512u);
    if (!ampk_add48(owned, measured, &total_b)) return run_fmt(e, "total budget overflow");
    if (!ampk_add48(total_b, mapped_w, &b_cg)) return run_fmt(e, "cgroup budget overflow");
    uint64_t margin = total_b / 20u;
    if (margin < AMPK_MARGIN_FLOOR) margin = AMPK_MARGIN_FLOOR;
    if (opts && opts->margin_bytes > margin) margin = opts->margin_bytes;
    *binfo = (ampk_budget_info){
        .total_bytes = total_b, .owned_bytes = owned, .measured_bytes = measured, .cgroup_bytes = b_cg,
        .margin_bytes = margin, .slab_bytes = lay->slab_size, .worker_stack_bytes = worker_stack_bytes,
        .mapped_weights_bytes = mapped_w, .eff_ctx = lay->eff_ctx, .eff_threads = lay->eff_threads
    };
    return AMPK_OK;
}

RUN_MINSIZE
int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *opts, uint64_t r0_struct_bytes,
                        uint64_t worker_stack_bytes, ampk_layout *lay, ampk_budget_info *binfo, ampk_err *e) {
    AMPK_MEMSET(lay, 0, sizeof(*lay));
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND), tmax = ampk_meta32(pi, AMPK_M_T_MAX);
    uint32_t max_t = ampk_meta32(pi, AMPK_M_MAX_THREADS), wmode = opts ? opts->weights : AMPK_WEIGHTS_COPY;
    if (wmode != AMPK_WEIGHTS_COPY && wmode != AMPK_WEIGHTS_MAP) return run_arg(e, "invalid weights mode");
    uint32_t eff_ctx = 0u;
    if (kind == AMPK_KIND_TEXT || kind == AMPK_KIND_WHISPER) {
        uint32_t req = (opts && opts->max_ctx > 0u) ? opts->max_ctx : tmax;
        eff_ctx = (req < tmax) ? req : tmax;
        if (eff_ctx < 1u) return run_arg(e, "eff_ctx must be >= 1");
    }
    uint32_t req_t = (opts && opts->threads > 0u) ? opts->threads : max_t;
    uint32_t eff_t = (req_t < 1u) ? 1u : (req_t > max_t ? max_t : req_t);
    lay->eff_ctx = eff_ctx; lay->eff_threads = eff_t;

    uint64_t r0_cur = 0u, c = 0u, tok_sz = sec_size_of(pi, AMPK_SEC_TOKENIZER);
    if (!ampk_add48(r0_struct_bytes, AMPK_BOUNCE_BYTES, &r0_cur) ||
        !append_aligned(&r0_cur, 64u, sizeof(ampk_mtl_gpu_ctrl), &lay->r0_gpu_off))
        return run_fmt(e, "region 0 overflow");
    lay->r0_off = 0u; lay->r0_size = r0_cur; lay->r1_off = r0_cur;

    uint32_t merges = ampk_meta32(pi, AMPK_M_MERGES), sp_bytes = ampk_meta32(pi, AMPK_M_SPECIAL_BYTES);
    lay->rank_bmp_size = ((uint64_t)merges + 7u) / 8u;
    lay->trie_size = tok_sz > 0u ? (16ull * ((uint64_t)sp_bytes + 1u)) : 0u;
    lay->vocab_idx_size = tok_sz > 0u ? ampk_tok_vocab_idx_bytes(ampk_meta32(pi, AMPK_M_ARCH),
                                                                 ampk_meta32(pi, AMPK_M_VOCAB), merges) : 0u;
    lay->plan_work_size = (uint64_t)ampk_plan_work_bytes(pi);
    static const uint16_t k_r1_o[9] = {
        (uint16_t)offsetof(ampk_layout, meta_off), (uint16_t)offsetof(ampk_layout, tensors_off),
        (uint16_t)offsetof(ampk_layout, plan_off), (uint16_t)offsetof(ampk_layout, memplan_off),
        (uint16_t)offsetof(ampk_layout, tok_off), (uint16_t)offsetof(ampk_layout, rank_bmp_off),
        (uint16_t)offsetof(ampk_layout, trie_off), (uint16_t)offsetof(ampk_layout, vocab_idx_off),
        (uint16_t)offsetof(ampk_layout, plan_work_off)
    };
    uint64_t r1_sz[9] = {
        sec_size_of(pi, AMPK_SEC_META), sec_size_of(pi, AMPK_SEC_TENSORS), sec_size_of(pi, AMPK_SEC_PLAN),
        sec_size_of(pi, AMPK_SEC_MEMPLAN), tok_sz, lay->rank_bmp_size, lay->trie_size,
        lay->vocab_idx_size, lay->plan_work_size
    };
    for (int i = 0; i < 9; i++)
        if (!r1_alloc(&c, r1_sz[i], (uint64_t *)(void *)((uint8_t *)lay + k_r1_o[i])))
            return run_fmt(e, "r1 overflow");
    lay->r1_size = c;

    if (!next_region_off(lay->r1_off, lay->r1_size, 16384u, &lay->r2_off))
        return run_fmt(e, "region 2 alignment overflow");
    lay->r2_size = ampk_le64(pi->meta + AMPK_M_STATIC_REGION);
    if (!next_region_off(lay->r2_off, lay->r2_size, 64u, &lay->r3_off))
        return run_fmt(e, "region 3 alignment overflow");
    if (eff_ctx > 0u) {
        uint32_t hd = ampk_meta32(pi, AMPK_M_HEAD_DIM), kv_fmt = ampk_meta32(pi, AMPK_M_KV_FORMAT);
        lay->kv_row_bytes = (kv_fmt == AMPK_DT_F16) ? (2ull * hd) : (34ull * (hd / 32u));
        if (!mul48_ok(eff_ctx, lay->kv_row_bytes, &lay->kv_head_stride) ||
            !mul48_ok(ampk_meta32(pi, AMPK_M_KV_HEADS), lay->kv_head_stride, &lay->kv_side_stride) ||
            !mul48_ok(2u, lay->kv_side_stride, &lay->kv_layer_stride) ||
            !mul48_ok(ampk_meta32(pi, AMPK_M_LAYERS), lay->kv_layer_stride, &lay->r3_size))
            return run_fmt(e, "KV region size overflow");
    }
    if (!next_region_off(lay->r3_off, lay->r3_size, 64u, &lay->r4_off))
        return run_fmt(e, "region 4 alignment overflow");
    lay->per_thread_scratch = ampk_per_thread_scratch(pi);
    if (!mul48_ok(eff_t, lay->per_thread_scratch, &lay->r4_size)) return run_fmt(e, "region 4 overflow");
    if (kind == AMPK_KIND_VISION) {
        ampk_vis_ws_layout vw; ampk_vis_ws(ampk_meta32(pi, AMPK_M_IMAGE_SIZE), &vw);
        if (!append_aligned(&lay->r4_size, 64u, vw.size, &lay->vis_ws_off))
            return run_fmt(e, "region 4 vision workspace overflow");
        lay->vis_ws_size = vw.size;
#if defined(__wasm__)
        uint32_t mi = (opts && opts->max_input > 0u) ? opts->max_input : 2048u;
        if (mi > 4096u) return run_arg(e, "vision max_input exceeds 4096");
        uint64_t ing_sz = 3ull * (uint64_t)mi * (uint64_t)mi;
        if (!append_aligned(&lay->r4_size, 64u, ing_sz, &lay->wasm_ingress_off))
            return run_fmt(e, "region 4 vision ingress overflow");
        lay->wasm_ingress_size = ing_sz;
#endif
    }
    if (!next_region_off(lay->r4_off, lay->r4_size, 65536u, &lay->r5_off))
        return run_fmt(e, "region 5 alignment overflow");
    uint64_t w_sz = sec_size_of(pi, AMPK_SEC_WEIGHTS);
    lay->r5_size = (wmode == AMPK_WEIGHTS_COPY) ? w_sz : 0u;
    if (!next_region_off(lay->r5_off, lay->r5_size, 65536u, &lay->slab_size)) return run_fmt(e, "slab size overflow");
    return binfo ? fill_budget_info(opts, wmode, w_sz, worker_stack_bytes, lay, binfo, e) : AMPK_OK;
}

/* Reset Whisper incremental grammar & timestamp cache to empty history (O(1)). */
static inline void wpg_reset(ampk_model *m) {
    AMPK_MEMSET(&m->wpg, 0, sizeof(m->wpg)); m->wpg.valid = 1; m->wpg_tent.valid = 0;
}

/* Advance Whisper grammar & last-timestamp (> first_ts) summary by one token at history index idx (O(1)). */
RUN_COLD uint32_t wpg_advance_one(const ampk_whisper_meta *wm, ampk_wpg_cache *c, int32_t tok, uint32_t idx) {
    uint32_t next_st = ampk_whisper_grammar_step(wm, c->st, tok, idx, &c->hdr_len, &c->has_nots);
    if (next_st == UINT32_MAX) return UINT32_MAX;
    if (next_st == AMPK_WPG_SAMPLED && idx >= c->hdr_len && (uint32_t)tok > wm->first_ts) c->last_ts = (uint32_t)tok;
    c->st = next_st; c->len = idx + 1u;
    return next_st;
}

/* Ensure m->wpg matches committed TOKEN_HISTORY[0..committed_pos-1] (O(1) when synced, rebuilt once after reset). */
RUN_COLD uint32_t wpg_sync(ampk_model *m) {
    if (m->wpg.valid && m->wpg.len == m->committed_pos) return m->wpg.st;
    wpg_reset(m);
    const int32_t *hist = (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
    if (m->committed_pos > 0u && !hist) { m->wpg.st = UINT32_MAX; return UINT32_MAX; }
    for (uint32_t i = 0u; i < m->committed_pos; i++)
        if (wpg_advance_one(&m->wm, &m->wpg, hist[i], i) == UINT32_MAX) { m->wpg.st = UINT32_MAX; return UINT32_MAX; }
    return m->wpg.st;
}

/* Cache role buffer pointers and STEP/AUDIO_ENCODE/VAD_STEP/IMAGE_ENCODE program slices from PLAN and MEMPLAN. */
RUN_MINSIZE
int ampk_init_roles(ampk_model *m, ampk_err *e) {
    AMPK_MEMSET(m->role_ptr, 0, sizeof(m->role_ptr)); AMPK_MEMSET(m->role_size, 0, sizeof(m->role_size));
    uint32_t nb = ampk_le16(m->memplan_sec + AMPK_MP_BUFFERS), nr = ampk_le16(m->memplan_sec + AMPK_MP_ROLES);
    const uint8_t *bufs = m->memplan_sec + AMPK_MEMPLAN_HEADER, *roles = bufs + 32ull * nb;
    for (uint32_t i = 0; i < nr; i++) {
        uint32_t r = ampk_le16(roles + 8ull * i + AMPK_R_ROLE), bid = ampk_le32(roles + 8ull * i + AMPK_R_BUFFER);
        if (r >= 1u && r <= AMPK_ROLE_MAX && bid < nb) {
            const uint8_t *b = bufs + 32ull * bid;
            m->role_ptr[r] = m->r2_static + ampk_le64(b + AMPK_B_OFFSET);
            m->role_size[r] = ampk_le64(b + AMPK_B_SIZE);
        }
    }
    _Static_assert(AMPK_PROG_STEP == 1u && AMPK_PROG_AUDIO_ENCODE == 2u &&
                   AMPK_PROG_VAD_STEP == 3u && AMPK_PROG_IMAGE_ENCODE == 4u, "program kind table index pin");
    uint32_t *pfirst[4] = {&m->step_first_op, &m->audio_first_op, &m->vad_first_op, &m->image_first_op};
    uint32_t *pcnt[4] = {&m->step_op_count, &m->audio_op_count, &m->vad_op_count, &m->image_op_count};
    for (uint32_t i = 0; i < 4u; i++) *pfirst[i] = *pcnt[i] = 0u;
    m->enc_state = AMPK_ENC_NONE; wpg_reset(m);
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    const uint8_t *pgs = m->plan_sec + AMPK_PLAN_HEADER;
    for (uint32_t i = 0; i < np; i++) {
        uint32_t pk = ampk_le32(pgs + 16ull * i + AMPK_PG_KIND);
        if (pk >= AMPK_PROG_STEP && pk <= AMPK_PROG_IMAGE_ENCODE) {
            *pfirst[pk - 1u] = ampk_le32(pgs + 16ull * i + AMPK_PG_FIRST);
            *pcnt[pk - 1u] = ampk_le32(pgs + 16ull * i + AMPK_PG_COUNT);
        }
    }
    static const struct { uint8_t kmask; uint8_t pslot; const char *msg; } k_req[4] = {
        {(1u << AMPK_KIND_TEXT) | (1u << AMPK_KIND_WHISPER), 0u, "model lacks STEP program"},
        {(1u << AMPK_KIND_WHISPER), 1u, "Whisper model lacks AUDIO_ENCODE program"},
        {(1u << AMPK_KIND_VAD), 2u, "VAD model lacks VAD_STEP program"},
        {(1u << AMPK_KIND_VISION), 3u, "vision model lacks IMAGE_ENCODE program"}
    };
    uint32_t kind = ampk_meta32(&m->pi, AMPK_M_MODEL_KIND);
    for (int i = 0; i < 4; i++)
        if (kind < 8u && (k_req[i].kmask & (1u << kind)) && *pcnt[k_req[i].pslot] == 0u)
            return run_fmt(e, k_req[i].msg);
    return AMPK_OK;
}

/* Weak fallbacks for text-only builds without ampk_ops_speech.c / ampk_whisper.c (AMPK_SPEECH_STRONG overrides). */
#define AMPK_WEAK __attribute__((weak, noinline))
#if !defined(AMPK_SPEECH_STRONG)
AMPK_WEAK int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *t, uint64_t l, ampk_err *e) {
    (void)m; (void)t; (void)l; return run_err(e, AMPK_ERR_UNSUPPORTED, "Whisper runtime not linked");
}
AMPK_WEAK uint32_t ampk_whisper_grammar_step(const ampk_whisper_meta *w, uint32_t s, int32_t t,
                                             uint32_t i, uint32_t *oh, int *on) {
    (void)w; (void)s; (void)t; (void)i; (void)oh; (void)on; return UINT32_MAX;
}
AMPK_WEAK uint32_t ampk_whisper_grammar_state(const ampk_whisper_meta *w, const int32_t *h, uint32_t l,
                                              uint32_t *oh, int *on) {
    (void)w; (void)h; (void)l; if (oh) *oh = 0u; if (on) *on = 0; return UINT32_MAX;
}
AMPK_WEAK int ampk_whisper_grammar_accept(const ampk_whisper_meta *w, const int32_t *h, uint32_t c,
                                          const int32_t *a, uint32_t n) {
    (void)w; (void)h; (void)c; (void)a; (void)n; return 0;
}
AMPK_WEAK int ampk_exec_logit_rules(ampk_model *m, uint32_t t) { (void)m; (void)t; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t l, float s, uint32_t n) {
    (void)m; (void)v; (void)l; (void)s; (void)n; return AMPK_ERR_UNSUPPORTED;
}
AMPK_WEAK int ampk_exec_audio_encode(ampk_model *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_vad_step(ampk_model *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
#endif
static inline void zero_roles(ampk_model *m, const uint8_t *roles, size_t n) {
    for (size_t i = 0; i < n; i++) {
        uint8_t r = roles[i];
        if (m->role_ptr[r] && m->role_size[r]) AMPK_MEMSET(m->role_ptr[r], 0, (size_t)m->role_size[r]);
    }
}
static void reset_decoder_empty(ampk_model *m) {
    static const uint8_t r[6] = {AMPK_ROLE_TOKENS_IN, AMPK_ROLE_LOGITS_OUT, AMPK_ROLE_TOKEN_HISTORY,
                                 AMPK_ROLE_SAMPLER_SCRATCH, AMPK_ROLE_TOKENIZER_SCRATCH, AMPK_ROLE_LOGIT_MASK};
    zero_roles(m, r, sizeof(r));
    if (m->r3_kv && m->lay.r3_size > 0u) AMPK_MEMSET(m->r3_kv, 0, (size_t)m->lay.r3_size);
    m->committed_pos = 0u; m->state = AMPK_STATE_EMPTY; wpg_reset(m);
}

typedef struct { ampk_model *m; ampk_tok_iter_fn iter; const void *iter_ctx; uint32_t n; } prefill_fenv_ctx;
static int array_tok_iter(const void *ctx, uint32_t idx, int32_t *out) { *out = ((const int32_t *)ctx)[idx]; return 1; }

static int prefill_fenv_body(void *p) {
    prefill_fenv_ctx *c = (prefill_fenv_ctx *)p;
    ampk_model *m = c->m;
    uint32_t p_cap = ampk_meta32(&m->pi, AMPK_M_P), cur_pos = m->committed_pos;
    int32_t *hist = (int32_t *)(void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
    int32_t *tok_in = (int32_t *)(void *)m->role_ptr[AMPK_ROLE_TOKENS_IN];
    for (uint32_t done = 0u; done < c->n;) {
        uint32_t chunk = (c->n - done > p_cap) ? p_cap : (c->n - done);
        int is_last = (done + chunk == c->n);
        for (uint32_t i = 0; i < chunk; i++) {
            int32_t t = 0;
            if (!c->iter(c->iter_ctx, done + i, &t)) return AMPK_ERR_ARG;
            tok_in[i] = hist[cur_pos + i] = t;
        }
#if !defined(__wasm__)
        int rc = (m->metal_active && m->metal_exec_step) ? m->metal_exec_step(m, cur_pos, chunk, is_last)
                                                         : ampk_exec_step(m, cur_pos, chunk, is_last);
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
    if ((kind != AMPK_KIND_TEXT && kind != AMPK_KIND_WHISPER) || m->step_op_count == 0u)
        return run_err(e, AMPK_ERR_UNSUPPORTED, "model lacks text STEP program");
    int is_w = (kind == AMPK_KIND_WHISPER);
    if (is_w && (m->enc_state != AMPK_ENC_VALID || (check_wm && !m->wm.valid)))
        return run_arg(e, "Whisper encoder state not valid");
    if (out_whisper) *out_whisper = is_w;
    return AMPK_OK;
}

RUN_MINSIZE
int ampk_prefill_iter(ampk_model *m, int32_t n, ampk_tok_iter_fn iter, const void *ctx, ampk_err *e) {
    int is_w = 0, rc = check_text_ready(m, 1, &is_w, e);
    if (rc != AMPK_OK) return rc;
    if (m->state == AMPK_STATE_POISONED || !iter || n <= 0 || (uint32_t)n > m->eff_ctx - m->committed_pos)
        return run_arg(e, "invalid prefill state or token count");
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    for (uint32_t i = 0; i < (uint32_t)n; i++) {
        int32_t t = 0;
        if (!iter(ctx, i, &t) || t < 0 || (uint32_t)t >= vocab) return run_arg(e, "token id out of vocab range");
    }
    ampk_wpg_cache tent; tent.valid = 0;
    if (is_w) {
        if (wpg_sync(m) == UINT32_MAX) return run_arg(e, "invalid Whisper history");
        tent = m->wpg;
        for (uint32_t i = 0; i < (uint32_t)n; i++) {
            int32_t t = 0;
            if (!iter(ctx, i, &t)) return run_arg(e, "token iterator failed");
            if (wpg_advance_one(&m->wm, &tent, t, m->committed_pos + i) == UINT32_MAX)
                return run_arg(e, "token violates Whisper prompt grammar");
        }
        m->wpg_tent = tent; m->wpg_tent.valid = 1;
    }
    prefill_fenv_ctx pctx = {m, iter, ctx, (uint32_t)n};
    rc = ampk_fenv_call(prefill_fenv_body, &pctx);
    m->wpg_tent.valid = 0;
    if (rc != AMPK_OK) { m->state = AMPK_STATE_POISONED; return run_err(e, rc, "STEP execution failed"); }
    if (is_w) { m->wpg = tent; m->wpg.valid = 1; }
    m->committed_pos += (uint32_t)n; m->state = AMPK_STATE_READY;
    return AMPK_OK;
}

int ampk_prefill(ampk_model *m, const int32_t *tokens, int32_t n, ampk_err *e) {
    return tokens ? ampk_prefill_iter(m, n, array_tok_iter, tokens, e)
                  : run_arg(e, "invalid prefill state or token count");
}
int ampk_append(ampk_model *m, int32_t token, ampk_err *e) { return ampk_prefill(m, &token, 1, e); }

typedef struct { ampk_model *m; const ampk_sampling *s; int32_t *out_token; ampk_err *e; } sample_fenv_ctx;

static int sample_fenv_body(void *p) {
    sample_fenv_ctx *c = (sample_fenv_ctx *)p;
    ampk_model *m = c->m;
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
#if !defined(__wasm__)
    if (m->metal_active && m->metal_sample_argmax) {
        if (!ampk_validate_sampling_params(c->s, vocab)) return run_arg(c->e, "invalid sampling arguments");
        if (c->s->temperature == 0.0 && c->s->repetition_penalty == 1.0 && !m->role_ptr[AMPK_ROLE_LOGIT_MASK]) {
            int rc = m->metal_sample_argmax(m, c->out_token);
            return (rc == AMPK_OK) ? AMPK_OK
                 : run_err(c->e, rc, rc == AMPK_ERR_BACKEND ? "Metal argmax command buffer failed"
                                                            : "Metal argmax failed");
        }
    }
#endif
    return ampk_sample_core((const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT], vocab,
                            m->role_ptr[AMPK_ROLE_LOGIT_MASK],
                            (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY],
                            m->committed_pos, (uint64_t)m->committed_pos,
                            m->role_ptr[AMPK_ROLE_SAMPLER_SCRATCH], m->role_size[AMPK_ROLE_SAMPLER_SCRATCH],
                            c->s, c->out_token, c->e);
}

RUN_COLD int sample_ready(ampk_model *m, const ampk_sampling *s, int32_t *out_token, int for_dec, ampk_err *e) {
    int is_w = 0, rc = check_text_ready(m, 0, &is_w, e);
    if (rc != AMPK_OK) return rc;
    if (m->state != AMPK_STATE_READY || !s || !out_token || (for_dec && m->committed_pos >= m->eff_ctx))
        return run_arg(e, for_dec ? "invalid decode state or context full" : "model not in READY state or null output");
    if (is_w) {
        uint32_t gst = wpg_sync(m);
        if (gst == UINT32_MAX || gst < AMPK_WPG_HDR_DONE || (for_dec && gst == AMPK_WPG_AFTER_EOT))
            return run_arg(e, for_dec ? "Whisper header incomplete or already at end of text"
                                      : "Whisper header incomplete");
    }
    sample_fenv_ctx ctx = {m, s, out_token, e};
    return ampk_fenv_call(sample_fenv_body, &ctx);
}

int ampk_sample(ampk_model *m, const ampk_sampling *s, int32_t *out, ampk_err *e) {
    return sample_ready(m, s, out, 0, e);
}

int ampk_decode(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    int32_t tok = -1;
    int rc = sample_ready(m, s, out_token ? &tok : NULL, 1, e);
    if (rc != AMPK_OK || (rc = ampk_append(m, tok, e)) != AMPK_OK) return rc;
    *out_token = tok; return AMPK_OK;
}

RUN_MINSIZE
int ampk_reset(ampk_model *m, int32_t keep_pos, ampk_err *e) {
    int rc = check_text_ready(m, 0, NULL, e);
    if (rc != AMPK_OK) return rc;
    if (keep_pos < 0 || (uint32_t)keep_pos > m->committed_pos) return run_arg(e, "keep_pos out of range");
    if (keep_pos == 0) reset_decoder_empty(m);
    else {
        if ((uint32_t)keep_pos < m->committed_pos) { m->wpg.valid = 0; m->wpg_tent.valid = 0; }
        m->committed_pos = (uint32_t)keep_pos; m->state = AMPK_STATE_NO_LOGITS;
    }
    return AMPK_OK;
}

const float *ampk_logits(const ampk_model *m, int32_t *out_vocab) {
    if (!m || m->state != AMPK_STATE_READY || !m->role_ptr[AMPK_ROLE_LOGITS_OUT]) {
        if (out_vocab) *out_vocab = 0;
        return NULL;
    }
    if (out_vocab) *out_vocab = (int32_t)ampk_meta32(&m->pi, AMPK_M_VOCAB);
    return (const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT];
}

RUN_MINSIZE
uint64_t ampk_test_model_kv_hash(const ampk_model *m) {
    if (!m || !m->r3_kv || m->committed_pos == 0u) return 0u;
    uint32_t layers = ampk_meta32(&m->pi, AMPK_M_LAYERS), kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    ampk_xxh64_state st; ampk_xxh64_init(&st);
    for (uint32_t l = 0; l < layers; l++)
        for (uint32_t s = 0; s < 2u; s++)
            for (uint32_t h = 0; h < kvh; h++) {
                uint64_t off = (uint64_t)l * m->lay.kv_layer_stride + (uint64_t)s * m->lay.kv_side_stride +
                               (uint64_t)h * m->lay.kv_head_stride;
                ampk_xxh64_update(&st, m->r3_kv + off, (size_t)(m->committed_pos * m->lay.kv_row_bytes));
            }
    return ampk_xxh64_final(&st);
}

/* ---- Speech (Whisper AUDIO_ENCODE) and Silero VAD v5 state machines (Section 7.2) ---- */
static int audio_encode_fenv_body(void *p) { return ampk_exec_audio_encode((ampk_model *)p); }
static int vad_step_fenv_body(void *p) { return ampk_exec_vad_step((ampk_model *)p); }

RUN_COLD int check_model_kind(const ampk_model *m, uint32_t want_kind, uint32_t op_cnt,
                              int need_ops, const char *unsup_msg, ampk_err *e) {
    if (!m) return run_arg(e, "null model");
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != want_kind || (need_ops && op_cnt == 0u))
        return run_err(e, AMPK_ERR_UNSUPPORTED, unsup_msg);
    return AMPK_OK;
}

static void fail_audio_encode_reset(ampk_model *m) {
    static const uint8_t enc_role[1] = {AMPK_ROLE_ENCODER_KV};
    zero_roles(m, enc_role, 1u); m->enc_state = AMPK_ENC_NONE; reset_decoder_empty(m);
}

RUN_MINSIZE
int ampk_audio_encode(ampk_model *m, const float *pcm_16k, int32_t n_samples, ampk_err *e) {
    int rc = check_model_kind(m, AMPK_KIND_WHISPER, m ? m->audio_op_count : 0u, 1,
                              "model lacks Whisper AUDIO_ENCODE program", e);
    if (rc != AMPK_OK) return rc;
    uint32_t win = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
    if (!pcm_16k || n_samples <= 0 || (uint32_t)n_samples > win) return run_arg(e, "invalid PCM input or sample count");
    if (ampk_check_finite_f32(pcm_16k, (size_t)(uint32_t)n_samples) != AMPK_OK) {
        fail_audio_encode_reset(m); return run_err(e, AMPK_ERR_NONFINITE, "non-finite PCM sample in audio_encode");
    }
    float *pcm_dst = (float *)(void *)m->role_ptr[AMPK_ROLE_PCM_IN];
    if (!pcm_dst) { fail_audio_encode_reset(m); return run_err(e, AMPK_ERR_BACKEND, "PCM_IN role unavailable"); }
    if (pcm_dst != pcm_16k) AMPK_MEMCPY(pcm_dst, pcm_16k, (size_t)(uint32_t)n_samples * sizeof(float));
    if ((uint32_t)n_samples < win)
        AMPK_MEMSET(pcm_dst + (uint32_t)n_samples, 0, (size_t)(win - (uint32_t)n_samples) * sizeof(float));
    if ((rc = ampk_fenv_call(audio_encode_fenv_body, m)) != AMPK_OK) {
        fail_audio_encode_reset(m); return run_err(e, rc, "AUDIO_ENCODE execution failed");
    }
    m->enc_state = AMPK_ENC_VALID; reset_decoder_empty(m);
    return AMPK_OK;
}

RUN_MINSIZE
int ampk_vad_step(ampk_model *m, const float *pcm_512, float *out_prob, ampk_err *e) {
    int rc = check_model_kind(m, AMPK_KIND_VAD, m ? m->vad_op_count : 0u, 1, "model lacks VAD_STEP program", e);
    if (rc != AMPK_OK) return rc;
    if (!pcm_512 || !out_prob) return run_arg(e, "null pcm_512 or out_prob");
    if (ampk_check_finite_f32(pcm_512, 512u) != AMPK_OK)
        return run_err(e, AMPK_ERR_NONFINITE, "non-finite PCM sample in vad_step");
    if (!m->role_ptr[AMPK_ROLE_PCM_IN] || !m->role_ptr[AMPK_ROLE_VAD_PROB_OUT] ||
        !m->role_ptr[AMPK_ROLE_VAD_STATE] || !m->role_ptr[AMPK_ROLE_VAD_STAGE])
        return run_err(e, AMPK_ERR_BACKEND, "VAD roles unavailable");
    AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_PCM_IN], pcm_512, 512u * sizeof(float));
    if ((rc = ampk_fenv_call(vad_step_fenv_body, m)) != AMPK_OK) return run_err(e, rc, "VAD_STEP execution failed");
    float prob = 0.0f;
    AMPK_MEMCPY(&prob, m->role_ptr[AMPK_ROLE_VAD_PROB_OUT], sizeof(float));
    if (!ampk_is_finite(prob)) return run_err(e, AMPK_ERR_NONFINITE, "non-finite VAD probability");
    if (ampk_check_finite_f32((const float *)(const void *)m->role_ptr[AMPK_ROLE_VAD_STAGE],
                              (size_t)(m->role_size[AMPK_ROLE_VAD_STAGE] / sizeof(float))) != AMPK_OK)
        return run_err(e, AMPK_ERR_NONFINITE, "non-finite VAD stage state");
    AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_VAD_STATE], m->role_ptr[AMPK_ROLE_VAD_STAGE],
                (size_t)m->role_size[AMPK_ROLE_VAD_STATE]);
    *out_prob = prob; return AMPK_OK;
}

RUN_MINSIZE
int ampk_vad_reset(ampk_model *m, ampk_err *e) {
    int rc = check_model_kind(m, AMPK_KIND_VAD, 0u, 0, "model is not a VAD model", e);
    if (rc != AMPK_OK) return rc;
    static const uint8_t r[4] = {AMPK_ROLE_VAD_STATE, AMPK_ROLE_VAD_STAGE, AMPK_ROLE_VAD_PROB_OUT, AMPK_ROLE_PCM_IN};
    zero_roles(m, r, sizeof(r)); return AMPK_OK;
}

/* ---- Vision (Section 7.2): validation, resize and IMAGE_ENCODE live in ampk_ops_vision.c ---- */
int ampk_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h,
                     int32_t stride, const float **out_emb, int32_t *out_dim, ampk_err *e) {
    return m ? ampk_exec_image_embed(m, rgb8, len, w, h, stride, out_emb, out_dim, e) : run_arg(e, "null model");
}

#if !defined(AMPK_VISION_STRONG)
AMPK_WEAK int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb, size_t l, int32_t w, int32_t h,
                                    int32_t s, const float **oe, int32_t *od, ampk_err *e) {
    (void)m; (void)rgb; (void)l; (void)w; (void)h; (void)s; (void)oe; (void)od;
    return run_err(e, AMPK_ERR_UNSUPPORTED, "vision runtime not linked");
}
AMPK_WEAK int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn r, void *c, int32_t w, int32_t h,
                                    const float **oe, int32_t *od, ampk_err *e) {
    (void)m; (void)r; (void)c; (void)w; (void)h; (void)oe; (void)od;
    return run_err(e, AMPK_ERR_UNSUPPORTED, "vision runtime not linked");
}
#endif

uint32_t ampk_metal_active_profile(const ampk_model *m) {
#if defined(__wasm__)
    (void)m; return AMPK_MTL_PROF_NONE;
#else
    return (m && m->metal_active && m->metal_stats.profile <= AMPK_MTL_PROF_FTZ_V1)
               ? m->metal_stats.profile : AMPK_MTL_PROF_NONE;
#endif
}
