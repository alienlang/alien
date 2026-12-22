/* AMPK freestanding core: 6-region slab layout, streaming XXH64 verification, TOKENIZER validation,
 * token byte decoding and the text state machine (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.2,
 * 6.3, 7.2, 7.4 and Appendix A.8). Zero OS headers, zero heap allocations. */
#include "ampk_rt_internal.h"

/* Out-of-line cold error setter shared across ampk_run.c to avoid inline expansion of ampk_set_err. */
static __attribute__((noinline)) int run_err(ampk_err *e, int code, const char *msg) {
    return ampk_set_err(e, code, msg);
}

/* ---- Streaming XXH64 (seed 0, Appendix A.1) ---- */

#define XXH64_P1 11400714785074694791ull
#define XXH64_P2 14029467366897019727ull
#define XXH64_P3 1609587929392839161ull
#define XXH64_P4 9650029242287828579ull
#define XXH64_P5 2870177450012600261ull

static inline uint64_t xxh_rotl(uint64_t x, int r) { return (x << r) | (x >> (64 - r)); }
static inline uint64_t xxh_round(uint64_t acc, uint64_t in) { return xxh_rotl(acc + in * XXH64_P2, 31) * XXH64_P1; }
static inline uint64_t xxh_merge(uint64_t acc, uint64_t val) {
    return (acc ^ xxh_round(0u, val)) * XXH64_P1 + XXH64_P4;
}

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
    const uint8_t *p = data;
    size_t rem = len;
    if (s->memsize + rem < 32u) {
        AMPK_MEMCPY(s->mem + s->memsize, p, rem);
        s->memsize += (uint32_t)rem;
        return;
    }
    if (s->memsize > 0u) {
        size_t fill = 32u - s->memsize;
        AMPK_MEMCPY(s->mem + s->memsize, p, fill);
        xxh_stripe(s, s->mem);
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
    const uint8_t *p = s->mem;
    size_t rem = s->memsize;
    for (; rem >= 8u; p += 8u, rem -= 8u) {
        h = xxh_rotl(h ^ xxh_round(0u, ampk_le64(p)), 27) * XXH64_P1 + XXH64_P4;
    }
    if (rem >= 4u) {
        h = xxh_rotl(h ^ ((uint64_t)ampk_le32(p) * XXH64_P1), 23) * XXH64_P2 + XXH64_P3;
        p += 4u; rem -= 4u;
    }
    for (; rem > 0u; p++, rem--) h = xxh_rotl(h ^ ((uint64_t)(*p) * XXH64_P5), 11) * XXH64_P1;
    h ^= h >> 33; h *= XXH64_P2; h ^= h >> 29; h *= XXH64_P3;
    return h ^ (h >> 32);
}

static inline int reader_read_once(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n, size_t *got) {
    return r->read_at ? r->read_at(r->ctx, off, dst, n, got) : r->read_seq(r->ctx, dst, n, got);
}

/* Read exact chunk from seekable or forward-only ampk_reader at current offset `off`. */
static int reader_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n) {
    for (size_t done = 0u; done < n;) {
        size_t got = 0u;
        if (reader_read_once(r, off + done, dst + done, n - done, &got) != 0 || got == 0u || got > n - done) return 0;
        done += got;
    }
    return 1;
}

int ampk_verify_hash(const ampk_reader *r, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq)) return run_err(e, AMPK_ERR_ARG, "invalid reader");
    uint64_t fsize = 0u;
    if (r->size(r->ctx, &fsize) != 0 || fsize < AMPK_PREFIX_BYTES || fsize >= AMPK_FILE_LIMIT)
        return run_err(e, AMPK_ERR_FORMAT, "invalid package size");
    uint8_t buf[4096];
    if (!reader_read_exact(r, 0u, buf, AMPK_PREFIX_BYTES))
        return run_err(e, AMPK_ERR_FORMAT, "short prefix read");
    ampk_prefix_info pi;
    ampk_diag diag;
    if (ampk_validate_prefix(buf, fsize, 0, &pi, &diag) != AMPK_OK)
        return run_err(e, AMPK_ERR_FORMAT, "prefix validation failed");
    uint64_t expected = ampk_le64(buf + 56u);
    AMPK_MEMSET(buf + 56u, 0, 8u);
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    ampk_xxh64_update(&st, buf, AMPK_PREFIX_BYTES);
    for (uint64_t pos = AMPK_PREFIX_BYTES; pos < fsize;) {
        size_t want = (fsize - pos > sizeof(buf)) ? sizeof(buf) : (size_t)(fsize - pos);
        if (!reader_read_exact(r, pos, buf, want))
            return run_err(e, AMPK_ERR_FORMAT, "short read during hash verification");
        ampk_xxh64_update(&st, buf, want);
        pos += want;
    }
    /* Confirm exact EOF. */
    size_t extra = 0u;
    uint8_t b = 0u;
    if (reader_read_once(r, fsize, &b, 1u, &extra) != 0 || extra != 0u)
        return run_err(e, AMPK_ERR_FORMAT, "trailing bytes past file size");
    if (ampk_xxh64_final(&st) != expected) return run_err(e, AMPK_ERR_FORMAT, "XXH64 hash mismatch");
    return AMPK_OK;
}

/* ---- Section 6.3 6-region slab layout & Section 7.4 budget calculation ---- */

static uint64_t sec_size_of(const ampk_prefix_info *pi, uint32_t kind) {
    int slot = pi->idx[kind];
    return (slot >= 0) ? pi->sec[slot].size : 0u;
}

static inline int mul48_ok(uint64_t a, uint64_t b, uint64_t *out) {
    uint64_t v = ampk_mul48(a, b);
    if (v == UINT64_MAX) return 0;
    *out = v;
    return 1;
}

static int r1_alloc(uint64_t *c, uint64_t sz, uint64_t *out_off) {
    *out_off = *c;
    return ampk_add48(*c, sz, c) && ampk_align_up_checked(*c, 64u, c);
}

static int next_region_off(uint64_t prev_off, uint64_t prev_sz, uint64_t align, uint64_t *out) {
    uint64_t sz = 0u;
    return ampk_add48(prev_off, prev_sz, &sz) && ampk_align_up_checked(sz, align, out);
}

static int append_aligned(uint64_t *cur, uint64_t align, uint64_t sz, uint64_t *out_off) {
    return ampk_align_up_checked(*cur, align, out_off) && ampk_add48(*out_off, sz, cur);
}

/* Populate Section 7.4 budget breakdown from computed 6-region slab layout. */
static int fill_budget_info(const ampk_open_opts *opts, uint32_t wmode, uint64_t w_sz,
                            uint64_t worker_stack_bytes, const ampk_layout *lay,
                            ampk_budget_info *binfo, ampk_err *e) {
    uint64_t spawned = (lay->eff_threads > 1u) ? (uint64_t)(lay->eff_threads - 1u) : 0u;
    uint64_t stacks = 0u, owned = 0u, total_b = 0u, b_cg = 0u;
    if (!mul48_ok(spawned, worker_stack_bytes, &stacks) ||
        !ampk_add48(lay->slab_size, 65536u, &owned) || !ampk_add48(owned, stacks, &owned))
        return run_err(e, AMPK_ERR_FORMAT, "owned budget overflow");
    uint64_t mapped_w = (wmode == AMPK_WEIGHTS_MAP) ? w_sz : 0u;
    uint64_t pt_est = ((lay->slab_size + mapped_w + 511u) / 512u) + 65536u;
    uint64_t measured = 65536u + (uint64_t)lay->eff_threads * 16384u + pt_est;
    if (!ampk_add48(owned, measured, &total_b)) return run_err(e, AMPK_ERR_FORMAT, "total budget overflow");
    if (!ampk_add48(total_b, mapped_w, &b_cg)) return run_err(e, AMPK_ERR_FORMAT, "cgroup budget overflow");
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

int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *opts, uint64_t r0_struct_bytes,
                        uint64_t worker_stack_bytes, ampk_layout *lay, ampk_budget_info *binfo, ampk_err *e) {
    AMPK_MEMSET(lay, 0, sizeof(*lay));
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND), tmax = ampk_meta32(pi, AMPK_M_T_MAX);
    uint32_t max_t = ampk_meta32(pi, AMPK_M_MAX_THREADS), wmode = opts ? opts->weights : AMPK_WEIGHTS_COPY;
    if (wmode != AMPK_WEIGHTS_COPY && wmode != AMPK_WEIGHTS_MAP)
        return run_err(e, AMPK_ERR_ARG, "invalid weights mode");
    uint32_t eff_ctx = 0u;
    if (kind == AMPK_KIND_TEXT || kind == AMPK_KIND_WHISPER) {
        uint32_t req = (opts && opts->max_ctx > 0u) ? opts->max_ctx : tmax;
        eff_ctx = (req < tmax) ? req : tmax;
        if (eff_ctx < 1u) return run_err(e, AMPK_ERR_ARG, "eff_ctx must be >= 1");
    }
    uint32_t req_t = (opts && opts->threads > 0u) ? opts->threads : max_t;
    uint32_t eff_t = (req_t < 1u) ? 1u : (req_t > max_t ? max_t : req_t);
    lay->eff_ctx = eff_ctx; lay->eff_threads = eff_t;

    /* Region 0: model struct + pool struct + 64 KiB bounce buffer + 64 B GPU ctrl, 64 B aligned. */
    uint64_t r0_cur = 0u;
    if (!ampk_add48(r0_struct_bytes, AMPK_BOUNCE_BYTES, &r0_cur) ||
        !append_aligned(&r0_cur, 64u, sizeof(ampk_mtl_gpu_ctrl), &lay->r0_gpu_off))
        return run_err(e, AMPK_ERR_FORMAT, "region 0 overflow");
    lay->r0_off = 0u; lay->r0_size = r0_cur;

    /* Region 1: copies of META, TENSORS, PLAN, MEMPLAN, TOKENIZER + rank bitmap + trie + validator workspace. */
    lay->r1_off = lay->r0_size;
    uint64_t c = 0u, tok_sz = sec_size_of(pi, AMPK_SEC_TOKENIZER);
    uint32_t merges = ampk_meta32(pi, AMPK_M_MERGES), sp_bytes = ampk_meta32(pi, AMPK_M_SPECIAL_BYTES);
    lay->rank_bmp_size = ((uint64_t)merges + 7u) / 8u;
    lay->trie_size = tok_sz > 0u ? (16ull * ((uint64_t)sp_bytes + 1u)) : 0u;
    lay->vocab_idx_size = tok_sz > 0u ? ampk_tok_vocab_idx_bytes(ampk_meta32(pi, AMPK_M_ARCH),
                                                                 ampk_meta32(pi, AMPK_M_VOCAB), merges) : 0u;
    lay->plan_work_size = (uint64_t)ampk_plan_work_bytes(pi);
    if (!r1_alloc(&c, sec_size_of(pi, AMPK_SEC_META), &lay->meta_off) ||
        !r1_alloc(&c, sec_size_of(pi, AMPK_SEC_TENSORS), &lay->tensors_off) ||
        !r1_alloc(&c, sec_size_of(pi, AMPK_SEC_PLAN), &lay->plan_off) ||
        !r1_alloc(&c, sec_size_of(pi, AMPK_SEC_MEMPLAN), &lay->memplan_off) ||
        !r1_alloc(&c, tok_sz, &lay->tok_off) ||
        !r1_alloc(&c, lay->rank_bmp_size, &lay->rank_bmp_off) ||
        !r1_alloc(&c, lay->trie_size, &lay->trie_off) ||
        !r1_alloc(&c, lay->vocab_idx_size, &lay->vocab_idx_off) ||
        !r1_alloc(&c, lay->plan_work_size, &lay->plan_work_off))
        return run_err(e, AMPK_ERR_FORMAT, "r1 overflow");
    lay->r1_size = c;

    /* Region 2: static region (16 KiB aligned, Section 6.3). */
    if (!next_region_off(lay->r1_off, lay->r1_size, 16384u, &lay->r2_off))
        return run_err(e, AMPK_ERR_FORMAT, "region 2 alignment overflow");
    lay->r2_size = ampk_le64(pi->meta + AMPK_M_STATIC_REGION);

    /* Region 3: KV cache (64 B aligned; empty for VAD and vision). */
    if (!next_region_off(lay->r2_off, lay->r2_size, 64u, &lay->r3_off))
        return run_err(e, AMPK_ERR_FORMAT, "region 3 alignment overflow");
    if (eff_ctx > 0u) {
        uint32_t hd = ampk_meta32(pi, AMPK_M_HEAD_DIM), kv_fmt = ampk_meta32(pi, AMPK_M_KV_FORMAT);
        lay->kv_row_bytes = (kv_fmt == AMPK_DT_F16) ? (2ull * hd) : (34ull * (hd / 32u));
        if (!mul48_ok(eff_ctx, lay->kv_row_bytes, &lay->kv_head_stride) ||
            !mul48_ok(ampk_meta32(pi, AMPK_M_KV_HEADS), lay->kv_head_stride, &lay->kv_side_stride) ||
            !mul48_ok(2u, lay->kv_side_stride, &lay->kv_layer_stride) ||
            !mul48_ok(ampk_meta32(pi, AMPK_M_LAYERS), lay->kv_layer_stride, &lay->r3_size))
            return run_err(e, AMPK_ERR_FORMAT, "KV region size overflow");
    }

    /* Region 4: per-thread scratch (64 B aligned) + vision WebAssembly image-ingress buffer (Section 7.6). */
    if (!next_region_off(lay->r3_off, lay->r3_size, 64u, &lay->r4_off))
        return run_err(e, AMPK_ERR_FORMAT, "region 4 alignment overflow");
    lay->per_thread_scratch = ampk_per_thread_scratch(pi);
    if (!mul48_ok(eff_t, lay->per_thread_scratch, &lay->r4_size))
        return run_err(e, AMPK_ERR_FORMAT, "region 4 overflow");
    if (kind == AMPK_KIND_VISION) {
        ampk_vis_ws_layout vw;
        ampk_vis_ws(ampk_meta32(pi, AMPK_M_IMAGE_SIZE), &vw);
        if (!append_aligned(&lay->r4_size, 64u, vw.size, &lay->vis_ws_off))
            return run_err(e, AMPK_ERR_FORMAT, "region 4 vision workspace overflow");
        lay->vis_ws_size = vw.size;
#if defined(__wasm__)
        uint32_t mi = (opts && opts->max_input > 0u) ? opts->max_input : 2048u;
        if (mi > 4096u) return run_err(e, AMPK_ERR_ARG, "vision max_input exceeds 4096");
        uint64_t ing_sz = 3ull * (uint64_t)mi * (uint64_t)mi;
        if (!append_aligned(&lay->r4_size, 64u, ing_sz, &lay->wasm_ingress_off))
            return run_err(e, AMPK_ERR_FORMAT, "region 4 vision ingress overflow");
        lay->wasm_ingress_size = ing_sz;
#endif
    }

    /* Region 5: weights copy (64 KiB aligned; 0 in mapping mode). */
    if (!next_region_off(lay->r4_off, lay->r4_size, 65536u, &lay->r5_off))
        return run_err(e, AMPK_ERR_FORMAT, "region 5 alignment overflow");
    uint64_t w_sz = sec_size_of(pi, AMPK_SEC_WEIGHTS);
    lay->r5_size = (wmode == AMPK_WEIGHTS_COPY) ? w_sz : 0u;
    if (!next_region_off(lay->r5_off, lay->r5_size, 65536u, &lay->slab_size))
        return run_err(e, AMPK_ERR_FORMAT, "slab size overflow");
    return binfo ? fill_budget_info(opts, wmode, w_sz, worker_stack_bytes, lay, binfo, e) : AMPK_OK;
}

/* Reset Whisper incremental grammar & timestamp cache to empty history (O(1)). */
static inline void wpg_reset(ampk_model *m) {
    AMPK_MEMSET(&m->wpg, 0, sizeof(m->wpg));
    m->wpg.valid = 1;
    m->wpg_tent.valid = 0;
}

/* Advance Whisper grammar & last-timestamp (> first_ts) summary by one token at history index idx (O(1)). */
#if defined(__clang__)
__attribute__((noinline, minsize))
#else
__attribute__((noinline))
#endif
static uint32_t wpg_advance_one(const ampk_whisper_meta *wm, ampk_wpg_cache *c, int32_t tok, uint32_t idx) {
    uint32_t next_st = ampk_whisper_grammar_step(wm, c->st, tok, idx, &c->hdr_len, &c->has_nots);
    if (next_st == UINT32_MAX) return UINT32_MAX;
    if (next_st == AMPK_WPG_SAMPLED && idx >= c->hdr_len && (uint32_t)tok > wm->first_ts)
        c->last_ts = (uint32_t)tok;
    c->st = next_st;
    c->len = idx + 1u;
    return next_st;
}

/* Ensure m->wpg matches committed TOKEN_HISTORY[0..committed_pos-1]: O(1) when already synced,
 * rebuilt once after a truncating ampk_reset(keep_pos). */
#if defined(__clang__)
__attribute__((noinline, minsize))
#else
__attribute__((noinline))
#endif
static uint32_t wpg_sync(ampk_model *m) {
    if (m->wpg.valid && m->wpg.len == m->committed_pos) return m->wpg.st;
    wpg_reset(m);
    const int32_t *hist = (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
    if (m->committed_pos > 0u && !hist) { m->wpg.st = UINT32_MAX; return UINT32_MAX; }
    for (uint32_t i = 0u; i < m->committed_pos; i++) {
        if (wpg_advance_one(&m->wm, &m->wpg, hist[i], i) == UINT32_MAX) {
            m->wpg.st = UINT32_MAX; return UINT32_MAX;
        }
    }
    return m->wpg.st;
}

/* Cache role buffer pointers and STEP/AUDIO_ENCODE/VAD_STEP program slices from validated PLAN and MEMPLAN. */
int ampk_init_roles(ampk_model *m, ampk_err *e) {
    AMPK_MEMSET(m->role_ptr, 0, sizeof(m->role_ptr));
    AMPK_MEMSET(m->role_size, 0, sizeof(m->role_size));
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
                   AMPK_PROG_VAD_STEP == 3u && AMPK_PROG_IMAGE_ENCODE == 4u,
                   "program kind table index pin");
    uint32_t *pfirst[4] = {&m->step_first_op, &m->audio_first_op, &m->vad_first_op, &m->image_first_op};
    uint32_t *pcnt[4] = {&m->step_op_count, &m->audio_op_count, &m->vad_op_count, &m->image_op_count};
    for (uint32_t i = 0; i < 4u; i++) { *pfirst[i] = 0u; *pcnt[i] = 0u; }
    m->enc_state = AMPK_ENC_NONE;
    wpg_reset(m);
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    const uint8_t *pgs = m->plan_sec + AMPK_PLAN_HEADER;
    for (uint32_t i = 0; i < np; i++) {
        uint32_t pk = ampk_le32(pgs + 16ull * i + AMPK_PG_KIND);
        if (pk >= AMPK_PROG_STEP && pk <= AMPK_PROG_IMAGE_ENCODE) {
            *pfirst[pk - 1u] = ampk_le32(pgs + 16ull * i + AMPK_PG_FIRST);
            *pcnt[pk - 1u] = ampk_le32(pgs + 16ull * i + AMPK_PG_COUNT);
        }
    }
    uint32_t kind = ampk_meta32(&m->pi, AMPK_M_MODEL_KIND);
    if ((kind == AMPK_KIND_TEXT || kind == AMPK_KIND_WHISPER) && m->step_op_count == 0u)
        return run_err(e, AMPK_ERR_FORMAT, "model lacks STEP program");
    if (kind == AMPK_KIND_WHISPER && m->audio_op_count == 0u)
        return run_err(e, AMPK_ERR_FORMAT, "Whisper model lacks AUDIO_ENCODE program");
    if (kind == AMPK_KIND_VAD && m->vad_op_count == 0u)
        return run_err(e, AMPK_ERR_FORMAT, "VAD model lacks VAD_STEP program");
    if (kind == AMPK_KIND_VISION && m->image_op_count == 0u)
        return run_err(e, AMPK_ERR_FORMAT, "vision model lacks IMAGE_ENCODE program");
    return AMPK_OK;
}

/* Weak fallbacks for text-only builds that do not link ampk_ops_speech.c / ampk_whisper.c.
 * Builds linking speech/whisper into a static archive define AMPK_SPEECH_STRONG=1 so archive
 * extraction unconditionally pulls strong definitions from ampk_ops_speech.o / ampk_whisper.o. */
#define AMPK_WEAK __attribute__((weak, noinline))
#if !defined(AMPK_SPEECH_STRONG)
AMPK_WEAK int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *t, uint64_t l, ampk_err *e) {
    (void)m; (void)t; (void)l; return run_err(e, AMPK_ERR_UNSUPPORTED, "Whisper runtime not linked");
}
AMPK_WEAK uint32_t ampk_whisper_grammar_step(const ampk_whisper_meta *wm, uint32_t st, int32_t tok,
                                             uint32_t idx, uint32_t *oh, int *on) {
    (void)wm; (void)st; (void)tok; (void)idx; (void)oh; (void)on; return UINT32_MAX;
}
AMPK_WEAK uint32_t ampk_whisper_grammar_state(const ampk_whisper_meta *wm, const int32_t *h, uint32_t l,
                                              uint32_t *oh, int *on) {
    (void)wm; (void)h; (void)l; if (oh) *oh = 0u; if (on) *on = 0; return UINT32_MAX;
}
AMPK_WEAK int ampk_whisper_grammar_accept(const ampk_whisper_meta *wm, const int32_t *h, uint32_t cl,
                                          const int32_t *a, uint32_t na) {
    (void)wm; (void)h; (void)cl; (void)a; (void)na; return 0;
}
AMPK_WEAK int ampk_exec_logit_rules(ampk_model *m, uint32_t tl) { (void)m; (void)tl; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t l, float sc, uint32_t n) {
    (void)m; (void)v; (void)l; (void)sc; (void)n; return AMPK_ERR_UNSUPPORTED;
}
AMPK_WEAK int ampk_exec_audio_encode(ampk_model *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_vad_step(ampk_model *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
#endif
/* ampk_full_attn (ampk_ops_full_attn.c) deliberately has no weak fallback: only ampk_ops_speech.c and
 * ampk_ops_vision.c reference it, so the text profile links 0 bytes of it, and a build linking either without the
 * shared unit fails at link time rather than reporting AMPK_ERR_UNSUPPORTED from every encoder. */

/* ---- Text & Whisper decoder state machine (Section 7.2), wrapped in ampk_fenv_call ---- */

static inline void zero_roles(ampk_model *m, const uint8_t *roles, size_t n) {
    for (size_t i = 0; i < n; i++) {
        uint32_t r = roles[i];
        if (m->role_ptr[r] && m->role_size[r] > 0u) AMPK_MEMSET(m->role_ptr[r], 0, (size_t)m->role_size[r]);
    }
}

static void reset_decoder_empty(ampk_model *m) {
    static const uint8_t text_roles[6] = {
        AMPK_ROLE_TOKENS_IN, AMPK_ROLE_LOGITS_OUT, AMPK_ROLE_TOKEN_HISTORY,
        AMPK_ROLE_SAMPLER_SCRATCH, AMPK_ROLE_TOKENIZER_SCRATCH, AMPK_ROLE_LOGIT_MASK
    };
    zero_roles(m, text_roles, sizeof(text_roles));
    if (m->r3_kv && m->lay.r3_size > 0u) AMPK_MEMSET(m->r3_kv, 0, (size_t)m->lay.r3_size);
    m->committed_pos = 0u;
    m->state = AMPK_STATE_EMPTY;
    wpg_reset(m);
}

typedef struct {
    ampk_model *m; ampk_tok_iter_fn iter; const void *iter_ctx; uint32_t n;
} prefill_fenv_ctx;

static int array_tok_iter(const void *ctx, uint32_t idx, int32_t *out) {
    *out = ((const int32_t *)ctx)[idx];
    return 1;
}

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
        int rc = (m->metal_active && m->metal_exec_step)
                     ? m->metal_exec_step(m, cur_pos, chunk, is_last)
                     : ampk_exec_step(m, cur_pos, chunk, is_last);
#else
        int rc = ampk_exec_step(m, cur_pos, chunk, is_last);
#endif
        if (rc != AMPK_OK) return rc;
        cur_pos += chunk; done += chunk;
    }
    return AMPK_OK;
}

static int check_text_ready(const ampk_model *m, int check_wm, int *out_whisper, ampk_err *e) {
    if (!m) return run_err(e, AMPK_ERR_ARG, "null model");
    uint32_t kind = ampk_meta32(&m->pi, AMPK_M_MODEL_KIND);
    if ((kind != AMPK_KIND_TEXT && kind != AMPK_KIND_WHISPER) || m->step_op_count == 0u)
        return run_err(e, AMPK_ERR_UNSUPPORTED, "model lacks text STEP program");
    int is_w = (kind == AMPK_KIND_WHISPER);
    if (is_w && (m->enc_state != AMPK_ENC_VALID || (check_wm && !m->wm.valid)))
        return run_err(e, AMPK_ERR_ARG, "Whisper encoder state not valid");
    if (out_whisper) *out_whisper = is_w;
    return AMPK_OK;
}

int ampk_prefill_iter(ampk_model *m, int32_t n, ampk_tok_iter_fn iter, const void *ctx, ampk_err *e) {
    int is_whisper = 0, rc = check_text_ready(m, 1, &is_whisper, e);
    if (rc != AMPK_OK) return rc;
    if (m->state == AMPK_STATE_POISONED || !iter || n <= 0 || (uint32_t)n > m->eff_ctx - m->committed_pos)
        return run_err(e, AMPK_ERR_ARG, "invalid prefill state or token count");
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    for (uint32_t i = 0; i < (uint32_t)n; i++) {
        int32_t t = 0;
        if (!iter(ctx, i, &t) || t < 0 || (uint32_t)t >= vocab)
            return run_err(e, AMPK_ERR_ARG, "token id out of vocab range");
    }
    ampk_wpg_cache tent;
    tent.valid = 0;
    if (is_whisper) {
        if (wpg_sync(m) == UINT32_MAX) return run_err(e, AMPK_ERR_ARG, "invalid Whisper history");
        tent = m->wpg;
        for (uint32_t i = 0; i < (uint32_t)n; i++) {
            int32_t t = 0;
            if (!iter(ctx, i, &t)) return run_err(e, AMPK_ERR_ARG, "token iterator failed");
            if (wpg_advance_one(&m->wm, &tent, t, m->committed_pos + i) == UINT32_MAX)
                return run_err(e, AMPK_ERR_ARG, "token violates Whisper prompt grammar");
        }
        m->wpg_tent = tent; m->wpg_tent.valid = 1;
    }
    prefill_fenv_ctx pctx = {m, iter, ctx, (uint32_t)n};
    rc = ampk_fenv_call(prefill_fenv_body, &pctx);
    m->wpg_tent.valid = 0;
    if (rc != AMPK_OK) { m->state = AMPK_STATE_POISONED; return run_err(e, rc, "STEP execution failed"); }
    if (is_whisper) { m->wpg = tent; m->wpg.valid = 1; }
    m->committed_pos += (uint32_t)n;
    m->state = AMPK_STATE_READY;
    return AMPK_OK;
}

int ampk_prefill(ampk_model *m, const int32_t *tokens, int32_t n, ampk_err *e) {
    if (!tokens) return run_err(e, AMPK_ERR_ARG, "invalid prefill state or token count");
    return ampk_prefill_iter(m, n, array_tok_iter, tokens, e);
}

int ampk_append(ampk_model *m, int32_t token, ampk_err *e) { return ampk_prefill(m, &token, 1, e); }

typedef struct { ampk_model *m; const ampk_sampling *s; int32_t *out_token; ampk_err *e; } sample_fenv_ctx;

static int sample_fenv_body(void *p) {
    sample_fenv_ctx *c = (sample_fenv_ctx *)p;
    ampk_model *m = c->m;
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
#if !defined(__wasm__)
    if (m->metal_active && m->metal_sample_argmax) {
        if (!ampk_validate_sampling_params(c->s, vocab))
            return run_err(c->e, AMPK_ERR_ARG, "invalid sampling arguments");
        if (c->s->temperature == 0.0 && c->s->repetition_penalty == 1.0 &&
            m->role_ptr[AMPK_ROLE_LOGIT_MASK] == NULL) {
            int rc = m->metal_sample_argmax(m, c->out_token);
            if (rc != AMPK_OK)
                return run_err(c->e, rc, rc == AMPK_ERR_BACKEND ? "Metal argmax command buffer failed"
                                                                     : "Metal argmax failed");
            return AMPK_OK;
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

static int sample_ready(ampk_model *m, const ampk_sampling *s, int32_t *out_token, int for_decode, ampk_err *e) {
    int is_whisper = 0, rc = check_text_ready(m, 0, &is_whisper, e);
    if (rc != AMPK_OK) return rc;
    if (m->state != AMPK_STATE_READY || !s || !out_token || (for_decode && m->committed_pos >= m->eff_ctx))
        return run_err(e, AMPK_ERR_ARG, for_decode ? "invalid decode state or context full"
                                                        : "model not in READY state or null output");
    if (is_whisper) {
        uint32_t gst = wpg_sync(m);
        if (gst == UINT32_MAX || gst < AMPK_WPG_HDR_DONE || (for_decode && gst == AMPK_WPG_AFTER_EOT))
            return run_err(e, AMPK_ERR_ARG, for_decode ? "Whisper header incomplete or already at end of text"
                                                            : "Whisper header incomplete");
    }
    sample_fenv_ctx ctx = {m, s, out_token, e};
    return ampk_fenv_call(sample_fenv_body, &ctx);
}

int ampk_sample(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    return sample_ready(m, s, out_token, 0, e);
}

int ampk_decode(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    int32_t tok = -1;
    int rc = sample_ready(m, s, out_token ? &tok : NULL, 1, e);
    if (rc != AMPK_OK || (rc = ampk_append(m, tok, e)) != AMPK_OK) return rc;
    *out_token = tok;
    return AMPK_OK;
}

int ampk_reset(ampk_model *m, int32_t keep_pos, ampk_err *e) {
    int rc = check_text_ready(m, 0, NULL, e);
    if (rc != AMPK_OK) return rc;
    if (keep_pos < 0 || (uint32_t)keep_pos > m->committed_pos)
        return run_err(e, AMPK_ERR_ARG, "keep_pos out of range");
    if (keep_pos == 0) reset_decoder_empty(m);
    else {
        if ((uint32_t)keep_pos < m->committed_pos) { m->wpg.valid = 0; m->wpg_tent.valid = 0; }
        m->committed_pos = (uint32_t)keep_pos;
        m->state = AMPK_STATE_NO_LOGITS;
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

uint64_t ampk_test_model_kv_hash(const ampk_model *m) {
    if (!m || !m->r3_kv || m->committed_pos == 0u) return 0u;
    uint32_t layers = ampk_meta32(&m->pi, AMPK_M_LAYERS), kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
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

static int check_model_kind(const ampk_model *m, uint32_t want_kind, uint32_t op_cnt,
                            int need_ops, const char *unsup_msg, ampk_err *e) {
    if (!m) return run_err(e, AMPK_ERR_ARG, "null model");
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != want_kind || (need_ops && op_cnt == 0u))
        return run_err(e, AMPK_ERR_UNSUPPORTED, unsup_msg);
    return AMPK_OK;
}

static void fail_audio_encode_reset(ampk_model *m) {
    static const uint8_t enc_role[1] = {AMPK_ROLE_ENCODER_KV};
    zero_roles(m, enc_role, 1u);
    m->enc_state = AMPK_ENC_NONE;
    reset_decoder_empty(m);
}

int ampk_audio_encode(ampk_model *m, const float *pcm_16k, int32_t n_samples, ampk_err *e) {
    int rc = check_model_kind(m, AMPK_KIND_WHISPER, m ? m->audio_op_count : 0u, 1,
                              "model lacks Whisper AUDIO_ENCODE program", e);
    if (rc != AMPK_OK) return rc;
    uint32_t win = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
    if (!pcm_16k || n_samples <= 0 || (uint32_t)n_samples > win)
        return run_err(e, AMPK_ERR_ARG, "invalid PCM input or sample count");
    if (ampk_check_finite_f32(pcm_16k, (size_t)(uint32_t)n_samples) != AMPK_OK) {
        fail_audio_encode_reset(m);
        return run_err(e, AMPK_ERR_NONFINITE, "non-finite PCM sample in audio_encode");
    }
    float *pcm_dst = (float *)(void *)m->role_ptr[AMPK_ROLE_PCM_IN];
    if (!pcm_dst) { fail_audio_encode_reset(m); return run_err(e, AMPK_ERR_BACKEND, "PCM_IN role unavailable"); }
    if (pcm_dst != pcm_16k) AMPK_MEMCPY(pcm_dst, pcm_16k, (size_t)(uint32_t)n_samples * sizeof(float));
    if ((uint32_t)n_samples < win)
        AMPK_MEMSET(pcm_dst + (uint32_t)n_samples, 0, (size_t)(win - (uint32_t)n_samples) * sizeof(float));
    if ((rc = ampk_fenv_call(audio_encode_fenv_body, m)) != AMPK_OK) {
        fail_audio_encode_reset(m);
        return run_err(e, rc, "AUDIO_ENCODE execution failed");
    }
    m->enc_state = AMPK_ENC_VALID;
    reset_decoder_empty(m);
    return AMPK_OK;
}

int ampk_vad_step(ampk_model *m, const float *pcm_512, float *out_prob, ampk_err *e) {
    int rc = check_model_kind(m, AMPK_KIND_VAD, m ? m->vad_op_count : 0u, 1, "model lacks VAD_STEP program", e);
    if (rc != AMPK_OK) return rc;
    if (!pcm_512 || !out_prob) return run_err(e, AMPK_ERR_ARG, "null pcm_512 or out_prob");
    if (ampk_check_finite_f32(pcm_512, 512u) != AMPK_OK)
        return run_err(e, AMPK_ERR_NONFINITE, "non-finite PCM sample in vad_step");
    if (!m->role_ptr[AMPK_ROLE_PCM_IN] || !m->role_ptr[AMPK_ROLE_VAD_PROB_OUT] ||
        !m->role_ptr[AMPK_ROLE_VAD_STATE] || !m->role_ptr[AMPK_ROLE_VAD_STAGE])
        return run_err(e, AMPK_ERR_BACKEND, "VAD roles unavailable");
    AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_PCM_IN], pcm_512, 512u * sizeof(float));
    if ((rc = ampk_fenv_call(vad_step_fenv_body, m)) != AMPK_OK)
        return run_err(e, rc, "VAD_STEP execution failed");
    float prob = 0.0f;
    AMPK_MEMCPY(&prob, m->role_ptr[AMPK_ROLE_VAD_PROB_OUT], sizeof(float));
    if (!ampk_is_finite(prob)) return run_err(e, AMPK_ERR_NONFINITE, "non-finite VAD probability");
    const float *stage = (const float *)(const void *)m->role_ptr[AMPK_ROLE_VAD_STAGE];
    if (ampk_check_finite_f32(stage, (size_t)(m->role_size[AMPK_ROLE_VAD_STAGE] / sizeof(float))) != AMPK_OK)
        return run_err(e, AMPK_ERR_NONFINITE, "non-finite VAD stage state");
    AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_VAD_STATE], m->role_ptr[AMPK_ROLE_VAD_STAGE],
                (size_t)m->role_size[AMPK_ROLE_VAD_STATE]);
    *out_prob = prob;
    return AMPK_OK;
}

int ampk_vad_reset(ampk_model *m, ampk_err *e) {
    int rc = check_model_kind(m, AMPK_KIND_VAD, 0u, 0, "model is not a VAD model", e);
    if (rc != AMPK_OK) return rc;
    static const uint8_t vad_roles[4] = {
        AMPK_ROLE_VAD_STATE, AMPK_ROLE_VAD_STAGE, AMPK_ROLE_VAD_PROB_OUT, AMPK_ROLE_PCM_IN
    };
    zero_roles(m, vad_roles, sizeof(vad_roles));
    return AMPK_OK;
}

/* ---- Vision (Section 7.2): validation, resize and IMAGE_ENCODE live in ampk_ops_vision.c ---- */

int ampk_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h,
                     int32_t stride, const float **out_embedding, int32_t *out_dim, ampk_err *e) {
    if (!m) return run_err(e, AMPK_ERR_ARG, "null model");
    return ampk_exec_image_embed(m, rgb8, len, w, h, stride, out_embedding, out_dim, e);
}

/* Weak fallbacks for builds that do not link ampk_ops_vision.c (the text and speech profiles). Builds linking it
 * into a static archive define AMPK_VISION_STRONG=1 so archive extraction pulls the strong definitions. */
#if !defined(AMPK_VISION_STRONG)
AMPK_WEAK int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h,
                                    int32_t stride, const float **out_embedding, int32_t *out_dim, ampk_err *e) {
    (void)m; (void)rgb8; (void)len; (void)w; (void)h; (void)stride; (void)out_embedding; (void)out_dim;
    return run_err(e, AMPK_ERR_UNSUPPORTED, "vision runtime not linked");
}
AMPK_WEAK int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn row, void *ctx, int32_t w, int32_t h,
                                    const float **out_embedding, int32_t *out_dim, ampk_err *e) {
    (void)m; (void)row; (void)ctx; (void)w; (void)h; (void)out_embedding; (void)out_dim;
    return run_err(e, AMPK_ERR_UNSUPPORTED, "vision runtime not linked");
}
#endif

/* Active Metal precision profile (AMPK_MTL_PROF_*): production non-Apple and WebAssembly
 * builds always return AMPK_MTL_PROF_NONE (metal_active stays 0); a non-NONE return off Apple
 * occurs strictly when the portable ampk_metal_test_set_env_hook unit-test mock is active. */
uint32_t ampk_metal_active_profile(const ampk_model *m) {
#if defined(__wasm__)
    (void)m;
    return AMPK_MTL_PROF_NONE;
#else
    return (m && m->metal_active && m->metal_stats.profile <= AMPK_MTL_PROF_FTZ_V1)
               ? m->metal_stats.profile : AMPK_MTL_PROF_NONE;
#endif
}
