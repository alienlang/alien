#ifndef ALIEN_ML_RT_QDECODE_LOOP_H
#define ALIEN_ML_RT_QDECODE_LOOP_H
/* In-daemon greedy decode over static plans (ml.static_plan): structural validation (35-op quant &
 * 32-op BF16 wpack), workspace layout, step metadata/stop-set, chunk schedule, LM probe merge,
 * neg-cache, RPC I/O, and KV undo copy live in Typed Alien-S (ext/ml/kernels/rt_qdecode_loop_leaves.aln). */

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

/* n1_h/n2_h/fn_h = RMSNorm (invd, eps, weight) handles; proj_h/proj_n feed qdl_as_layer_proj_table. */
typedef struct {
    int64_t li, mode, fq, fo, fg, fd, attn_scale_u32, sc_dt;
    int64_t n1_h[3], n2_h[3], proj_h[14], proj_n[10];
} RtQdlLayerOut;

typedef struct {
    int64_t fn_h[3], lm_mode, lm_fmt, lm_w_h, lm_s_h;
    int64_t lm_wn, lm_sn, lm_w_dt, lm_s_dt, sneg_h, sfloor_h;
} RtQdlTailOut;

/* One projection: weight/scale handles and element counts, then its (n, k) shape. */
typedef struct {
    int64_t hw, hs, wn, sn, n, k;
} RtQdlProj;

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

/* Work-stealing chunk per phase; once fewer than *_tail units remain, claims shrink to the tail chunk. */
typedef struct {
    int64_t ch, ch_dn, tail, mlp_ch, mlp_tail, lm_ch, lm_tail;
} RtQdlSched;

/* K-blocks of d/ff and 32-column pair counts of Q, K (= V), QKV and gate/up; kv_stride = f32s per KV head. */
typedef struct {
    int64_t nb_d, nb_ff, pq, pk, qkv_tot, ff_pairs, kv_stride;
} RtQdlDims;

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
_Static_assert(sizeof(RtQdlPlanHdr) == 248 && offsetof(RtQdlPlanHdr, nl) == 88 &&
               offsetof(RtQdlPlanHdr, emb_s_h) == 240, "RtQdlPlanHdr layout mismatch");
_Static_assert(sizeof(RtQdlLayerOut) == 304 && offsetof(RtQdlLayerOut, n1_h) == 64 &&
               offsetof(RtQdlLayerOut, proj_n) == 224, "RtQdlLayerOut layout mismatch");
_Static_assert(sizeof(RtQdlTailOut) == 104 && offsetof(RtQdlTailOut, lm_mode) == 24 &&
               offsetof(RtQdlTailOut, sfloor_h) == 96, "RtQdlTailOut layout mismatch");
_Static_assert(sizeof(RtQdlWsPlan) == 256 && offsetof(RtQdlWsPlan, off_x) == 96 &&
               offsetof(RtQdlWsPlan, has_attn_f64) == 248, "RtQdlWsPlan layout mismatch");
_Static_assert(sizeof(RtQdlStepCtx) == 128 && offsetof(RtQdlStepCtx, cur_tok) == 56 &&
               offsetof(RtQdlStepCtx, use_meta_pos) == 120, "RtQdlStepCtx layout mismatch");
_Static_assert(sizeof(RtQdlRespOut) == 32 && sizeof(RtQdlSched) == 56 && sizeof(RtQdlDims) == 56 &&
               sizeof(RtQdlProj) == 48, "leaf output layout mismatch");

/* (pointer, length) of object X as passed to a (slice u8) leaf parameter. */
#define RT_QDL_BUF(X) (uint8_t *)(void *)&(X), (int64_t)sizeof(X)

#ifdef ALIEN_ML_HAVE_QDECODE_LEAVES
extern int64_t qdl_as_match_plan_hdr(uint8_t *hdr, int64_t hdr_len, const uint8_t *ops, int64_t ops_len);
extern int64_t qdl_as_check_kv_unique(const uint8_t *slot_ids, int64_t ids_len, uint8_t *seen, int64_t seen_len,
                                      int64_t n_kv);
extern int64_t qdl_as_match_layer(const uint8_t *hdr, int64_t hdr_len, const uint8_t *ops, int64_t ops_len,
                                  uint8_t *out, int64_t out_len);
extern int64_t qdl_as_match_tail(const uint8_t *hdr, int64_t hdr_len, const uint8_t *ops, int64_t ops_len,
                                 uint8_t *out, int64_t out_len);
extern int64_t qdl_as_layer_proj_table(const uint8_t *hdr, int64_t hdr_len, const uint8_t *lo, int64_t lo_len,
                                       uint8_t *out, int64_t out_len);
extern int64_t qdl_as_check_neg_table(const uint8_t *neg_f32, int64_t neg_len, int64_t v);
extern int64_t qdl_as_neg_cache_op(uint8_t *cache, int64_t cache_len, const uint8_t *key, int64_t key_len,
                                   int64_t insert);
extern int64_t qdl_as_plan_workspace(uint8_t *pl, int64_t pl_len);
extern int64_t qdl_as_bind_ws(int64_t base, const uint8_t *pl, int64_t pl_len, uint8_t *bufs, int64_t bufs_len);
extern int64_t qdl_as_init_fast_dims(int64_t d, int64_t ff, int64_t kw, int64_t hd, int64_t bs,
                                     uint8_t *out, int64_t out_len);
extern int64_t qdl_as_layer_sched(int64_t mode, int64_t pq, int64_t ff_pairs, int64_t lm_pairs, int64_t nt,
                                  uint8_t *out, int64_t out_len);
extern int64_t qdl_as_qkv_subranges(int64_t pq, int64_t pk, int64_t u0, int64_t u1, uint8_t *out, int64_t out_len);
extern int64_t qdl_as_merge_lm_probes(const uint8_t *probes, int64_t probes_len, int64_t nt, int64_t v);
extern int64_t qdl_as_validate_step_meta(uint8_t *ctx, int64_t ctx_len, const uint8_t *meta, int64_t meta_len);
extern int64_t qdl_as_build_stop_set(const uint8_t *stops, int64_t stops_len, uint8_t *sset, int64_t sset_len,
                                     int64_t n_stop);
extern int64_t qdl_as_advance_step_meta(uint8_t *ctx, int64_t ctx_len, uint8_t *meta, int64_t meta_len,
                                        const uint8_t *sset, int64_t sset_len);
extern int64_t qdl_as_validate_greedy_args(int64_t n_steps, int64_t bs, int64_t n_kv, int64_t n_stop, int64_t ntoks,
                                           int64_t max_io);
extern int64_t qdl_as_decode_probe_f32(int64_t v0_u32, int64_t v1_u32);
extern int64_t qdl_as_parse_plan_resp(const uint8_t *resp, int64_t resp_len, uint8_t *out, int64_t out_len);
extern int64_t qdl_as_format_greedy_reply(uint8_t *out, int64_t out_len, const uint8_t *toks, int64_t toks_len,
                                          int64_t status, int64_t count);
extern int64_t qdl_as_kv_plane_copy(uint32_t *pool, uint32_t *undo, int64_t nk, int64_t hd, int64_t stride_elems,
                                    int64_t restore);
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
#define RT_QD_STOP_SET_BYTES 1040
#define RT_QD_STORE(A, V) atomic_store_explicit((A), (V), memory_order_relaxed)
#define RT_QD_LOAD(A) atomic_load_explicit((A), memory_order_acquire)

typedef struct {
    const float *norm1_w, *norm2_w;
    uint8_t mode; /* 0 = ggml_q8_0/q4_0, 1 = q4_g32, 2 = CPU_WPACK bf16 */
    RtQdFmt fq, fo, fg, fd;
    const uint8_t *qw[7]; /* Q, K, V, O, gate, up, down */
    const void *sc[7];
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

/* Split-phase reusable barrier: exactly one worker receives true from arrive and MUST call release
 * on every path; non-last workers register waiters before re-checking gen (seq_cst) to avoid lost wakes. */
static inline bool rt_qd_barrier_arrive(RtLvBar *b, int nt, uint32_t *local_gen) {
    if (nt <= 1) return true;
    uint32_t next = *local_gen + 1u;
    *local_gen = next;
    if (atomic_fetch_add_explicit(&b->arrived, 1, memory_order_acq_rel) == nt - 1) return true;
    for (int spin = 0; spin < 32768; ++spin) {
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

static inline void rt_qd_barrier_release(RtLvBar *b, int nt, uint32_t local_gen) {
    if (nt <= 1) return;
    atomic_store_explicit(&b->arrived, 0, memory_order_relaxed);
    atomic_store_explicit(&b->gen, local_gen, memory_order_seq_cst);
    if (__builtin_expect(atomic_load_explicit(&b->waiters, memory_order_seq_cst) != 0u, 0))
        rt_pool_futex_wake(&b->gen, INT_MAX);
}

/* Resolves RMSNorm (invd, eps, weight) handles h and verifies invd/eps match the reference pair. */
static inline bool rt_qd_res_norm(RtState *st, const int64_t h[3], int64_t d, bool set_ref, float *invd0, float *eps0,
                                  const float **out_w) {
    const RtSlot *si = rt_lv_slot(st, h[0], DT_F32, 1), *se = rt_lv_slot(st, h[1], DT_F32, 1);
    const RtSlot *sw = rt_lv_slot(st, h[2], DT_F32, d);
    if (!si || !se || !sw) return false;
    float iv = *(const float *)si->host_ptr, ep = *(const float *)se->host_ptr;
    if (set_ref) { *invd0 = iv; *eps0 = ep; }
    else if (iv != *invd0 || ep != *eps0) return false;
    *out_w = (const float *)sw->host_ptr;
    return true;
}

/* Resolves one quantized (mode < 2) or CPU_WPACK bf16 (mode == 2) projection into host pointers. */
static inline bool rt_qd_res_proj(RtState *st, int64_t mode, RtDtype sdt, const RtQdlProj *p,
                                  const uint8_t **ow, const void **os) {
    const RtSlot *sw = rt_lv_slot(st, p->hw, mode == 2 ? DT_F32 : DT_U8, p->wn), *ss = NULL;
    *ow = NULL;
    if (!sw) return false;
    if (mode == 2) {
        *ow = rt_wpack_lookup(st, sw, RT_WPACK_BF16, p->n, p->k, NULL, NULL);
    } else if ((ss = rt_lv_slot(st, p->hs, sdt, p->sn))) {
        *ow = (const uint8_t *)sw->host_ptr;
    }
    *os = ss ? ss->host_ptr : NULL;
    return *ow != NULL;
}

static pthread_mutex_t g_rt_qd_neg_mu = PTHREAD_MUTEX_INITIALIZER;
static int64_t g_rt_qd_neg_cache[25];

static int64_t rt_qd_neg_cache_call(const int64_t *key, int64_t ins) {
    pthread_mutex_lock(&g_rt_qd_neg_mu);
    int64_t r = qdl_as_neg_cache_op(RT_QDL_BUF(g_rt_qd_neg_cache), (const uint8_t *)key, 48, ins);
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

/* Thin C shell over qdl_as_match_* leaves: Alien-S checks the structure, C resolves host pointers into zeroed sp. */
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
    if (!qdl_as_match_plan_hdr(RT_QDL_BUF(hdr), ops_b, ops_len)) return false;
    const RtSlot *scos = rt_lv_slot(st, hdr.scos_h, DT_F64, hdr.np_hd);
    const RtSlot *ssin = rt_lv_slot(st, hdr.ssin_h, DT_F64, hdr.np_hd);
    if (!scos || !ssin) return false;
    const bool eq = hdr.emb_is_q != 0;
    const RtSlot *ew = rt_lv_slot(st, hdr.emb_w_h, eq ? DT_U8 : DT_F32, hdr.ew_n);
    const RtSlot *es = eq ? rt_lv_slot(st, hdr.emb_s_h, DT_F16, hdr.es_n) : NULL;
    if (!ew || (eq && !es)) return false;
    sp->emb_is_q = eq; sp->emb_fmt = (RtQdFmt)hdr.emb_fmt;
    if (eq) { sp->emb_qw = (const uint8_t *)ew->host_ptr; sp->emb_sc = (const uint16_t *)es->host_ptr; }
    else sp->emb_fp = (const float *)ew->host_ptr;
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
    if (!qdl_as_check_kv_unique((const uint8_t *)kv_slots, n_kv * 8, RT_QDL_BUF(kv_bits), n_kv)) return false;
    sp->n_layers = (int)hdr.nl; sp->d = hdr.d; sp->ff = hdr.ff; sp->nh = hdr.nh; sp->nk = hdr.nk;
    sp->hd = hdr.hd; sp->kw = hdr.kw; sp->v = hdr.v; sp->n_pos = hdr.n_pos; sp->width = hdr.width;
    sp->bs = bs; sp->min_num_blocks = blks0;
    sp->cos_tab = (const double *)scos->host_ptr; sp->sin_tab = (const double *)ssin->host_ptr;
    float invd0 = 0.0f, eps0 = 0.0f;
    for (int li = 0; li < sp->n_layers; ++li) {
        RtQdlLayerOut lo = { .li = li };
        RtQdlProj pt[7];
        RtQdLlamaLayer *L = &sp->layers[li];
        const RtSlot *kp = rt_lookup_handle(st, kv_hs[2 * li]), *vp = rt_lookup_handle(st, kv_hs[2 * li + 1]);
        if (!kp || !vp || !qdl_as_match_layer(RT_QDL_BUF(hdr), ops_b, ops_len, RT_QDL_BUF(lo)) ||
            !qdl_as_layer_proj_table(RT_QDL_BUF(hdr), RT_QDL_BUF(lo), RT_QDL_BUF(pt)) ||
            !rt_qd_res_norm(st, lo.n1_h, hdr.d, li == 0, &invd0, &eps0, &L->norm1_w) ||
            !rt_qd_res_norm(st, lo.n2_h, hdr.d, false, &invd0, &eps0, &L->norm2_w))
            return false;
        for (int p = 0; p < 7; ++p)
            if (!rt_qd_res_proj(st, lo.mode, (RtDtype)lo.sc_dt, &pt[p], &L->qw[p], &L->sc[p])) return false;
        L->mode = (uint8_t)lo.mode;
        L->fq = (RtQdFmt)lo.fq; L->fo = (RtQdFmt)lo.fo; L->fg = (RtQdFmt)lo.fg; L->fd = (RtQdFmt)lo.fd;
        L->k_pool = (float *)kp->host_ptr; L->v_pool = (float *)vp->host_ptr;
        uint32_t asu = (uint32_t)lo.attn_scale_u32;
        memcpy(&L->attn_scale, &asu, 4);
    }
    RtQdlTailOut to = {0};
    if (!qdl_as_match_tail(RT_QDL_BUF(hdr), ops_b, ops_len, RT_QDL_BUF(to)) ||
        !rt_qd_res_norm(st, to.fn_h, hdr.d, false, &invd0, &eps0, &sp->final_norm_w))
        return false;
    sp->lm_mode = (int)to.lm_mode; sp->lm_fmt = (RtQdFmt)to.lm_fmt;
    if (to.lm_mode == 1) {
        const RtSlot *slm = rt_lv_slot(st, to.lm_w_h, DT_F32, to.lm_wn);
        if (!slm) return false;
        sp->lm_fp = (const float *)slm->host_ptr;
        if (rt_wpack_bf16_supported()) sp->lm_qw = rt_wpack_lookup(st, slm, RT_WPACK_BF16, hdr.v, hdr.d, NULL, NULL);
        if (sp->lm_qw) sp->lm_mode = 3;
    } else {
        const void *sc_v = NULL;
        const RtQdlProj lm = { to.lm_w_h, to.lm_s_h, to.lm_wn, to.lm_sn, 0, 0 };
        if (!rt_qd_res_proj(st, 0, (RtDtype)to.lm_s_dt, &lm, &sp->lm_qw, &sc_v)) return false;
        if (to.lm_mode == 0) sp->lm_sc = (const uint16_t *)sc_v;
        else sp->lm_sc_f32 = (const float *)sc_v;
    }
    const RtSlot *sneg = rt_lv_slot(st, to.sneg_h, DT_F32, hdr.v);
    const RtSlot *sfloor = rt_lv_slot(st, to.sfloor_h, DT_F32, 1);
    if (!sneg || !sfloor || *(const float *)sfloor->host_ptr != -1073741824.0f ||
        !rt_qd_check_neg_cached(st, to.sneg_h, sneg, hdr.v))
        return false;
    sp->invd = invd0; sp->eps = eps0;
    return true;
}

/* Quantized activation row: int8 blocks q with per-block scale d and bias correction corr. BF16 rows keep uint16_t
 * values in q and leave d/corr unused. */
typedef struct {
    int8_t *q;
    float *d;
    int32_t *corr;
} RtQdRow;

/* Computes w (1 or 2) adjacent 32-column pairs starting at pair p into out. */
static inline void rt_qd_fast_pairs(RtQdTier tier, RtQdFmt f, const RtQdRow *a, const uint8_t *qw, const uint16_t *sc,
                                    int64_t nb, int64_t p, int64_t w, float *out) {
    for (int64_t e = p + w; p < e; ++p, out += 32) {
#if RT_QD_HAVE_VNNI512
        if (tier == RT_QD_TIER_VNNI512) {
            const int64_t b0 = p * nb * 2;
            rt_qd_gemv2_vnni_ex(f, a->q, a->d, a->corr, qw + b0 * rt_qd_panel_block_bytes(f), sc + b0 * RT_QD_NR, nb,
                                out, p + 1 < e);
            continue;
        }
#endif
        rt_qd_tile(tier, f, a->q, nb * RT_QD_QK, a->d, a->corr, qw, sc, nb, 2 * p, 1, out);
    }
}

/* Streams pairs [p0, p1) of a quantized matrix (n valid rows) into dst, handling tail clipping cleanly. */
static inline void rt_qd_fast_mat_pairs(RtQdTier tier, RtQdFmt f, const RtQdRow *a, const uint8_t *qw,
                                        const uint16_t *sc, int64_t nb, int64_t n, int64_t p0, int64_t p1, float *dst) {
    float tmp[64];
    for (int64_t p = p0; p < p1; p += 2) {
        int64_t w = p + 2 <= p1 ? 2 : 1, c0 = p * 32, nc = n - c0;
        float *out = nc >= w * 32 ? dst + c0 : tmp;
        rt_qd_fast_pairs(tier, f, a, qw, sc, nb, p, w, out);
        if (out == tmp) memcpy(dst + c0, tmp, (size_t)nc * sizeof(float));
    }
}

#if RT_CPU_HAS_AVX512_BF16
/* Per-worker LM result read by qdl_as_merge_lm_probes: best logit and its token (-1 when idle), the largest |logit|,
 * and whether any logit was NaN or Inf. One cache line per worker. */
typedef struct {
    _Alignas(64) float best;
    float max_abs;
    int64_t bi, nonfin;
} RtQdLmProbe;
_Static_assert(sizeof(RtQdLmProbe) == 64 && offsetof(RtQdLmProbe, max_abs) == 4 && offsetof(RtQdLmProbe, bi) == 8 &&
               offsetof(RtQdLmProbe, nonfin) == 16, "RtQdLmProbe layout must match qdl_as_merge_lm_probes");

/* Running probe plus its vector state: pr.best broadcast to 16 lanes, and the per-lane |logit| maximum. */
typedef struct {
    RtQdLmProbe pr;
    __m512 vbest, vmax_abs;
} RtQdLmScan;

static inline void rt_qd_f32_to_bf16(const float *src, uint16_t *dst, int64_t n) {
    for (int64_t j = 0; j < n; j += 16)
        _mm256_storeu_si256((__m256i *)(void *)(dst + j), (__m256i)_mm512_cvtneps_pbh(_mm512_loadu_ps(src + j)));
}

/* Folds the logits of tokens [base, base + 16) selected by m into s. A worker claims ascending columns, so the strict
 * > keeps the lowest token on ties. */
static inline void rt_qd_lm_scan16(RtQdLmScan *s, __m512 v, __mmask16 m, int64_t base) {
    __m512i ax = _mm512_and_si512(_mm512_castps_si512(v), _mm512_set1_epi32(0x7FFFFFFF));
    if (__builtin_expect(_mm512_mask_cmpge_epu32_mask(m, ax, _mm512_set1_epi32(0x7F800000)) != 0, 0)) {
        s->pr.nonfin = 1;
        return;
    }
    s->vmax_abs = _mm512_mask_max_ps(s->vmax_abs, m, _mm512_castsi512_ps(ax), s->vmax_abs);
    unsigned gt = _mm512_mask_cmp_ps_mask(m, v, s->vbest, _CMP_GT_OQ);
    if (__builtin_expect(gt == 0, 1)) return;
    _Alignas(64) float lanes[16];
    _mm512_store_ps(lanes, v);
    for (; gt; gt &= gt - 1u) {
        int l = __builtin_ctz(gt);
        if (lanes[l] > s->pr.best) {
            s->pr.best = lanes[l];
            s->pr.bi = base + l;
        }
    }
    s->vbest = _mm512_set1_ps(s->pr.best);
}

/* M=1 kernel over np (1 or 2) packed 32-column panels w: accumulates vdpbf16ps in ascending K into out[2 * np].
 * kp is a multiple of 16 (the plan matcher requires d % 32 == ff % 32 == 0). Every 8 K pairs it prefetches one line
 * 64 pairs (8 KiB, two pages) ahead, running on into the panels nw claimed next (NULL when none). */
static inline __attribute__((always_inline)) void rt_qd_bf16_gemv(const uint16_t *a, const uint16_t *const w[2],
                                                                  const uint16_t *const nw[2], int np, int64_t kp,
                                                                  __m512 out[4]) {
    __m512 acc[4] = { _mm512_setzero_ps(), _mm512_setzero_ps(), _mm512_setzero_ps(), _mm512_setzero_ps() };
    for (int64_t k0 = 0; k0 < kp; k0 += 8) {
        const int64_t pf = k0 + 64;
        for (int j = 0; j < np; ++j) {
            if (pf < kp) _mm_prefetch((const char *)(w[j] + pf * 64), _MM_HINT_T0);
            else if (nw[j] && pf - kp < kp) _mm_prefetch((const char *)(nw[j] + (pf - kp) * 64), _MM_HINT_T0);
        }
        _Pragma("GCC unroll 4") for (int64_t k = k0; k < k0 + 8; ++k) {
            const __m512bh av = (__m512bh)_mm512_set1_epi32((int)rt_bf16_load_pair_u32(a + 2 * k));
            _Pragma("GCC unroll 4") for (int j = 0; j < 2 * np; ++j) {
                const uint16_t *wk = w[j >> 1] + k * 64 + (j & 1) * 32;
                acc[j] = _mm512_dpbf16_ps(acc[j], av, (__m512bh)_mm512_loadu_si512((const void *)wk));
            }
        }
    }
    _Pragma("GCC unroll 4") for (int j = 0; j < 2 * np; ++j) out[j] = acc[j];
}

/* dst = [res +] a @ W^T over 32-column panels [p0, p1) of an n-column BF16 pack; also feeds scan when non-NULL. */
static void rt_qd_bf16_stream(const RtQdRow *a, const uint8_t *qw, int64_t kp, int64_t n, int64_t p0, int64_t p1,
                              const float *res, float *dst, RtQdLmScan *scan) {
    const uint16_t *abf = (const uint16_t *)(const void *)a->q, *wp = (const uint16_t *)(const void *)qw;
    const int64_t ps = kp * 64;
    for (int64_t p = p0, np; p < p1; p += np) {
        const int64_t c0 = p * 32, nc = n - c0;
        np = p + 1 < p1 && nc >= 64 ? 2 : 1;
        const uint16_t *w[2] = { wp + p * ps, wp + (p + 1) * ps };
        const uint16_t *nw[2] = { p + np < p1 ? wp + (p + np) * ps : NULL,
                                  p + np + 1 < p1 ? wp + (p + np + 1) * ps : NULL };
        __m512 y[4];
        if (np == 2) rt_qd_bf16_gemv(abf, w, nw, 2, kp, y);
        else rt_qd_bf16_gemv(abf, w, nw, 1, kp, y);
        for (int64_t j = 0, c = c0; j < 2 * np && c < n; ++j, c += 16) {
            const __mmask16 m = n - c >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << (n - c)) - 1u);
            const __m512 v = res ? _mm512_add_ps(y[j], _mm512_maskz_loadu_ps(m, res + c)) : y[j];
            _mm512_mask_storeu_ps(dst + c, m, v);
            if (scan) rt_qd_lm_scan16(scan, v, m, c);
        }
    }
}
#endif

typedef struct {
    float *x, *h, *r, *q, *att, *k, *v, *mlp, *logits;
    RtQdRow row_d, row_ff;
    float *kv_undo, *attn_scratch;
    double *attn_scratch_f64;
} RtQdWsBufs;
_Static_assert(sizeof(void *) == 8 && sizeof(RtQdWsBufs) == 144 && offsetof(RtQdWsBufs, row_d) == 72 &&
               offsetof(RtQdWsBufs, kv_undo) == 120 && offsetof(RtQdWsBufs, attn_scratch_f64) == 136,
               "RtQdWsBufs layout must match qdl_as_bind_ws");

typedef struct {
    const RtQdLlamaSpec *sp;
    RtQdTier tier;
    int32_t *meta;
    const double *cos_row, *sin_row;
    const uint8_t *stop_set;
    int64_t *out_toks;
    int64_t meta_bytes, out_count, kv_slot_off;
    int out_status;
    bool fallback_to_plan;
    RtQdWsBufs b;
    RtQdlDims dm;
    RtQdlStepCtx sctx;
    _Alignas(64) _Atomic bool step_stop[2];
    _Alignas(64) _Atomic bool step_bad;
    RtLvBar bar;
    _Alignas(64) _Atomic int64_t dyn_qkv;
    _Alignas(64) _Atomic int64_t dyn_o;
    _Alignas(64) _Atomic int64_t dyn_mlp;
    _Alignas(64) _Atomic int64_t dyn_down;
    _Alignas(64) _Atomic int64_t dyn_lm;
    _Alignas(64) _Atomic bool mlp_bad;
#if RT_CPU_HAS_AVX512_BF16
    RtQdLmProbe lm_probe[RT_POOL_MAX_THREADS];
#endif
} RtQdFastCtx;

/* Claims the next [u0, u1) of tot units: ch at a time, or tail_ch once at most tail units remain. */
static inline bool rt_qd_dyn_claim(_Atomic int64_t *ctr, int64_t tot, int64_t ch, int64_t tail_ch, int64_t tail,
                                   int64_t *u0, int64_t *u1) {
    int64_t cur = atomic_load_explicit(ctr, memory_order_relaxed);
    if (cur >= tot) return false;
    if (tot - cur <= tail) ch = tail_ch;
    *u0 = atomic_fetch_add_explicit(ctr, ch, memory_order_relaxed);
    *u1 = *u0 + ch < tot ? *u0 + ch : tot;
    return *u0 < tot;
}

#if defined(__AVX512F__)
static inline void rt_qd_fast_q4g32_slice(const float *a, const uint8_t *qw, const void *sc,
                                          float *out, int64_t n, int64_t k, int64_t c0, int64_t c1) {
    RtQgemmTask qt = { .a = a, .qw = qw, .sw = (const float *)sc, .out = out, .mode = RT_QUANT_Q4_G32,
                       .impl = RT_QGEMM_IMPL_AVX512, .m = 1, .n = n, .k = k, .a_k_stride = k, .group_size = 32 };
    rt_qgemm_q4_g32_m1_avx512(&qt, c0, c1);
}
#endif

/* Runs 32-column pairs [p0, p1) of projection pi (index into qw/sc): Q/K/V write q/k/v, O writes r = x + o(att), and
 * down writes x = r + down(mlp). */
static void rt_qd_fast_proj(const RtQdFastCtx *c, const RtQdLlamaLayer *L, int pi, int64_t p0, int64_t p1) {
    const RtQdWsBufs *b = &c->b;
    const bool is_o = pi == 3, is_dn = pi == 6;
    const RtQdRow *a = is_dn ? &b->row_ff : &b->row_d;
    const RtQdFmt f = is_o ? L->fo : is_dn ? L->fd : L->fq;
    const float *res = is_o ? b->x : is_dn ? b->r : NULL;
    float *dst = is_o ? b->r : is_dn ? b->x : pi == 0 ? b->q : pi == 1 ? b->k : b->v;
    const int64_t nb = is_dn ? c->dm.nb_ff : c->dm.nb_d, n = pi == 1 || pi == 2 ? c->sp->kw : c->sp->d;
    if (L->mode == 2) {
#if RT_CPU_HAS_AVX512_BF16
        rt_qd_bf16_stream(a, L->qw[pi], nb * (RT_QD_QK / 2), n, p0, p1, res, dst, NULL);
#endif
        return;
    }
    const int64_t c0 = p0 * 32, c1 = p1 * 32 < n ? p1 * 32 : n;
    if (L->mode == 1) {
#if defined(__AVX512F__)
        const float *in = is_o ? b->att : is_dn ? b->mlp : b->h;
        rt_qd_fast_q4g32_slice(in, L->qw[pi], L->sc[pi], dst, n, nb * RT_QD_QK, c0, c1);
#endif
    } else {
        rt_qd_fast_mat_pairs(c->tier, f, a, L->qw[pi], (const uint16_t *)L->sc[pi], nb, n, p0, p1, dst);
    }
    if (!res) return;
    int64_t j = c0;
#if defined(__AVX512F__)
    for (; j + 16 <= c1; j += 16)
        _mm512_storeu_ps(dst + j, _mm512_add_ps(_mm512_loadu_ps(res + j), _mm512_loadu_ps(dst + j)));
#endif
    for (; j < c1; ++j) dst[j] = res[j] + dst[j];
}

static inline void rt_qd_swiglu_vec(const float *gbuf, const float *ubuf, float *dst, int64_t nc) {
    int64_t j = 0;
#if defined(__AVX512F__)
    for (; j + 16 <= nc; j += 16) {
        __m512 g = rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + j));
        _mm512_storeu_ps(dst + j, _mm512_mul_ps(g, _mm512_loadu_ps(ubuf + j)));
    }
#endif
    for (; j < nc; ++j) dst[j] = rt_silu_f32(gbuf[j]) * ubuf[j];
}

static void rt_qd_fast_swiglu_range(RtQdFastCtx *c, const RtQdLlamaLayer *L, int64_t u0, int64_t u1) {
    const int64_t nb_d = c->dm.nb_d;
    const uint8_t *wg = L->qw[4], *wu = L->qw[5];
    const RtQdRow *a = &c->b.row_d, *ff = &c->b.row_ff;
    float gbuf[64], ubuf[64], mbuf[64];
    if (L->mode == 1) {
#if defined(__AVX512F__)
        const int64_t d = c->sp->d;
        const float *scg = (const float *)L->sc[4], *scu = (const float *)L->sc[5];
        for (int64_t c0 = u0 * 32; c0 < u1 * 32; c0 += 32) {
            rt_qd_fast_q4g32_slice(c->b.h, wg + c0 * (d / 2), scg + c0 * nb_d, gbuf, 32, d, 0, 32);
            rt_qd_fast_q4g32_slice(c->b.h, wu + c0 * (d / 2), scu + c0 * nb_d, ubuf, 32, d, 0, 32);
            rt_qd_swiglu_vec(gbuf, ubuf, c->b.mlp + c0, 32);
        }
#endif
        return;
    }
    if (L->mode == 2) {
#if RT_CPU_HAS_AVX512_BF16
        const int64_t d = c->sp->d, ps = d * 32;
        const uint16_t *abf = (const uint16_t *)(const void *)a->q;
        const uint16_t *wgb = (const uint16_t *)(const void *)wg, *wub = (const uint16_t *)(const void *)wu;
        for (int64_t u = u0; u < u1; ++u) {
            const uint16_t *w[2] = { wgb + u * ps, wub + u * ps };
            const uint16_t *nw[2] = { u + 1 < u1 ? w[0] + ps : NULL, u + 1 < u1 ? w[1] + ps : NULL };
            __m512 y[4];
            rt_qd_bf16_gemv(abf, w, nw, 2, d / 2, y);
            __m512 lo = _mm512_mul_ps(rt_avx512_silu_ps(y[0]), y[2]), hi = _mm512_mul_ps(rt_avx512_silu_ps(y[1]), y[3]);
            _mm512_storeu_si512((void *)(ff->q + u * 64), (__m512i)_mm512_cvtne2ps_pbh(hi, lo));
        }
#endif
        return;
    }
    const uint16_t *scg = (const uint16_t *)L->sc[4], *scu = (const uint16_t *)L->sc[5];
    const int32_t bias = rt_qd_weight_bias(L->fd);
    for (int64_t u = u0; u < u1; u += 2) {
        int64_t w = u + 2 <= u1 ? 2 : 1;
        rt_qd_fast_pairs(c->tier, L->fg, a, wg, scg, nb_d, u, w, gbuf);
        rt_qd_fast_pairs(c->tier, L->fg, a, wu, scu, nb_d, u, w, ubuf);
        rt_qd_swiglu_vec(gbuf, ubuf, mbuf, w * 32);
        if (!rt_qd_quant_row(mbuf, w, bias, ff->q + u * 32, ff->d + u, ff->corr + u, c->tier))
            RT_QD_STORE(&c->mlp_bad, true);
    }
}

/* Runs LM-head pairs [u0, u1) for lm_mode 0..2; rt_qd_fast_run_lm streams the BF16 head itself. */
static void rt_qd_fast_lm_range(RtQdFastCtx *c, int64_t u0, int64_t u1) {
    const RtQdLlamaSpec *sp = c->sp;
    const int64_t d = sp->d, v = sp->v;
    if (sp->lm_mode == 0) {
        rt_qd_fast_mat_pairs(c->tier, sp->lm_fmt, &c->b.row_d, sp->lm_qw, sp->lm_sc, c->dm.nb_d, v, u0, u1,
                             c->b.logits);
        return;
    }
    for (int64_t c0 = u0 * 32; c0 < u1 * 32; c0 += 32) {
        const int64_t nc = v - c0 < 32 ? v - c0 : 32;
        float *out = c->b.logits + c0;
        if (sp->lm_mode == 1) rt_gemv_f32_nrange(c->b.h, sp->lm_fp + c0 * d, out, nc, d, true, 0, nc);
#if defined(__AVX512F__)
        else rt_qgemm_q8_m1_avx512(c->b.h, (const int8_t *)(sp->lm_qw + c0 * d), sp->lm_sc_f32 + c0, out, d, 0, nc,
                                   RT_QGEMM_IMPL_AVX512);
#endif
    }
}

/* Copies the current step's KV slot of every layer to (or back from) the undo buffer. */
static void rt_qd_fast_kv_undo(RtQdFastCtx *c, bool restore) {
    const int64_t nk = c->sp->nk, hd = c->sp->hd, stride = c->dm.kv_stride;
    uint32_t *u = (uint32_t *)(void *)c->b.kv_undo;
    for (int li = 0; li < c->sp->n_layers; ++li, u += 2 * nk * hd) {
        const RtQdLlamaLayer *L = &c->sp->layers[li];
        (void)qdl_as_kv_plane_copy((uint32_t *)(void *)(L->k_pool + c->kv_slot_off), u, nk, hd, stride, restore);
        (void)qdl_as_kv_plane_copy((uint32_t *)(void *)(L->v_pool + c->kv_slot_off), u + hd, nk, hd, stride, restore);
    }
}

/* Converts activation row in (d values) to the input format of a mode-0 (qfmt weights) or mode-2 (bf16) projection. */
static inline bool rt_qd_row_prep(RtQdFastCtx *c, const float *in, int mode, RtQdFmt qfmt) {
    const RtQdRow *a = &c->b.row_d;
    if (mode == 0) return rt_qd_quant_row(in, c->dm.nb_d, rt_qd_weight_bias(qfmt), a->q, a->d, a->corr, c->tier);
#if RT_CPU_HAS_AVX512_BF16
    if (mode == 2) rt_qd_f32_to_bf16(in, (uint16_t *)(void *)a->q, c->sp->d);
#endif
    return true;
}

static inline bool rt_qd_norm_prep(RtQdFastCtx *c, const float *in, const float *w, int mode, RtQdFmt qfmt) {
    rt_lv_rmsnorm_row(in, w, c->b.h, c->sp->d, c->sp->invd, c->sp->eps);
    return rt_qd_row_prep(c, c->b.h, mode, qfmt);
}

/* Appends this worker's KV heads and runs their attention. With conv set, also converts the finished heads of att to
 * the o_proj input format, so the barrier owner does not have to. */
static void rt_qd_fast_layer_kv_attn(RtQdFastCtx *c, const RtQdLlamaLayer *L, int tid, int nt,
                                     float *att_acc, double *att_f64, bool conv) {
    const RtQdLlamaSpec *sp = c->sp;
    const int64_t nk = sp->nk, hd = sp->hd, gqa_ratio = sp->nh / nk, qw = gqa_ratio * hd;
    for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
        const int64_t slot = c->kv_slot_off + kv_h * c->dm.kv_stride, q0 = kv_h * qw;
        float *kh = c->b.k + kv_h * hd, *att = c->b.att + q0;
        rt_lv_rope_head(kh, c->cos_row, c->sin_row, hd);
        memcpy(L->k_pool + slot, kh, (size_t)hd * sizeof(float));
        memcpy(L->v_pool + slot, c->b.v + kv_h * hd, (size_t)hd * sizeof(float));
        rt_lv_gqa_attn(c->b.q + q0, L->k_pool, L->v_pool, c->meta + 4, nk, kv_h, gqa_ratio, sp->bs, hd,
                       c->sctx.cur_pos + 1, L->attn_scale, c->cos_row, c->sin_row, att_acc, att_f64, att);
        if (!conv) continue;
        if (L->mode == 0) {
            const RtQdRow *a = &c->b.row_d;
            const int64_t b0 = q0 / RT_QD_QK;
            if (!rt_qd_quant_row(att, qw / RT_QD_QK, rt_qd_weight_bias(L->fo), a->q + q0, a->d + b0, a->corr + b0,
                                 c->tier))
                RT_QD_STORE(&c->mlp_bad, true);
        }
#if RT_CPU_HAS_AVX512_BF16
        else rt_qd_f32_to_bf16(att, (uint16_t *)(void *)c->b.row_d.q + q0, qw);
#endif
    }
}

static bool rt_qd_fast_run_layer(RtQdFastCtx *c, int li, int tid, int nt, uint32_t *sense,
                                 float *att_acc, double *att_f64) {
    const RtQdLlamaSpec *sp = c->sp;
    const RtQdLlamaLayer *L = &sp->layers[li];
    const RtQdlDims *dm = &c->dm;
    RtQdlSched sc;
    int64_t u0, u1, sr[6] = {0};
    (void)qdl_as_layer_sched(L->mode, dm->pq, dm->ff_pairs, 0, nt, RT_QDL_BUF(sc));
    while (rt_qd_dyn_claim(&c->dyn_qkv, dm->qkv_tot, sc.ch, 1, sc.tail, &u0, &u1)) {
        (void)qdl_as_qkv_subranges(dm->pq, dm->pk, u0, u1, RT_QDL_BUF(sr));
        for (int i = 0; i < 3; ++i)
            if (sr[2 * i] < sr[2 * i + 1]) rt_qd_fast_proj(c, L, i, sr[2 * i], sr[2 * i + 1]);
    }
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        RT_QD_STORE(&c->dyn_o, 0);
        RT_QD_STORE(&c->mlp_bad, false);
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    /* Workers convert their own heads when a KV head's queries end on a quant-block (32) or vector (16) boundary. */
    const int64_t qw = sp->nh / sp->nk * sp->hd;
    const bool conv = (L->mode == 0 && qw % RT_QD_QK == 0) || (L->mode == 2 && qw % 16 == 0);
    rt_qd_fast_layer_kv_attn(c, L, tid, nt, att_acc, att_f64, conv);
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        if (conv ? RT_QD_LOAD(&c->mlp_bad) : !rt_qd_row_prep(c, c->b.att, L->mode, L->fo))
            RT_QD_STORE(&c->step_bad, true);
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    if (RT_QD_LOAD(&c->step_bad)) return false;

    while (rt_qd_dyn_claim(&c->dyn_o, dm->pq, sc.ch, 1, sc.tail, &u0, &u1)) rt_qd_fast_proj(c, L, 3, u0, u1);
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        RT_QD_STORE(&c->dyn_mlp, 0);
        RT_QD_STORE(&c->mlp_bad, false);
        if (!rt_qd_norm_prep(c, c->b.r, L->norm2_w, L->mode, L->fg)) RT_QD_STORE(&c->step_bad, true);
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    if (RT_QD_LOAD(&c->step_bad)) return false;

    while (rt_qd_dyn_claim(&c->dyn_mlp, dm->ff_pairs, sc.mlp_ch, 1, sc.mlp_tail, &u0, &u1))
        rt_qd_fast_swiglu_range(c, L, u0, u1);
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        RT_QD_STORE(&c->dyn_down, 0);
        if (RT_QD_LOAD(&c->mlp_bad)) RT_QD_STORE(&c->step_bad, true);
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    if (RT_QD_LOAD(&c->step_bad)) return false;

    while (rt_qd_dyn_claim(&c->dyn_down, dm->pq, sc.ch_dn, 1, 0, &u0, &u1)) rt_qd_fast_proj(c, L, 6, u0, u1);
    if (rt_qd_barrier_arrive(&c->bar, nt, sense)) {
        const bool last = li + 1 == sp->n_layers;
        const int lm_nm = sp->lm_mode == 0 ? 0 : (sp->lm_mode == 3 ? 2 : 1);
        RT_QD_STORE(last ? &c->dyn_lm : &c->dyn_qkv, 0);
        if (!(last ? rt_qd_norm_prep(c, c->b.x, sp->final_norm_w, lm_nm, sp->lm_fmt)
                   : rt_qd_norm_prep(c, c->b.x, L[1].norm1_w, L[1].mode, L[1].fq)))
            RT_QD_STORE(&c->step_bad, true);
        rt_qd_barrier_release(&c->bar, nt, *sense);
    }
    return !RT_QD_LOAD(&c->step_bad);
}

/* Fills this worker's share of the logits; the BF16 head also records its LM probe. */
static void rt_qd_fast_run_lm(RtQdFastCtx *c, int tid, int nt) {
    const RtQdLlamaSpec *sp = c->sp;
    const int64_t pairs = rt_qd_alloc_panels(sp->v) / 2;
    RtQdlSched sc;
    int64_t u0, u1;
    (void)qdl_as_layer_sched(sp->lm_mode, 0, 0, pairs, nt, RT_QDL_BUF(sc));
#if RT_CPU_HAS_AVX512_BF16
    if (sp->lm_mode == 3) {
        RtQdLmScan s = { .pr = { .best = -INFINITY, .bi = -1 }, .vbest = _mm512_set1_ps(-INFINITY),
                         .vmax_abs = _mm512_setzero_ps() };
        while (rt_qd_dyn_claim(&c->dyn_lm, pairs, sc.lm_ch, 2, sc.lm_tail, &u0, &u1))
            rt_qd_bf16_stream(&c->b.row_d, sp->lm_qw, sp->d / 2, sp->v, u0, u1, NULL, c->b.logits, &s);
        s.pr.max_abs = _mm512_reduce_max_ps(s.vmax_abs);
        c->lm_probe[tid] = s.pr;
        return;
    }
#endif
    (void)tid;
    while (rt_qd_dyn_claim(&c->dyn_lm, pairs, sc.lm_ch, sc.lm_ch, 0, &u0, &u1)) rt_qd_fast_lm_range(c, u0, u1);
}

/* Barrier-owner step start: validates the metadata cursor, saves the KV slot, embeds the token and prepares layer 0.
 * Returns false (KV untouched) when the plan path must take over. */
static bool rt_qd_fast_step_begin(RtQdFastCtx *c) {
    const RtQdLlamaSpec *sp = c->sp;
    const RtQdlStepCtx *s = &c->sctx;
    if (!qdl_as_validate_step_meta(RT_QDL_BUF(c->sctx), (const uint8_t *)c->meta, c->meta_bytes)) return false;
    c->cos_row = sp->cos_tab + s->cur_pos * sp->hd;
    c->sin_row = sp->sin_tab + s->cur_pos * sp->hd;
    c->kv_slot_off = s->cur_page * sp->nk * c->dm.kv_stride + s->cur_off * sp->hd;
    rt_qd_fast_kv_undo(c, false);
    if (sp->emb_is_q) rt_qd_dequant_row(sp->emb_fmt, sp->emb_qw, sp->emb_sc, c->dm.nb_d, s->cur_tok, c->b.x);
    else memcpy(c->b.x, sp->emb_fp + s->cur_tok * sp->d, (size_t)sp->d * sizeof(float));
    RT_QD_STORE(&c->dyn_qkv, 0);
    return rt_qd_norm_prep(c, c->b.x, sp->layers[0].norm1_w, sp->layers[0].mode, sp->layers[0].fq);
}

/* Barrier-owner step end: commits the greedy token and advances the metadata. Returns true when decoding stops. */
static bool rt_qd_fast_step_end(RtQdFastCtx *c, int64_t step, int nt) {
    int64_t bi = -1;
#if RT_CPU_HAS_AVX512_BF16
    if (c->sp->lm_mode == 3) bi = qdl_as_merge_lm_probes(RT_QDL_BUF(c->lm_probe), nt, c->sp->v);
#endif
    (void)nt;
    if (bi < 0) {
        float bv = -FLT_MAX, lsum = 0.0f;
        bool bad = false;
        rt_qd_exact_f32_probe(c->b.logits, c->sp->v, &bv, &bi, &lsum, &bad);
        if (bad || bi < 0 || !isfinite(lsum) || !isfinite(bv)) {
            c->out_status = 2;
            return true;
        }
    }
    c->out_toks[c->out_count++] = bi;
    c->sctx.bi = bi;
    c->sctx.step = step;
    int64_t rc = qdl_as_advance_step_meta(RT_QDL_BUF(c->sctx), (uint8_t *)c->meta, c->meta_bytes,
                                          c->stop_set, RT_QD_STOP_SET_BYTES);
    if (rc >= 0) c->out_status = (int)rc;
    return rc >= 0;
}

static void rt_qd_llama_fast_worker(void *arg, int tid, int nt) {
    RtQdFastCtx *c = (RtQdFastCtx *)arg;
    const int64_t hd = c->sp->hd;
    uint32_t sense = 0u;
    float stack_acc[256];
    float *att_acc = c->b.attn_scratch ? c->b.attn_scratch + tid * hd : stack_acc;
    double *att_f64 = c->b.attn_scratch_f64 ? c->b.attn_scratch_f64 + tid * hd : NULL;

    for (int64_t step = 0; step < c->sctx.n_steps; ++step) {
        _Atomic bool *stop = &c->step_stop[step & 1];
        if (rt_qd_barrier_arrive(&c->bar, nt, &sense)) {
            RT_QD_STORE(&c->step_bad, false);
            c->fallback_to_plan = !rt_qd_fast_step_begin(c);
            RT_QD_STORE(stop, c->fallback_to_plan);
            rt_qd_barrier_release(&c->bar, nt, sense);
        }
        if (RT_QD_LOAD(stop)) break;

        for (int li = 0; li < c->sp->n_layers; ++li)
            if (!rt_qd_fast_run_layer(c, li, tid, nt, &sense, att_acc, att_f64)) break;
        if (RT_QD_LOAD(&c->step_bad)) {
            if (rt_qd_barrier_arrive(&c->bar, nt, &sense)) {
                rt_qd_fast_kv_undo(c, true);
                c->fallback_to_plan = true;
                rt_qd_barrier_release(&c->bar, nt, sense);
            }
            break;
        }
        rt_qd_fast_run_lm(c, tid, nt);
        if (rt_qd_barrier_arrive(&c->bar, nt, &sense)) {
            if (rt_qd_fast_step_end(c, step, nt)) RT_QD_STORE(stop, true);
            rt_qd_barrier_release(&c->bar, nt, sense);
        }
        if (RT_QD_LOAD(stop)) break;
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
    RtQdLlamaSpec *sp = (RtQdLlamaSpec *)calloc(1, sizeof(*sp));
    if (!sp) return false;
    if (!rt_qd_match_llama_plan(st, plan, bs, meta->numel, kv_hs, n_kv, sp)) { free(sp); return false; }
    rt_pool_init(&st->pool);
    RtQdlWsPlan ws = {
        .n_layers = sp->n_layers, .d = sp->d, .ff = sp->ff, .kw = sp->kw,
        .hd = sp->hd, .v = sp->v, .n_steps = n_steps,
        .pool_nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1,
        .max_slot_bytes = (int64_t)RT_MAX_SLOT_BYTES
    };
    if (!qdl_as_plan_workspace(RT_QDL_BUF(ws))) { free(sp); return false; }
    RtQdFastCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    void *ws_raw = NULL;
    int64_t *out_toks = (int64_t *)malloc((size_t)n_steps * sizeof(int64_t));
    char *payload = (char *)malloc((size_t)ws.plen);
    if (!out_toks || !payload || posix_memalign(&ws_raw, 64, (size_t)ws.total) != 0 || !ws_raw ||
        !qdl_as_bind_ws((int64_t)(uintptr_t)ws_raw, RT_QDL_BUF(ws), RT_QDL_BUF(ctx.b)) ||
        !qdl_as_init_fast_dims(sp->d, sp->ff, sp->kw, sp->hd, bs, RT_QDL_BUF(ctx.dm))) {
        free(payload); free(out_toks); free(ws_raw); free(sp); return false;
    }
    ctx.sp = sp; ctx.tier = rt_qd_tier(); ctx.meta = (int32_t *)meta->host_ptr;
    ctx.meta_bytes = meta->numel * 4; ctx.stop_set = stop_set; ctx.out_toks = out_toks;
    ctx.sctx = (RtQdlStepCtx){
        .v = sp->v, .n_pos = sp->n_pos, .width = sp->width, .meta_width = meta->numel - 4, .bs = bs,
        .min_blocks = sp->min_num_blocks, .n_steps = n_steps, .n_stop = n_stop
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

static inline void rt_qd_free_if_live(RtState *st, uint64_t h) {
    if (rt_lookup_handle(st, h)) rt_free_slot_idx(st, rt_handle_slot(h));
}

RT_NOINLINE static void rt_qd_plan_decode_greedy(RtState *st, int fd, uint64_t req_id, char **toks, int ntoks) {
    int64_t n_steps = 0, bs = 0, n_kv = 0, n_stop = 0;
    uint64_t meta_h = 0;
    if (ntoks < 9 || !rt_parse_i64(toks[4], &n_steps) || !rt_parse_i64(toks[5], &bs) ||
        !rt_parse_u64(toks[6], &meta_h) || !rt_parse_i64(toks[7], &n_kv) || n_kv < 0 || n_kv > RT_PLAN_MAX_IO - 1 ||
        ntoks < 9 + (int)n_kv || !rt_parse_i64(toks[8 + n_kv], &n_stop) ||
        !qdl_as_validate_greedy_args(n_steps, bs, n_kv, n_stop, ntoks, RT_PLAN_MAX_IO)) {
        send_err(fd, req_id, 0, "ERR_PARSE",
                 "PLAN_DECODE_GREEDY <plan> <n> <block_size> <meta> <n_kv> <kv...> <n_stop> <ids...>");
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
    uint8_t stop_set[RT_QD_STOP_SET_BYTES];
    if (!qdl_as_build_stop_set((const uint8_t *)stops, n_stop * 8, RT_QDL_BUF(stop_set), n_stop)) {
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
        int64_t rk = qdl_as_parse_plan_resp((const uint8_t *)resp, (int64_t)rn, RT_QDL_BUF(ro));
        if (rk != 1) {
            if (ro.keep_len > 0 && strncmp(resp, "OK ", 3) == 0) {
                resp[ro.keep_len] = '\0';
                int nt = split_ws_meta(resp, ds->qd_rt, RT_PLAN_MAX_IO + 3, ds->line_meta);
                for (int i = 2; i < nt; ++i) {
                    uint64_t h = 0;
                    if (rt_parse_u64(ds->qd_rt[i], &h)) rt_qd_free_if_live(st, h);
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
        rt_qd_free_if_live(st, hp);
        rt_qd_free_if_live(st, hl);
        int64_t tok = qdl_as_decode_probe_f32((int64_t)u0, (int64_t)u1);
        if (tok < 0) { status = 2; break; }
        out_toks[count++] = tok;
        RtQdlStepCtx sctx = {
            .meta_width = meta->numel - 4, .bs = bs, .step = step,
            .n_steps = n_steps, .n_stop = n_stop, .bi = tok, .use_meta_pos = 1
        };
        int64_t st_rc = qdl_as_advance_step_meta(RT_QDL_BUF(sctx), (uint8_t *)meta->host_ptr, meta->numel * 4,
                                                 RT_QDL_BUF(stop_set));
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
