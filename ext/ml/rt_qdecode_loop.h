#ifndef ALIEN_ML_RT_QDECODE_LOOP_H
#define ALIEN_ML_RT_QDECODE_LOOP_H
/* In-daemon greedy decoding over a captured static decode plan (ml.static_plan).
 *
 *   V1 <id> PLAN_DECODE_GREEDY <plan_id> <n_steps> <block_size> <meta_h> <n_kv> <kv_h...> <n_stop> [<stop_id>...]
 *
 * meta_h is the plan's i32 metadata [token, pos, page, offset, block_table...]. Each step replays the plan
 * (either via the fused persistent-pool Llama Q4_0/Q8_0 fast path when the plan structurally matches
 * static_plan.aln's quantized Llama decode graph, or via handle_plan_run with full validation and paged-KV
 * undo for every other plan), reads the greedy token, and rewrites meta_h in place for the next position.
 * Replies "OK <id> <status> <count> <tok...>" with status 0 = all n_steps ran, 1 = stop id, 2 = non-finite
 * probe (metadata left on the failing step so the caller can replay with PLAN_RUN), 3 = context full before
 * n_steps; a failing step replies with that step's error. */

#if defined(__clang__)
#pragma float_control(push)
#pragma clang fp contract(off)
#pragma clang fp exceptions(strict)
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif

/* Fixed-size saved copy of the daemon's response-capture state (nested capture of PLAN_RUN replies). */
typedef struct {
    void *base;
    uint32_t off, cap;
    size_t pos;
    bool capture, overflow;
} RtQdCaptureSave;

/* Redirects send_all into buf, saving the outer capture state. */
static void rt_qd_capture_push(RtState *st, RtQdCaptureSave *sv, char *buf, size_t cap) {
    sv->base = st->shm_base;
    sv->off = st->shm_resp_off;
    sv->cap = st->shm_resp_cap;
    sv->pos = st->shm_resp_pos;
    sv->capture = st->shm_resp_capture;
    sv->overflow = st->shm_resp_overflow;
    st->shm_base = buf;
    st->shm_resp_off = 0;
    st->shm_resp_cap = (uint32_t)cap;
    st->shm_resp_pos = 0;
    st->shm_resp_capture = true;
    st->shm_resp_overflow = false;
}

/* Restores the outer capture state; returns the captured byte count (0 on overflow). */
static size_t rt_qd_capture_pop(RtState *st, const RtQdCaptureSave *sv) {
    size_t n = st->shm_resp_overflow ? 0 : st->shm_resp_pos;
    st->shm_base = sv->base;
    st->shm_resp_off = sv->off;
    st->shm_resp_cap = sv->cap;
    st->shm_resp_pos = sv->pos;
    st->shm_resp_capture = sv->capture;
    st->shm_resp_overflow = sv->overflow;
    return n;
}

/* ---- Fused persistent-pool Llama Q8_0 / Q4_0 greedy decode fast path -------------------------- */

#define RT_QD_FAST_MAX_LAYERS 512

typedef struct {
    const float *norm1_w;
    const float *norm2_w;
    bool is_q4g32;
    RtQdFmt fq, fk, fv, fo, fg, fu, fd;
    const uint8_t *qw_q, *qw_k, *qw_v, *qw_o, *qw_g, *qw_u, *qw_d;
    const void *sc_q, *sc_k, *sc_v, *sc_o, *sc_g, *sc_u, *sc_d;
    float *k_pool, *v_pool;
    int64_t num_blocks;
    float attn_scale;
} RtQdLlamaLayer;

typedef struct {
    int n_layers;
    int64_t d, ff, nh, nk, hd, kw, v, n_pos, width, bs, min_num_blocks;
    float invd, eps;
    const double *cos_tab, *sin_tab;
    bool emb_is_q;
    RtQdFmt emb_fmt;
    const uint8_t *emb_qw;
    const uint16_t *emb_sc;
    const float *emb_fp;
    const float *final_norm_w;
    int lm_mode; /* 0 = ggml_q8_0/q4_0, 1 = fp32, 2 = q8_0 */
    RtQdFmt lm_fmt;
    const uint8_t *lm_qw;
    const uint16_t *lm_sc;
    const float *lm_sc_f32;
    const float *lm_fp;
    RtQdLlamaLayer layers[RT_QD_FAST_MAX_LAYERS];
} RtQdLlamaSpec;

/* Dekker futex-backed monotonic-generation barrier (~50 ns uncontended, zero ABA, zero yield storms). */
typedef struct {
    _Alignas(64) _Atomic int arrived;
    _Alignas(64) _Atomic uint32_t gen;
    _Alignas(64) _Atomic uint32_t waiters;
} RtQdBarrier;

static inline void rt_qd_barrier_wait(RtQdBarrier *b, int nt, uint32_t *local_gen) {
    if (nt <= 1) return;
    uint32_t next = *local_gen + 1u;
    *local_gen = next;
    if (atomic_fetch_add_explicit(&b->arrived, 1, memory_order_acq_rel) == nt - 1) {
        atomic_store_explicit(&b->arrived, 0, memory_order_relaxed);
        atomic_store_explicit(&b->gen, next, memory_order_seq_cst);
        if (__builtin_expect(atomic_load_explicit(&b->waiters, memory_order_seq_cst) != 0u, 0))
            rt_pool_futex_wake(&b->gen, INT_MAX);
    } else {
        for (int spin = 0; spin < 8192; ++spin) {
            if (atomic_load_explicit(&b->gen, memory_order_acquire) == next) return;
            rt_cpu_relax();
        }
        atomic_fetch_add_explicit(&b->waiters, 1u, memory_order_seq_cst);
        uint32_t cur;
        while ((cur = atomic_load_explicit(&b->gen, memory_order_seq_cst)) != next)
            rt_pool_futex_wait(&b->gen, cur);
        atomic_fetch_sub_explicit(&b->waiters, 1u, memory_order_relaxed);
    }
}

/* Helper: checks that ref is REF_REG with index idx. */
static inline bool rt_qd_is_reg(const RtPlanRef *r, int idx) {
    return r->kind == REF_REG && r->idx == idx;
}

/* Helper: checks that ref is REF_INPUT with index idx. */
static inline bool rt_qd_is_in(const RtPlanRef *r, int idx) {
    return r->kind == REF_INPUT && r->idx == idx;
}

/* Helper: resolves a resident REF_HANDLE slot of required host dtype and numel (non-mmap, non-kv). */
static const RtSlot *rt_qd_res_slot(RtState *st, const RtPlanRef *r, RtDtype dt, int64_t numel) {
    if (r->kind != REF_HANDLE) return NULL;
    const RtSlot *s = rt_lookup_handle(st, r->handle);
    if (!s || s->is_cuda || s->is_mmap || s->is_kv_pool || s->dtype != dt || s->numel != numel || !s->host_ptr)
        return NULL;
    return s;
}

/* Matches a 7-op static_plan.aln Llama RMSNorm block at ops[bo..bo+6] reading r:x_reg. */
static bool rt_qd_match_rmsnorm(RtState *st, const RtPlanOp *ops, int bo, int x_reg, int64_t d,
                                float *out_invd, float *out_eps, const float **out_w) {
    if (ops[bo + 0].kind != POP_EW_BINARY || strcmp(ops[bo + 0].sub_op, "mul") != 0 ||
        !rt_qd_is_reg(&ops[bo + 0].refs[0], x_reg) || !rt_qd_is_reg(&ops[bo + 0].refs[1], x_reg))
        return false;
    if (ops[bo + 1].kind != POP_REDUCE_AXIS || strcmp(ops[bo + 1].sub_op, "sum") != 0 ||
        !rt_qd_is_reg(&ops[bo + 1].refs[0], bo + 0) ||
        ops[bo + 1].dims[0] != 1 || ops[bo + 1].dims[1] != d || ops[bo + 1].dims[2] != 1)
        return false;
    const RtSlot *sinvd = rt_qd_res_slot(st, &ops[bo + 2].refs[1], DT_F32, 1);
    const RtSlot *seps = rt_qd_res_slot(st, &ops[bo + 3].refs[1], DT_F32, 1);
    const RtSlot *sw = rt_qd_res_slot(st, &ops[bo + 6].refs[1], DT_F32, d);
    if (!sinvd || !seps || !sw) return false;
    if (ops[bo + 2].kind != POP_EW_BINARY || strcmp(ops[bo + 2].sub_op, "mul") != 0 ||
        !rt_qd_is_reg(&ops[bo + 2].refs[0], bo + 1))
        return false;
    if (ops[bo + 3].kind != POP_EW_BINARY || strcmp(ops[bo + 3].sub_op, "add") != 0 ||
        !rt_qd_is_reg(&ops[bo + 3].refs[0], bo + 2))
        return false;
    if (ops[bo + 4].kind != POP_EW_UNARY || strcmp(ops[bo + 4].sub_op, "rsqrt") != 0 ||
        !rt_qd_is_reg(&ops[bo + 4].refs[0], bo + 3))
        return false;
    if (ops[bo + 5].kind != POP_EW_BINARY || strcmp(ops[bo + 5].sub_op, "mul") != 0 ||
        !rt_qd_is_reg(&ops[bo + 5].refs[0], x_reg) || !rt_qd_is_reg(&ops[bo + 5].refs[1], bo + 4))
        return false;
    if (ops[bo + 6].kind != POP_EW_BINARY || strcmp(ops[bo + 6].sub_op, "mul") != 0 ||
        !rt_qd_is_reg(&ops[bo + 6].refs[0], bo + 5))
        return false;
    *out_invd = *(const float *)sinvd->host_ptr;
    *out_eps = *(const float *)seps->host_ptr;
    *out_w = (const float *)sw->host_ptr;
    return true;
}

/* Matches a 1-row ggml_q8_0, ggml_q4_0, or (on AVX-512) q4_g32 POP_QGEMM at op reading r:in_reg. */
static bool rt_qd_match_qgemm(RtState *st, const RtPlanOp *op, int in_reg, int64_t n, int64_t k,
                              RtQdFmt *out_f, bool *out_q4g32, const uint8_t **out_qw, const void **out_sc) {
    if (op->kind != POP_QGEMM || !rt_qd_is_reg(&op->refs[0], in_reg) ||
        op->dims[0] != 1 || op->dims[1] != n || op->dims[2] != k)
        return false;
    RtQdFmt f = rt_qd_parse_fmt(op->sub_op);
    if (f != RT_QD_NONE) {
        if (k < RT_QD_QK || (k % RT_QD_QK) != 0) return false;
        int64_t np = rt_qd_alloc_panels(n), nb = k / RT_QD_QK, nbp = 0, wbytes = 0, scn = 0;
        if (__builtin_mul_overflow(np, nb, &nbp) ||
            __builtin_mul_overflow(nbp, rt_qd_panel_block_bytes(f), &wbytes) ||
            __builtin_mul_overflow(nbp, (int64_t)RT_QD_NR, &scn))
            return false;
        const RtSlot *qw = rt_qd_res_slot(st, &op->refs[1], DT_U8, wbytes);
        const RtSlot *sc = rt_qd_res_slot(st, &op->refs[2], DT_F16, scn);
        if (!qw || !sc) return false;
        *out_f = f;
        *out_q4g32 = false;
        *out_qw = (const uint8_t *)qw->host_ptr;
        *out_sc = sc->host_ptr;
        return true;
    }
#if defined(__AVX512F__)
    if (strcmp(op->sub_op, "q4_g32") == 0 && k >= 32 && (k % 32) == 0 && rt_qd_tier() == RT_QD_TIER_VNNI512) {
        int64_t wbytes = 0, scn = 0;
        if (__builtin_mul_overflow(n, k / 2, &wbytes) || __builtin_mul_overflow(n, k / 32, &scn))
            return false;
        const RtSlot *qw = rt_qd_res_slot(st, &op->refs[1], DT_U8, wbytes);
        const RtSlot *sc = rt_qd_res_slot(st, &op->refs[2], DT_F32, scn);
        if (!qw || !sc) return false;
        *out_f = RT_QD_NONE;
        *out_q4g32 = true;
        *out_qw = (const uint8_t *)qw->host_ptr;
        *out_sc = sc->host_ptr;
        return true;
    }
#endif
    return false;
}

/* Strictly verifies whether plan is static_plan.aln's quantized Llama decode plan; returns false on any
 * deviation so rt_qd_plan_decode_greedy falls back cleanly to handle_plan_run. */
static bool rt_qd_match_llama_plan(RtState *st, const RtCompiledPlan *plan, int64_t bs, int64_t meta_numel,
                                   const uint64_t *kv_hs, int64_t n_kv, RtQdLlamaSpec *sp) {
    if (!plan || plan->n_outputs != 2 || n_kv < 2 || (n_kv & 1) != 0) return false;
    int nl = (int)(n_kv / 2);
    if (nl < 1 || nl > RT_QD_FAST_MAX_LAYERS || plan->n_inputs != 1 + 2 * nl) return false;
    int expect_ops = 11 + nl * 35 + 14;
    if (plan->n_ops != expect_ops) return false;
    const RtPlanOp *ops = plan->ops;
    int to = 11 + nl * 35;
    if (plan->out_regs[0] != to + 13 || plan->out_regs[1] != to + 7) return false;

    /* Header ops 0..5: metadata slices and seq_len = pos + 1. */
    if (ops[0].kind != POP_COPY_STRIDED || !rt_qd_is_in(&ops[0].refs[0], 0) ||
        ops[0].dims[0] != 1 || ops[0].dims[1] != 0 || ops[0].dims[2] != 1 || ops[0].dims[3] != 0 ||
        ops[0].shape[0] != 1 || ops[0].in_st[0] != 1 || ops[0].out_st[0] != 1)
        return false;
    if (ops[1].kind != POP_COPY_STRIDED || !rt_qd_is_in(&ops[1].refs[0], 0) ||
        ops[1].dims[0] != 1 || ops[1].dims[1] != 1 || ops[1].dims[2] != 1 || ops[1].dims[3] != 0 ||
        ops[1].shape[0] != 1 || ops[1].in_st[0] != 1 || ops[1].out_st[0] != 1)
        return false;
    if (ops[2].kind != POP_FILL || ops[2].dtype != DT_I32 || ops[2].dims[0] != 1 || ops[2].scalar.val.i32 != 1)
        return false;
    if (ops[3].kind != POP_EW_BINARY || strcmp(ops[3].sub_op, "add") != 0 ||
        !rt_qd_is_reg(&ops[3].refs[0], 1) || !rt_qd_is_reg(&ops[3].refs[1], 2))
        return false;
    if (ops[4].kind != POP_COPY_STRIDED || !rt_qd_is_in(&ops[4].refs[0], 0) ||
        ops[4].dims[0] != 1 || ops[4].dims[1] != 2 || ops[4].dims[2] != 2 || ops[4].dims[3] != 0 ||
        ops[4].shape[0] != 2 || ops[4].in_st[0] != 1 || ops[4].out_st[0] != 1)
        return false;
    if (ops[5].kind != POP_COPY_STRIDED || !rt_qd_is_in(&ops[5].refs[0], 0) ||
        ops[5].dims[0] != 1 || ops[5].dims[1] != 4 || ops[5].dims[3] != 0 ||
        ops[5].shape[0] < 1 || ops[5].dims[2] != ops[5].shape[0] || ops[5].in_st[0] != 1 || ops[5].out_st[0] != 1)
        return false;
    int64_t width = ops[5].shape[0];
    if (width > INT32_MAX || meta_numel < 4 + width) return false;

    /* Header ops 6..9: RoPE cos/sin table gathers. */
    if (ops[6].kind != POP_GATHER || !rt_qd_is_reg(&ops[6].refs[1], 1) ||
        ops[8].kind != POP_GATHER || !rt_qd_is_reg(&ops[8].refs[1], 1))
        return false;
    int64_t n_pos = ops[6].dims[0], hd = ops[6].dims[1], np_hd = 0;
    if (n_pos < 1 || n_pos > INT32_MAX || hd < 2 || hd > INT32_MAX || (hd & 1) != 0 ||
        ops[8].dims[0] != n_pos || ops[8].dims[1] != hd || __builtin_mul_overflow(n_pos, hd, &np_hd))
        return false;
    const RtSlot *scos = rt_qd_res_slot(st, &ops[6].refs[0], DT_F64, np_hd);
    const RtSlot *ssin = rt_qd_res_slot(st, &ops[8].refs[0], DT_F64, np_hd);
    if (!scos || !ssin) return false;

    /* Header op 10: embedding gather (QGATHER or GATHER). */
    int64_t v = 0, d = 0, vd = 0;
    if (ops[10].kind == POP_QGATHER && rt_qd_is_reg(&ops[10].refs[2], 0)) {
        RtQdFmt ef = rt_qd_parse_fmt(ops[10].sub_op);
        v = ops[10].dims[0];
        d = ops[10].dims[1];
        if (ef == RT_QD_NONE || v < 1 || v > 16777216 || d < RT_QD_QK || d > INT32_MAX || (d % RT_QD_QK) != 0)
            return false;
        int64_t np = rt_qd_alloc_panels(v), nb = d / RT_QD_QK, nbp = 0, ew_n = 0, es_n = 0;
        if (__builtin_mul_overflow(np, nb, &nbp) ||
            __builtin_mul_overflow(nbp, rt_qd_panel_block_bytes(ef), &ew_n) ||
            __builtin_mul_overflow(nbp, (int64_t)RT_QD_NR, &es_n) ||
            __builtin_mul_overflow(v, d, &vd))
            return false;
        const RtSlot *eqw = rt_qd_res_slot(st, &ops[10].refs[0], DT_U8, ew_n);
        const RtSlot *esc = rt_qd_res_slot(st, &ops[10].refs[1], DT_F16, es_n);
        if (!eqw || !esc) return false;
        sp->emb_is_q = true;
        sp->emb_fmt = ef;
        sp->emb_qw = (const uint8_t *)eqw->host_ptr;
        sp->emb_sc = (const uint16_t *)esc->host_ptr;
        sp->emb_fp = NULL;
    } else if (ops[10].kind == POP_GATHER && rt_qd_is_reg(&ops[10].refs[1], 0)) {
        v = ops[10].dims[0];
        d = ops[10].dims[1];
        if (v < 1 || v > 16777216 || d < RT_QD_QK || d > INT32_MAX || (d % RT_QD_QK) != 0 ||
            __builtin_mul_overflow(v, d, &vd))
            return false;
        const RtSlot *efp = rt_qd_res_slot(st, &ops[10].refs[0], DT_F32, vd);
        if (!efp) return false;
        sp->emb_is_q = false;
        sp->emb_fmt = RT_QD_NONE;
        sp->emb_qw = NULL;
        sp->emb_sc = NULL;
        sp->emb_fp = (const float *)efp->host_ptr;
    } else {
        return false;
    }

    /* Inspect layer 0 geometry to anchor nh, nk, kw, ff, then validate RoPE repeat strides (ops 7 & 9). */
    const RtPlanOp *pa0 = &ops[11 + 19];
    if (pa0->kind != POP_PAGED_ATTN_APPEND) return false;
    int64_t nh = pa0->dims[0], nk = pa0->dims[1], nh_hd = 0, kw = 0, qk_h = 0, qk_d = 0;
    if (nh < 1 || nk < 1 || (nh % nk) != 0 || pa0->dims[2] != width || pa0->dims[3] != bs || pa0->dims[4] != hd ||
        __builtin_mul_overflow(nh, hd, &nh_hd) || d != nh_hd || __builtin_mul_overflow(nk, hd, &kw) ||
        __builtin_add_overflow(nh, nk, &qk_h) || __builtin_mul_overflow(qk_h, hd, &qk_d))
        return false;
    if (ops[7].kind != POP_COPY_STRIDED || !rt_qd_is_reg(&ops[7].refs[0], 6) ||
        ops[7].dims[0] != 2 || ops[7].dims[1] != 0 || ops[7].dims[2] != qk_d || ops[7].dims[3] != 0 ||
        ops[7].shape[0] != qk_h || ops[7].shape[1] != hd ||
        ops[7].in_st[0] != 0 || ops[7].in_st[1] != 1 || ops[7].out_st[0] != hd || ops[7].out_st[1] != 1)
        return false;
    if (ops[9].kind != POP_COPY_STRIDED || !rt_qd_is_reg(&ops[9].refs[0], 8) ||
        ops[9].dims[0] != 2 || ops[9].dims[1] != 0 || ops[9].dims[2] != qk_d || ops[9].dims[3] != 0 ||
        ops[9].shape[0] != qk_h || ops[9].shape[1] != hd ||
        ops[9].in_st[0] != 0 || ops[9].in_st[1] != 1 || ops[9].out_st[0] != hd || ops[9].out_st[1] != 1)
        return false;
    if (ops[11 + 29].kind != POP_QGEMM) return false;
    int64_t ff = ops[11 + 29].dims[1];
    if (ff < RT_QD_QK || ff > INT32_MAX || (ff % RT_QD_QK) != 0) return false;

    /* Verify all KV pools are live, distinct (O(L) hash set), non-CUDA, f32 KV_POOL_ALLOC with matching metadata. */
    uint64_t kv_seen[2048];
    memset(kv_seen, 0, sizeof(kv_seen));
    int64_t min_blks = INT64_MAX;
    for (int i = 0; i < 2 * nl; ++i) {
        const RtSlot *ks = rt_lookup_handle(st, kv_hs[i]);
        if (!ks || ks->is_cuda || ks->is_mmap || !ks->is_kv_pool || ks->dtype != DT_F32 || !ks->host_ptr ||
            ks->kv_meta.n_kv_heads != nk || ks->kv_meta.block_size != bs || ks->kv_meta.head_dim != hd ||
            ks->kv_meta.num_blocks < 1)
            return false;
        if (ks->kv_meta.num_blocks < min_blks) min_blks = ks->kv_meta.num_blocks;
        uint64_t hk = kv_hs[i];
        uint32_t slot = (uint32_t)((hk ^ (hk >> 33)) * 0xff51afd7ed558ccdULL >> 33) & 2047u;
        for (uint32_t step = 0; step < 2048u; ++step) {
            uint32_t p = (slot + step) & 2047u;
            if (kv_seen[p] == 0u) { kv_seen[p] = hk; break; }
            if (kv_seen[p] == hk) return false;
        }
    }

    sp->n_layers = nl;
    sp->d = d;
    sp->ff = ff;
    sp->nh = nh;
    sp->nk = nk;
    sp->hd = hd;
    sp->kw = kw;
    sp->v = v;
    sp->n_pos = n_pos;
    sp->width = width;
    sp->bs = bs;
    sp->min_num_blocks = min_blks;
    sp->cos_tab = (const double *)scos->host_ptr;
    sp->sin_tab = (const double *)ssin->host_ptr;

    /* Verify every layer's 35 ops. */
    float invd0 = 0.0f, eps0 = 0.0f;
    for (int li = 0; li < nl; ++li) {
        int bo = 11 + li * 35;
        int x_reg = li == 0 ? 10 : bo - 1;
        RtQdLlamaLayer *L = &sp->layers[li];
        float iv1 = 0.0f, ep1 = 0.0f, iv2 = 0.0f, ep2 = 0.0f;
        if (!rt_qd_match_rmsnorm(st, ops, bo, x_reg, d, &iv1, &ep1, &L->norm1_w)) return false;
        if (li == 0) { invd0 = iv1; eps0 = ep1; }
        else if (iv1 != invd0 || ep1 != eps0) return false;
        bool q4q = false, q4k = false, q4v = false, q4o = false, q4g = false, q4u = false, q4d = false;
        if (!rt_qd_match_qgemm(st, &ops[bo + 7], bo + 6, d, d, &L->fq, &q4q, &L->qw_q, &L->sc_q) ||
            !rt_qd_match_qgemm(st, &ops[bo + 8], bo + 6, kw, d, &L->fk, &q4k, &L->qw_k, &L->sc_k) ||
            !rt_qd_match_qgemm(st, &ops[bo + 9], bo + 6, kw, d, &L->fv, &q4v, &L->qw_v, &L->sc_v) ||
            L->fk != L->fq || L->fv != L->fq || q4k != q4q || q4v != q4q)
            return false;
        L->is_q4g32 = q4q;
        /* RoPE ops bo+10..bo+18 */
        if (ops[bo + 10].kind != POP_CONCAT2 || !rt_qd_is_reg(&ops[bo + 10].refs[0], bo + 7) ||
            !rt_qd_is_reg(&ops[bo + 10].refs[1], bo + 8) || ops[bo + 10].dims[0] != 1 ||
            ops[bo + 10].dims[1] != d || ops[bo + 10].dims[2] != kw)
            return false;
        if (ops[bo + 11].kind != POP_CAST || ops[bo + 11].dtype != DT_F64 || !rt_qd_is_reg(&ops[bo + 11].refs[0], bo + 10))
            return false;
        if (ops[bo + 12].kind != POP_COPY_STRIDED || !rt_qd_is_reg(&ops[bo + 12].refs[0], bo + 11) ||
            ops[bo + 12].dims[0] != 3 || ops[bo + 12].dims[1] != hd / 2 ||
            ops[bo + 12].dims[2] != qk_d || ops[bo + 12].dims[3] != 0 ||
            ops[bo + 12].shape[0] != qk_h || ops[bo + 12].shape[1] != 2 || ops[bo + 12].shape[2] != hd / 2 ||
            ops[bo + 12].in_st[0] != hd || ops[bo + 12].in_st[1] != -(hd / 2) || ops[bo + 12].in_st[2] != 1 ||
            ops[bo + 12].out_st[0] != hd || ops[bo + 12].out_st[1] != hd / 2 || ops[bo + 12].out_st[2] != 1)
            return false;
        if (ops[bo + 13].kind != POP_EW_BINARY || strcmp(ops[bo + 13].sub_op, "mul") != 0 ||
            !rt_qd_is_reg(&ops[bo + 13].refs[0], bo + 12) || !rt_qd_is_reg(&ops[bo + 13].refs[1], 9))
            return false;
        if (ops[bo + 14].kind != POP_EW_BINARY || strcmp(ops[bo + 14].sub_op, "mul") != 0 ||
            !rt_qd_is_reg(&ops[bo + 14].refs[0], bo + 11) || !rt_qd_is_reg(&ops[bo + 14].refs[1], 7))
            return false;
        if (ops[bo + 15].kind != POP_EW_BINARY || strcmp(ops[bo + 15].sub_op, "add") != 0 ||
            !rt_qd_is_reg(&ops[bo + 15].refs[0], bo + 14) || !rt_qd_is_reg(&ops[bo + 15].refs[1], bo + 13))
            return false;
        if (ops[bo + 16].kind != POP_CAST || ops[bo + 16].dtype != DT_F32 || !rt_qd_is_reg(&ops[bo + 16].refs[0], bo + 15))
            return false;
        if (ops[bo + 17].kind != POP_COPY_STRIDED || !rt_qd_is_reg(&ops[bo + 17].refs[0], bo + 16) ||
            ops[bo + 17].dims[0] != 1 || ops[bo + 17].dims[1] != 0 || ops[bo + 17].dims[2] != d ||
            ops[bo + 17].dims[3] != 0 || ops[bo + 17].shape[0] != d ||
            ops[bo + 17].in_st[0] != 1 || ops[bo + 17].out_st[0] != 1)
            return false;
        if (ops[bo + 18].kind != POP_COPY_STRIDED || !rt_qd_is_reg(&ops[bo + 18].refs[0], bo + 16) ||
            ops[bo + 18].dims[0] != 1 || ops[bo + 18].dims[1] != d || ops[bo + 18].dims[2] != kw ||
            ops[bo + 18].dims[3] != 0 || ops[bo + 18].shape[0] != kw ||
            ops[bo + 18].in_st[0] != 1 || ops[bo + 18].out_st[0] != 1)
            return false;
        /* Paged attention op bo+19 */
        const RtPlanOp *pa = &ops[bo + 19];
        if (pa->kind != POP_PAGED_ATTN_APPEND ||
            !rt_qd_is_reg(&pa->refs[0], bo + 17) || !rt_qd_is_reg(&pa->refs[1], bo + 18) ||
            !rt_qd_is_reg(&pa->refs[2], bo + 9) ||
            !rt_qd_is_in(&pa->refs[3], 1 + 2 * li) || !rt_qd_is_in(&pa->refs[4], 2 + 2 * li) ||
            !rt_qd_is_reg(&pa->refs[5], 5) || !rt_qd_is_reg(&pa->refs[6], 3) || !rt_qd_is_reg(&pa->refs[7], 4) ||
            pa->dims[0] != nh || pa->dims[1] != nk || pa->dims[2] != width || pa->dims[3] != bs || pa->dims[4] != hd ||
            !isfinite((float)pa->fparams[0]) || !((float)pa->fparams[0] > 0.0f))
            return false;
        const RtSlot *kp = rt_lookup_handle(st, kv_hs[2 * li]);
        const RtSlot *vp = rt_lookup_handle(st, kv_hs[2 * li + 1]);
        if (!kp || !vp || kp->kv_meta.num_blocks != vp->kv_meta.num_blocks) return false;
        L->k_pool = (float *)kp->host_ptr;
        L->v_pool = (float *)vp->host_ptr;
        L->num_blocks = kp->kv_meta.num_blocks;
        L->attn_scale = (float)pa->fparams[0];
        /* O_proj + residual */
        if (!rt_qd_match_qgemm(st, &ops[bo + 20], bo + 19, d, d, &L->fo, &q4o, &L->qw_o, &L->sc_o) ||
            q4o != L->is_q4g32)
            return false;
        if (ops[bo + 21].kind != POP_EW_BINARY || strcmp(ops[bo + 21].sub_op, "add") != 0 ||
            !rt_qd_is_reg(&ops[bo + 21].refs[0], x_reg) || !rt_qd_is_reg(&ops[bo + 21].refs[1], bo + 20))
            return false;
        /* Post-attn RMSNorm + SwiGLU MLP + residual */
        if (!rt_qd_match_rmsnorm(st, ops, bo + 22, bo + 21, d, &iv2, &ep2, &L->norm2_w) ||
            iv2 != invd0 || ep2 != eps0)
            return false;
        if (!rt_qd_match_qgemm(st, &ops[bo + 29], bo + 28, ff, d, &L->fg, &q4g, &L->qw_g, &L->sc_g) ||
            q4g != L->is_q4g32)
            return false;
        if (ops[bo + 30].kind != POP_EW_UNARY || strcmp(ops[bo + 30].sub_op, "silu") != 0 ||
            !rt_qd_is_reg(&ops[bo + 30].refs[0], bo + 29))
            return false;
        if (!rt_qd_match_qgemm(st, &ops[bo + 31], bo + 28, ff, d, &L->fu, &q4u, &L->qw_u, &L->sc_u) ||
            L->fu != L->fg || q4u != L->is_q4g32)
            return false;
        if (ops[bo + 32].kind != POP_EW_BINARY || strcmp(ops[bo + 32].sub_op, "mul") != 0 ||
            !rt_qd_is_reg(&ops[bo + 32].refs[0], bo + 30) || !rt_qd_is_reg(&ops[bo + 32].refs[1], bo + 31))
            return false;
        if (!rt_qd_match_qgemm(st, &ops[bo + 33], bo + 32, d, ff, &L->fd, &q4d, &L->qw_d, &L->sc_d) ||
            q4d != L->is_q4g32)
            return false;
        if (ops[bo + 34].kind != POP_EW_BINARY || strcmp(ops[bo + 34].sub_op, "add") != 0 ||
            !rt_qd_is_reg(&ops[bo + 34].refs[0], bo + 21) || !rt_qd_is_reg(&ops[bo + 34].refs[1], bo + 33))
            return false;
    }

    /* Verify tail ops to..to+13 (final RMSNorm, quantized or fp32 lm_head, greedy probe). */
    float ivf = 0.0f, epf = 0.0f;
    if (!rt_qd_match_rmsnorm(st, ops, to, to - 1, d, &ivf, &epf, &sp->final_norm_w) ||
        ivf != invd0 || epf != eps0)
        return false;
    bool lm_q4g32 = false;
    const void *lm_sc_v = NULL;
    if (rt_qd_match_qgemm(st, &ops[to + 7], to + 6, v, d, &sp->lm_fmt, &lm_q4g32, &sp->lm_qw, &lm_sc_v) && !lm_q4g32) {
        sp->lm_mode = 0;
        sp->lm_sc = (const uint16_t *)lm_sc_v;
        sp->lm_sc_f32 = NULL;
        sp->lm_fp = NULL;
    } else if (ops[to + 7].kind == POP_GEMM && rt_qd_is_reg(&ops[to + 7].refs[0], to + 6) &&
               ops[to + 7].dims[0] == 1 && ops[to + 7].dims[1] == v && ops[to + 7].dims[2] == d &&
               ops[to + 7].dims[3] == 0 && ops[to + 7].dims[4] == 1) {
        const RtSlot *slm = rt_qd_res_slot(st, &ops[to + 7].refs[1], DT_F32, vd);
        if (!slm) return false;
        sp->lm_mode = 1;
        sp->lm_fmt = RT_QD_NONE;
        sp->lm_qw = NULL;
        sp->lm_sc = NULL;
        sp->lm_sc_f32 = NULL;
        sp->lm_fp = (const float *)slm->host_ptr;
#if defined(__AVX512F__)
    } else if (ops[to + 7].kind == POP_QGEMM && strcmp(ops[to + 7].sub_op, "q8_0") == 0 &&
               rt_qd_tier() == RT_QD_TIER_VNNI512 &&
               rt_qd_is_reg(&ops[to + 7].refs[0], to + 6) &&
               ops[to + 7].dims[0] == 1 && ops[to + 7].dims[1] == v && ops[to + 7].dims[2] == d) {
        const RtSlot *qw = rt_qd_res_slot(st, &ops[to + 7].refs[1], DT_U8, vd);
        const RtSlot *sc = rt_qd_res_slot(st, &ops[to + 7].refs[2], DT_F32, v);
        if (!qw || !sc) return false;
        sp->lm_mode = 2;
        sp->lm_fmt = RT_QD_NONE;
        sp->lm_qw = (const uint8_t *)qw->host_ptr;
        sp->lm_sc = NULL;
        sp->lm_sc_f32 = (const float *)sc->host_ptr;
        sp->lm_fp = NULL;
#endif
    } else {
        return false;
    }
    if (ops[to + 8].kind != POP_REDUCE_AXIS || strcmp(ops[to + 8].sub_op, "max") != 0 ||
        !rt_qd_is_reg(&ops[to + 8].refs[0], to + 7) ||
        ops[to + 8].dims[0] != 1 || ops[to + 8].dims[1] != v || ops[to + 8].dims[2] != 1)
        return false;
    if (ops[to + 9].kind != POP_EW_BINARY || strcmp(ops[to + 9].sub_op, "eq") != 0 ||
        !rt_qd_is_reg(&ops[to + 9].refs[0], to + 7) || !rt_qd_is_reg(&ops[to + 9].refs[1], to + 8))
        return false;
    const RtSlot *sneg = rt_qd_res_slot(st, &ops[to + 10].refs[1], DT_F32, v);
    const RtSlot *sfloor = rt_qd_res_slot(st, &ops[to + 10].refs[2], DT_F32, 1);
    if (ops[to + 10].kind != POP_EW_TERNARY ||
        !rt_qd_is_reg(&ops[to + 10].refs[0], to + 9) || !sneg || !sfloor)
        return false;
    if (*(const float *)sfloor->host_ptr != -1073741824.0f) return false;
    const float *neg_p = (const float *)sneg->host_ptr;
    for (int64_t i = 0; i < v; ++i)
        if (neg_p[i] != -(float)i) return false;
    if (ops[to + 11].kind != POP_REDUCE_AXIS || strcmp(ops[to + 11].sub_op, "max") != 0 ||
        !rt_qd_is_reg(&ops[to + 11].refs[0], to + 10) ||
        ops[to + 11].dims[0] != 1 || ops[to + 11].dims[1] != v || ops[to + 11].dims[2] != 1)
        return false;
    if (ops[to + 12].kind != POP_REDUCE_AXIS || strcmp(ops[to + 12].sub_op, "sum") != 0 ||
        !rt_qd_is_reg(&ops[to + 12].refs[0], to + 7) ||
        ops[to + 12].dims[0] != 1 || ops[to + 12].dims[1] != v || ops[to + 12].dims[2] != 1)
        return false;
    if (ops[to + 13].kind != POP_CONCAT2 || !rt_qd_is_reg(&ops[to + 13].refs[0], to + 11) ||
        !rt_qd_is_reg(&ops[to + 13].refs[1], to + 12) ||
        ops[to + 13].dims[0] != 1 || ops[to + 13].dims[1] != 1 || ops[to + 13].dims[2] != 1)
        return false;
    sp->invd = invd0;
    sp->eps = eps0;
    return true;
}

/* Single-row RMSNorm (bit-exact with static_plan.aln's norm-op + rt_op_reduce_axis) fused directly
 * with Q8_0 activation quantization into (qa, da, corr). Returns false on non-finite or fp16 overflow. */
static bool rt_qd_rmsnorm_quant(const float *x, const float *w, int64_t d, float invd, float eps,
                                int32_t bias, int8_t *qa, float *da, int32_t *corr, RtQdTier tier) {
    int64_t i = 0;
    float sum = 0.0f;
#if defined(__AVX512F__)
    if (d >= 16) {
        __m512 vacc = _mm512_setzero_ps();
        for (; i + 16 <= d; i += 16) {
            __m512 vx = _mm512_loadu_ps(x + i);
            vacc = _mm512_add_ps(vacc, _mm512_mul_ps(vx, vx));
        }
        sum = _mm512_reduce_add_ps(vacc);
    }
#endif
    for (; i < d; ++i) sum = sum + x[i] * x[i];
    float scale = 1.0f / sqrtf(sum * invd + eps);
    int64_t nb = d / RT_QD_QK;
    float tmp[RT_QD_QK];
#if defined(__AVX512F__)
    __m512 vsc = _mm512_set1_ps(scale);
#endif
    for (int64_t b = 0; b < nb; ++b) {
        const float *xb = x + b * RT_QD_QK;
        const float *wb = w + b * RT_QD_QK;
#if defined(__AVX512F__)
        __m512 y0 = _mm512_mul_ps(_mm512_mul_ps(_mm512_loadu_ps(xb), vsc), _mm512_loadu_ps(wb));
        __m512 y1 = _mm512_mul_ps(_mm512_mul_ps(_mm512_loadu_ps(xb + 16), vsc), _mm512_loadu_ps(wb + 16));
        _mm512_storeu_ps(tmp, y0);
        _mm512_storeu_ps(tmp + 16, y1);
#else
        for (int j = 0; j < RT_QD_QK; ++j) tmp[j] = (xb[j] * scale) * wb[j];
#endif
        if (!rt_qd_quant_block(tmp, bias, qa + b * RT_QD_QK, &da[b], &corr[b], tier))
            return false;
    }
    return true;
}

/* Computes 32 output rows (pair p) of one quantized matrix, dispatching to the active ISA tier. */
static inline void rt_qd_fast_pair_ex(RtQdTier tier, RtQdFmt f, const int8_t *qa, const float *da,
                                      const int32_t *corr, const uint8_t *qw, const uint16_t *sc,
                                      int64_t nb, int64_t p, float *out32, bool pf_next) {
#if RT_QD_HAVE_VNNI512
    if (tier == RT_QD_TIER_VNNI512) {
        const int64_t pb = rt_qd_panel_block_bytes(f);
        const uint8_t *w0 = qw + p * nb * 2 * pb;
        const uint16_t *s0 = sc + p * nb * 2 * RT_QD_NR;
        rt_qd_gemv2_vnni_ex(f, qa, da, corr, w0, s0, nb, out32, pf_next);
        return;
    }
#endif
    (void)pf_next;
    rt_qd_tile(tier, f, qa, nb * RT_QD_QK, da, corr, qw, sc, nb, 2 * p, 1, out32);
}

static inline void rt_qd_fast_pair(RtQdTier tier, RtQdFmt f, const int8_t *qa, const float *da,
                                   const int32_t *corr, const uint8_t *qw, const uint16_t *sc,
                                   int64_t nb, int64_t p, float *out32) {
    rt_qd_fast_pair_ex(tier, f, qa, da, corr, qw, sc, nb, p, out32, false);
}

/* Computes 64 output rows (pairs p and p+1), streaming prefetch seamlessly from pair p into p+1. */
static inline void rt_qd_fast_pair2(RtQdTier tier, RtQdFmt f, const int8_t *qa, const float *da,
                                    const int32_t *corr, const uint8_t *qw, const uint16_t *sc,
                                    int64_t nb, int64_t p, float *out64) {
    rt_qd_fast_pair_ex(tier, f, qa, da, corr, qw, sc, nb, p, out64, true);
    rt_qd_fast_pair_ex(tier, f, qa, da, corr, qw, sc, nb, p + 1, out64 + 32, false);
}

/* Rotates one head [hd] in exact f64 (bit-identical to static_plan.aln's rope-op) in place. */
static inline void rt_qd_rope_head_f64(float *h, const double *cos_row, const double *sin_row, int64_t hd) {
    int64_t half = hd / 2;
    for (int64_t i = 0; i < half; ++i) {
        double x0 = (double)h[i], x1 = (double)h[half + i];
        double y0 = x0 * cos_row[i] + x1 * sin_row[i];
        double y1 = x1 * cos_row[half + i] + x0 * sin_row[half + i];
        h[i] = (float)y0;
        h[half + i] = (float)y1;
    }
}

typedef struct {
    const RtQdLlamaSpec *sp;
    RtQdTier tier;
    int32_t *meta;
    int64_t meta_width;
    int64_t n_steps;
    const int64_t *stops;
    int64_t n_stop;
    int64_t *out_toks;
    int64_t out_count;
    int out_status;
    bool fallback_to_plan;
    /* Step-local state updated by tid 0 before barriers (double-buffered step_stop eliminates cross-step race) */
    int64_t cur_tok, cur_pos, cur_page, cur_off;
    _Alignas(64) _Atomic bool step_stop[2];
    _Alignas(64) _Atomic bool step_bad;
    /* Shared workspace buffers (64-byte aligned, allocated once for all n_steps) */
    float *x, *h, *r, *q, *k, *v, *att, *mlp, *logits;
    int8_t *qa_d, *qa_ff;
    float *da_d, *da_ff;
    int32_t *corr_d, *corr_ff;
    float *kv_undo;
    float *attn_scratch;
    double *attn_scratch_f64;
    /* Dynamic tail-stealing counters and barrier */
    RtQdBarrier bar;
    _Alignas(64) _Atomic int64_t dyn_qkv;
    _Alignas(64) _Atomic int64_t dyn_o;
    _Alignas(64) _Atomic int64_t dyn_mlp;
    _Alignas(64) _Atomic int64_t dyn_down;
    _Alignas(64) _Atomic int64_t dyn_lm;
    _Alignas(64) _Atomic bool mlp_bad;
} RtQdFastCtx;

/* Runs a q4_g32 M=1 slice [c0, c1) via rt_qgemm_q4_g32_m1_avx512 (bit-exact with POP_QGEMM q4_g32). */
static inline void rt_qd_fast_q4g32_slice(const float *a, const uint8_t *qw, const void *sc,
                                          float *out, int64_t n, int64_t k, int64_t c0, int64_t c1) {
#if defined(__AVX512F__)
    RtQgemmTask qt;
    memset(&qt, 0, sizeof(qt));
    qt.a = a; qt.qw = qw; qt.sw = (const float *)sc; qt.out = out;
    qt.mode = RT_QUANT_Q4_G32; qt.impl = RT_QGEMM_IMPL_AVX512;
    qt.m = 1; qt.n = n; qt.k = k; qt.a_k_stride = k; qt.group_size = 32;
    rt_qgemm_q4_g32_m1_avx512(&qt, c0, c1);
#else
    (void)a; (void)qw; (void)sc; (void)out; (void)n; (void)k; (void)c0; (void)c1;
#endif
}

/* Executes a range [u0, u1) of fused Q+K+V panel pairs into q, k, v. */
static void rt_qd_fast_qkv_range(RtQdFastCtx *c, const RtQdLlamaLayer *L, int64_t nb_d,
                                 int64_t pq, int64_t pk, int64_t u0, int64_t u1) {
    const RtQdLlamaSpec *sp = c->sp;
    if (L->is_q4g32) {
        for (int64_t u = u0; u < u1; ++u) {
            if (u < pq) {
                int64_t c0 = u * 32, c1 = c0 + 32 < sp->d ? c0 + 32 : sp->d;
                rt_qd_fast_q4g32_slice(c->h, L->qw_q, L->sc_q, c->q, sp->d, sp->d, c0, c1);
            } else if (u < pq + pk) {
                int64_t c0 = (u - pq) * 32, c1 = c0 + 32 < sp->kw ? c0 + 32 : sp->kw;
                rt_qd_fast_q4g32_slice(c->h, L->qw_k, L->sc_k, c->k, sp->kw, sp->d, c0, c1);
            } else {
                int64_t c0 = (u - pq - pk) * 32, c1 = c0 + 32 < sp->kw ? c0 + 32 : sp->kw;
                rt_qd_fast_q4g32_slice(c->h, L->qw_v, L->sc_v, c->v, sp->kw, sp->d, c0, c1);
            }
        }
        return;
    }
    const uint16_t *scq = (const uint16_t *)L->sc_q;
    const uint16_t *sck = (const uint16_t *)L->sc_k;
    const uint16_t *scv = (const uint16_t *)L->sc_v;
    float tmp[64];
    int64_t u = u0;
    while (u < u1) {
        if (u < pq) {
            int64_t end = u1 < pq ? u1 : pq;
            for (; u + 2 <= end; u += 2)
                rt_qd_fast_pair2(c->tier, L->fq, c->qa_d, c->da_d, c->corr_d, L->qw_q, scq, nb_d, u, c->q + u * 32);
            if (u < end) {
                rt_qd_fast_pair(c->tier, L->fq, c->qa_d, c->da_d, c->corr_d, L->qw_q, scq, nb_d, u, c->q + u * 32);
                ++u;
            }
        } else if (u < pq + pk) {
            int64_t end = u1 < pq + pk ? u1 : pq + pk;
            for (; u + 2 <= end; u += 2) {
                int64_t p = u - pq, c0 = p * 32, nc = sp->kw - c0;
                if (nc >= 64) {
                    rt_qd_fast_pair2(c->tier, L->fk, c->qa_d, c->da_d, c->corr_d, L->qw_k, sck, nb_d, p, c->k + c0);
                } else {
                    rt_qd_fast_pair2(c->tier, L->fk, c->qa_d, c->da_d, c->corr_d, L->qw_k, sck, nb_d, p, tmp);
                    memcpy(c->k + c0, tmp, (size_t)nc * sizeof(float));
                }
            }
            if (u < end) {
                int64_t p = u - pq, c0 = p * 32, nc = sp->kw - c0 < 32 ? sp->kw - c0 : 32;
                if (nc == 32) {
                    rt_qd_fast_pair(c->tier, L->fk, c->qa_d, c->da_d, c->corr_d, L->qw_k, sck, nb_d, p, c->k + c0);
                } else {
                    rt_qd_fast_pair(c->tier, L->fk, c->qa_d, c->da_d, c->corr_d, L->qw_k, sck, nb_d, p, tmp);
                    memcpy(c->k + c0, tmp, (size_t)nc * sizeof(float));
                }
                ++u;
            }
        } else {
            int64_t end = u1;
            for (; u + 2 <= end; u += 2) {
                int64_t p = u - pq - pk, c0 = p * 32, nc = sp->kw - c0;
                if (nc >= 64) {
                    rt_qd_fast_pair2(c->tier, L->fv, c->qa_d, c->da_d, c->corr_d, L->qw_v, scv, nb_d, p, c->v + c0);
                } else {
                    rt_qd_fast_pair2(c->tier, L->fv, c->qa_d, c->da_d, c->corr_d, L->qw_v, scv, nb_d, p, tmp);
                    memcpy(c->v + c0, tmp, (size_t)nc * sizeof(float));
                }
            }
            if (u < end) {
                int64_t p = u - pq - pk, c0 = p * 32, nc = sp->kw - c0 < 32 ? sp->kw - c0 : 32;
                if (nc == 32) {
                    rt_qd_fast_pair(c->tier, L->fv, c->qa_d, c->da_d, c->corr_d, L->qw_v, scv, nb_d, p, c->v + c0);
                } else {
                    rt_qd_fast_pair(c->tier, L->fv, c->qa_d, c->da_d, c->corr_d, L->qw_v, scv, nb_d, p, tmp);
                    memcpy(c->v + c0, tmp, (size_t)nc * sizeof(float));
                }
                ++u;
            }
        }
    }
}

/* Executes [u0, u1) pairs of O_proj or Down_proj fused with residual add: dst = res + proj(in). */
static void rt_qd_fast_proj_add_range(RtQdTier tier, bool is_q4g32, RtQdFmt f, const float *in_f32,
                                      const int8_t *qa, const float *da, const int32_t *corr,
                                      const uint8_t *qw, const void *sc_v,
                                      int64_t nb, int64_t n, const float *res, float *dst,
                                      int64_t u0, int64_t u1) {
    if (is_q4g32) {
        int64_t c0 = u0 * 32, c1 = u1 * 32 < n ? u1 * 32 : n;
        rt_qd_fast_q4g32_slice(in_f32, qw, sc_v, dst, n, nb * RT_QD_QK, c0, c1);
        int64_t j = c0;
#if defined(__AVX512F__)
        for (; j + 16 <= c1; j += 16)
            _mm512_storeu_ps(dst + j, _mm512_add_ps(_mm512_loadu_ps(res + j), _mm512_loadu_ps(dst + j)));
#endif
        for (; j < c1; ++j) dst[j] = res[j] + dst[j];
        return;
    }
    const uint16_t *sc = (const uint16_t *)sc_v;
    float tmp[64];
    int64_t u = u0;
    for (; u + 2 <= u1; u += 2) {
        int64_t c0 = u * 32, nc = n - c0 < 64 ? n - c0 : 64;
        rt_qd_fast_pair2(tier, f, qa, da, corr, qw, sc, nb, u, tmp);
        int64_t j = 0;
#if defined(__AVX512F__)
        for (; j + 16 <= nc; j += 16)
            _mm512_storeu_ps(dst + c0 + j, _mm512_add_ps(_mm512_loadu_ps(res + c0 + j), _mm512_loadu_ps(tmp + j)));
#endif
        for (; j < nc; ++j) dst[c0 + j] = res[c0 + j] + tmp[j];
    }
    if (u < u1) {
        int64_t c0 = u * 32, nc = n - c0 < 32 ? n - c0 : 32;
        rt_qd_fast_pair(tier, f, qa, da, corr, qw, sc, nb, u, tmp);
        int64_t j = 0;
#if defined(__AVX512F__)
        for (; j + 16 <= nc; j += 16)
            _mm512_storeu_ps(dst + c0 + j, _mm512_add_ps(_mm512_loadu_ps(res + c0 + j), _mm512_loadu_ps(tmp + j)));
#endif
        for (; j < nc; ++j) dst[c0 + j] = res[c0 + j] + tmp[j];
    }
}

/* Executes [u0, u1) pairs of fused Gate + Up + SwiGLU (+ inline Q8_0 block quantize for ggml). */
static void rt_qd_fast_swiglu_range(RtQdFastCtx *c, const RtQdLlamaLayer *L, int64_t nb_d,
                                    int32_t down_bias, int64_t u0, int64_t u1) {
    const RtQdLlamaSpec *sp = c->sp;
    if (L->is_q4g32) {
        float gbuf[32], ubuf[32];
        for (int64_t u = u0; u < u1; ++u) {
            int64_t c0 = u * 32, c1 = c0 + 32 < sp->ff ? c0 + 32 : sp->ff, nc = c1 - c0;
            rt_qd_fast_q4g32_slice(c->h, L->qw_g + c0 * (sp->d / 2), (const float *)L->sc_g + c0 * (sp->d / 32),
                                   gbuf, nc, sp->d, 0, nc);
            rt_qd_fast_q4g32_slice(c->h, L->qw_u + c0 * (sp->d / 2), (const float *)L->sc_u + c0 * (sp->d / 32),
                                   ubuf, nc, sp->d, 0, nc);
            int64_t j = 0;
#if defined(__AVX512F__)
            for (; j + 16 <= nc; j += 16)
                _mm512_storeu_ps(c->mlp + c0 + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + j)), _mm512_loadu_ps(ubuf + j)));
#endif
            for (; j < nc; ++j) c->mlp[c0 + j] = rt_silu_f32(gbuf[j]) * ubuf[j];
        }
        return;
    }
    const uint16_t *scg = (const uint16_t *)L->sc_g, *scu = (const uint16_t *)L->sc_u;
    float gbuf[64], ubuf[64], mbuf[64];
    int64_t u = u0;
    for (; u + 2 <= u1; u += 2) {
        rt_qd_fast_pair2(c->tier, L->fg, c->qa_d, c->da_d, c->corr_d, L->qw_g, scg, nb_d, u, gbuf);
        rt_qd_fast_pair2(c->tier, L->fu, c->qa_d, c->da_d, c->corr_d, L->qw_u, scu, nb_d, u, ubuf);
#if defined(__AVX512F__)
        for (int j = 0; j < 64; j += 16) {
            __m512 vg = rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + j));
            _mm512_storeu_ps(mbuf + j, _mm512_mul_ps(vg, _mm512_loadu_ps(ubuf + j)));
        }
#else
        for (int j = 0; j < 64; ++j) mbuf[j] = rt_silu_f32(gbuf[j]) * ubuf[j];
#endif
        if (!rt_qd_quant_block(mbuf, down_bias, c->qa_ff + u * 32, &c->da_ff[u], &c->corr_ff[u], c->tier) ||
            !rt_qd_quant_block(mbuf + 32, down_bias, c->qa_ff + (u + 1) * 32, &c->da_ff[u + 1], &c->corr_ff[u + 1], c->tier))
            atomic_store_explicit(&c->mlp_bad, true, memory_order_relaxed);
    }
    if (u < u1) {
        rt_qd_fast_pair(c->tier, L->fg, c->qa_d, c->da_d, c->corr_d, L->qw_g, scg, nb_d, u, gbuf);
        rt_qd_fast_pair(c->tier, L->fu, c->qa_d, c->da_d, c->corr_d, L->qw_u, scu, nb_d, u, ubuf);
#if defined(__AVX512F__)
        for (int j = 0; j < 32; j += 16) {
            __m512 vg = rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + j));
            _mm512_storeu_ps(mbuf + j, _mm512_mul_ps(vg, _mm512_loadu_ps(ubuf + j)));
        }
#else
        for (int j = 0; j < 32; ++j) mbuf[j] = rt_silu_f32(gbuf[j]) * ubuf[j];
#endif
        if (!rt_qd_quant_block(mbuf, down_bias, c->qa_ff + u * 32, &c->da_ff[u], &c->corr_ff[u], c->tier))
            atomic_store_explicit(&c->mlp_bad, true, memory_order_relaxed);
    }
}

/* Executes [u0, u1) pairs of lm_head (ggml, fp32, or q8_0) and writes exact logits into c->logits[c0..c0+nc). */
static void rt_qd_fast_lm_range(RtQdFastCtx *c, int64_t nb_d, int64_t u0, int64_t u1) {
    const RtQdLlamaSpec *sp = c->sp;
    float tmp[64];
    if (sp->lm_mode != 0) {
        for (int64_t u = u0; u < u1; ++u) {
            int64_t c0 = u * 32, nc = sp->v - c0 < 32 ? sp->v - c0 : 32;
            if (sp->lm_mode == 1) {
                rt_gemv_f32_nrange(c->h, sp->lm_fp + c0 * sp->d, tmp, nc, sp->d, true, 0, nc);
            } else {
#if defined(__AVX512F__)
                rt_qgemm_q8_m1_avx512(c->h, (const int8_t *)(sp->lm_qw + c0 * sp->d), sp->lm_sc_f32 + c0,
                                      tmp, sp->d, 0, nc, RT_QGEMM_IMPL_AVX512);
#endif
            }
            memcpy(c->logits + c0, tmp, (size_t)nc * sizeof(float));
        }
        return;
    }
    int64_t u = u0;
    for (; u + 2 <= u1; u += 2) {
        int64_t c0 = u * 32, nc = sp->v - c0 < 64 ? sp->v - c0 : 64;
        rt_qd_fast_pair2(c->tier, sp->lm_fmt, c->qa_d, c->da_d, c->corr_d, sp->lm_qw, sp->lm_sc, nb_d, u, tmp);
        memcpy(c->logits + c0, tmp, (size_t)nc * sizeof(float));
    }
    if (u < u1) {
        int64_t c0 = u * 32, nc = sp->v - c0 < 32 ? sp->v - c0 : 32;
        rt_qd_fast_pair(c->tier, sp->lm_fmt, c->qa_d, c->da_d, c->corr_d, sp->lm_qw, sp->lm_sc, nb_d, u, tmp);
        memcpy(c->logits + c0, tmp, (size_t)nc * sizeof(float));
    }
}

/* Saves or restores one (page, off) KV slot across all n_layers (exact undo on non-finite fallback). */
static void rt_qd_fast_kv_undo(RtQdFastCtx *c, bool restore) {
    const RtQdLlamaSpec *sp = c->sp;
    size_t head_bytes = (size_t)sp->hd * sizeof(float);
    size_t stride = (size_t)sp->bs * (size_t)sp->hd;
    size_t slot_off = (size_t)c->cur_page * (size_t)sp->nk * stride + (size_t)c->cur_off * (size_t)sp->hd;
    float *u = c->kv_undo;
    for (int li = 0; li < sp->n_layers; ++li) {
        const RtQdLlamaLayer *L = &sp->layers[li];
        for (int64_t h = 0; h < sp->nk; ++h) {
            float *kp = L->k_pool + slot_off + (size_t)h * stride;
            float *vp = L->v_pool + slot_off + (size_t)h * stride;
            if (!restore) {
                memcpy(u, kp, head_bytes);
                u += sp->hd;
                memcpy(u, vp, head_bytes);
                u += sp->hd;
            } else {
                memcpy(kp, u, head_bytes);
                u += sp->hd;
                memcpy(vp, u, head_bytes);
                u += sp->hd;
            }
        }
    }
}

/* Persistent worker running all n_steps of the fused Llama greedy decode loop inside one rt_pool_run. */
static void rt_qd_llama_fast_worker(void *arg, int tid, int nt) {
    RtQdFastCtx *c = (RtQdFastCtx *)arg;
    const RtQdLlamaSpec *sp = c->sp;
    const int64_t d = sp->d, ff = sp->ff, nh = sp->nh, nk = sp->nk, hd = sp->hd, bs = sp->bs;
    const int64_t nb_d = d / RT_QD_QK, nb_ff = ff / RT_QD_QK;
    const int64_t pq = rt_qd_alloc_panels(d) / 2, pk = rt_qd_alloc_panels(sp->kw) / 2;
    const int64_t qkv_tot = pq + 2 * pk, ff_pairs = rt_qd_alloc_panels(ff) / 2;
    const int64_t lm_pairs = rt_qd_alloc_panels(sp->v) / 2;
    const int64_t gqa_ratio = nh / nk;
    uint32_t sense = 0u;
    float stack_acc[256];
    float *att_acc = c->attn_scratch ? (c->attn_scratch + (size_t)tid * (size_t)hd) : stack_acc;
    double *att_f64 = c->attn_scratch_f64 ? (c->attn_scratch_f64 + (size_t)tid * (size_t)hd) : NULL;

    int64_t min_blocks = sp->min_num_blocks;
    if (min_blocks <= 0) {
        min_blocks = sp->layers[0].num_blocks;
        for (int li = 1; li < sp->n_layers; ++li)
            if (sp->layers[li].num_blocks < min_blocks) min_blocks = sp->layers[li].num_blocks;
    }
    int64_t validated_blocks = 0;
    for (int64_t step = 0; step < c->n_steps; ++step) {
        const int sidx = (int)(step & 1);
        /* Step prelude on tid 0: validate metadata (O(1) amortized block-table high-water mark), save KV undo, gather embedding, norm+quant layer 0. */
        if (tid == 0) {
            atomic_store_explicit(&c->step_stop[sidx], false, memory_order_release);
            atomic_store_explicit(&c->step_bad, false, memory_order_release);
            int64_t tok = (int64_t)c->meta[0], pos = (int64_t)c->meta[1];
            int64_t page = (int64_t)c->meta[2], off = (int64_t)c->meta[3];
            const int32_t *bt = c->meta + 4;
            bool ok = tok >= 0 && tok < sp->v && pos >= 0 && pos < sp->n_pos &&
                      pos / bs < sp->width && pos / bs < c->meta_width &&
                      bt[pos / bs] == (int32_t)page && (pos % bs) == off;
            if (ok) {
                int64_t need_blocks = pos / bs + 1;
                if (need_blocks > validated_blocks) {
                    for (int64_t bi = validated_blocks; bi < need_blocks; ++bi) {
                        if (bt[bi] < 0 || bt[bi] >= min_blocks) { ok = false; break; }
                    }
                    if (ok) validated_blocks = need_blocks;
                }
            }
            if (!ok) {
                c->fallback_to_plan = true;
                atomic_store_explicit(&c->step_stop[sidx], true, memory_order_release);
            } else {
                c->cur_tok = tok;
                c->cur_pos = pos;
                c->cur_page = page;
                c->cur_off = off;
                rt_qd_fast_kv_undo(c, false);
                if (sp->emb_is_q)
                    rt_qd_dequant_row(sp->emb_fmt, sp->emb_qw, sp->emb_sc, nb_d, tok, c->x);
                else
                    memcpy(c->x, sp->emb_fp + tok * d, (size_t)d * sizeof(float));
                if (sp->layers[0].is_q4g32) {
                    rt_lv_rmsnorm_row(c->x, sp->layers[0].norm1_w, c->h, d, sp->invd, sp->eps);
                } else if (!rt_qd_rmsnorm_quant(c->x, sp->layers[0].norm1_w, d, sp->invd, sp->eps,
                                                rt_qd_weight_bias(sp->layers[0].fq),
                                                c->qa_d, c->da_d, c->corr_d, c->tier)) {
                    /* Hand non-finite / fp16-overflow quantize to handle_plan_run for exact NON_FINITE parity. */
                    c->fallback_to_plan = true;
                    atomic_store_explicit(&c->step_stop[sidx], true, memory_order_release);
                }
                atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
            }
        }
        rt_qd_barrier_wait(&c->bar, nt, &sense);
        if (atomic_load_explicit(&c->step_stop[sidx], memory_order_acquire)) break;

        const double *cos_row = sp->cos_tab + c->cur_pos * hd;
        const double *sin_row = sp->sin_tab + c->cur_pos * hd;
        const int32_t *bt = c->meta + 4;
        const int64_t k_limit = c->cur_pos + 1;
        const size_t kv_stride = (size_t)bs * (size_t)hd;
        const size_t kv_slot_off = (size_t)c->cur_page * (size_t)nk * kv_stride + (size_t)c->cur_off * (size_t)hd;

        for (int li = 0; li < sp->n_layers; ++li) {
            const RtQdLlamaLayer *L = &sp->layers[li];

            /* 1. Fused Q + K + V projection (100% dynamic chunk=1 work-stealing: zero straggler barrier wait). */
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_qkv, 1, memory_order_relaxed);
                if (u0 >= qkv_tot) break;
                rt_qd_fast_qkv_range(c, L, nb_d, pq, pk, u0, u0 + 1);
            }
            if (tid == 0) {
                atomic_store_explicit(&c->dyn_o, 0, memory_order_relaxed);
                atomic_store_explicit(&c->mlp_bad, false, memory_order_relaxed);
            }
            rt_qd_barrier_wait(&c->bar, nt, &sense);

            /* 2. Fused parallel RoPE (K & Q) + KV append + GQA Paged Attention + inline att quantize! */
            const bool inline_att_q = !L->is_q4g32 && (((gqa_ratio * hd) % RT_QD_QK) == 0);
            const int32_t o_bias = L->is_q4g32 ? 0 : rt_qd_weight_bias(L->fo);
            for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
                float *kh = c->k + kv_h * hd;
                rt_qd_rope_head_f64(kh, cos_row, sin_row, hd);
                memcpy(L->k_pool + kv_slot_off + (size_t)kv_h * kv_stride, kh, (size_t)hd * sizeof(float));
                memcpy(L->v_pool + kv_slot_off + (size_t)kv_h * kv_stride, c->v + kv_h * hd, (size_t)hd * sizeof(float));
                int64_t qh0 = kv_h * gqa_ratio;
                for (int64_t g = 0; g < gqa_ratio; ++g)
                    rt_qd_rope_head_f64(c->q + (qh0 + g) * hd, cos_row, sin_row, hd);
                int64_t g = 0;
#if defined(__AVX512F__)
                if (hd == 32) {
                    for (; g + 2 <= gqa_ratio; g += 2)
                        rt_paged_attn_gqa2_d32_avx512(c->q + (qh0 + g) * 32, L->k_pool, L->v_pool, bt,
                                                      nk, kv_h, bs, k_limit, L->attn_scale, c->att + (qh0 + g) * 32);
                } else if (hd == 64) {
                    for (; g + 4 <= gqa_ratio; g += 4)
                        rt_paged_attn_gqa4_d64_avx512(c->q + (qh0 + g) * 64, L->k_pool, L->v_pool, bt,
                                                      nk, kv_h, bs, k_limit, L->attn_scale, c->att + (qh0 + g) * 64);
                } else if (hd == 128) {
                    for (; g + 4 <= gqa_ratio; g += 4)
                        rt_paged_attn_gqa4_d128_avx512(c->q + (qh0 + g) * 128, L->k_pool, L->v_pool, bt,
                                                       nk, kv_h, bs, k_limit, L->attn_scale, c->att + (qh0 + g) * 128);
                }
#endif
                for (; g < gqa_ratio; ++g)
                    rt_paged_attn_head(c->q + (qh0 + g) * hd, L->k_pool, L->v_pool, bt, nk, kv_h, bs, hd,
                                       k_limit, L->attn_scale, att_acc, att_f64, c->att + (qh0 + g) * hd);
                if (inline_att_q) {
                    int64_t b0 = (qh0 * hd) / RT_QD_QK, bn = (gqa_ratio * hd) / RT_QD_QK;
                    for (int64_t bi = 0; bi < bn; ++bi) {
                        int64_t b = b0 + bi;
                        if (!rt_qd_quant_block(c->att + b * RT_QD_QK, o_bias,
                                               c->qa_d + b * RT_QD_QK, &c->da_d[b], &c->corr_d[b], c->tier))
                            atomic_store_explicit(&c->mlp_bad, true, memory_order_relaxed);
                    }
                }
            }
            rt_qd_barrier_wait(&c->bar, nt, &sense);

            /* 3. Finish att quant (if not inline and not q4_g32) -> Fused O_proj + residual add. */
            if (inline_att_q) {
                if (atomic_load_explicit(&c->mlp_bad, memory_order_relaxed)) {
                    if (tid == 0) atomic_store_explicit(&c->step_bad, true, memory_order_release);
                    rt_qd_barrier_wait(&c->bar, nt, &sense);
                    break;
                }
            } else if (!L->is_q4g32) {
                if (tid == 0) {
                    if (!rt_qd_quant_row(c->att, nb_d, o_bias, c->qa_d, c->da_d, c->corr_d, c->tier))
                        atomic_store_explicit(&c->step_bad, true, memory_order_release);
                }
                rt_qd_barrier_wait(&c->bar, nt, &sense);
                if (atomic_load_explicit(&c->step_bad, memory_order_acquire)) break;
            }

            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_o, 1, memory_order_relaxed);
                if (u0 >= pq) break;
                rt_qd_fast_proj_add_range(c->tier, L->is_q4g32, L->fo, c->att, c->qa_d, c->da_d, c->corr_d,
                                          L->qw_o, L->sc_o, nb_d, d, c->x, c->r, u0, u0 + 1);
            }
            if (tid == 0) {
                atomic_store_explicit(&c->dyn_mlp, 0, memory_order_relaxed);
                atomic_store_explicit(&c->mlp_bad, false, memory_order_relaxed);
            }
            rt_qd_barrier_wait(&c->bar, nt, &sense);

            /* 4. Post-attn RMSNorm(+Quant) (tid 0) -> Fused Gate + Up + SwiGLU (+ inline Q8_0 Quant). */
            if (tid == 0) {
                if (L->is_q4g32) {
                    rt_lv_rmsnorm_row(c->r, L->norm2_w, c->h, d, sp->invd, sp->eps);
                } else if (!rt_qd_rmsnorm_quant(c->r, L->norm2_w, d, sp->invd, sp->eps,
                                                rt_qd_weight_bias(L->fg), c->qa_d, c->da_d, c->corr_d, c->tier)) {
                    atomic_store_explicit(&c->step_bad, true, memory_order_release);
                }
            }
            rt_qd_barrier_wait(&c->bar, nt, &sense);
            if (atomic_load_explicit(&c->step_bad, memory_order_acquire)) break;

            int32_t down_bias = L->is_q4g32 ? 0 : rt_qd_weight_bias(L->fd);
            int64_t mlp_ch = ff_pairs >= (int64_t)nt * 8 ? 2 : 1;
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_mlp, mlp_ch, memory_order_relaxed);
                if (u0 >= ff_pairs) break;
                rt_qd_fast_swiglu_range(c, L, nb_d, down_bias, u0, u0 + mlp_ch < ff_pairs ? u0 + mlp_ch : ff_pairs);
            }
            if (tid == 0) atomic_store_explicit(&c->dyn_down, 0, memory_order_relaxed);
            rt_qd_barrier_wait(&c->bar, nt, &sense);
            if (atomic_load_explicit(&c->mlp_bad, memory_order_relaxed)) {
                if (tid == 0) atomic_store_explicit(&c->step_bad, true, memory_order_release);
                rt_qd_barrier_wait(&c->bar, nt, &sense);
                break;
            }

            /* 5. Fused Down_proj + residual add (x = r + Down(mlp)). */
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_down, 1, memory_order_relaxed);
                if (u0 >= pq) break;
                rt_qd_fast_proj_add_range(c->tier, L->is_q4g32, L->fd, c->mlp, c->qa_ff, c->da_ff, c->corr_ff,
                                          L->qw_d, L->sc_d, nb_ff, d, c->r, c->x, u0, u0 + 1);
            }
            if (tid == 0) {
                if (li + 1 < sp->n_layers) atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
                else atomic_store_explicit(&c->dyn_lm, 0, memory_order_relaxed);
            }
            rt_qd_barrier_wait(&c->bar, nt, &sense);

            /* 6. Next layer pre-attn RMSNorm(+Quant) (or final RMSNorm(+Quant) after last layer). */
            if (tid == 0) {
                if (li + 1 < sp->n_layers) {
                    const RtQdLlamaLayer *NL = &sp->layers[li + 1];
                    if (NL->is_q4g32) {
                        rt_lv_rmsnorm_row(c->x, NL->norm1_w, c->h, d, sp->invd, sp->eps);
                    } else if (!rt_qd_rmsnorm_quant(c->x, NL->norm1_w, d, sp->invd, sp->eps,
                                                    rt_qd_weight_bias(NL->fq),
                                                    c->qa_d, c->da_d, c->corr_d, c->tier)) {
                        atomic_store_explicit(&c->step_bad, true, memory_order_release);
                    }
                } else if (sp->lm_mode != 0) {
                    rt_lv_rmsnorm_row(c->x, sp->final_norm_w, c->h, d, sp->invd, sp->eps);
                } else if (!rt_qd_rmsnorm_quant(c->x, sp->final_norm_w, d, sp->invd, sp->eps,
                                                rt_qd_weight_bias(sp->lm_fmt),
                                                c->qa_d, c->da_d, c->corr_d, c->tier)) {
                    atomic_store_explicit(&c->step_bad, true, memory_order_release);
                }
            }
            rt_qd_barrier_wait(&c->bar, nt, &sense);
            if (atomic_load_explicit(&c->step_bad, memory_order_acquire)) break;
        }

        if (atomic_load_explicit(&c->step_bad, memory_order_acquire)) {
            if (tid == 0) {
                rt_qd_fast_kv_undo(c, true);
                c->fallback_to_plan = true;
            }
            rt_qd_barrier_wait(&c->bar, nt, &sense);
            break;
        }

        /* 7. Final lm_head into c->logits[0..v) (100% dynamic chunk=4 work-stealing). */
        int64_t lm_chunk = lm_pairs >= (int64_t)nt * 32 ? 4 : 1;
        for (;;) {
            int64_t u0 = atomic_fetch_add_explicit(&c->dyn_lm, lm_chunk, memory_order_relaxed);
            if (u0 >= lm_pairs) break;
            rt_qd_fast_lm_range(c, nb_d, u0, u0 + lm_chunk < lm_pairs ? u0 + lm_chunk : lm_pairs);
        }
        rt_qd_barrier_wait(&c->bar, nt, &sense);

        /* 8. Deterministic rt_op_reduce_axis-identical FP32 probe reduction on tid 0, advance metadata. */
        if (tid == 0) {
            float bv = -FLT_MAX, lsum = 0.0f;
            int64_t bi = -1;
            bool bad = false;
            rt_qd_exact_f32_probe(c->logits, sp->v, &bv, &bi, &lsum, &bad);
            if (bad || bi < 0 || !isfinite(lsum) || !isfinite(bv)) {
                /* Match generic PLAN_DECODE_GREEDY status=2: the step's KV writes stay committed. */
                c->out_status = 2;
                atomic_store_explicit(&c->step_stop[sidx], true, memory_order_release);
            } else {
                c->out_toks[c->out_count++] = bi;
                bool hit_stop = false;
                for (int64_t si = 0; si < c->n_stop; ++si)
                    if (c->stops[si] == bi) hit_stop = true;
                if (hit_stop) {
                    c->out_status = 1;
                    atomic_store_explicit(&c->step_stop[sidx], true, memory_order_release);
                } else if (step + 1 == c->n_steps) {
                    c->out_status = 0;
                    atomic_store_explicit(&c->step_stop[sidx], true, memory_order_release);
                } else {
                    int64_t npos = c->cur_pos + 1;
                    /* Match generic PLAN_DECODE_GREEDY: only meta_width overflow ends status=3;
                     * npos >= sp->n_pos or npos / bs >= sp->width advances meta so next step falls back for OOB parity. */
                    if (npos < 1 || npos > INT32_MAX || npos / bs >= c->meta_width) {
                        c->out_status = 3;
                        atomic_store_explicit(&c->step_stop[sidx], true, memory_order_release);
                    } else {
                        c->meta[0] = (int32_t)bi;
                        c->meta[1] = (int32_t)npos;
                        c->meta[2] = c->meta[4 + npos / bs];
                        c->meta[3] = (int32_t)(npos % bs);
                    }
                }
            }
        }
        rt_qd_barrier_wait(&c->bar, nt, &sense);
        if (atomic_load_explicit(&c->step_stop[sidx], memory_order_acquire)) break;
    }
}

/* Attempts the fused Llama QDecode fast path; returns true if it completed and sent the reply.
 * On mid-run fallback, transfers any already-emitted prefix tokens to (*pref_toks_out, *pref_count_out). */
static bool rt_qd_try_llama_fast(RtState *st, int fd, uint64_t req_id, const RtCompiledPlan *plan,
                                 int64_t n_steps, int64_t bs, uint64_t meta_h, const uint64_t *kv_hs,
                                 int64_t n_kv, const int64_t *stops, int64_t n_stop,
                                 int64_t **pref_toks_out, int64_t *pref_count_out) {
    *pref_toks_out = NULL;
    *pref_count_out = 0;
    const char *qd_dis = getenv("ALIEN_ML_QD_DISABLE_FAST");
    if (qd_dis && qd_dis[0] == '1') return false;
    RtSlot *meta = rt_lookup_handle(st, meta_h);
    if (!meta || meta->dtype != DT_I32 || meta->numel < 5 || meta->is_cuda ||
        meta->is_mmap || meta->is_kv_pool || !meta->host_ptr)
        return false;
    RtQdLlamaSpec *sp = (RtQdLlamaSpec *)malloc(sizeof(*sp));
    if (!sp) return false;
    if (!rt_qd_match_llama_plan(st, plan, bs, meta->numel, kv_hs, n_kv, sp)) {
        free(sp);
        return false;
    }
    rt_pool_init(&st->pool);
    double proj_work = (double)sp->d * (double)sp->ff;
    int nt = proj_work < 524288.0 ? 1 : (st->pool.nthreads > 1 ? st->pool.nthreads : 1);
    if (nt > RT_POOL_MAX_THREADS) nt = RT_POOL_MAX_THREADS;
    int64_t nb_d = sp->d / RT_QD_QK, nb_ff = sp->ff / RT_QD_QK;
    size_t t1 = 0, t2 = 0, sz_x = 0, sz_k = 0, sz_ff = 0, sz_lg = 0, sz_qa_d = 0, sz_da_d = 0;
    size_t sz_qa_ff = 0, sz_da_ff = 0, sz_undo = 0, sz_ascr = 0, sz_af64 = 0, total = 0, plen = 0;
    bool sz_ok = rt_lv_mul_sz((size_t)sp->d, 4u, &t1) && rt_lv_align64_sz(t1, &sz_x) &&
                 rt_lv_mul_sz((size_t)sp->kw, 4u, &t1) && rt_lv_align64_sz(t1, &sz_k) &&
                 rt_lv_mul_sz((size_t)sp->ff, 4u, &t1) && rt_lv_align64_sz(t1, &sz_ff) &&
                 rt_lv_mul_sz((size_t)sp->v, 4u, &t1) && rt_lv_align64_sz(t1, &sz_lg) &&
                 rt_lv_align64_sz((size_t)sp->d, &sz_qa_d) &&
                 rt_lv_mul_sz((size_t)nb_d, 4u, &t1) && rt_lv_align64_sz(t1, &sz_da_d) &&
                 rt_lv_align64_sz((size_t)sp->ff, &sz_qa_ff) &&
                 rt_lv_mul_sz((size_t)nb_ff, 4u, &t1) && rt_lv_align64_sz(t1, &sz_da_ff) &&
                 rt_lv_mul_sz((size_t)sp->n_layers, 2u, &t1) && rt_lv_mul_sz(t1, (size_t)sp->kw, &t2) &&
                 rt_lv_mul_sz(t2, 4u, &t1) && rt_lv_align64_sz(t1, &sz_undo) &&
                 (sp->hd <= 256 || (rt_lv_mul_sz((size_t)nt, (size_t)sp->hd, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_ascr))) &&
                 (sp->hd <= 128 || (rt_lv_mul_sz((size_t)nt, (size_t)sp->hd, &t1) && rt_lv_mul_sz(t1, 8u, &t2) && rt_lv_align64_sz(t2, &sz_af64))) &&
                 rt_lv_mul_sz(5u, sz_x, &total) && rt_lv_mul_sz(2u, sz_k, &t1) && rt_lv_add_sz(total, t1, &total) &&
                 rt_lv_add_sz(total, sz_ff, &total) && rt_lv_add_sz(total, sz_lg, &total) && rt_lv_add_sz(total, sz_qa_d, &total) &&
                 rt_lv_mul_sz(2u, sz_da_d, &t1) && rt_lv_add_sz(total, t1, &total) &&
                 rt_lv_add_sz(total, sz_qa_ff, &total) && rt_lv_mul_sz(2u, sz_da_ff, &t1) && rt_lv_add_sz(total, t1, &total) &&
                 rt_lv_add_sz(total, sz_undo, &total) && rt_lv_add_sz(total, sz_ascr, &total) && rt_lv_add_sz(total, sz_af64, &total) &&
                 total > 0 && total <= RT_MAX_SLOT_BYTES &&
                 rt_lv_mul_sz((size_t)n_steps, 24u, &t1) && rt_lv_add_sz(t1, 64u, &plen);
    if (!sz_ok) {
        free(sp);
        return false;
    }
    /* Preallocate reply buffer and token array before mutating KV or metadata. */
    void *ws_raw = NULL;
    int64_t *out_toks = (int64_t *)malloc((size_t)n_steps * sizeof(int64_t));
    char *payload = (char *)malloc(plen);
    if (!out_toks || !payload || posix_memalign(&ws_raw, 64, total) != 0 || !ws_raw) {
        free(payload);
        free(out_toks);
        free(ws_raw);
        free(sp);
        return false;
    }
    uint8_t *p = (uint8_t *)ws_raw;
    RtQdFastCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.sp = sp;
    ctx.tier = rt_qd_tier();
    ctx.meta = (int32_t *)meta->host_ptr;
    ctx.meta_width = meta->numel - 4;
    ctx.n_steps = n_steps;
    ctx.stops = stops;
    ctx.n_stop = n_stop;
    ctx.out_toks = out_toks;
    ctx.x = (float *)(void *)p; p += sz_x;
    ctx.h = (float *)(void *)p; p += sz_x;
    ctx.r = (float *)(void *)p; p += sz_x;
    ctx.q = (float *)(void *)p; p += sz_x;
    ctx.att = (float *)(void *)p; p += sz_x;
    ctx.k = (float *)(void *)p; p += sz_k;
    ctx.v = (float *)(void *)p; p += sz_k;
    ctx.mlp = (float *)(void *)p; p += sz_ff;
    ctx.logits = (float *)(void *)p; p += sz_lg;
    ctx.qa_d = (int8_t *)p; p += sz_qa_d;
    ctx.da_d = (float *)(void *)p; p += sz_da_d;
    ctx.corr_d = (int32_t *)(void *)p; p += sz_da_d;
    ctx.qa_ff = (int8_t *)p; p += sz_qa_ff;
    ctx.da_ff = (float *)(void *)p; p += sz_da_ff;
    ctx.corr_ff = (int32_t *)(void *)p; p += sz_da_ff;
    ctx.kv_undo = (float *)(void *)p; p += sz_undo;
    if (sz_ascr) { ctx.attn_scratch = (float *)(void *)p; p += sz_ascr; }
    if (sz_af64) { ctx.attn_scratch_f64 = (double *)(void *)p; p += sz_af64; }
    atomic_init(&ctx.bar.arrived, 0);
    atomic_init(&ctx.bar.gen, 0u);
    atomic_init(&ctx.bar.waiters, 0u);
    atomic_init(&ctx.step_stop[0], false);
    atomic_init(&ctx.step_stop[1], false);
    atomic_init(&ctx.step_bad, false);

    rt_pool_run(&st->pool, nt, rt_qd_llama_fast_worker, &ctx);

    if (ctx.fallback_to_plan) {
        /* Metadata sits on the failing step with its KV untouched; hand any completed prefix tokens
         * back to generic PLAN_DECODE_GREEDY so progress is preserved and remaining steps stay bounded. */
        if (ctx.out_count > 0) {
            *pref_toks_out = out_toks;
            *pref_count_out = ctx.out_count;
        } else {
            free(out_toks);
        }
        free(payload);
        free(ws_raw);
        free(sp);
        return false;
    }

    st->qd_fast_hits++;

    size_t olen = (size_t)snprintf(payload, plen, "%d %" PRId64, ctx.out_status, ctx.out_count);
    for (int64_t i = 0; i < ctx.out_count; ++i) {
        int w = snprintf(payload + olen, plen - olen, " %" PRId64, out_toks[i]);
        if (w > 0 && olen + (size_t)w < plen) olen += (size_t)w;
    }
    send_ok(fd, req_id, payload);
    free(payload);
    free(out_toks);
    free(ws_raw);
    free(sp);
    return true;
}

/* Runs the greedy loop described above and sends its single reply. */
RT_NOINLINE static void rt_qd_plan_decode_greedy(RtState *st, int fd, uint64_t req_id, char **toks, int ntoks) {
    int64_t n_steps = 0, bs = 0, n_kv = 0, n_stop = 0;
    uint64_t meta_h = 0;
    if (ntoks < 9 || !rt_parse_i64(toks[4], &n_steps) || !rt_parse_i64(toks[5], &bs) || !rt_parse_u64(toks[6], &meta_h) ||
        !rt_parse_i64(toks[7], &n_kv) || n_steps < 1 || n_steps > 1000000 || bs < 1 || bs > INT32_MAX || n_kv < 0 ||
        n_kv > RT_PLAN_MAX_IO - 1 || ntoks < 9 + (int)n_kv || !rt_parse_i64(toks[8 + n_kv], &n_stop) || n_stop < 0 ||
        n_stop > 64 || ntoks != 9 + (int)n_kv + (int)n_stop) {
        send_err(fd, req_id, 0, "ERR_PARSE", "PLAN_DECODE_GREEDY <plan> <n> <block_size> <meta> <n_kv> <kv...> <n_stop> <ids...>");
        return;
    }
    if (g_wire_st != st || st->is_cuda) {
        send_err(fd, req_id, 0, "ERR_UNSUPPORTED", "PLAN_DECODE_GREEDY needs the CPU dispatcher");
        return;
    }
    int64_t plan_id = 0;
    const RtCompiledPlan *plan = rt_parse_i64(toks[3], &plan_id) ? rt_plan_lookup(st, plan_id) : NULL;
    if (!plan || plan->n_outputs != 2) {
        send_err(fd, req_id, 0, "ERR_INVALID_ARG", "PLAN_DECODE_GREEDY needs a live plan returning [probe, logits]");
        return;
    }
    int64_t stops[64];
    for (int64_t i = 0; i < n_stop; ++i)
        if (!rt_parse_i64(toks[9 + n_kv + i], &stops[i])) {
            send_err(fd, req_id, 0, "ERR_PARSE", "bad PLAN_DECODE_GREEDY stop id");
            return;
        }
    uint64_t kv_hs[RT_PLAN_MAX_IO];
    bool kv_parsed = true;
    for (int64_t i = 0; i < n_kv; ++i)
        if (!rt_parse_u64(toks[8 + i], &kv_hs[i])) kv_parsed = false;
    int64_t *pref_toks = NULL;
    int64_t pref_count = 0;
    if (kv_parsed && rt_qd_try_llama_fast(st, fd, req_id, plan, n_steps, bs, meta_h, kv_hs, n_kv, stops, n_stop,
                                          &pref_toks, &pref_count))
        return;

    /* Generic fallback: PLAN_RUN tokens V1 id PLAN_RUN plan ni meta kv... 0 */
    RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
    if (!ds) {
        free(pref_toks);
        send_err(fd, req_id, 0, "ERR_OOM", "PLAN_DECODE_GREEDY dispatch scratch allocation failed");
        return;
    }
    char **ptoks = ds->qd_ptoks;
    char ni_buf[24];
    snprintf(ni_buf, sizeof(ni_buf), "%" PRId64, n_kv + 1);
    ptoks[0] = toks[0];
    ptoks[1] = toks[1];
    ptoks[2] = (char *)"PLAN_RUN";
    ptoks[3] = toks[3];
    ptoks[4] = ni_buf;
    ptoks[5] = toks[6];
    for (int64_t i = 0; i < n_kv; ++i) ptoks[6 + i] = toks[8 + i];
    ptoks[6 + n_kv] = (char *)"0";
    int pn = 7 + (int)n_kv;
    char *out = (char *)malloc((size_t)n_steps * 24u + 32u);
    if (!out) {
        free(pref_toks);
        send_err(fd, req_id, 0, "OOM", "PLAN_DECODE_GREEDY reply buffer");
        return;
    }
    size_t olen = 0;
    int64_t count = 0;
    for (int64_t i = 0; i < pref_count && i < n_steps; ++i) {
        int w = snprintf(out + olen, 24, " %" PRId64, pref_toks[i]);
        if (w > 0 && w < 24) olen += (size_t)w;
        count++;
    }
    free(pref_toks);
    int status = 0;
    char resp[1024];
    for (int64_t step = count; step < n_steps; ++step) {
        RtSlot *meta = rt_lookup_handle(st, meta_h);
        if (!meta || meta->dtype != DT_I32 || meta->numel < 5 || meta->is_cuda || !meta->host_ptr) {
            free(out);
            send_err(fd, req_id, 0, "ERR_STALE_HANDLE", "PLAN_DECODE_GREEDY metadata must be live i32 [>= 5]");
            return;
        }
        if (meta->is_mmap || meta->is_kv_pool) {
            free(out);
            send_err(fd, req_id, 0, "ERR_INVALID_ARG", "PLAN_DECODE_GREEDY metadata cannot be mmap or kv_pool");
            return;
        }
        RtQdCaptureSave sv;
        rt_qd_capture_push(st, &sv, resp, sizeof(resp) - 1);
        handle_plan_run(st, fd, req_id, ptoks, pn);
        size_t rn = rt_qd_capture_pop(st, &sv);
        resp[rn] = '\0';
        size_t keep = rn;
        while (keep > 0 && (resp[keep - 1] == '\n' || resp[keep - 1] == '\r')) resp[--keep] = '\0';
        uint64_t hp = 0, hl = 0;
        char **rt = ds->qd_rt;
        int nt = keep > 0 && strncmp(resp, "OK ", 3) == 0 ? split_ws(resp, rt, RT_PLAN_MAX_IO + 3) : 0;
        if (nt != 4 || !rt_parse_u64(rt[2], &hp) || !rt_parse_u64(rt[3], &hl)) {
            for (int i = 2; i < nt; ++i) { /* never leave a published output behind */
                uint64_t h = 0;
                if (rt_parse_u64(rt[i], &h) && rt_lookup_handle(st, h)) rt_free_slot_idx(st, rt_handle_slot(h));
            }
            free(out);
            if (keep > 0 && strncmp(resp, "ERR", 3) == 0) {
                resp[keep] = '\n';
                (void)send_all(fd, resp, keep + 1); /* the failing step's own error line */
            } else {
                send_err(fd, req_id, 0, "ERR_INTERNAL", "PLAN_DECODE_GREEDY: plan must return [probe, logits]");
            }
            return;
        }
        RtSlot *ps = rt_lookup_handle(st, hp);
        float v0 = NAN, v1 = NAN;
        if (ps && ps->dtype == DT_F32 && ps->numel == 2 && ps->host_ptr) {
            v0 = ((const float *)ps->host_ptr)[0];
            v1 = ((const float *)ps->host_ptr)[1];
        }
        if (rt_lookup_handle(st, hp)) rt_free_slot_idx(st, rt_handle_slot(hp));
        if (rt_lookup_handle(st, hl)) rt_free_slot_idx(st, rt_handle_slot(hl));
        if (!isfinite(v0) || !isfinite(v1) || v0 > 0.0f || v0 < -16777216.0f) {
            status = 2;
            break;
        }
        int64_t tok = (int64_t)(-v0);
        int w = snprintf(out + olen, 13, " %" PRId64, tok);
        if (w > 0 && w < 13) olen += (size_t)w;
        count++;
        bool stop = false;
        for (int64_t i = 0; i < n_stop; ++i) stop = stop || stops[i] == tok;
        if (stop) {
            status = 1;
            break;
        }
        if (step + 1 == n_steps) break; /* all steps ran, even if the last one filled the context */
        int32_t *m = (int32_t *)meta->host_ptr;
        int64_t pos = (int64_t)m[1] + 1, width = meta->numel - 4;
        if (pos < 1 || pos > INT32_MAX || pos / bs >= width) {
            status = 3;
            break;
        }
        m[0] = (int32_t)tok;
        m[1] = (int32_t)pos;
        m[2] = m[4 + pos / bs];
        m[3] = (int32_t)(pos % bs);
    }
    out[olen] = '\0';
    size_t plen = olen + 48u;
    char *payload = (char *)malloc(plen);
    if (!payload) {
        free(out);
        send_err(fd, req_id, 0, "OOM", "PLAN_DECODE_GREEDY reply buffer");
        return;
    }
    snprintf(payload, plen, "%d %" PRId64 "%s", status, count, out);
    send_ok(fd, req_id, payload);
    free(payload);
    free(out);
}

#if defined(__clang__)
#pragma float_control(pop)
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

#endif /* ALIEN_ML_RT_QDECODE_LOOP_H */
