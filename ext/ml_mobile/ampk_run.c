/* AMPK freestanding core: 6-region slab layout, streaming XXH64 verification, TOKENIZER validation,
 * token byte decoding and the text state machine (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.2,
 * 6.3, 7.2, 7.4 and Appendix A.8). Zero OS headers, zero heap allocations. */
#include "ampk_rt_internal.h"

/* ---- Streaming XXH64 (seed 0, Appendix A.1) ---- */

#define XXH64_P1 11400714785074694791ull
#define XXH64_P2 14029467366897019727ull
#define XXH64_P3 1609587929392839161ull
#define XXH64_P4 9650029242287828579ull
#define XXH64_P5 2870177450012600261ull

static inline uint64_t xxh_rotl(uint64_t x, int r) { return (x << r) | (x >> (64 - r)); }

static inline uint64_t xxh_round(uint64_t acc, uint64_t in) {
    acc += in * XXH64_P2;
    acc = xxh_rotl(acc, 31);
    return acc * XXH64_P1;
}

static inline uint64_t xxh_merge(uint64_t acc, uint64_t val) {
    val = xxh_round(0u, val);
    acc ^= val;
    return acc * XXH64_P1 + XXH64_P4;
}

void ampk_xxh64_init(ampk_xxh64_state *s) {
    s->v1 = XXH64_P1 + XXH64_P2;
    s->v2 = XXH64_P2;
    s->v3 = 0u;
    s->v4 = 0u - XXH64_P1;
    s->total = 0u;
    s->memsize = 0u;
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
        s->v1 = xxh_round(s->v1, ampk_le64(s->mem));
        s->v2 = xxh_round(s->v2, ampk_le64(s->mem + 8));
        s->v3 = xxh_round(s->v3, ampk_le64(s->mem + 16));
        s->v4 = xxh_round(s->v4, ampk_le64(s->mem + 24));
        p += fill;
        rem -= fill;
        s->memsize = 0u;
    }
    while (rem >= 32u) {
        s->v1 = xxh_round(s->v1, ampk_le64(p));
        s->v2 = xxh_round(s->v2, ampk_le64(p + 8));
        s->v3 = xxh_round(s->v3, ampk_le64(p + 16));
        s->v4 = xxh_round(s->v4, ampk_le64(p + 24));
        p += 32u;
        rem -= 32u;
    }
    if (rem > 0u) {
        s->memsize = (uint32_t)rem;
        AMPK_MEMCPY(s->mem, p, rem);
    }
}

uint64_t ampk_xxh64_final(const ampk_xxh64_state *s) {
    uint64_t h;
    if (s->total >= 32u) {
        h = xxh_rotl(s->v1, 1) + xxh_rotl(s->v2, 7) + xxh_rotl(s->v3, 12) + xxh_rotl(s->v4, 18);
        h = xxh_merge(h, s->v1);
        h = xxh_merge(h, s->v2);
        h = xxh_merge(h, s->v3);
        h = xxh_merge(h, s->v4);
    } else {
        h = XXH64_P5;
    }
    h += s->total;
    const uint8_t *p = s->mem;
    size_t rem = s->memsize;
    while (rem >= 8u) {
        h ^= xxh_round(0u, ampk_le64(p));
        h = xxh_rotl(h, 27) * XXH64_P1 + XXH64_P4;
        p += 8u;
        rem -= 8u;
    }
    if (rem >= 4u) {
        h ^= (uint64_t)ampk_le32(p) * XXH64_P1;
        h = xxh_rotl(h, 23) * XXH64_P2 + XXH64_P3;
        p += 4u;
        rem -= 4u;
    }
    while (rem > 0u) {
        h ^= (uint64_t)(*p) * XXH64_P5;
        h = xxh_rotl(h, 11) * XXH64_P1;
        p++;
        rem--;
    }
    h ^= h >> 33;
    h *= XXH64_P2;
    h ^= h >> 29;
    h *= XXH64_P3;
    h ^= h >> 32;
    return h;
}

/* Read exact chunk from seekable or forward-only ampk_reader at current offset `off`. */
static int reader_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n) {
    size_t done = 0u;
    while (done < n) {
        size_t got = 0u;
        int rc = r->read_at ? r->read_at(r->ctx, off + done, dst + done, n - done, &got)
                            : r->read_seq(r->ctx, dst + done, n - done, &got);
        if (rc != 0 || got == 0u || got > n - done) return 0;
        done += got;
    }
    return 1;
}

int ampk_verify_hash(const ampk_reader *r, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq)) {
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid reader");
    }
    uint64_t fsize = 0u;
    if (r->size(r->ctx, &fsize) != 0 || fsize < AMPK_PREFIX_BYTES || fsize >= AMPK_FILE_LIMIT) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid package size");
    }
    uint8_t buf[4096];
    if (!reader_read_exact(r, 0u, buf, AMPK_PREFIX_BYTES)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "short prefix read");
    }
    ampk_prefix_info pi;
    ampk_diag diag;
    if (ampk_validate_prefix(buf, fsize, 0, &pi, &diag) != AMPK_OK) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "prefix validation failed");
    }
    uint64_t expected = ampk_le64(buf + 56u);
    AMPK_MEMSET(buf + 56u, 0, 8u);
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    ampk_xxh64_update(&st, buf, AMPK_PREFIX_BYTES);
    uint64_t pos = AMPK_PREFIX_BYTES;
    while (pos < fsize) {
        size_t want = (fsize - pos > sizeof(buf)) ? sizeof(buf) : (size_t)(fsize - pos);
        if (!reader_read_exact(r, pos, buf, want)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "short read during hash verification");
        }
        ampk_xxh64_update(&st, buf, want);
        pos += want;
    }
    /* Confirm exact EOF. */
    size_t extra = 0u;
    uint8_t b = 0u;
    int eof_rc = r->read_at ? r->read_at(r->ctx, fsize, &b, 1u, &extra) : r->read_seq(r->ctx, &b, 1u, &extra);
    if (eof_rc != 0 || extra != 0u) return ampk_set_err(e, AMPK_ERR_FORMAT, "trailing bytes past file size");
    if (ampk_xxh64_final(&st) != expected) return ampk_set_err(e, AMPK_ERR_FORMAT, "XXH64 hash mismatch");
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

/* Populate Section 7.4 budget breakdown from computed 6-region slab layout. */
static int fill_budget_info(const ampk_open_opts *opts, uint32_t wmode, uint64_t w_sz,
                            uint64_t worker_stack_bytes, const ampk_layout *lay,
                            ampk_budget_info *binfo, ampk_err *e) {
    uint64_t spawned = (lay->eff_threads > 1u) ? (uint64_t)(lay->eff_threads - 1u) : 0u;
    uint64_t stacks = 0u, owned = 0u;
    if (!mul48_ok(spawned, worker_stack_bytes, &stacks) ||
        !ampk_add48(lay->slab_size, 65536u, &owned) ||
        !ampk_add48(owned, stacks, &owned)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "owned budget overflow");
    }
    uint64_t va_total = lay->slab_size + ((wmode == AMPK_WEIGHTS_MAP) ? w_sz : 0u);
    uint64_t pt_est = ((va_total + 511u) / 512u) + 65536u;
    uint64_t measured = 65536u + (uint64_t)lay->eff_threads * 16384u + pt_est;
    uint64_t total_b = 0u, b_cg = 0u;
    if (!ampk_add48(owned, measured, &total_b)) return ampk_set_err(e, AMPK_ERR_FORMAT, "total budget overflow");
    uint64_t mapped_w = (wmode == AMPK_WEIGHTS_MAP) ? w_sz : 0u;
    if (!ampk_add48(total_b, mapped_w, &b_cg)) return ampk_set_err(e, AMPK_ERR_FORMAT, "cgroup budget overflow");
    uint64_t margin = total_b / 20u;
    if (margin < AMPK_MARGIN_FLOOR) margin = AMPK_MARGIN_FLOOR;
    if (opts && opts->margin_bytes > margin) margin = opts->margin_bytes;
    binfo->total_bytes = total_b;
    binfo->owned_bytes = owned;
    binfo->measured_bytes = measured;
    binfo->cgroup_bytes = b_cg;
    binfo->margin_bytes = margin;
    binfo->slab_bytes = lay->slab_size;
    binfo->worker_stack_bytes = worker_stack_bytes;
    binfo->mapped_weights_bytes = mapped_w;
    binfo->eff_ctx = lay->eff_ctx;
    binfo->eff_threads = lay->eff_threads;
    binfo->wasm_initial_extent = 0u;
    binfo->wasm_retained_bytes = 0u;
    return AMPK_OK;
}

int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *opts, uint64_t r0_struct_bytes,
                        uint64_t worker_stack_bytes, ampk_layout *lay, ampk_budget_info *binfo, ampk_err *e) {
    AMPK_MEMSET(lay, 0, sizeof(*lay));
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND);
    uint32_t tmax = ampk_meta32(pi, AMPK_M_T_MAX);
    uint32_t max_t = ampk_meta32(pi, AMPK_M_MAX_THREADS);
    uint32_t wmode = opts ? opts->weights : AMPK_WEIGHTS_COPY;
    if (wmode != AMPK_WEIGHTS_COPY && wmode != AMPK_WEIGHTS_MAP) {
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid weights mode");
    }
    uint32_t eff_ctx = 0u;
    if (kind == AMPK_KIND_TEXT || kind == AMPK_KIND_WHISPER) {
        uint32_t req = (opts && opts->max_ctx > 0u) ? opts->max_ctx : tmax;
        eff_ctx = (req < tmax) ? req : tmax;
        if (eff_ctx < 1u) return ampk_set_err(e, AMPK_ERR_ARG, "eff_ctx must be >= 1");
    }
    uint32_t req_t = (opts && opts->threads > 0u) ? opts->threads : max_t;
    uint32_t eff_t = (req_t < 1u) ? 1u : (req_t > max_t ? max_t : req_t);
    lay->eff_ctx = eff_ctx;
    lay->eff_threads = eff_t;

    /* Region 0: model struct + pool struct + 64 KiB bounce buffer + 64 B GPU ctrl, 64 B aligned. */
    uint64_t r0_raw = 0u, r0_gpu = 0u;
    if (!ampk_add48(r0_struct_bytes, AMPK_BOUNCE_BYTES, &r0_raw) ||
        !ampk_align_up_checked(r0_raw, 64u, &r0_gpu) ||
        !ampk_add48(r0_gpu, sizeof(ampk_mtl_gpu_ctrl), &lay->r0_size)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "region 0 overflow");
    }
    lay->r0_off = 0u;
    lay->r0_gpu_off = r0_gpu;

    /* Region 1: copies of META, TENSORS, PLAN, MEMPLAN, TOKENIZER + rank bitmap + trie + validator workspace. */
    lay->r1_off = lay->r0_size;
    uint64_t c = 0u, sz = 0u;
    uint64_t meta_sz = sec_size_of(pi, AMPK_SEC_META);
    uint64_t ten_sz = sec_size_of(pi, AMPK_SEC_TENSORS);
    uint64_t plan_sz = sec_size_of(pi, AMPK_SEC_PLAN);
    uint64_t mp_sz = sec_size_of(pi, AMPK_SEC_MEMPLAN);
    uint64_t tok_sz = sec_size_of(pi, AMPK_SEC_TOKENIZER);
    lay->meta_off = c;
    if (!ampk_add48(c, meta_sz, &c) || !ampk_align_up_checked(c, 64u, &c)) return ampk_set_err(e, AMPK_ERR_FORMAT, "r1 overflow");
    lay->tensors_off = c;
    if (!ampk_add48(c, ten_sz, &c) || !ampk_align_up_checked(c, 64u, &c)) return ampk_set_err(e, AMPK_ERR_FORMAT, "r1 overflow");
    lay->plan_off = c;
    if (!ampk_add48(c, plan_sz, &c) || !ampk_align_up_checked(c, 64u, &c)) return ampk_set_err(e, AMPK_ERR_FORMAT, "r1 overflow");
    lay->memplan_off = c;
    if (!ampk_add48(c, mp_sz, &c) || !ampk_align_up_checked(c, 64u, &c)) return ampk_set_err(e, AMPK_ERR_FORMAT, "r1 overflow");
    lay->tok_off = c;
    if (!ampk_add48(c, tok_sz, &c) || !ampk_align_up_checked(c, 64u, &c)) return ampk_set_err(e, AMPK_ERR_FORMAT, "r1 overflow");
    uint32_t merges = ampk_meta32(pi, AMPK_M_MERGES);
    uint32_t sp_bytes = ampk_meta32(pi, AMPK_M_SPECIAL_BYTES);
    lay->rank_bmp_off = c;
    lay->rank_bmp_size = ((uint64_t)merges + 7u) / 8u;
    if (!ampk_add48(c, lay->rank_bmp_size, &c) || !ampk_align_up_checked(c, 64u, &c)) return ampk_set_err(e, AMPK_ERR_FORMAT, "r1 overflow");
    lay->trie_off = c;
    lay->trie_size = tok_sz > 0u ? (16ull * ((uint64_t)sp_bytes + 1u)) : 0u;
    if (!ampk_add48(c, lay->trie_size, &c) || !ampk_align_up_checked(c, 64u, &c)) return ampk_set_err(e, AMPK_ERR_FORMAT, "r1 overflow");
    lay->vocab_idx_off = c;
    lay->vocab_idx_size = tok_sz > 0u ? ampk_tok_vocab_idx_bytes(ampk_meta32(pi, AMPK_M_ARCH),
                                                                 ampk_meta32(pi, AMPK_M_VOCAB), merges) : 0u;
    if (!ampk_add48(c, lay->vocab_idx_size, &c) || !ampk_align_up_checked(c, 64u, &c)) return ampk_set_err(e, AMPK_ERR_FORMAT, "r1 overflow");
    lay->plan_work_off = c;
    lay->plan_work_size = (uint64_t)ampk_plan_work_bytes(pi);
    if (!ampk_add48(c, lay->plan_work_size, &c) || !ampk_align_up_checked(c, 64u, &lay->r1_size)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "region 1 overflow");
    }

    /* Region 2: static region (16 KiB aligned, Section 6.3). */
    if (!ampk_add48(lay->r1_off, lay->r1_size, &sz) || !ampk_align_up_checked(sz, 16384u, &lay->r2_off)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "region 2 alignment overflow");
    }
    lay->r2_size = ampk_le64(pi->meta + AMPK_M_STATIC_REGION);

    /* Region 3: KV cache (64 B aligned; empty for VAD and vision). */
    if (!ampk_add48(lay->r2_off, lay->r2_size, &sz) || !ampk_align_up_checked(sz, 64u, &lay->r3_off)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "region 3 alignment overflow");
    }
    if (eff_ctx > 0u) {
        uint32_t hd = ampk_meta32(pi, AMPK_M_HEAD_DIM);
        uint32_t kv_fmt = ampk_meta32(pi, AMPK_M_KV_FORMAT);
        uint32_t kvh = ampk_meta32(pi, AMPK_M_KV_HEADS);
        uint32_t layers = ampk_meta32(pi, AMPK_M_LAYERS);
        lay->kv_row_bytes = (kv_fmt == AMPK_DT_F16) ? (2ull * hd) : (34ull * (hd / 32u));
        if (!mul48_ok(eff_ctx, lay->kv_row_bytes, &lay->kv_head_stride) ||
            !mul48_ok(kvh, lay->kv_head_stride, &lay->kv_side_stride) ||
            !mul48_ok(2u, lay->kv_side_stride, &lay->kv_layer_stride) ||
            !mul48_ok(layers, lay->kv_layer_stride, &lay->r3_size)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "KV region size overflow");
        }
    }

    /* Region 4: per-thread scratch (64 B aligned) + vision WebAssembly image-ingress buffer (Section 7.6). */
    if (!ampk_add48(lay->r3_off, lay->r3_size, &sz) || !ampk_align_up_checked(sz, 64u, &lay->r4_off)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "region 4 alignment overflow");
    }
    lay->per_thread_scratch = ampk_per_thread_scratch(pi);
    if (!mul48_ok(eff_t, lay->per_thread_scratch, &lay->r4_size)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "region 4 overflow");
    }
    if (kind == AMPK_KIND_VISION) {
        ampk_vis_ws_layout vw;
        ampk_vis_ws(ampk_meta32(pi, AMPK_M_IMAGE_SIZE), &vw);
        if (!ampk_align_up_checked(lay->r4_size, 64u, &lay->vis_ws_off) ||
            !ampk_add48(lay->vis_ws_off, vw.size, &lay->r4_size)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "region 4 vision workspace overflow");
        }
        lay->vis_ws_size = vw.size;
    }
#if defined(__wasm__)
    if (kind == AMPK_KIND_VISION) {
        uint32_t mi = (opts && opts->max_input > 0u) ? opts->max_input : 2048u;
        if (mi > 4096u) return ampk_set_err(e, AMPK_ERR_ARG, "vision max_input exceeds 4096");
        uint64_t ing_off = 0u, ing_sz = 3ull * (uint64_t)mi * (uint64_t)mi;
        if (!ampk_align_up_checked(lay->r4_size, 64u, &ing_off) ||
            !ampk_add48(ing_off, ing_sz, &lay->r4_size)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "region 4 vision ingress overflow");
        }
        lay->wasm_ingress_off = ing_off;
        lay->wasm_ingress_size = ing_sz;
    }
#endif

    /* Region 5: weights copy (64 KiB aligned; 0 in mapping mode). */
    if (!ampk_add48(lay->r4_off, lay->r4_size, &sz) || !ampk_align_up_checked(sz, 65536u, &lay->r5_off)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "region 5 alignment overflow");
    }
    uint64_t w_sz = sec_size_of(pi, AMPK_SEC_WEIGHTS);
    lay->r5_size = (wmode == AMPK_WEIGHTS_COPY) ? w_sz : 0u;
    if (!ampk_add48(lay->r5_off, lay->r5_size, &sz) || !ampk_align_up_checked(sz, 65536u, &lay->slab_size)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "slab size overflow");
    }

    if (binfo) {
        return fill_budget_info(opts, wmode, w_sz, worker_stack_bytes, lay, binfo, e);
    }
    return AMPK_OK;
}

/* Cache role buffer pointers and STEP/AUDIO_ENCODE/VAD_STEP program slices from validated PLAN and MEMPLAN. */
int ampk_init_roles(ampk_model *m, ampk_err *e) {
    AMPK_MEMSET(m->role_ptr, 0, sizeof(m->role_ptr));
    AMPK_MEMSET(m->role_size, 0, sizeof(m->role_size));
    uint32_t nb = ampk_le16(m->memplan_sec + AMPK_MP_BUFFERS);
    uint32_t nr = ampk_le16(m->memplan_sec + AMPK_MP_ROLES);
    const uint8_t *bufs = m->memplan_sec + AMPK_MEMPLAN_HEADER;
    const uint8_t *roles = bufs + 32ull * nb;
    for (uint32_t i = 0; i < nr; i++) {
        uint32_t r = ampk_le16(roles + 8ull * i + AMPK_R_ROLE);
        uint32_t bid = ampk_le32(roles + 8ull * i + AMPK_R_BUFFER);
        if (r >= 1u && r <= AMPK_ROLE_MAX && bid < nb) {
            const uint8_t *b = bufs + 32ull * bid;
            m->role_ptr[r] = m->r2_static + ampk_le64(b + AMPK_B_OFFSET);
            m->role_size[r] = ampk_le64(b + AMPK_B_SIZE);
        }
    }
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    const uint8_t *pgs = m->plan_sec + AMPK_PLAN_HEADER;
    m->step_first_op = 0u;
    m->step_op_count = 0u;
    m->audio_first_op = 0u;
    m->audio_op_count = 0u;
    m->vad_first_op = 0u;
    m->vad_op_count = 0u;
    m->image_first_op = 0u;
    m->image_op_count = 0u;
    m->enc_state = AMPK_ENC_NONE;
    for (uint32_t i = 0; i < np; i++) {
        uint32_t pk = ampk_le32(pgs + 16ull * i + AMPK_PG_KIND);
        uint32_t pf = ampk_le32(pgs + 16ull * i + AMPK_PG_FIRST);
        uint32_t pc = ampk_le32(pgs + 16ull * i + AMPK_PG_COUNT);
        if (pk == AMPK_PROG_STEP) { m->step_first_op = pf; m->step_op_count = pc; }
        else if (pk == AMPK_PROG_AUDIO_ENCODE) { m->audio_first_op = pf; m->audio_op_count = pc; }
        else if (pk == AMPK_PROG_VAD_STEP) { m->vad_first_op = pf; m->vad_op_count = pc; }
        else if (pk == AMPK_PROG_IMAGE_ENCODE) { m->image_first_op = pf; m->image_op_count = pc; }
    }
    uint32_t kind = ampk_meta32(&m->pi, AMPK_M_MODEL_KIND);
    if ((kind == AMPK_KIND_TEXT || kind == AMPK_KIND_WHISPER) && m->step_op_count == 0u) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "model lacks STEP program");
    }
    if (kind == AMPK_KIND_WHISPER && m->audio_op_count == 0u) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "Whisper model lacks AUDIO_ENCODE program");
    }
    if (kind == AMPK_KIND_VAD && m->vad_op_count == 0u) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "VAD model lacks VAD_STEP program");
    }
    if (kind == AMPK_KIND_VISION && m->image_op_count == 0u) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "vision model lacks IMAGE_ENCODE program");
    }
    return AMPK_OK;
}

/* Weak fallbacks for text-only builds that do not link ampk_ops_speech.c / ampk_whisper.c.
 * Builds linking speech/whisper into a static archive define AMPK_SPEECH_STRONG=1 so archive
 * extraction unconditionally pulls strong definitions from ampk_ops_speech.o / ampk_whisper.o. */
#if !defined(AMPK_SPEECH_STRONG)
__attribute__((weak, noinline))
int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *tail, uint64_t tail_len, ampk_err *e) {
    (void)m; (void)tail; (void)tail_len;
    return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "Whisper runtime not linked");
}

__attribute__((weak, noinline))
uint32_t ampk_whisper_grammar_step(const ampk_whisper_meta *wm, uint32_t st, int32_t tok,
                                   uint32_t idx, uint32_t *io_hdr_len, int *io_has_nots) {
    (void)wm; (void)st; (void)tok; (void)idx; (void)io_hdr_len; (void)io_has_nots;
    return UINT32_MAX;
}

__attribute__((weak, noinline))
uint32_t ampk_whisper_grammar_state(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t len,
                                    uint32_t *out_hdr_len, int *out_has_nots) {
    (void)wm; (void)hist; (void)len;
    if (out_hdr_len) *out_hdr_len = 0u;
    if (out_has_nots) *out_has_nots = 0;
    return UINT32_MAX;
}

__attribute__((weak, noinline))
int ampk_whisper_grammar_accept(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t cur_len,
                                const int32_t *add, uint32_t n_add) {
    (void)wm; (void)hist; (void)cur_len; (void)add; (void)n_add;
    return 0;
}

__attribute__((weak, noinline))
int ampk_exec_logit_rules(ampk_model *m, uint32_t total_len) {
    (void)m; (void)total_len;
    return AMPK_ERR_UNSUPPORTED;
}

__attribute__((weak, noinline))
int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t n) {
    (void)m; (void)v; (void)layer; (void)scale; (void)n;
    return AMPK_ERR_UNSUPPORTED;
}

__attribute__((weak, noinline))
int ampk_exec_audio_encode(ampk_model *m) {
    (void)m;
    return AMPK_ERR_UNSUPPORTED;
}

__attribute__((weak, noinline))
int ampk_exec_vad_step(ampk_model *m) {
    (void)m;
    return AMPK_ERR_UNSUPPORTED;
}

__attribute__((weak, noinline))
int ampk_full_attn(const ampk_model *m, uint32_t v_q, const float *q_fixed, uint32_t v_k, uint32_t v_v,
                   uint32_t v_out, uint32_t rows, float scale) {
    (void)m; (void)v_q; (void)q_fixed; (void)v_k; (void)v_v; (void)v_out; (void)rows; (void)scale;
    return AMPK_ERR_UNSUPPORTED;
}
#endif

/* ---- Text & Whisper decoder state machine (Section 7.2), wrapped in ampk_fenv_call ---- */

static void reset_decoder_empty(ampk_model *m) {
    static const uint32_t text_roles[] = {
        AMPK_ROLE_TOKENS_IN, AMPK_ROLE_LOGITS_OUT, AMPK_ROLE_TOKEN_HISTORY,
        AMPK_ROLE_SAMPLER_SCRATCH, AMPK_ROLE_TOKENIZER_SCRATCH, AMPK_ROLE_LOGIT_MASK
    };
    for (size_t i = 0; i < sizeof(text_roles) / sizeof(text_roles[0]); i++) {
        uint32_t r = text_roles[i];
        if (m->role_ptr[r] && m->role_size[r] > 0u) AMPK_MEMSET(m->role_ptr[r], 0, (size_t)m->role_size[r]);
    }
    if (m->r3_kv && m->lay.r3_size > 0u) AMPK_MEMSET(m->r3_kv, 0, (size_t)m->lay.r3_size);
    m->committed_pos = 0u;
    m->state = AMPK_STATE_EMPTY;
}

typedef struct {
    ampk_model *m;
    ampk_tok_iter_fn iter;
    const void *iter_ctx;
    uint32_t n;
} prefill_fenv_ctx;

static int array_tok_iter(const void *ctx, uint32_t idx, int32_t *out) {
    const int32_t *tokens = (const int32_t *)ctx;
    *out = tokens[idx];
    return 1;
}

static int prefill_fenv_body(void *p) {
    prefill_fenv_ctx *c = (prefill_fenv_ctx *)p;
    ampk_model *m = c->m;
    uint32_t p_cap = ampk_meta32(&m->pi, AMPK_M_P);
    int32_t *hist = (int32_t *)(void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
    int32_t *tok_in = (int32_t *)(void *)m->role_ptr[AMPK_ROLE_TOKENS_IN];
    uint32_t cur_pos = m->committed_pos;
    uint32_t done = 0u;
    while (done < c->n) {
        uint32_t chunk = (c->n - done > p_cap) ? p_cap : (c->n - done);
        int is_last = (done + chunk == c->n);
        for (uint32_t i = 0; i < chunk; i++) {
            int32_t t = 0;
            if (!c->iter(c->iter_ctx, done + i, &t)) return AMPK_ERR_ARG;
            tok_in[i] = t;
            hist[cur_pos + i] = t;
        }
#if !defined(__wasm__)
        int rc = (m->metal_active && m->metal_exec_step)
                     ? m->metal_exec_step(m, cur_pos, chunk, is_last)
                     : ampk_exec_step(m, cur_pos, chunk, is_last);
#else
        int rc = ampk_exec_step(m, cur_pos, chunk, is_last);
#endif
        if (rc != AMPK_OK) return rc;
        cur_pos += chunk;
        done += chunk;
    }
    return AMPK_OK;
}

static int check_text_model(const ampk_model *m, ampk_err *e) {
    if (!m) return ampk_set_err(e, AMPK_ERR_ARG, "null model");
    uint32_t kind = ampk_meta32(&m->pi, AMPK_M_MODEL_KIND);
    if ((kind != AMPK_KIND_TEXT && kind != AMPK_KIND_WHISPER) || m->step_op_count == 0u) {
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "model lacks text STEP program");
    }
    return AMPK_OK;
}

int ampk_prefill_iter(ampk_model *m, int32_t n, ampk_tok_iter_fn iter, const void *ctx, ampk_err *e) {
    int rc = check_text_model(m, e);
    if (rc != AMPK_OK) return rc;
    int is_whisper = (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER);
    if (is_whisper && (m->enc_state != AMPK_ENC_VALID || !m->wm.valid)) {
        return ampk_set_err(e, AMPK_ERR_ARG, "Whisper encoder state not valid");
    }
    if (m->state == AMPK_STATE_POISONED || !iter || n <= 0 || (uint32_t)n > m->eff_ctx - m->committed_pos) {
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid prefill state or token count");
    }
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    for (uint32_t i = 0; i < (uint32_t)n; i++) {
        int32_t t = 0;
        if (!iter(ctx, i, &t) || t < 0 || (uint32_t)t >= vocab) {
            return ampk_set_err(e, AMPK_ERR_ARG, "token id out of vocab range");
        }
    }
    if (is_whisper) {
        const int32_t *hist = (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
        uint32_t hdr_len = 0u;
        int has_nots = 0;
        uint32_t gst = ampk_whisper_grammar_state(&m->wm, hist, m->committed_pos, &hdr_len, &has_nots);
        if (gst == UINT32_MAX) return ampk_set_err(e, AMPK_ERR_ARG, "invalid Whisper history");
        for (uint32_t i = 0; i < (uint32_t)n; i++) {
            int32_t t = 0;
            if (!iter(ctx, i, &t)) return ampk_set_err(e, AMPK_ERR_ARG, "token iterator failed");
            gst = ampk_whisper_grammar_step(&m->wm, gst, t, m->committed_pos + i, &hdr_len, &has_nots);
            if (gst == UINT32_MAX) return ampk_set_err(e, AMPK_ERR_ARG, "token violates Whisper prompt grammar");
        }
    }
    prefill_fenv_ctx pctx = {m, iter, ctx, (uint32_t)n};
    rc = ampk_fenv_call(prefill_fenv_body, &pctx);
    if (rc != AMPK_OK) {
        m->state = AMPK_STATE_POISONED;
        return ampk_set_err(e, rc, "STEP execution failed");
    }
    m->committed_pos += (uint32_t)n;
    m->state = AMPK_STATE_READY;
    return AMPK_OK;
}

int ampk_prefill(ampk_model *m, const int32_t *tokens, int32_t n, ampk_err *e) {
    if (!tokens) return ampk_set_err(e, AMPK_ERR_ARG, "invalid prefill state or token count");
    return ampk_prefill_iter(m, n, array_tok_iter, tokens, e);
}

int ampk_append(ampk_model *m, int32_t token, ampk_err *e) {
    return ampk_prefill(m, &token, 1, e);
}

typedef struct {
    ampk_model *m;
    const ampk_sampling *s;
    int32_t *out_token;
    ampk_err *e;
} sample_fenv_ctx;

static int sample_fenv_body(void *p) {
    sample_fenv_ctx *c = (sample_fenv_ctx *)p;
    ampk_model *m = c->m;
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
#if !defined(__wasm__)
    if (m->metal_active && m->metal_sample_argmax) {
        if (!ampk_validate_sampling_params(c->s, vocab)) {
            return ampk_set_err(c->e, AMPK_ERR_ARG, "invalid sampling arguments");
        }
        if (c->s->temperature == 0.0 && c->s->repetition_penalty == 1.0 &&
            m->role_ptr[AMPK_ROLE_LOGIT_MASK] == NULL) {
            int rc = m->metal_sample_argmax(m, c->out_token);
            if (rc != AMPK_OK) {
                return ampk_set_err(c->e, rc, rc == AMPK_ERR_BACKEND ? "Metal argmax command buffer failed"
                                                                     : "Metal argmax failed");
            }
            return AMPK_OK;
        }
    }
#endif
    const float *logits = (const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT];
    const uint8_t *mask = m->role_ptr[AMPK_ROLE_LOGIT_MASK];
    const int32_t *hist = (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
    return ampk_sample_core(logits, vocab, mask, hist, m->committed_pos, (uint64_t)m->committed_pos,
                            m->role_ptr[AMPK_ROLE_SAMPLER_SCRATCH], m->role_size[AMPK_ROLE_SAMPLER_SCRATCH],
                            c->s, c->out_token, c->e);
}

int ampk_sample(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    int rc = check_text_model(m, e);
    if (rc != AMPK_OK) return rc;
    int is_whisper = (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER);
    if (is_whisper && m->enc_state != AMPK_ENC_VALID) {
        return ampk_set_err(e, AMPK_ERR_ARG, "Whisper encoder state not valid");
    }
    if (m->state != AMPK_STATE_READY || !s || !out_token) {
        return ampk_set_err(e, AMPK_ERR_ARG, "model not in READY state or null output");
    }
    if (is_whisper) {
        const int32_t *hist = (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
        uint32_t gst = ampk_whisper_grammar_state(&m->wm, hist, m->committed_pos, NULL, NULL);
        if (gst == UINT32_MAX || gst < AMPK_WPG_HDR_DONE) {
            return ampk_set_err(e, AMPK_ERR_ARG, "Whisper header incomplete");
        }
    }
    sample_fenv_ctx ctx = {m, s, out_token, e};
    return ampk_fenv_call(sample_fenv_body, &ctx);
}

int ampk_decode(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    int rc = check_text_model(m, e);
    if (rc != AMPK_OK) return rc;
    int is_whisper = (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER);
    if (is_whisper && m->enc_state != AMPK_ENC_VALID) {
        return ampk_set_err(e, AMPK_ERR_ARG, "Whisper encoder state not valid");
    }
    if (m->state != AMPK_STATE_READY || !s || !out_token || m->committed_pos >= m->eff_ctx) {
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid decode state or context full");
    }
    if (is_whisper) {
        const int32_t *hist = (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
        uint32_t gst = ampk_whisper_grammar_state(&m->wm, hist, m->committed_pos, NULL, NULL);
        if (gst == UINT32_MAX || gst < AMPK_WPG_HDR_DONE || gst == AMPK_WPG_AFTER_EOT) {
            return ampk_set_err(e, AMPK_ERR_ARG, "Whisper header incomplete or already at end of text");
        }
    }
    int32_t tok = -1;
    rc = ampk_sample(m, s, &tok, e);
    if (rc != AMPK_OK) return rc;
    rc = ampk_append(m, tok, e);
    if (rc != AMPK_OK) return rc;
    *out_token = tok;
    return AMPK_OK;
}

int ampk_reset(ampk_model *m, int32_t keep_pos, ampk_err *e) {
    int rc = check_text_model(m, e);
    if (rc != AMPK_OK) return rc;
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER && m->enc_state != AMPK_ENC_VALID) {
        return ampk_set_err(e, AMPK_ERR_ARG, "Whisper encoder state not valid");
    }
    if (keep_pos < 0 || (uint32_t)keep_pos > m->committed_pos) {
        return ampk_set_err(e, AMPK_ERR_ARG, "keep_pos out of range");
    }
    if (keep_pos == 0) {
        reset_decoder_empty(m);
    } else {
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
    uint32_t layers = ampk_meta32(&m->pi, AMPK_M_LAYERS);
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    for (uint32_t l = 0; l < layers; l++) {
        for (uint32_t s = 0; s < 2u; s++) {
            for (uint32_t h = 0; h < kvh; h++) {
                uint64_t off = (uint64_t)l * m->lay.kv_layer_stride + (uint64_t)s * m->lay.kv_side_stride +
                               (uint64_t)h * m->lay.kv_head_stride;
                ampk_xxh64_update(&st, m->r3_kv + off, (size_t)(m->committed_pos * m->lay.kv_row_bytes));
            }
        }
    }
    return ampk_xxh64_final(&st);
}

/* ---- Speech (Whisper AUDIO_ENCODE) and Silero VAD v5 state machines (Section 7.2) ---- */

static int audio_encode_fenv_body(void *p) {
    return ampk_exec_audio_encode((ampk_model *)p);
}

static int vad_step_fenv_body(void *p) {
    return ampk_exec_vad_step((ampk_model *)p);
}

static void fail_audio_encode_reset(ampk_model *m) {
    if (m->role_ptr[AMPK_ROLE_ENCODER_KV] && m->role_size[AMPK_ROLE_ENCODER_KV] > 0u) {
        AMPK_MEMSET(m->role_ptr[AMPK_ROLE_ENCODER_KV], 0, (size_t)m->role_size[AMPK_ROLE_ENCODER_KV]);
    }
    m->enc_state = AMPK_ENC_NONE;
    reset_decoder_empty(m);
}

int ampk_audio_encode(ampk_model *m, const float *pcm_16k, int32_t n_samples, ampk_err *e) {
    if (!m) return ampk_set_err(e, AMPK_ERR_ARG, "null model");
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_WHISPER || m->audio_op_count == 0u) {
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "model lacks Whisper AUDIO_ENCODE program");
    }
    uint32_t win = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
    if (!pcm_16k || n_samples <= 0 || (uint32_t)n_samples > win) {
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid PCM input or sample count");
    }
    for (uint32_t i = 0u; i < (uint32_t)n_samples; i++) {
        if (!ampk_is_finite(pcm_16k[i])) {
            fail_audio_encode_reset(m);
            return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite PCM sample in audio_encode");
        }
    }
    float *pcm_dst = (float *)(void *)m->role_ptr[AMPK_ROLE_PCM_IN];
    if (!pcm_dst) {
        fail_audio_encode_reset(m);
        return ampk_set_err(e, AMPK_ERR_BACKEND, "PCM_IN role unavailable");
    }
    if (pcm_dst != pcm_16k) AMPK_MEMCPY(pcm_dst, pcm_16k, (size_t)(uint32_t)n_samples * sizeof(float));
    if ((uint32_t)n_samples < win) {
        AMPK_MEMSET(pcm_dst + (uint32_t)n_samples, 0, (size_t)(win - (uint32_t)n_samples) * sizeof(float));
    }
    int rc = ampk_fenv_call(audio_encode_fenv_body, m);
    if (rc != AMPK_OK) {
        fail_audio_encode_reset(m);
        return ampk_set_err(e, rc, "AUDIO_ENCODE execution failed");
    }
    m->enc_state = AMPK_ENC_VALID;
    reset_decoder_empty(m);
    return AMPK_OK;
}

int ampk_vad_step(ampk_model *m, const float *pcm_512, float *out_prob, ampk_err *e) {
    if (!m) return ampk_set_err(e, AMPK_ERR_ARG, "null model");
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_VAD || m->vad_op_count == 0u) {
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "model lacks VAD_STEP program");
    }
    if (!pcm_512 || !out_prob) {
        return ampk_set_err(e, AMPK_ERR_ARG, "null pcm_512 or out_prob");
    }
    for (uint32_t i = 0u; i < 512u; i++) {
        if (!ampk_is_finite(pcm_512[i])) {
            return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite PCM sample in vad_step");
        }
    }
    if (!m->role_ptr[AMPK_ROLE_PCM_IN] || !m->role_ptr[AMPK_ROLE_VAD_PROB_OUT] ||
        !m->role_ptr[AMPK_ROLE_VAD_STATE] || !m->role_ptr[AMPK_ROLE_VAD_STAGE]) {
        return ampk_set_err(e, AMPK_ERR_BACKEND, "VAD roles unavailable");
    }
    AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_PCM_IN], pcm_512, 512u * sizeof(float));
    int rc = ampk_fenv_call(vad_step_fenv_body, m);
    if (rc != AMPK_OK) return ampk_set_err(e, rc, "VAD_STEP execution failed");
    float prob = 0.0f;
    AMPK_MEMCPY(&prob, m->role_ptr[AMPK_ROLE_VAD_PROB_OUT], sizeof(float));
    if (!ampk_is_finite(prob)) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite VAD probability");
    const float *stage = (const float *)(const void *)m->role_ptr[AMPK_ROLE_VAD_STAGE];
    uint64_t n_st = m->role_size[AMPK_ROLE_VAD_STAGE] / sizeof(float);
    for (uint64_t i = 0u; i < n_st; i++) {
        if (!ampk_is_finite(stage[i])) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite VAD stage state");
    }
    AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_VAD_STATE], m->role_ptr[AMPK_ROLE_VAD_STAGE],
                (size_t)m->role_size[AMPK_ROLE_VAD_STATE]);
    *out_prob = prob;
    return AMPK_OK;
}

int ampk_vad_reset(ampk_model *m, ampk_err *e) {
    if (!m) return ampk_set_err(e, AMPK_ERR_ARG, "null model");
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_VAD) {
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "model is not a VAD model");
    }
    static const uint32_t vad_roles[] = {
        AMPK_ROLE_VAD_STATE, AMPK_ROLE_VAD_STAGE, AMPK_ROLE_VAD_PROB_OUT, AMPK_ROLE_PCM_IN
    };
    for (size_t i = 0; i < sizeof(vad_roles) / sizeof(vad_roles[0]); i++) {
        uint32_t r = vad_roles[i];
        if (m->role_ptr[r] && m->role_size[r] > 0u) AMPK_MEMSET(m->role_ptr[r], 0, (size_t)m->role_size[r]);
    }
    return AMPK_OK;
}

/* ---- Vision (Section 7.2): validation, resize and IMAGE_ENCODE live in ampk_ops_vision.c ---- */

int ampk_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h,
                     int32_t stride, const float **out_embedding, int32_t *out_dim, ampk_err *e) {
    if (!m) return ampk_set_err(e, AMPK_ERR_ARG, "null model");
    return ampk_exec_image_embed(m, rgb8, len, w, h, stride, out_embedding, out_dim, e);
}

/* Weak fallbacks for builds that do not link ampk_ops_vision.c (the text and speech profiles). Builds linking it
 * into a static archive define AMPK_VISION_STRONG=1 so archive extraction pulls the strong definitions. */
#if !defined(AMPK_VISION_STRONG)
__attribute__((weak, noinline))
int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h, int32_t stride,
                          const float **out_embedding, int32_t *out_dim, ampk_err *e) {
    (void)m; (void)rgb8; (void)len; (void)w; (void)h; (void)stride; (void)out_embedding; (void)out_dim;
    return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "vision runtime not linked");
}

__attribute__((weak, noinline))
int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn row, void *ctx, int32_t w, int32_t h,
                          const float **out_embedding, int32_t *out_dim, ampk_err *e) {
    (void)m; (void)row; (void)ctx; (void)w; (void)h; (void)out_embedding; (void)out_dim;
    return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "vision runtime not linked");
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
