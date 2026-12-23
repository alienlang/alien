#ifndef ALIEN_ML_RT_QDECODE_LOOP_H
#define ALIEN_ML_RT_QDECODE_LOOP_H
/* In-daemon greedy decode over static plans (ml.static_plan): structural validation (35-op quant &
 * 32-op BF16 wpack), workspace layout, step metadata/stop-set, neg-cache, RPC I/O, and KV undo copy
 * live in Typed Alien-S (ext/ml/kernels/rt_qdecode_loop_leaves.aln). */

#if defined(__clang__)
#pragma float_control(push)
#pragma clang fp contract(off)
#pragma clang fp exceptions(strict)
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif

/* Pinned flat layouts matching struct-layout definitions in ext/ml/kernels/rt_qdecode_loop_leaves.aln. */
typedef struct {
    int64_t n_outputs, n_inputs, n_ops, out_reg0, out_reg1, bs, meta_numel, n_kv;
    int64_t lops, op_stride, flags, nl, d, ff, nh, nk, hd, kw, v, n_pos, width, vd, np_hd;
    int64_t emb_is_q, emb_fmt, ew_n, es_n, scos_h, ssin_h, emb_w_h, emb_s_h;
} RtQdlPlanHdr;

typedef struct {
    int64_t li, mode, fq, fo, fg, fd, attn_scale_u32, sc_dt;
    int64_t n1_invd_h, n1_eps_h, n1_w_h, n2_invd_h, n2_eps_h, n2_w_h;
    int64_t q_w_h, q_s_h, k_w_h, k_s_h, v_w_h, v_s_h, o_w_h, o_s_h;
    int64_t g_w_h, g_s_h, u_w_h, u_s_h, d_w_h, d_s_h;
    int64_t q_wn, q_sn, kv_wn, kv_sn, o_wn, o_sn, gu_wn, gu_sn, dn_wn, dn_sn;
} RtQdlLayerOut;

typedef struct {
    int64_t fn_invd_h, fn_eps_h, fn_w_h, lm_mode, lm_fmt, lm_w_h, lm_s_h;
    int64_t lm_wn, lm_sn, lm_w_dt, lm_s_dt, sneg_h, sfloor_h;
} RtQdlTailOut;

typedef struct {
    int64_t n_layers, d, ff, kw, hd, v, n_steps, pool_nt, max_slot_bytes, nt, total, plen;
    int64_t off_x, off_h, off_r, off_q, off_att, off_k, off_v, off_mlp, off_logits;
    int64_t off_qa_d, off_da_d, off_corr_d, off_qa_ff, off_da_ff, off_corr_ff, off_kv_undo;
    int64_t off_attn_scr, off_attn_f64, has_attn_scr, has_attn_f64;
} RtQdlWsPlan;

typedef struct {
    int64_t v, n_pos, width, meta_width, bs, min_blocks, validated_blocks;
    int64_t cur_tok, cur_pos, cur_page, cur_off, step, n_steps, n_stop, bi, use_meta_pos;
} RtQdlStepCtx;

typedef struct {
    int64_t kind, keep_len, hp, hl;
} RtQdlRespOut;

_Static_assert(POP_FILL == 1 && POP_EW_UNARY == 3 && POP_EW_BINARY == 4 && POP_EW_TERNARY == 5 &&
               POP_CAST == 6 && POP_COPY_STRIDED == 7 && POP_CONCAT2 == 8 && POP_GEMM == 9 &&
               POP_REDUCE_AXIS == 12 && POP_GATHER == 13 && POP_QGEMM == 31 && POP_GEMM_EPI == 32 &&
               POP_PAGED_ATTN_APPEND == 39 && POP_QGATHER == 42,
               "RtPlanOpKind enum values must match rt_qdecode_loop_leaves.aln");
_Static_assert(REF_REG == 1 && REF_INPUT == 2 && REF_HANDLE == 3 &&
               DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_F16 == 7 && DT_U8 == 9,
               "RtRefKind/RtDtype enum values must match rt_qdecode_loop_leaves.aln");
_Static_assert(sizeof(RtPlanRef) == 16 && offsetof(RtPlanRef, kind) == 0 &&
               offsetof(RtPlanRef, idx) == 4 && offsetof(RtPlanRef, handle) == 8,
               "RtPlanRef layout must match rt_qdecode_loop_leaves.aln");
_Static_assert(offsetof(RtPlanOp, kind) == 0 && offsetof(RtPlanOp, dtype) == 4 &&
               offsetof(RtPlanOp, sub_op) == 8 && offsetof(RtPlanOp, refs) == 32 &&
               offsetof(RtPlanOp, scalar) + offsetof(AlienArg, val) == 184 &&
               offsetof(RtPlanOp, dims) == 192 && offsetof(RtPlanOp, shape) == 256 &&
               offsetof(RtPlanOp, in_st) == 320 && offsetof(RtPlanOp, out_st) == 384 &&
               offsetof(RtPlanOp, fparams) == 448,
               "RtPlanOp field offsets must match rt_qdecode_loop_leaves.aln");
_Static_assert(sizeof(RtQdlPlanHdr) == 248 && offsetof(RtQdlPlanHdr, nl) == 88 && offsetof(RtQdlPlanHdr, emb_s_h) == 240,
               "RtQdlPlanHdr layout mismatch");
_Static_assert(sizeof(RtQdlLayerOut) == 304 && offsetof(RtQdlLayerOut, n1_invd_h) == 64 &&
               offsetof(RtQdlLayerOut, n2_invd_h) == 88 && offsetof(RtQdlLayerOut, dn_sn) == 296,
               "RtQdlLayerOut layout mismatch");
_Static_assert(sizeof(RtQdlTailOut) == 104 && offsetof(RtQdlTailOut, lm_mode) == 24 && offsetof(RtQdlTailOut, sfloor_h) == 96,
               "RtQdlTailOut layout mismatch");
_Static_assert(sizeof(RtQdlWsPlan) == 256 && offsetof(RtQdlWsPlan, off_x) == 96 && offsetof(RtQdlWsPlan, has_attn_f64) == 248,
               "RtQdlWsPlan layout mismatch");
_Static_assert(sizeof(RtQdlStepCtx) == 128 && offsetof(RtQdlStepCtx, cur_tok) == 56 && offsetof(RtQdlStepCtx, use_meta_pos) == 120,
               "RtQdlStepCtx layout mismatch");
_Static_assert(sizeof(RtQdlRespOut) == 32 && offsetof(RtQdlRespOut, hp) == 16 && offsetof(RtQdlRespOut, hl) == 24,
               "RtQdlRespOut layout mismatch");

#ifdef ALIEN_ML_HAVE_QDECODE_LEAVES
extern int64_t qdl_as_match_plan_hdr(uint8_t *hdr, int64_t hdr_len, const uint8_t *ops, int64_t ops_len);
extern int64_t qdl_as_check_kv_unique(const uint8_t *slot_ids, int64_t ids_len, uint8_t *seen, int64_t seen_len, int64_t n_kv);
extern int64_t qdl_as_match_layer(const uint8_t *hdr, int64_t hdr_len, const uint8_t *ops, int64_t ops_len, uint8_t *out, int64_t out_len);
extern int64_t qdl_as_match_tail(const uint8_t *hdr, int64_t hdr_len, const uint8_t *ops, int64_t ops_len, uint8_t *out, int64_t out_len);
extern int64_t qdl_as_check_neg_table(const uint8_t *neg_f32, int64_t neg_len, int64_t v);
extern int64_t qdl_as_neg_cache_op(uint8_t *cache, int64_t cache_len, const uint8_t *key, int64_t key_len, int64_t insert);
extern int64_t qdl_as_plan_workspace(uint8_t *pl, int64_t pl_len);
extern int64_t qdl_as_bind_ws(int64_t base, const uint8_t *pl, int64_t pl_len, uint8_t *bufs, int64_t bufs_len);
extern int64_t qdl_as_validate_step_meta(uint8_t *ctx, int64_t ctx_len, const uint8_t *meta, int64_t meta_len);
extern int64_t qdl_as_build_stop_set(const uint8_t *stops, int64_t stops_len, uint8_t *sset, int64_t sset_len, int64_t n_stop);
extern int64_t qdl_as_advance_step_meta(uint8_t *ctx, int64_t ctx_len, uint8_t *meta, int64_t meta_len, const uint8_t *sset, int64_t sset_len);
extern int64_t qdl_as_validate_greedy_args(int64_t n_steps, int64_t bs, int64_t n_kv, int64_t n_stop, int64_t ntoks, int64_t max_io);
extern int64_t qdl_as_decode_probe_f32(int64_t v0_u32, int64_t v1_u32);
extern int64_t qdl_as_parse_plan_resp(const uint8_t *resp, int64_t resp_len, uint8_t *out, int64_t out_len);
extern int64_t qdl_as_format_greedy_reply(uint8_t *out, int64_t out_len, const uint8_t *toks, int64_t toks_len, int64_t status, int64_t count);
extern int64_t qdl_as_kv_plane_copy(uint32_t *pool, uint32_t *undo, int64_t nk, int64_t hd, int64_t stride_elems, int64_t restore);
#else
#error "ext/ml/rt_qdecode_loop.h requires -DALIEN_ML_HAVE_QDECODE_LEAVES + rt_qdecode_loop_leaves.o"
#endif

/* Saves (buf != NULL) or restores (buf == NULL) daemon response-capture state around PLAN_RUN. */
typedef struct { void *base; uint32_t off, cap; size_t pos; bool capture, overflow; } RtQdCaptureSave;

static size_t rt_qd_capture_swap(RtState *st, RtQdCaptureSave *sv, char *buf, size_t cap) {
    if (buf) {
        sv->base = st->shm_base; sv->off = st->shm_resp_off; sv->cap = st->shm_resp_cap;
        sv->pos = st->shm_resp_pos; sv->capture = st->shm_resp_capture; sv->overflow = st->shm_resp_overflow;
        st->shm_base = buf; st->shm_resp_off = 0; st->shm_resp_cap = (uint32_t)cap;
        st->shm_resp_pos = 0; st->shm_resp_capture = true; st->shm_resp_overflow = false;
        return 0;
    }
    size_t n = st->shm_resp_overflow ? 0 : st->shm_resp_pos;
    st->shm_base = sv->base; st->shm_resp_off = sv->off; st->shm_resp_cap = sv->cap;
    st->shm_resp_pos = sv->pos; st->shm_resp_capture = sv->capture; st->shm_resp_overflow = sv->overflow;
    return n;
}

/* ---- Fused persistent-pool Llama Q8_0 / Q4_0 / Q4_G32 / BF16 greedy decode fast path ---------- */

#define RT_QD_FAST_MAX_LAYERS 512

typedef struct {
    const float *norm1_w, *norm2_w;
    uint8_t mode; /* 0 = ggml_q8_0/q4_0, 1 = q4_g32, 2 = CPU_WPACK bf16 */
    RtQdFmt fq, fo, fg, fd;
    const uint8_t *qw_q, *qw_k, *qw_v, *qw_o, *qw_g, *qw_u, *qw_d;
    const void *sc_q, *sc_k, *sc_v, *sc_o, *sc_g, *sc_u, *sc_d;
    float *k_pool, *v_pool;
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
    int lm_mode; /* 0 = ggml_q8_0/q4_0, 1 = fp32, 2 = q8_0, 3 = CPU_WPACK bf16 */
    RtQdFmt lm_fmt;
    const uint8_t *lm_qw;
    const uint16_t *lm_sc;
    const float *lm_sc_f32;
    const float *lm_fp;
    RtQdLlamaLayer layers[RT_QD_FAST_MAX_LAYERS];
} RtQdLlamaSpec;

typedef struct {
    _Alignas(64) _Atomic int arrived;
    _Alignas(64) _Atomic uint32_t gen;
    _Alignas(64) _Atomic uint32_t waiters;
} RtQdBarrier;

/* Split-phase reusable barrier: exactly one worker receives true from arrive and MUST call release
 * on every path; non-last workers register waiters before re-checking gen (seq_cst) to avoid lost wakes. */
static inline bool rt_qd_barrier_arrive(RtQdBarrier *b, int nt, uint32_t *local_gen) {
    if (nt <= 1) return true;
    uint32_t next = *local_gen + 1u;
    *local_gen = next;
    if (atomic_fetch_add_explicit(&b->arrived, 1, memory_order_acq_rel) == nt - 1) return true;
    for (int spin = 0; spin < 8192; ++spin) {
        if (atomic_load_explicit(&b->gen, memory_order_acquire) == next) return false;
        rt_cpu_relax();
    }
    atomic_fetch_add_explicit(&b->waiters, 1u, memory_order_seq_cst);
    uint32_t cur;
    while ((cur = atomic_load_explicit(&b->gen, memory_order_seq_cst)) != next)
        rt_pool_futex_wait(&b->gen, cur);
    atomic_fetch_sub_explicit(&b->waiters, 1u, memory_order_relaxed);
    return false;
}

static inline void rt_qd_barrier_release(RtQdBarrier *b, int nt, uint32_t local_gen) {
    if (nt <= 1) return;
    atomic_store_explicit(&b->arrived, 0, memory_order_relaxed);
    atomic_store_explicit(&b->gen, local_gen, memory_order_seq_cst);
    if (__builtin_expect(atomic_load_explicit(&b->waiters, memory_order_seq_cst) != 0u, 0))
        rt_pool_futex_wake(&b->gen, INT_MAX);
}

/* Resolves a live non-CUDA, non-mmap, non-KV host slot by handle, dtype, and numel. */
static inline const RtSlot *rt_qd_res_h(RtState *st, int64_t h, RtDtype dt, int64_t numel) {
    if (h < 0) return NULL;
    const RtSlot *s = rt_lookup_handle(st, (uint64_t)h);
    if (!s || s->is_cuda || s->is_mmap || s->is_kv_pool || s->dtype != dt || s->numel != numel || !s->host_ptr)
        return NULL;
    return s;
}

/* Resolves RMSNorm scalar invd/eps + weight vector handles and verifies invd/eps match the reference pair. */
static inline bool rt_qd_res_norm(RtState *st, int64_t h_invd, int64_t h_eps, int64_t h_w, int64_t d,
                                  bool set_ref, float *invd0, float *eps0, const float **out_w) {
    const RtSlot *si = rt_qd_res_h(st, h_invd, DT_F32, 1);
    const RtSlot *se = rt_qd_res_h(st, h_eps, DT_F32, 1);
    const RtSlot *sw = rt_qd_res_h(st, h_w, DT_F32, d);
    if (!si || !se || !sw) return false;
    float iv = *(const float *)si->host_ptr, ep = *(const float *)se->host_ptr;
    if (set_ref) { *invd0 = iv; *eps0 = ep; }
    else if (iv != *invd0 || ep != *eps0) return false;
    *out_w = (const float *)sw->host_ptr;
    return true;
}

/* Resolves one quantized (mode < 2) or CPU_WPACK bf16 (mode == 2) projection handle into host pointers. */
static inline bool rt_qd_res_proj(RtState *st, int64_t mode, int64_t hw, int64_t hs, RtDtype sdt,
                                  int64_t wn, int64_t sn, int64_t n, int64_t k,
                                  const uint8_t **ow, const void **os) {
    if (mode == 2) {
        const RtSlot *sw = rt_qd_res_h(st, hw, DT_F32, wn);
        const uint8_t *wp = sw ? rt_wpack_lookup(st, sw, RT_WPACK_BF16, n, k, NULL, NULL) : NULL;
        if (!wp) return false;
        *ow = wp; *os = NULL;
        return true;
    }
    const RtSlot *sw = rt_qd_res_h(st, hw, DT_U8, wn), *ss = rt_qd_res_h(st, hs, sdt, sn);
    if (!sw || !ss) return false;
    *ow = (const uint8_t *)sw->host_ptr; *os = ss->host_ptr;
    return true;
}

static pthread_mutex_t g_rt_qd_neg_mu = PTHREAD_MUTEX_INITIALIZER;
static int64_t g_rt_qd_neg_cache[25];

static int64_t rt_qd_neg_cache_call(const int64_t *key, int64_t ins) {
    pthread_mutex_lock(&g_rt_qd_neg_mu);
    int64_t r = qdl_as_neg_cache_op((uint8_t *)g_rt_qd_neg_cache, 200, (const uint8_t *)key, 48, ins);
    pthread_mutex_unlock(&g_rt_qd_neg_mu);
    return r;
}

/* Validates immutable negative-index table once and caches via Alien-S leaf qdl_as_neg_cache_op. */
static bool rt_qd_check_neg_cached(const RtState *st, int64_t h, const RtSlot *sneg, int64_t v) {
    if (!st || !sneg || !sneg->host_ptr || v <= 0) return false;
    bool imm = rt_slot_is_readonly(sneg);
    int64_t key[6] = { (int64_t)(uintptr_t)st, (int64_t)st->handle_seed, h, (int64_t)sneg->gen,
                       (int64_t)(uintptr_t)sneg->host_ptr, v };
    if (imm && rt_qd_neg_cache_call(key, 0)) return true;
    if (!qdl_as_check_neg_table((const uint8_t *)sneg->host_ptr, v * 4, v)) return false;
    if (imm) (void)rt_qd_neg_cache_call(key, 1);
    return true;
}

/* Thin C shell over qdl_as_match_* leaves: delegates structural checks to Alien-S and resolves host pointers. */
static bool rt_qd_match_llama_plan(RtState *st, const RtCompiledPlan *plan, int64_t bs, int64_t meta_numel,
                                   const uint64_t *kv_hs, int64_t n_kv, RtQdLlamaSpec *sp) {
    if (!plan || !plan->ops || !plan->out_regs || plan->n_outputs != 2) return false;
    RtQdlPlanHdr hdr = {
        .n_outputs = plan->n_outputs, .n_inputs = plan->n_inputs, .n_ops = plan->n_ops,
        .out_reg0 = plan->out_regs[0], .out_reg1 = plan->out_regs[1],
        .bs = bs, .meta_numel = meta_numel, .n_kv = n_kv, .op_stride = (int64_t)sizeof(RtPlanOp)
    };
#if defined(__AVX512F__)
    if (rt_qd_tier() == RT_QD_TIER_VNNI512) hdr.flags |= 1;
#endif
    if (rt_wpack_bf16_supported()) hdr.flags |= 2;
    int64_t ops_len = (int64_t)plan->n_ops * (int64_t)sizeof(RtPlanOp);
    const uint8_t *ops_b = (const uint8_t *)(const void *)plan->ops;
    if (!qdl_as_match_plan_hdr((uint8_t *)&hdr, (int64_t)sizeof(hdr), ops_b, ops_len)) return false;
    const RtSlot *scos = rt_qd_res_h(st, hdr.scos_h, DT_F64, hdr.np_hd);
    const RtSlot *ssin = rt_qd_res_h(st, hdr.ssin_h, DT_F64, hdr.np_hd);
    if (!scos || !ssin) return false;
    if (hdr.emb_is_q) {
        const RtSlot *eqw = rt_qd_res_h(st, hdr.emb_w_h, DT_U8, hdr.ew_n);
        const RtSlot *esc = rt_qd_res_h(st, hdr.emb_s_h, DT_F16, hdr.es_n);
        if (!eqw || !esc) return false;
        sp->emb_is_q = true; sp->emb_fmt = (RtQdFmt)hdr.emb_fmt;
        sp->emb_qw = (const uint8_t *)eqw->host_ptr; sp->emb_sc = (const uint16_t *)esc->host_ptr; sp->emb_fp = NULL;
    } else {
        const RtSlot *efp = rt_qd_res_h(st, hdr.emb_w_h, DT_F32, hdr.ew_n);
        if (!efp) return false;
        sp->emb_is_q = false; sp->emb_fmt = RT_QD_NONE;
        sp->emb_qw = NULL; sp->emb_sc = NULL; sp->emb_fp = (const float *)efp->host_ptr;
    }
    int64_t blks0 = 0, kv_slots[1024];
    if (n_kv < 2 || n_kv > 1024) return false;
    for (int i = 0; i < (int)n_kv; ++i) {
        const RtSlot *ks = rt_lookup_handle(st, kv_hs[i]);
        if (!ks || ks->is_cuda || ks->is_mmap || !ks->is_kv_pool || ks->dtype != DT_F32 || !ks->host_ptr ||
            ks->kv_meta.n_kv_heads != hdr.nk || ks->kv_meta.block_size != bs ||
            ks->kv_meta.head_dim != hdr.hd || ks->kv_meta.num_blocks < 1 ||
            (blks0 && ks->kv_meta.num_blocks != blks0))
            return false;
        blks0 = ks->kv_meta.num_blocks;
        kv_slots[i] = (int64_t)rt_handle_slot(kv_hs[i]);
    }
    uint64_t kv_bits[(RT_MAX_SLOTS + 63) / 64] = {0};
    if (!qdl_as_check_kv_unique((const uint8_t *)kv_slots, n_kv * 8,
                                (uint8_t *)kv_bits, (int64_t)sizeof(kv_bits), n_kv))
        return false;
    sp->n_layers = (int)hdr.nl; sp->d = hdr.d; sp->ff = hdr.ff; sp->nh = hdr.nh; sp->nk = hdr.nk;
    sp->hd = hdr.hd; sp->kw = hdr.kw; sp->v = hdr.v; sp->n_pos = hdr.n_pos; sp->width = hdr.width;
    sp->bs = bs; sp->min_num_blocks = blks0;
    sp->cos_tab = (const double *)scos->host_ptr; sp->sin_tab = (const double *)ssin->host_ptr;
    float invd0 = 0.0f, eps0 = 0.0f;
    for (int li = 0; li < sp->n_layers; ++li) {
        RtQdlLayerOut lo = { .li = li };
        if (!qdl_as_match_layer((const uint8_t *)&hdr, (int64_t)sizeof(hdr), ops_b, ops_len,
                                (uint8_t *)&lo, (int64_t)sizeof(lo)))
            return false;
        RtQdLlamaLayer *L = &sp->layers[li];
        RtDtype sdt = (RtDtype)lo.sc_dt;
        const RtSlot *kp = rt_lookup_handle(st, kv_hs[2 * li]), *vp = rt_lookup_handle(st, kv_hs[2 * li + 1]);
        if (!kp || !vp ||
            !rt_qd_res_norm(st, lo.n1_invd_h, lo.n1_eps_h, lo.n1_w_h, hdr.d, li == 0, &invd0, &eps0, &L->norm1_w) ||
            !rt_qd_res_norm(st, lo.n2_invd_h, lo.n2_eps_h, lo.n2_w_h, hdr.d, false, &invd0, &eps0, &L->norm2_w))
            return false;
        struct { int64_t hw, hs, wn, sn, n, k; const uint8_t **ow; const void **os; } ps[7] = {
            { lo.q_w_h, lo.q_s_h, lo.q_wn, lo.q_sn, hdr.d, hdr.d, &L->qw_q, &L->sc_q },
            { lo.k_w_h, lo.k_s_h, lo.kv_wn, lo.kv_sn, hdr.kw, hdr.d, &L->qw_k, &L->sc_k },
            { lo.v_w_h, lo.v_s_h, lo.kv_wn, lo.kv_sn, hdr.kw, hdr.d, &L->qw_v, &L->sc_v },
            { lo.o_w_h, lo.o_s_h, lo.o_wn, lo.o_sn, hdr.d, hdr.d, &L->qw_o, &L->sc_o },
            { lo.g_w_h, lo.g_s_h, lo.gu_wn, lo.gu_sn, hdr.ff, hdr.d, &L->qw_g, &L->sc_g },
            { lo.u_w_h, lo.u_s_h, lo.gu_wn, lo.gu_sn, hdr.ff, hdr.d, &L->qw_u, &L->sc_u },
            { lo.d_w_h, lo.d_s_h, lo.dn_wn, lo.dn_sn, hdr.d, hdr.ff, &L->qw_d, &L->sc_d }
        };
        for (int p = 0; p < 7; ++p)
            if (!rt_qd_res_proj(st, lo.mode, ps[p].hw, ps[p].hs, sdt, ps[p].wn, ps[p].sn, ps[p].n, ps[p].k, ps[p].ow, ps[p].os))
                return false;
        L->mode = (uint8_t)lo.mode;
        L->fq = (RtQdFmt)lo.fq; L->fo = (RtQdFmt)lo.fo; L->fg = (RtQdFmt)lo.fg; L->fd = (RtQdFmt)lo.fd;
        L->k_pool = (float *)kp->host_ptr; L->v_pool = (float *)vp->host_ptr;
        uint32_t asu = (uint32_t)lo.attn_scale_u32;
        memcpy(&L->attn_scale, &asu, 4);
    }
    RtQdlTailOut to = {0};
    if (!qdl_as_match_tail((const uint8_t *)&hdr, (int64_t)sizeof(hdr), ops_b, ops_len,
                           (uint8_t *)&to, (int64_t)sizeof(to)) ||
        !rt_qd_res_norm(st, to.fn_invd_h, to.fn_eps_h, to.fn_w_h, hdr.d, false, &invd0, &eps0, &sp->final_norm_w))
        return false;
    sp->lm_mode = (int)to.lm_mode; sp->lm_fmt = (RtQdFmt)to.lm_fmt;
    sp->lm_qw = NULL; sp->lm_sc = NULL; sp->lm_sc_f32 = NULL; sp->lm_fp = NULL;
    if (to.lm_mode == 1) {
        const RtSlot *slm = rt_qd_res_h(st, to.lm_w_h, DT_F32, to.lm_wn);
        if (!slm) return false;
        const uint8_t *wp = rt_wpack_bf16_supported()
            ? rt_wpack_lookup(st, slm, RT_WPACK_BF16, hdr.v, hdr.d, NULL, NULL) : NULL;
        if (wp) { sp->lm_mode = 3; sp->lm_qw = wp; }
        else sp->lm_fp = (const float *)slm->host_ptr;
    } else {
        const void *sc_v = NULL;
        if (!rt_qd_res_proj(st, 0, to.lm_w_h, to.lm_s_h, (RtDtype)to.lm_s_dt, to.lm_wn, to.lm_sn, 0, 0, &sp->lm_qw, &sc_v))
            return false;
        if (to.lm_mode == 0) sp->lm_sc = (const uint16_t *)sc_v;
        else sp->lm_sc_f32 = (const float *)sc_v;
    }
    const RtSlot *sneg = rt_qd_res_h(st, to.sneg_h, DT_F32, hdr.v);
    const RtSlot *sfloor = rt_qd_res_h(st, to.sfloor_h, DT_F32, 1);
    if (!sneg || !sfloor || *(const float *)sfloor->host_ptr != -1073741824.0f ||
        !rt_qd_check_neg_cached(st, to.sneg_h, sneg, hdr.v))
        return false;
    sp->invd = invd0; sp->eps = eps0;
    return true;
}

static inline void rt_qd_fast_pair_ex(RtQdTier tier, RtQdFmt f, const int8_t *qa, const float *da,
                                      const int32_t *corr, const uint8_t *qw, const uint16_t *sc,
                                      int64_t nb, int64_t p, float *out32, bool pf_next) {
#if RT_QD_HAVE_VNNI512
    if (tier == RT_QD_TIER_VNNI512) {
        const int64_t pb = rt_qd_panel_block_bytes(f);
        rt_qd_gemv2_vnni_ex(f, qa, da, corr, qw + p * nb * 2 * pb, sc + p * nb * 2 * RT_QD_NR, nb, out32, pf_next);
        return;
    }
#endif
    (void)pf_next;
    rt_qd_tile(tier, f, qa, nb * RT_QD_QK, da, corr, qw, sc, nb, 2 * p, 1, out32);
}

static inline void rt_qd_fast_pair2(RtQdTier tier, RtQdFmt f, const int8_t *qa, const float *da,
                                    const int32_t *corr, const uint8_t *qw, const uint16_t *sc,
                                    int64_t nb, int64_t p, float *out64) {
    rt_qd_fast_pair_ex(tier, f, qa, da, corr, qw, sc, nb, p, out64, true);
    rt_qd_fast_pair_ex(tier, f, qa, da, corr, qw, sc, nb, p + 1, out64 + 32, false);
}

/* Streams pairs [p0, p1) of a quantized matrix (n valid rows) into dst, handling tail clipping cleanly. */
static inline void rt_qd_fast_mat_pairs(RtQdTier tier, RtQdFmt f, const int8_t *qa, const float *da,
                                        const int32_t *corr, const uint8_t *qw, const uint16_t *sc,
                                        int64_t nb, int64_t n, int64_t p0, int64_t p1, float *dst) {
    float tmp[64];
    int64_t p = p0;
    for (; p + 2 <= p1; p += 2) {
        int64_t c0 = p * 32, nc = n - c0;
        if (nc >= 64) rt_qd_fast_pair2(tier, f, qa, da, corr, qw, sc, nb, p, dst + c0);
        else { rt_qd_fast_pair2(tier, f, qa, da, corr, qw, sc, nb, p, tmp); memcpy(dst + c0, tmp, (size_t)nc * sizeof(float)); }
    }
    if (p < p1) {
        int64_t c0 = p * 32, nc = n - c0 < 32 ? n - c0 : 32;
        if (nc == 32) rt_qd_fast_pair_ex(tier, f, qa, da, corr, qw, sc, nb, p, dst + c0, false);
        else { rt_qd_fast_pair_ex(tier, f, qa, da, corr, qw, sc, nb, p, tmp, false); memcpy(dst + c0, tmp, (size_t)nc * sizeof(float)); }
    }
}

#if RT_CPU_HAS_AVX512_BF16
static inline void rt_qd_f32_to_bf16(const float *src, uint16_t *dst, int64_t n) {
    for (int64_t j = 0; j < n; j += 16)
        _mm256_storeu_si256((__m256i *)(void *)(dst + j), (__m256i)_mm512_cvtneps_pbh(_mm512_loadu_ps(src + j)));
}

static void rt_qd_bf16_mat(const uint16_t *abf, const uint16_t *wp, int64_t k, int64_t n,
                           int64_t p0, int64_t p1, float *dst) {
    const int64_t kp = k >> 1;
    const size_t ps = (size_t)kp * 64u;
    for (int64_t p = p0; p < p1; ) {
        int64_t c0 = p * 32, rem = n - c0;
        const uint16_t *wa = wp + (size_t)p * ps;
        float *out = dst + (p - p0) * 32;
        if (p + 1 < p1 && rem >= 64) {
            rt_wpb_ukr64_1(abf, k, wa, wa + ps, out, n, kp, true);
            p += 2;
        } else {
            int64_t nc = rem < 32 ? rem : 32;
            __mmask16 m0 = nc >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << nc) - 1u);
            __mmask16 m1 = nc >= 32 ? (__mmask16)0xFFFF : nc <= 16 ? (__mmask16)0 : (__mmask16)((1u << (nc - 16)) - 1u);
            rt_wpb_ukr_1(abf, k, wa, out, n, kp, true, m0, m1);
            p += 1;
        }
    }
}
#endif

typedef struct {
    float *x, *h, *r, *q, *att, *k, *v, *mlp, *logits;
    int8_t *qa_d; float *da_d; int32_t *corr_d;
    int8_t *qa_ff; float *da_ff; int32_t *corr_ff;
    float *kv_undo, *attn_scratch; double *attn_scratch_f64;
} RtQdWsBufs;
_Static_assert(sizeof(void *) == 8 && sizeof(RtQdWsBufs) == 144 &&
               offsetof(RtQdWsBufs, kv_undo) == 120 && offsetof(RtQdWsBufs, attn_scratch_f64) == 136,
               "RtQdWsBufs layout must match qdl_as_bind_ws");

typedef struct {
    const RtQdLlamaSpec *sp;
    RtQdTier tier;
    int32_t *meta;
    int64_t meta_width, n_steps, n_stop, out_count, cur_tok, cur_pos, cur_page, cur_off;
    int64_t nb_d, nb_ff, pq, pk, qkv_tot, ff_pairs;
    size_t kv_stride, kv_slot_off;
    const double *cos_row, *sin_row;
    const uint8_t *stop_set;
    int64_t *out_toks;
    int out_status;
    bool fallback_to_plan;
    RtQdWsBufs b;
    RtQdlStepCtx sctx;
    _Alignas(64) _Atomic bool step_stop[2];
    _Alignas(64) _Atomic bool step_bad;
    RtQdBarrier bar;
    _Alignas(64) _Atomic int64_t dyn_qkv;
    _Alignas(64) _Atomic int64_t dyn_o;
    _Alignas(64) _Atomic int64_t dyn_mlp;
    _Alignas(64) _Atomic int64_t dyn_down;
    _Alignas(64) _Atomic int64_t dyn_lm;
    _Alignas(64) _Atomic bool mlp_bad;
} RtQdFastCtx;

static inline void rt_qd_fast_q4g32_slice(const float *a, const uint8_t *qw, const void *sc,
                                          float *out, int64_t n, int64_t k, int64_t c0, int64_t c1) {
#if defined(__AVX512F__)
    RtQgemmTask qt = {
        .a = a, .qw = qw, .sw = (const float *)sc, .out = out,
        .mode = RT_QUANT_Q4_G32, .impl = RT_QGEMM_IMPL_AVX512,
        .m = 1, .n = n, .k = k, .a_k_stride = k, .group_size = 32
    };
    rt_qgemm_q4_g32_m1_avx512(&qt, c0, c1);
#else
    (void)a; (void)qw; (void)sc; (void)out; (void)n; (void)k; (void)c0; (void)c1;
#endif
}

static inline void rt_qd_fast_mat_range(RtQdFastCtx *c, uint8_t mode, RtQdFmt f,
                                        const uint8_t *qw, const void *sc, int64_t nb,
                                        int64_t n, int64_t p0, int64_t p1, float *dst) {
    if (mode == 1) {
        int64_t c0 = p0 * 32, c1 = p1 * 32 < n ? p1 * 32 : n;
        rt_qd_fast_q4g32_slice(c->b.h, qw, sc, dst, n, nb * RT_QD_QK, c0, c1);
    } else if (mode == 2) {
#if RT_CPU_HAS_AVX512_BF16
        rt_qd_bf16_mat((const uint16_t *)(const void *)c->b.qa_d, (const uint16_t *)(const void *)qw,
                       nb * RT_QD_QK, n, p0, p1, dst + p0 * 32);
#endif
    } else {
        rt_qd_fast_mat_pairs(c->tier, f, c->b.qa_d, c->b.da_d, c->b.corr_d, qw, (const uint16_t *)sc, nb, n, p0, p1, dst);
    }
}

static void rt_qd_fast_qkv_range(RtQdFastCtx *c, const RtQdLlamaLayer *L, int64_t nb_d,
                                 int64_t pq, int64_t pk, int64_t u0, int64_t u1) {
    const RtQdLlamaSpec *sp = c->sp;
    if (u0 < pq)
        rt_qd_fast_mat_range(c, L->mode, L->fq, L->qw_q, L->sc_q, nb_d, sp->d, u0, u1 < pq ? u1 : pq, c->b.q);
    if (u1 > pq && u0 < pq + pk)
        rt_qd_fast_mat_range(c, L->mode, L->fq, L->qw_k, L->sc_k, nb_d, sp->kw,
                             u0 > pq ? u0 - pq : 0, (u1 < pq + pk ? u1 : pq + pk) - pq, c->b.k);
    if (u1 > pq + pk)
        rt_qd_fast_mat_range(c, L->mode, L->fq, L->qw_v, L->sc_v, nb_d, sp->kw,
                             u0 > pq + pk ? u0 - pq - pk : 0, u1 - pq - pk, c->b.v);
}

static inline void rt_qd_add_vec(const float *res, const float *src, float *dst, int64_t nc) {
    int64_t j = 0;
#if defined(__AVX512F__)
    for (; j + 16 <= nc; j += 16)
        _mm512_storeu_ps(dst + j, _mm512_add_ps(_mm512_loadu_ps(res + j), _mm512_loadu_ps(src + j)));
#endif
    for (; j < nc; ++j) dst[j] = res[j] + src[j];
}

static void rt_qd_fast_proj_add_range(RtQdTier tier, uint8_t mode, RtQdFmt f, const float *in_f32,
                                      const int8_t *qa, const float *da, const int32_t *corr,
                                      const uint8_t *qw, const void *sc_v,
                                      int64_t nb, int64_t n, const float *res, float *dst,
                                      int64_t u0, int64_t u1) {
    if (mode == 1) {
        int64_t c0 = u0 * 32, c1 = u1 * 32 < n ? u1 * 32 : n;
        rt_qd_fast_q4g32_slice(in_f32, qw, sc_v, dst, n, nb * RT_QD_QK, c0, c1);
        rt_qd_add_vec(res + c0, dst + c0, dst + c0, c1 - c0);
        return;
    }
    float tmp[64];
    for (int64_t u = u0; u < u1; u += 2) {
        int64_t e = u + 2 < u1 ? u + 2 : u1, c0 = u * 32, nc = (e - u) * 32;
        if (n - c0 < nc) nc = n - c0;
        if (mode == 2) {
#if RT_CPU_HAS_AVX512_BF16
            rt_qd_bf16_mat((const uint16_t *)(const void *)qa, (const uint16_t *)(const void *)qw, nb * RT_QD_QK, n, u, e, tmp);
#endif
        } else if (e - u == 2) {
            rt_qd_fast_pair2(tier, f, qa, da, corr, qw, (const uint16_t *)sc_v, nb, u, tmp);
        } else {
            rt_qd_fast_pair_ex(tier, f, qa, da, corr, qw, (const uint16_t *)sc_v, nb, u, tmp, false);
        }
        rt_qd_add_vec(tmp, res + c0, dst + c0, nc);
    }
}

static inline void rt_qd_swiglu_vec(const float *gbuf, const float *ubuf, float *dst, int nc) {
    int j = 0;
#if defined(__AVX512F__)
    for (; j + 16 <= nc; j += 16)
        _mm512_storeu_ps(dst + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + j)), _mm512_loadu_ps(ubuf + j)));
#endif
    for (; j < nc; ++j) dst[j] = rt_silu_f32(gbuf[j]) * ubuf[j];
}

static void rt_qd_fast_swiglu_range(RtQdFastCtx *c, const RtQdLlamaLayer *L, int64_t nb_d,
                                    int32_t down_bias, int64_t u0, int64_t u1) {
    const RtQdLlamaSpec *sp = c->sp;
    if (L->mode == 1) {
        float gbuf[32], ubuf[32];
        for (int64_t u = u0; u < u1; ++u) {
            int64_t c0 = u * 32, c1 = c0 + 32 < sp->ff ? c0 + 32 : sp->ff, nc = c1 - c0;
            if (nc <= 0 || nc > 32) continue;
            rt_qd_fast_q4g32_slice(c->b.h, L->qw_g + c0 * (sp->d / 2), (const float *)L->sc_g + c0 * (sp->d / 32), gbuf, nc, sp->d, 0, nc);
            rt_qd_fast_q4g32_slice(c->b.h, L->qw_u + c0 * (sp->d / 2), (const float *)L->sc_u + c0 * (sp->d / 32), ubuf, nc, sp->d, 0, nc);
            rt_qd_swiglu_vec(gbuf, ubuf, c->b.mlp + c0, (int)nc);
        }
        return;
    }
    if (L->mode == 2) {
#if RT_CPU_HAS_AVX512_BF16
        const int64_t d = sp->d, kp = d >> 1;
        const size_t ps = (size_t)kp * 64u;
        const uint16_t *abf = (const uint16_t *)(const void *)c->b.qa_d;
        const uint16_t *wg = (const uint16_t *)(const void *)L->qw_g, *wu = (const uint16_t *)(const void *)L->qw_u;
        uint16_t *out_bf = (uint16_t *)(void *)c->b.qa_ff;
        float gu[64], mb[32];
        for (int64_t u = u0; u < u1; ++u) {
            rt_wpb_ukr64_1(abf, d, wg + (size_t)u * ps, wu + (size_t)u * ps, gu, 64, kp, true);
            rt_qd_swiglu_vec(gu, gu + 32, mb, 32);
            rt_qd_f32_to_bf16(mb, out_bf + u * 32, 32);
        }
#endif
        return;
    }
    const uint16_t *scg = (const uint16_t *)L->sc_g, *scu = (const uint16_t *)L->sc_u;
    float gbuf[64], ubuf[64], mbuf[64];
    int64_t u = u0;
    for (; u + 2 <= u1; u += 2) {
        rt_qd_fast_pair2(c->tier, L->fg, c->b.qa_d, c->b.da_d, c->b.corr_d, L->qw_g, scg, nb_d, u, gbuf);
        rt_qd_fast_pair2(c->tier, L->fg, c->b.qa_d, c->b.da_d, c->b.corr_d, L->qw_u, scu, nb_d, u, ubuf);
        rt_qd_swiglu_vec(gbuf, ubuf, mbuf, 64);
        if (!rt_qd_quant_block(mbuf, down_bias, c->b.qa_ff + u * 32, &c->b.da_ff[u], &c->b.corr_ff[u], c->tier) ||
            !rt_qd_quant_block(mbuf + 32, down_bias, c->b.qa_ff + (u + 1) * 32, &c->b.da_ff[u + 1], &c->b.corr_ff[u + 1], c->tier))
            atomic_store_explicit(&c->mlp_bad, true, memory_order_relaxed);
    }
    if (u < u1) {
        rt_qd_fast_pair_ex(c->tier, L->fg, c->b.qa_d, c->b.da_d, c->b.corr_d, L->qw_g, scg, nb_d, u, gbuf, false);
        rt_qd_fast_pair_ex(c->tier, L->fg, c->b.qa_d, c->b.da_d, c->b.corr_d, L->qw_u, scu, nb_d, u, ubuf, false);
        rt_qd_swiglu_vec(gbuf, ubuf, mbuf, 32);
        if (!rt_qd_quant_block(mbuf, down_bias, c->b.qa_ff + u * 32, &c->b.da_ff[u], &c->b.corr_ff[u], c->tier))
            atomic_store_explicit(&c->mlp_bad, true, memory_order_relaxed);
    }
}

static void rt_qd_fast_lm_range(RtQdFastCtx *c, int64_t nb_d, int64_t u0, int64_t u1) {
    const RtQdLlamaSpec *sp = c->sp;
    if (sp->lm_mode == 3) {
#if RT_CPU_HAS_AVX512_BF16
        rt_qd_bf16_mat((const uint16_t *)(const void *)c->b.qa_d, (const uint16_t *)(const void *)sp->lm_qw,
                       sp->d, sp->v, u0, u1, c->b.logits + u0 * 32);
#endif
        return;
    }
    if (sp->lm_mode != 0) {
        float tmp[32];
        for (int64_t u = u0; u < u1; ++u) {
            int64_t c0 = u * 32, nc = sp->v - c0 < 32 ? sp->v - c0 : 32;
            if (sp->lm_mode == 1) rt_gemv_f32_nrange(c->b.h, sp->lm_fp + c0 * sp->d, tmp, nc, sp->d, true, 0, nc);
            else {
#if defined(__AVX512F__)
                rt_qgemm_q8_m1_avx512(c->b.h, (const int8_t *)(sp->lm_qw + c0 * sp->d), sp->lm_sc_f32 + c0,
                                      tmp, sp->d, 0, nc, RT_QGEMM_IMPL_AVX512);
#endif
            }
            memcpy(c->b.logits + c0, tmp, (size_t)nc * sizeof(float));
        }
        return;
    }
    rt_qd_fast_mat_pairs(c->tier, sp->lm_fmt, c->b.qa_d, c->b.da_d, c->b.corr_d, sp->lm_qw, sp->lm_sc, nb_d, sp->v, u0, u1, c->b.logits);
}

static void rt_qd_fast_kv_undo(RtQdFastCtx *c, bool restore) {
    const RtQdLlamaSpec *sp = c->sp;
    int64_t stride = sp->bs * sp->hd;
    size_t slot_off = (size_t)c->cur_page * (size_t)sp->nk * (size_t)stride + (size_t)c->cur_off * (size_t)sp->hd;
    uint32_t *u = (uint32_t *)(void *)c->b.kv_undo;
    for (int li = 0; li < sp->n_layers; ++li) {
        const RtQdLlamaLayer *L = &sp->layers[li];
        (void)qdl_as_kv_plane_copy((uint32_t *)(void *)(L->k_pool + slot_off), u, sp->nk, sp->hd, stride, restore ? 1 : 0);
        (void)qdl_as_kv_plane_copy((uint32_t *)(void *)(L->v_pool + slot_off), u + sp->hd, sp->nk, sp->hd, stride, restore ? 1 : 0);
        u += (size_t)sp->nk * 2u * (size_t)sp->hd;
    }
}

static inline bool rt_qd_norm_prep(RtQdFastCtx *c, const float *in, const float *w, int mode, RtQdFmt qfmt) {
    const RtQdLlamaSpec *sp = c->sp;
    rt_lv_rmsnorm_row(in, w, c->b.h, sp->d, sp->invd, sp->eps);
    if (mode == 0)
        return rt_qd_quant_row(c->b.h, sp->d / RT_QD_QK, rt_qd_weight_bias(qfmt),
                               c->b.qa_d, c->b.da_d, c->b.corr_d, c->tier);
#if RT_CPU_HAS_AVX512_BF16
    if (mode == 2) rt_qd_f32_to_bf16(c->b.h, (uint16_t *)(void *)c->b.qa_d, sp->d);
#endif
    return true;
}

static void rt_qd_fast_layer_kv_attn(RtQdFastCtx *c, const RtQdLlamaLayer *L, int tid, int nt,
                                     float *att_acc, double *att_f64, int att_mode, int32_t o_bias) {
    const RtQdLlamaSpec *sp = c->sp;
    const int64_t nk = sp->nk, hd = sp->hd, bs = sp->bs, gqa_ratio = sp->nh / nk, k_limit = c->cur_pos + 1;
    const int32_t *bt = c->meta + 4;
    for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
        float *kh = c->b.k + kv_h * hd;
        rt_lv_rope_head(kh, c->cos_row, c->sin_row, hd);
        memcpy(L->k_pool + c->kv_slot_off + (size_t)kv_h * c->kv_stride, kh, (size_t)hd * sizeof(float));
        memcpy(L->v_pool + c->kv_slot_off + (size_t)kv_h * c->kv_stride, c->b.v + kv_h * hd, (size_t)hd * sizeof(float));
        int64_t qh0 = kv_h * gqa_ratio;
        for (int64_t g = 0; g < gqa_ratio; ++g)
            rt_lv_rope_head(c->b.q + (qh0 + g) * hd, c->cos_row, c->sin_row, hd);
        int64_t g = 0;
#if defined(__AVX512F__)
        if (hd == 32) {
            for (; g + 2 <= gqa_ratio; g += 2)
                rt_paged_attn_gqa2_d32_avx512(c->b.q + (qh0 + g) * 32, L->k_pool, L->v_pool, bt,
                                              nk, kv_h, bs, k_limit, L->attn_scale, c->b.att + (qh0 + g) * 32);
        } else if (hd == 64) {
            for (; g + 4 <= gqa_ratio; g += 4)
                rt_paged_attn_gqa4_d64_avx512(c->b.q + (qh0 + g) * 64, L->k_pool, L->v_pool, bt,
                                              nk, kv_h, bs, k_limit, L->attn_scale, c->b.att + (qh0 + g) * 64);
        } else if (hd == 128) {
            for (; g + 4 <= gqa_ratio; g += 4)
                rt_paged_attn_gqa4_d128_avx512(c->b.q + (qh0 + g) * 128, L->k_pool, L->v_pool, bt,
                                               nk, kv_h, bs, k_limit, L->attn_scale, c->b.att + (qh0 + g) * 128);
        }
#endif
        for (; g < gqa_ratio; ++g)
            rt_paged_attn_head(c->b.q + (qh0 + g) * hd, L->k_pool, L->v_pool, bt, nk, kv_h, bs, hd,
                               k_limit, L->attn_scale, att_acc, att_f64, c->b.att + (qh0 + g) * hd);
        if (att_mode == 1) {
            int64_t b0 = (qh0 * hd) / RT_QD_QK, bn = (gqa_ratio * hd) / RT_QD_QK;
            for (int64_t bi = 0; bi < bn; ++bi) {
                int64_t b = b0 + bi;
                if (!rt_qd_quant_block(c->b.att + b * RT_QD_QK, o_bias,
                                       c->b.qa_d + b * RT_QD_QK, &c->b.da_d[b], &c->b.corr_d[b], c->tier))
                    atomic_store_explicit(&c->mlp_bad, true, memory_order_relaxed);
            }
        }
#if RT_CPU_HAS_AVX512_BF16
        else if (att_mode == 2) {
            rt_qd_f32_to_bf16(c->b.att + qh0 * hd, (uint16_t *)(void *)c->b.qa_d + qh0 * hd, gqa_ratio * hd);
        }
#endif
    }
}

static bool rt_qd_fast_run_layer(RtQdFastCtx *c, int li, int tid, int nt, uint32_t *sense,
                                 float *att_acc, double *att_f64) {
    const RtQdLlamaSpec *sp = c->sp;
    const RtQdLlamaLayer *L = &sp->layers[li];
    const int64_t d = sp->d, gqa_ratio = sp->nh / sp->nk, pq = c->pq;
    const int64_t ch = (L->mode == 2 && pq >= (int64_t)nt * 4) ? 2 : 1;
    const int64_t ch_dn = (L->mode == 2 && pq >= (int64_t)nt * 8) ? 2 : 1;
    for (;;) {
        int64_t u0 = atomic_fetch_add_explicit(&c->dyn_qkv, ch, memory_order_relaxed);
        if (u0 >= c->qkv_tot) break;
        rt_qd_fast_qkv_range(c, L, c->nb_d, pq, c->pk, u0, u0 + ch < c->qkv_tot ? u0 + ch : c->qkv_tot);
    }
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        atomic_store_explicit(&c->dyn_o, 0, memory_order_relaxed);
        atomic_store_explicit(&c->mlp_bad, false, memory_order_relaxed);
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    const bool inline_q = (L->mode == 0) && (((gqa_ratio * sp->hd) % RT_QD_QK) == 0);
    const bool inline_bf = (L->mode == 2) && (((gqa_ratio * sp->hd) % 16) == 0);
    const int32_t o_bias = L->mode == 0 ? rt_qd_weight_bias(L->fo) : 0;
    rt_qd_fast_layer_kv_attn(c, L, tid, nt, att_acc, att_f64, inline_q ? 1 : (inline_bf ? 2 : 0), o_bias);
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        if (inline_q) {
            if (atomic_load_explicit(&c->mlp_bad, memory_order_relaxed))
                atomic_store_explicit(&c->step_bad, true, memory_order_relaxed);
        } else if (L->mode == 0) {
            if (!rt_qd_quant_row(c->b.att, c->nb_d, o_bias, c->b.qa_d, c->b.da_d, c->b.corr_d, c->tier))
                atomic_store_explicit(&c->step_bad, true, memory_order_relaxed);
        } else if (L->mode == 2 && !inline_bf) {
#if RT_CPU_HAS_AVX512_BF16
            rt_qd_f32_to_bf16(c->b.att, (uint16_t *)(void *)c->b.qa_d, d);
#endif
        }
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    if (atomic_load_explicit(&c->step_bad, memory_order_acquire)) return false;

    for (;;) {
        int64_t u0 = atomic_fetch_add_explicit(&c->dyn_o, ch, memory_order_relaxed);
        if (u0 >= pq) break;
        rt_qd_fast_proj_add_range(c->tier, L->mode, L->fo, c->b.att, c->b.qa_d, c->b.da_d, c->b.corr_d,
                                  L->qw_o, L->sc_o, c->nb_d, d, c->b.x, c->b.r, u0, u0 + ch < pq ? u0 + ch : pq);
    }
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        atomic_store_explicit(&c->dyn_mlp, 0, memory_order_relaxed);
        atomic_store_explicit(&c->mlp_bad, false, memory_order_relaxed);
        if (!rt_qd_norm_prep(c, c->b.r, L->norm2_w, L->mode, L->fg))
            atomic_store_explicit(&c->step_bad, true, memory_order_relaxed);
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    if (atomic_load_explicit(&c->step_bad, memory_order_acquire)) return false;

    int32_t down_bias = L->mode == 0 ? rt_qd_weight_bias(L->fd) : 0;
    int64_t mlp_ch = c->ff_pairs >= (int64_t)nt * 8 ? 2 : 1;
    for (;;) {
        int64_t u0 = atomic_fetch_add_explicit(&c->dyn_mlp, mlp_ch, memory_order_relaxed);
        if (u0 >= c->ff_pairs) break;
        rt_qd_fast_swiglu_range(c, L, c->nb_d, down_bias, u0, u0 + mlp_ch < c->ff_pairs ? u0 + mlp_ch : c->ff_pairs);
    }
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        atomic_store_explicit(&c->dyn_down, 0, memory_order_relaxed);
        if (atomic_load_explicit(&c->mlp_bad, memory_order_relaxed))
            atomic_store_explicit(&c->step_bad, true, memory_order_relaxed);
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    if (atomic_load_explicit(&c->step_bad, memory_order_acquire)) return false;

    for (;;) {
        int64_t u0 = atomic_fetch_add_explicit(&c->dyn_down, ch_dn, memory_order_relaxed);
        if (u0 >= pq) break;
        rt_qd_fast_proj_add_range(c->tier, L->mode, L->fd, c->b.mlp, c->b.qa_ff, c->b.da_ff, c->b.corr_ff,
                                  L->qw_d, L->sc_d, c->nb_ff, d, c->b.r, c->b.x, u0, u0 + ch_dn < pq ? u0 + ch_dn : pq);
    }
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        atomic_store_explicit(li + 1 < sp->n_layers ? &c->dyn_qkv : &c->dyn_lm, 0, memory_order_relaxed);
        int lm_nm = sp->lm_mode == 0 ? 0 : (sp->lm_mode == 3 ? 2 : 1);
        bool ok = (li + 1 < sp->n_layers)
            ? rt_qd_norm_prep(c, c->b.x, sp->layers[li + 1].norm1_w, sp->layers[li + 1].mode, sp->layers[li + 1].fq)
            : rt_qd_norm_prep(c, c->b.x, sp->final_norm_w, lm_nm, sp->lm_fmt);
        if (!ok) atomic_store_explicit(&c->step_bad, true, memory_order_relaxed);
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    return !atomic_load_explicit(&c->step_bad, memory_order_acquire);
}

static void rt_qd_llama_fast_worker(void *arg, int tid, int nt) {
    RtQdFastCtx *c = (RtQdFastCtx *)arg;
    const RtQdLlamaSpec *sp = c->sp;
    const int64_t d = sp->d, hd = sp->hd, lm_pairs = rt_qd_alloc_panels(sp->v) / 2;
    uint32_t sense = 0u;
    float stack_acc[256];
    float *att_acc = c->b.attn_scratch ? (c->b.attn_scratch + (size_t)tid * (size_t)hd) : stack_acc;
    double *att_f64 = c->b.attn_scratch_f64 ? (c->b.attn_scratch_f64 + (size_t)tid * (size_t)hd) : NULL;
    const int64_t meta_bytes = (c->meta_width + 4) * 4;

    for (int64_t step = 0; step < c->n_steps; ++step) {
        const int sidx = (int)(step & 1);
        if (rt_qd_barrier_arrive(&c->bar, nt, &sense)) {
            atomic_store_explicit(&c->step_stop[sidx], false, memory_order_relaxed);
            atomic_store_explicit(&c->step_bad, false, memory_order_relaxed);
            if (!qdl_as_validate_step_meta((uint8_t *)&c->sctx, (int64_t)sizeof(c->sctx),
                                           (const uint8_t *)(const void *)c->meta, meta_bytes)) {
                c->fallback_to_plan = true;
                atomic_store_explicit(&c->step_stop[sidx], true, memory_order_relaxed);
            } else {
                c->cur_tok = c->sctx.cur_tok; c->cur_pos = c->sctx.cur_pos;
                c->cur_page = c->sctx.cur_page; c->cur_off = c->sctx.cur_off;
                c->cos_row = sp->cos_tab + c->cur_pos * hd; c->sin_row = sp->sin_tab + c->cur_pos * hd;
                c->kv_slot_off = (size_t)c->cur_page * (size_t)sp->nk * c->kv_stride + (size_t)c->cur_off * (size_t)hd;
                rt_qd_fast_kv_undo(c, false);
                if (sp->emb_is_q) rt_qd_dequant_row(sp->emb_fmt, sp->emb_qw, sp->emb_sc, c->nb_d, c->cur_tok, c->b.x);
                else memcpy(c->b.x, sp->emb_fp + c->cur_tok * d, (size_t)d * sizeof(float));
                if (!rt_qd_norm_prep(c, c->b.x, sp->layers[0].norm1_w, sp->layers[0].mode, sp->layers[0].fq)) {
                    c->fallback_to_plan = true;
                    atomic_store_explicit(&c->step_stop[sidx], true, memory_order_relaxed);
                }
                atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
            }
            rt_qd_barrier_release(&c->bar, nt, sense);
        }
        if (atomic_load_explicit(&c->step_stop[sidx], memory_order_acquire)) break;

        for (int li = 0; li < sp->n_layers; ++li)
            if (!rt_qd_fast_run_layer(c, li, tid, nt, &sense, att_acc, att_f64)) break;
        if (atomic_load_explicit(&c->step_bad, memory_order_acquire)) {
            if (rt_qd_barrier_arrive(&c->bar, nt, &sense)) {
                rt_qd_fast_kv_undo(c, true);
                c->fallback_to_plan = true;
                rt_qd_barrier_release(&c->bar, nt, sense);
            }
            break;
        }
        int64_t lm_chunk = lm_pairs >= (int64_t)nt * 32 ? 4 : (sp->lm_mode == 3 ? 2 : 1);
        for (;;) {
            int64_t u0 = atomic_fetch_add_explicit(&c->dyn_lm, lm_chunk, memory_order_relaxed);
            if (u0 >= lm_pairs) break;
            rt_qd_fast_lm_range(c, c->nb_d, u0, u0 + lm_chunk < lm_pairs ? u0 + lm_chunk : lm_pairs);
        }
        if (rt_qd_barrier_arrive(&c->bar, nt, &sense)) {
            float bv = -FLT_MAX, lsum = 0.0f;
            int64_t bi = -1;
            bool bad = false;
            rt_qd_exact_f32_probe(c->b.logits, sp->v, &bv, &bi, &lsum, &bad);
            if (bad || bi < 0 || !isfinite(lsum) || !isfinite(bv)) {
                c->out_status = 2;
                atomic_store_explicit(&c->step_stop[sidx], true, memory_order_relaxed);
            } else {
                c->out_toks[c->out_count++] = bi;
                c->sctx.bi = bi; c->sctx.step = step; c->sctx.n_steps = c->n_steps;
                c->sctx.n_stop = c->n_stop; c->sctx.use_meta_pos = 0;
                int64_t st_rc = qdl_as_advance_step_meta((uint8_t *)&c->sctx, (int64_t)sizeof(c->sctx),
                                                         (uint8_t *)(void *)c->meta, meta_bytes,
                                                         c->stop_set, 1040);
                if (st_rc >= 0) {
                    c->out_status = (int)st_rc;
                    atomic_store_explicit(&c->step_stop[sidx], true, memory_order_relaxed);
                }
            }
            rt_qd_barrier_release(&c->bar, nt, sense);
        }
        if (atomic_load_explicit(&c->step_stop[sidx], memory_order_acquire)) break;
    }
}

static bool rt_qd_try_llama_fast(RtState *st, int fd, uint64_t req_id, const RtCompiledPlan *plan,
                                 int64_t n_steps, int64_t bs, uint64_t meta_h, const uint64_t *kv_hs,
                                 int64_t n_kv, const uint8_t *stop_set, int64_t n_stop,
                                 int64_t **pref_toks_out, int64_t *pref_count_out) {
    *pref_toks_out = NULL; *pref_count_out = 0;
    const char *qd_dis = getenv("ALIEN_ML_QD_DISABLE_FAST");
    if (qd_dis && qd_dis[0] == '1') return false;
    RtSlot *meta = rt_lookup_handle(st, meta_h);
    if (!meta || meta->dtype != DT_I32 || meta->numel < 5 || meta->is_cuda ||
        meta->is_mmap || meta->is_kv_pool || !meta->host_ptr)
        return false;
    RtQdLlamaSpec *sp = (RtQdLlamaSpec *)malloc(sizeof(*sp));
    if (!sp) return false;
    if (!rt_qd_match_llama_plan(st, plan, bs, meta->numel, kv_hs, n_kv, sp)) { free(sp); return false; }
    rt_pool_init(&st->pool);
    RtQdlWsPlan ws = {
        .n_layers = sp->n_layers, .d = sp->d, .ff = sp->ff, .kw = sp->kw,
        .hd = sp->hd, .v = sp->v, .n_steps = n_steps,
        .pool_nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1,
        .max_slot_bytes = (int64_t)RT_MAX_SLOT_BYTES
    };
    if (!qdl_as_plan_workspace((uint8_t *)&ws, (int64_t)sizeof(ws))) { free(sp); return false; }
    RtQdFastCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    void *ws_raw = NULL;
    int64_t *out_toks = (int64_t *)malloc((size_t)n_steps * sizeof(int64_t));
    char *payload = (char *)malloc((size_t)ws.plen);
    if (!out_toks || !payload || posix_memalign(&ws_raw, 64, (size_t)ws.total) != 0 || !ws_raw ||
        !qdl_as_bind_ws((int64_t)(uintptr_t)ws_raw, (const uint8_t *)&ws, (int64_t)sizeof(ws),
                        (uint8_t *)&ctx.b, (int64_t)sizeof(ctx.b))) {
        free(payload); free(out_toks); free(ws_raw); free(sp); return false;
    }
    ctx.sp = sp; ctx.tier = rt_qd_tier(); ctx.meta = (int32_t *)meta->host_ptr;
    ctx.meta_width = meta->numel - 4; ctx.n_steps = n_steps; ctx.stop_set = stop_set; ctx.n_stop = n_stop;
    ctx.out_toks = out_toks;
    ctx.nb_d = sp->d / RT_QD_QK; ctx.nb_ff = sp->ff / RT_QD_QK;
    ctx.pq = rt_qd_alloc_panels(sp->d) / 2; ctx.pk = rt_qd_alloc_panels(sp->kw) / 2;
    ctx.qkv_tot = ctx.pq + 2 * ctx.pk; ctx.ff_pairs = rt_qd_alloc_panels(sp->ff) / 2;
    ctx.kv_stride = (size_t)bs * (size_t)sp->hd;
    ctx.sctx = (RtQdlStepCtx){
        .v = sp->v, .n_pos = sp->n_pos, .width = sp->width,
        .meta_width = ctx.meta_width, .bs = bs, .min_blocks = sp->min_num_blocks
    };
    atomic_init(&ctx.bar.arrived, 0); atomic_init(&ctx.bar.gen, 0u); atomic_init(&ctx.bar.waiters, 0u);
    atomic_init(&ctx.step_stop[0], false); atomic_init(&ctx.step_stop[1], false); atomic_init(&ctx.step_bad, false);

    rt_pool_run(&st->pool, (int)ws.nt, rt_qd_llama_fast_worker, &ctx);

    if (ctx.fallback_to_plan) {
        if (ctx.out_count > 0) { *pref_toks_out = out_toks; *pref_count_out = ctx.out_count; }
        else free(out_toks);
        free(payload); free(ws_raw); free(sp);
        return false;
    }
    st->qd_fast_hits++;
    if (qdl_as_format_greedy_reply((uint8_t *)payload, ws.plen, (const uint8_t *)out_toks,
                                   ctx.out_count * 8, ctx.out_status, ctx.out_count) >= 0)
        send_ok(fd, req_id, payload);
    else
        send_err(fd, req_id, 0, "ERR_INTERNAL", "PLAN_DECODE_GREEDY reply format overflow");
    free(payload); free(out_toks); free(ws_raw); free(sp);
    return true;
}

RT_NOINLINE static void rt_qd_plan_decode_greedy(RtState *st, int fd, uint64_t req_id, char **toks, int ntoks) {
    int64_t n_steps = 0, bs = 0, n_kv = 0, n_stop = 0;
    uint64_t meta_h = 0;
    if (ntoks < 9 || !rt_parse_i64(toks[4], &n_steps) || !rt_parse_i64(toks[5], &bs) || !rt_parse_u64(toks[6], &meta_h) ||
        !rt_parse_i64(toks[7], &n_kv) || n_kv < 0 || n_kv > RT_PLAN_MAX_IO - 1 || ntoks < 9 + (int)n_kv ||
        !rt_parse_i64(toks[8 + n_kv], &n_stop) ||
        !qdl_as_validate_greedy_args(n_steps, bs, n_kv, n_stop, ntoks, RT_PLAN_MAX_IO)) {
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
    uint8_t stop_set[1040];
    if (!qdl_as_build_stop_set((const uint8_t *)stops, n_stop * 8, stop_set, (int64_t)sizeof(stop_set), n_stop)) {
        send_err(fd, req_id, 0, "ERR_INTERNAL", "PLAN_DECODE_GREEDY stop-set build failed");
        return;
    }
    uint64_t kv_hs[RT_PLAN_MAX_IO];
    bool kv_parsed = true;
    for (int64_t i = 0; i < n_kv; ++i)
        if (!rt_parse_u64(toks[8 + i], &kv_hs[i])) kv_parsed = false;
    int64_t *pref_toks = NULL, pref_count = 0;
    if (kv_parsed && rt_qd_try_llama_fast(st, fd, req_id, plan, n_steps, bs, meta_h, kv_hs, n_kv, stop_set, n_stop,
                                          &pref_toks, &pref_count))
        return;

    RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
    if (!ds) {
        free(pref_toks);
        send_err(fd, req_id, 0, "ERR_OOM", "PLAN_DECODE_GREEDY dispatch scratch allocation failed");
        return;
    }
    char **ptoks = ds->qd_ptoks, ni_buf[24];
    snprintf(ni_buf, sizeof(ni_buf), "%" PRId64, n_kv + 1);
    ptoks[0] = toks[0]; ptoks[1] = toks[1]; ptoks[2] = (char *)"PLAN_RUN"; ptoks[3] = toks[3];
    ptoks[4] = ni_buf; ptoks[5] = toks[6];
    for (int64_t i = 0; i < n_kv; ++i) ptoks[6 + i] = toks[8 + i];
    ptoks[6 + n_kv] = (char *)"0";
    int pn = 7 + (int)n_kv;
    int64_t *out_toks = (int64_t *)malloc((size_t)n_steps * sizeof(int64_t));
    size_t plen = (size_t)n_steps * 24u + 64u;
    char *payload = (char *)malloc(plen);
    const char *ec = NULL, *em = NULL;
    if (!out_toks || !payload) { free(pref_toks); ec = "OOM"; em = "PLAN_DECODE_GREEDY reply buffer"; goto done; }
    int64_t count = pref_count < n_steps ? pref_count : n_steps;
    if (count > 0 && pref_toks) memcpy(out_toks, pref_toks, (size_t)count * sizeof(int64_t));
    free(pref_toks);
    int status = 0;
    char resp[1024];
    for (int64_t step = count; step < n_steps; ++step) {
        RtSlot *meta = rt_lookup_handle(st, meta_h);
        if (!meta || meta->dtype != DT_I32 || meta->numel < 5 || meta->is_cuda || !meta->host_ptr) {
            ec = "ERR_STALE_HANDLE"; em = "PLAN_DECODE_GREEDY metadata must be live i32 [>= 5]"; goto done;
        }
        if (meta->is_mmap || meta->is_kv_pool) {
            ec = "ERR_INVALID_ARG"; em = "PLAN_DECODE_GREEDY metadata cannot be mmap or kv_pool"; goto done;
        }
        RtQdCaptureSave sv;
        (void)rt_qd_capture_swap(st, &sv, resp, sizeof(resp) - 1);
        handle_plan_run(st, fd, req_id, ptoks, pn);
        size_t rn = rt_qd_capture_swap(st, &sv, NULL, 0);
        resp[rn] = '\0';
        RtQdlRespOut ro = {0};
        int64_t rk = qdl_as_parse_plan_resp((const uint8_t *)resp, (int64_t)rn, (uint8_t *)&ro, (int64_t)sizeof(ro));
        if (rk != 1) {
            if (ro.keep_len > 0 && strncmp(resp, "OK ", 3) == 0) {
                resp[ro.keep_len] = '\0';
                int nt = split_ws(resp, ds->qd_rt, RT_PLAN_MAX_IO + 3);
                for (int i = 2; i < nt; ++i) {
                    uint64_t h = 0;
                    if (rt_parse_u64(ds->qd_rt[i], &h) && rt_lookup_handle(st, h))
                        rt_free_slot_idx(st, rt_handle_slot(h));
                }
            }
            if (rk == 2) { resp[ro.keep_len] = '\n'; (void)send_all(fd, resp, (size_t)ro.keep_len + 1u); }
            else { ec = "ERR_INTERNAL"; em = "PLAN_DECODE_GREEDY: plan must return [probe, logits]"; }
            goto done;
        }
        uint64_t hp = (uint64_t)ro.hp, hl = (uint64_t)ro.hl;
        RtSlot *ps = rt_lookup_handle(st, hp);
        uint32_t u0 = 0x7FC00000u, u1 = 0x7FC00000u;
        if (ps && ps->dtype == DT_F32 && ps->numel == 2 && ps->host_ptr) {
            memcpy(&u0, ps->host_ptr, 4);
            memcpy(&u1, (const uint8_t *)ps->host_ptr + 4, 4);
        }
        if (rt_lookup_handle(st, hp)) rt_free_slot_idx(st, rt_handle_slot(hp));
        if (rt_lookup_handle(st, hl)) rt_free_slot_idx(st, rt_handle_slot(hl));
        int64_t tok = qdl_as_decode_probe_f32((int64_t)u0, (int64_t)u1);
        if (tok < 0) { status = 2; break; }
        out_toks[count++] = tok;
        RtQdlStepCtx sctx = {
            .meta_width = meta->numel - 4, .bs = bs, .step = step,
            .n_steps = n_steps, .n_stop = n_stop, .bi = tok, .use_meta_pos = 1
        };
        int64_t st_rc = qdl_as_advance_step_meta((uint8_t *)&sctx, (int64_t)sizeof(sctx),
                                                 (uint8_t *)meta->host_ptr, meta->numel * 4,
                                                 stop_set, (int64_t)sizeof(stop_set));
        if (st_rc >= 0) { status = (int)st_rc; break; }
    }
    if (qdl_as_format_greedy_reply((uint8_t *)payload, (int64_t)plen, (const uint8_t *)out_toks,
                                   count * 8, status, count) >= 0)
        send_ok(fd, req_id, payload);
    else { ec = "ERR_INTERNAL"; em = "PLAN_DECODE_GREEDY reply format overflow"; }
done:
    if (ec) send_err(fd, req_id, 0, ec, em);
    free(payload); free(out_toks);
}

#if defined(__clang__)
#pragma float_control(pop)
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

#endif /* ALIEN_ML_RT_QDECODE_LOOP_H */
