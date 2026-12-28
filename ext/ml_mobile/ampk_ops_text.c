/* Function-pointer boundary of the text STEP operators. Planning and arithmetic live in ampk_ops_text_s.als.
 * Typed Alien-S cannot call a function pointer or take the address of a leaf, so this file runs the CPU tier kernels,
 * the worker pool and the stack recorder for it, and hands ampk_tx_work to the pool. */
#include "ampk_rt_internal.h"

/* Results of ampk_tx_plan and ampk_tx_work from TX_RUN on. Smaller values are AMPK_OK or an error. */
enum { TX_RUN = 16, TX_QUANT_32, TX_QUANT_256, TX_Q8_L2_RG, TX_Q4_K_4R, TX_Q6_K_4R, TX_Q4_K_MT, TX_Q6_K_MT, TX_Q8_L2, TX_Q4_L2,
       TX_Q8_L1, TX_Q4_L1, TX_Q8_4R, TX_Q8, TX_Q4, TX_F16, TX_F32, TX_F16_SUM };
enum { TX_SERIAL = 2, TX_JOB_LANES = 552 };
enum { TX_FEAT_Q8_4R = 1u, TX_FEAT_Q8_L2_RG = 2u, TX_FEAT_WIDE = 4u, TX_FEAT_Q4_K_4R = 8u, TX_FEAT_Q6_K_4R = 16u };

/* Mat, Tx and Job of ampk_ops_text_s.als, which rejects a different size. Only the leaves use Mat and the unnamed words. */
typedef struct { uint64_t words[20]; } tx_mat;
typedef struct {
    const uint8_t *meta, *plan, *mem, *tensors, *weights, *r2, *kv, *scratch, *logits;
    uint64_t kv_layer, kv_side, kv_head, kv_row, per_thread;
    uint64_t idx, first, count, threads, feat, pos, n, vis, causal, total, dyn, mats, blocks, t0, t1;
    ampk_op_rec r;
    tx_mat mat[3];
} tx_op;
typedef struct {
    const uint8_t *p, *q; uint8_t *dst; uint64_t ps, qs, hs, qst, g, ng, m, nb, tid, begin, end, r, words[11];
    const uint8_t *a[16]; float y[TX_JOB_LANES];
} tx_job;
/* The layouts and numbers that ampk_ops_text_s.als spells out. Field k of Tx or Job is 8-byte word k after the leading pointers. */
#define TX_PTRS(n) (((n) * sizeof(void *) + 7u) & ~(size_t)7u)
#define TX_P(t, f, k) (offsetof(t, f) == (k) * sizeof(void *))
#define TX_O(f, k) (offsetof(tx_op, f) == TX_PTRS(9u) + 8u * (k))
#define TX_J(f, k) (offsetof(tx_job, f) == TX_PTRS(3u) + 8u * (k))
#define TX_R(f, k) (offsetof(ampk_op_rec, f) == 4u * (k))
#define TX_T(f, k) (offsetof(ampk_ten_ref, f) == 4u * (k))
_Static_assert(TX_P(tx_op, meta, 0u) && TX_P(tx_op, plan, 1u) && TX_P(tx_op, mem, 2u) && TX_P(tx_op, tensors, 3u) && TX_P(tx_op, weights, 4u) && TX_P(tx_op, r2, 5u) &&
    TX_P(tx_op, kv, 6u) && TX_P(tx_op, scratch, 7u) && TX_P(tx_op, logits, 8u) && TX_O(kv_layer, 0u) && TX_O(kv_side, 1u) && TX_O(kv_head, 2u) && TX_O(kv_row, 3u) &&
    TX_O(per_thread, 4u) && TX_O(idx, 5u) && TX_O(first, 6u) && TX_O(count, 7u) && TX_O(threads, 8u) && TX_O(feat, 9u) && TX_O(pos, 10u) && TX_O(n, 11u) && TX_O(vis, 12u) &&
    TX_O(causal, 13u) && TX_O(total, 14u) && TX_O(dyn, 15u) && TX_O(mats, 16u) && TX_O(blocks, 17u) && TX_O(t0, 18u) && TX_O(t1, 19u) && TX_O(r, 20u) && TX_O(mat, 28u) &&
    sizeof(tx_op) == TX_PTRS(9u) + 8u * 88u, "Tx");
_Static_assert(TX_P(tx_job, p, 0u) && TX_P(tx_job, q, 1u) && TX_P(tx_job, dst, 2u) && TX_J(ps, 0u) && TX_J(qs, 1u) && TX_J(hs, 2u) && TX_J(qst, 3u) && TX_J(g, 4u) && TX_J(ng, 5u) &&
    TX_J(m, 6u) && TX_J(nb, 7u) && TX_J(tid, 8u) && TX_J(begin, 9u) && TX_J(end, 10u) && TX_J(r, 11u) && TX_J(words, 12u) && TX_J(a, 23u) &&
    offsetof(tx_job, y) == offsetof(tx_job, a) + sizeof(((tx_job *)0)->a) && sizeof(tx_job) == offsetof(tx_job, y) + 2208u, "Job");
_Static_assert(_Generic(&((tx_job *)0)->a, const uint8_t *(*)[16]: 1, default: 0), "Job.a has 16 activation pointers");
_Static_assert(TX_JOB_LANES == 552, "Job.y has 552 lanes");
_Static_assert(AMPK_ROPE_NORMAL == 1, "normal RoPE mode");
_Static_assert(TX_FEAT_Q8_4R == 1u && TX_FEAT_Q8_L2_RG == 2u && TX_FEAT_WIDE == 4u && TX_FEAT_Q4_K_4R == 8u && TX_FEAT_Q6_K_4R == 16u, "Tx.feat bits");
_Static_assert(TX_R(op, 0u) && TX_R(fl, 1u) && TX_R(n_ops, 2u) && TX_R(v, 3u) && TX_R(i, 9u) && TX_R(f0, 15u) && sizeof(ampk_op_rec) == 64u && TX_T(dt, 0u) && TX_T(layout, 1u) &&
    TX_T(d0, 2u) && TX_T(rows, 3u) && TX_T(q, 4u) && offsetof(ampk_ten_ref, s) == 16u + sizeof(void *) && sizeof(ampk_ten_ref) == 16u + 2u * sizeof(void *), "ampk_op_rec and Ten");
_Static_assert(AMPK_M_EMBED == 44 && AMPK_M_HEADS == 52 && AMPK_M_KV_HEADS == 56 && AMPK_M_HEAD_DIM == 60 && AMPK_M_KV_FORMAT == 76 && AMPK_M_ROPE_MODE == 80 && AMPK_ROWS_N == 1 &&
    AMPK_ROWS_ONE == 2 && AMPK_OPF_QUANT_A8_32 == 1 && AMPK_OPF_QUANT_A8_256 == 2 && AMPK_OPF_BIAS == 4 && AMPK_OPF_FUSED_ROPE == 8 && AMPK_LAYOUT_GGUF == 0 && AMPK_LAYOUT_I4 == 1 &&
    AMPK_LAYOUT_I8 == 2 && AMPK_LAYOUT_SPLIT == 3 && AMPK_DT_F32 == 0 && AMPK_DT_F16 == 1 && AMPK_DT_Q4_0 == 2 && AMPK_DT_Q8_0 == 8 && AMPK_DT_Q4_K == 12 && AMPK_DT_Q6_K == 14, "format");
_Static_assert(AMPK_OP_EMBED == 1 && AMPK_OP_RMSNORM == 2 && AMPK_OP_LAYERNORM == 3 && AMPK_OP_HEAD_RMSNORM == 4 && AMPK_OP_QUANT_A8 == 5 && AMPK_OP_MATMUL == 6 && AMPK_OP_ADD == 7 &&
    AMPK_OP_MUL == 8 && AMPK_OP_SILU == 9 && AMPK_OP_SWIGLU == 10 && AMPK_OP_GELU == 11 && AMPK_OP_POS_EMBED == 17 && AMPK_OP_ROPE == 18 && AMPK_OP_KV_WRITE == 19 && AMPK_OP_ATTN == 20 &&
    AMPK_OP_LOGITS == 21 && AMPK_OP_CROSS_ATTN == 28, "operators");
_Static_assert(TX_RUN == 16 && TX_QUANT_32 == 17 && TX_QUANT_256 == 18 && TX_Q8_L2_RG == 19 && TX_Q4_K_4R == 20 && TX_Q6_K_4R == 21 && TX_Q4_K_MT == 22 && TX_Q6_K_MT == 23 && TX_Q8_L2 == 24 &&
    TX_Q4_L2 == 25 && TX_Q8_L1 == 26 && TX_Q4_L1 == 27 && TX_Q8_4R == 28 && TX_Q8 == 29 && TX_Q4 == 30 && TX_F16 == 31 && TX_F32 == 32 && TX_F16_SUM == 33 && TX_SERIAL == 2, "kernels");
typedef struct { const ampk_model *m; tx_op op; } tx_ctx;
AMPK_INTERNAL int64_t ampk_tx_plan(AMPK_RW), ampk_tx_start(AMPK_RW, int64_t tid, int64_t begin, int64_t end), ampk_tx_work(AMPK_RO, AMPK_RW, int64_t y),
    ampk_tx_q8_row(int64_t src, int64_t dst, int64_t nb);

/* Binary16 kernels, here until v128 converts binary16 lanes. All keep the Section 5.5 order with zero FMA. */
#if defined(AMPK_HAVE_V4)
#define TX_INLINE static inline __attribute__((always_inline))
/* r weight rows ws bytes apart by m activation rows, n a multiple of 8: out[t * os + i] is row i by activation t. */
TX_INLINE void f16_tile(const uint8_t *w, size_t ws, const uint8_t *const *x, int r, int m, size_t n, float *out, size_t os) {
    float p[8][8]; ampk_v4f a[8], b[8], u[4], v[4]; for (int k = 0; k < r * m; k++) a[k] = b[k] = ampk_v4f_splat(0.0f);
    AMPK_NO_UNROLL for (size_t e = 0u; e < n; e += 8u) {
        for (int i = 0; i < r; i++) ampk_v4f_f16x8_arith(w + (size_t)i * ws + 2u * e, &u[i], &v[i]);
        for (int k = 0; k < r * m; k++) {
            const float *xt = (const float *)(const void *)x[k / r] + e;
            a[k] = ampk_v4f_add(a[k], ampk_v4f_mul(u[k % r], ampk_v4f_ld(xt))); b[k] = ampk_v4f_add(b[k], ampk_v4f_mul(v[k % r], ampk_v4f_ld(xt + 4)));
        }
    }
    for (int k = 0; k < r * m; k++) { ampk_v4f_st(p[k], a[k]); ampk_v4f_st(p[k] + 4, b[k]); out[(size_t)(k / r) * os + (size_t)(k % r)] = ampk_reduce8_f32(p[k]); }
}
/* For m queries from t on, sum lanes d to end of the job's ng rows, v vectors at a time, weighted by q[64 * query + row]. */
TX_INLINE void f16_sums(tx_job *j, size_t t, size_t d, size_t end, int m, int v) {
    const float *w = (const float *)(const void *)j->q + 64u * t; float *y = j->y + 64u * t;
    AMPK_NO_UNROLL for (; d < end; d += 4u * (size_t)v) {
        ampk_v4f o[8], x[4], e = ampk_v4f_splat(0.0f); const uint8_t *p = j->p + 2u * d; for (int k = 0; k < m * v; k++) o[k] = e;
        AMPK_NO_UNROLL for (size_t i = 0u; i < j->ng; i++, p += j->ps) {
            for (int k = 0; k < v; k += 2) ampk_v4f_f16x8_arith(p + 8 * k, &x[k], &x[k + 1]);
            for (int k = 0; k < m * v; k++) {
                if (k % v == 0) e = ampk_v4f_splat(w[64u * (size_t)(k / v) + i]);
                o[k] = ampk_v4f_add(o[k], ampk_v4f_mul(e, x[k % v]));
            }
        }
        for (int k = 0; k < m * v; k++) ampk_v4f_st(y + 64 * (k / v) + 4 * (k % v) + d, o[k]);
    }
}
#endif
#if defined(__aarch64__)
void ampk_f16_dot_4x2(const uint8_t *w, size_t ws, const uint8_t *const *x, size_t n, float *out, size_t os) { f16_tile(w, ws, x, 4, 2, n, out, os); }
#endif
/* The two binary16 requests of a leaf: sums over nb lanes for m queries, or dots of g rows with m activation rows. AArch64
 * takes two queries or activations at a time, over multiples of 16 lanes or 4 rows. */
static void f16_call(tx_job *j, int sums) {
    size_t n = (size_t)j->nb, ws = (size_t)j->ps, os = (size_t)j->hs, m = (size_t)j->m, i = 0u, k = 0u;
#if defined(__aarch64__)
    size_t vec = sums ? (n & ~(size_t)15u) : (n % 8u == 0u) ? ((size_t)j->g & ~(size_t)3u) : 0u;
    for (; k < m; k += 2u) {
        if (sums) { if (m - k >= 2u) f16_sums(j, k, 0u, vec, 2, 4); else f16_sums(j, k, 0u, vec, 1, 4); }
        else for (i = 0u; i < vec; i += 4u) {
            const uint8_t *w = j->p + i * ws; float *y = j->y + k * os + i;
            if (m - k >= 2u) ampk_f16_dot_4x2(w, ws, j->a + k, n, y, os); else f16_tile(w, ws, j->a + k, 4, 1, n, y, os);
        }
    }
    i = vec;
#endif
#if defined(AMPK_HAVE_V4)
    if (sums) { f16_sums(j, 0u, i, n, (int)m, 2); return; }
#else
    for (; sums && k < m; k++) for (size_t d = 0u; d < n; d++) {
        const float *w = (const float *)(const void *)j->q + 64u * k; float s = 0.0f;
        for (i = 0u; i < j->ng; i++) s = s + w[i] * ampk_f16_to_f32(ampk_load_u16(j->p + i * ws + 2u * d));
        j->y[64u * k + d] = s;
    }
    if (sums) return;
#endif
#if defined(AMPK_HAVE_V4) && !defined(__aarch64__)
    /* Two or three activations fill the tile of four with copies, whose results land in rows of y that nobody reads. */
    if (m > 1u && n % 8u == 0u) { for (k = m; k < 4u; k++) j->a[k] = j->a[0]; for (; i < j->g; i++) f16_tile(j->p + i * ws, ws, j->a, 1, 4, n, j->y + i, os); }
#endif
    for (; i < j->g; i++) {
        for (k = 0u; k < m; k++) j->y[k * os + i] = ampk_dot_f16_f32(j->p + i * ws, (const float *)(const void *)j->a[k], n);
    }
}
static int tx_quant(const ampk_tier *t, int64_t fn, const void *src, uint64_t n, void *dst) { return (fn == TX_QUANT_32 ? t->quant_a8_32 : t->quant_a8_256)((const float *)src, (size_t)n, (uint8_t *)dst); }
/* Run the tier kernel a leaf asked for. Batched kernels take ng groups of g rows at strides ps and qs. A kernel for one
 * row runs over the g rows of a single group, and row i of activation row k gives y[k * hs + i]. */
AMPK_NOINLINE int tx_call(const ampk_tier *t, int64_t fn, tx_job *j) {
    const uint8_t *const *a = j->a; size_t g = (size_t)j->g, m = (size_t)j->m, nb = (size_t)j->nb, ps = (size_t)j->ps, qs = (size_t)j->qs, hs = (size_t)j->hs, qst = (size_t)j->qst;
    if (fn <= TX_QUANT_256) return tx_quant(t, fn, j->p, j->nb, j->dst);
    if (fn == TX_Q8_L2_RG) { t->dot_q8_0_l2_rg(j->p, j->q, 8u * ps, 8u * qs, (size_t)j->ng, a, m, nb, j->y); return AMPK_OK; }
    if (fn <= TX_Q6_K_4R) { (fn == TX_Q4_K_4R ? t->dot_q4_k_4r : t->dot_q6_k_4r)(j->p, hs, ps, j->q, qst, qs, (size_t)j->ng, a, m, nb, j->y); return AMPK_OK; }
    if (fn == TX_F16 || fn == TX_F16_SUM) { f16_call(j, fn == TX_F16_SUM); return AMPK_OK; }
    if (fn >= TX_Q8) {
        for (size_t k = 0u; k < m; k++) for (size_t i = 0u; i < g; i++) {
            const uint8_t *p = j->p + i * ps; float *y = j->y + k * hs + i;
            if (fn == TX_F32) *y = t->dot_f32((const float *)(const void *)p, (const float *)(const void *)a[k], nb); else *y = (fn == TX_Q8 ? t->dot_q8_0 : t->dot_q4_0)(p, a[k], nb);
        }
        return AMPK_OK;
    }
    for (size_t i = 0u; i < j->ng; i++) {
        const uint8_t *p = j->p + i * g * ps, *q = j->q + i * g * qs; float *y = j->y + i * m * g;
        switch (fn) {
            case TX_Q4_K_MT: case TX_Q6_K_MT: (fn == TX_Q4_K_MT ? t->dot_q4_k_mt : t->dot_q6_k_mt)(p, hs, q, qst, a, m, nb, y); break;
            case TX_Q8_L2: case TX_Q4_L2: (fn == TX_Q8_L2 ? t->dot_q8_0_l2 : t->dot_q4_0_l2)(p, q, a, m, nb, y); break;
            case TX_Q8_4R: for (size_t k = 0u; k < m; k++) t->dot_q8_0_4r(p, ps, a[k], nb, y + 4u * k); break;
            default:
                if (m == 1u) (fn == TX_Q8_L1 ? t->dot_q8_0_l1 : t->dot_q4_0_l1)(p, q, a[0], nb, y);
                else (fn == TX_Q8_L1 ? t->dot_q8_0_l1_mt : t->dot_q4_0_l1_mt)(p, q, a, m, nb, y);
                break;
        }
    }
    return AMPK_OK;
}

/* Bytes that a worker may use below its own frame. On AArch64 the audits hold an I8MM call chain to 8192 and any other tier to 4096 with
 * -fstack-usage, and each C frame of this file to 3072 with -Wframe-larger-than. They do not measure the frames of ampk_ops_text_s.als. */
#define AMPK_BATCH_KERNEL_STACK_BOUND 8192u
/* Record how deep the kernels under a worker frame can reach (matmulProbeSp in MlMobilePlanProofs.lean). */
static void matmul_probe_sp(const ampk_model *m, uint32_t tid, uintptr_t p) {
#if defined(__wasm__)
    (void)m; (void)tid; (void)p;
#else
    if (m->record_sp && m->pool && tid > 0u) m->record_sp(m->pool, tid, (p > AMPK_BATCH_KERNEL_STACK_BOUND) ? (p - AMPK_BATCH_KERNEL_STACK_BOUND) : 0u);
#endif
}
/* Pool task: advance one job over items [begin, end), running each kernel it asks for. */
static int tx_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const tx_ctx *c = (const tx_ctx *)p; const ampk_model *m = c->m; tx_job j; matmul_probe_sp(m, tid, (uintptr_t)&j);
    int64_t rc = ampk_tx_start(&j, sizeof j, tid, begin, end);
    while (rc == AMPK_OK && (rc = ampk_tx_work(&c->op, sizeof c->op, &j, sizeof j, (int64_t)(uintptr_t)j.y)) > TX_RUN) rc = tx_call(m->tier, rc, &j);
    return (int)rc;
}

AMPK_COLD_OP static int run_par_impl(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx, int dyn) {
    if (total == 0u) return AMPK_OK;
#if !defined(__wasm__)
    ampk_par_run_fn pr = (dyn && m->par_run_dyn) ? m->par_run_dyn : m->par_run;
    if (pr && m->pool && m->eff_threads > 1u && total > 1u) return pr(m->pool, total, fn, ctx);
#else
    (void)m; (void)dyn;
#endif
    return fn(ctx, 0u, 0u, total);
}
AMPK_COLD_OP int ampk_run_par(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx) { return run_par_impl(m, total, fn, ctx, 0); }
AMPK_COLD_OP int ampk_run_par_dyn(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx) { return run_par_impl(m, total, fn, ctx, 1); }

/* The batched kernels this tier has. Only native Q8_0 row groups take 8 activations at once. */
AMPK_COLD_OP static unsigned tx_feat(const ampk_tier *t) {
    unsigned f = (t->dot_q8_0_4r ? TX_FEAT_Q8_4R : 0u) | (t->dot_q8_0_l2_rg ? TX_FEAT_Q8_L2_RG : 0u) |
                 (t->dot_q4_k_4r ? TX_FEAT_Q4_K_4R : 0u) | (t->dot_q6_k_4r ? TX_FEAT_Q6_K_4R : 0u);
#if !defined(__wasm__)
    f |= TX_FEAT_WIDE;
#endif
    return f;
}
AMPK_COLD_OP static void tx_init(tx_ctx *c, const ampk_model *m, uint32_t pos, uint32_t n) {
    tx_op *o = &c->op; c->m = m; o->idx = o->first = o->count = o->vis = 0u; o->causal = 1u; o->meta = m->pi.meta; o->plan = m->plan_sec; o->mem = m->memplan_sec; o->tensors = m->tensors_sec; o->weights = m->weights_base;
    o->r2 = m->r2_static; o->kv = m->r3_kv; o->scratch = m->r4_scratch; o->logits = m->role_ptr[AMPK_ROLE_LOGITS_OUT];
    o->kv_layer = m->lay.kv_layer_stride; o->kv_side = m->lay.kv_side_stride; o->kv_head = m->lay.kv_head_stride; o->kv_row = m->lay.kv_row_bytes;
    o->per_thread = m->lay.per_thread_scratch; o->pos = pos; o->n = n; o->threads = (m->par_run && m->pool) ? m->eff_threads : 1u;
    o->feat = 0u;
}
/* Plan the operation in c->op.r, quantize the LOGITS input when asked, and run the workers. */
AMPK_COLD_OP static int tx_run(tx_ctx *c) {
    if (c->op.r.op == AMPK_OP_MATMUL || c->op.r.op == AMPK_OP_LOGITS) c->op.feat = tx_feat(c->m->tier);
    int64_t rc = ampk_tx_plan(&c->op, sizeof c->op);
    if (rc > TX_RUN) { int q = tx_quant(c->m->tier, rc, (const void *)(uintptr_t)c->op.t0, c->op.r.i[0], (void *)(uintptr_t)c->op.t1); if (q != AMPK_OK) return q; rc = TX_RUN; }
    if (rc != TX_RUN) return (int)rc;
    return c->op.dyn == TX_SERIAL ? tx_worker(c, 0u, 0u, (uint32_t)c->op.total) : run_par_impl(c->m, (uint32_t)c->op.total, tx_worker, c, (int)c->op.dyn);
}
/* Run one record. Only a bias (norm, MATMUL) or fused RoPE (KV_WRITE) names a fourth view. */
AMPK_COLD_OP static int tx_one(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v, uint32_t i0, uint32_t i1, float f0, uint32_t pos, uint32_t n) {
    tx_ctx c; tx_init(&c, m, pos, n); c.op.r = (ampk_op_rec){.op = op, .fl = fl, .i = {i0, i1}, .f0 = f0};
    c.op.r.v[0] = v[0]; c.op.r.v[1] = v[1]; c.op.r.v[2] = v[2]; if (fl & (AMPK_OPF_BIAS | AMPK_OPF_FUSED_ROPE)) c.op.r.v[3] = v[3];
    return tx_run(&c);
}
AMPK_COLD_OP int ampk_op_norm(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v, uint32_t dim, float eps, uint32_t n) { return tx_one(m, op, fl, v, dim, 0u, eps, 0u, n); }
AMPK_COLD_OP int ampk_op_quant_a8(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t dim, uint32_t n) { return tx_one(m, AMPK_OP_QUANT_A8, fl, v, dim, 0u, 0.0f, 0u, n); }
AMPK_COLD_OP int ampk_op_matmul(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t n) { return tx_one(m, AMPK_OP_MATMUL, fl, v, 0u, 0u, 0.0f, 0u, n); }
AMPK_COLD_OP int ampk_op_elem(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v, uint32_t i0, uint32_t i1, uint32_t pos, uint32_t n) { return tx_one(m, op, fl, v, i0, i1, 0.0f, pos, n); }

/* Attention over packed KV rows: causal, or over the first vis_fixed rows, which may be none. */
AMPK_COLD_OP int ampk_op_kv_attn(const ampk_model *m, const uint32_t *v, const uint8_t *kv_base, uint64_t layer_stride, uint64_t side_stride, uint64_t head_stride,
                    uint64_t row_bytes, uint32_t layer, float scale, uint32_t pos, uint32_t n, int is_causal, uint32_t vis_fixed) {
    tx_ctx c; tx_init(&c, m, pos, n); c.op.r = (ampk_op_rec){.op = AMPK_OP_ATTN, .v = {v[0], v[1]}, .i = {layer}, .f0 = scale};
    c.op.kv = kv_base; c.op.kv_layer = layer_stride; c.op.kv_side = side_stride; c.op.kv_head = head_stride; c.op.kv_row = row_bytes;
    c.op.causal = is_causal != 0; c.op.vis = vis_fixed; return tx_run(&c);
}

/* Store one KV head row in binary16 or Q8_0 (Section 5.7). */
AMPK_COLD_OP int ampk_store_kv_row(const ampk_model *m, const float *src, uint8_t *dst, uint32_t hd, uint32_t kv_fmt) {
    if (kv_fmt == AMPK_DT_F16) return (int)ampk_tx_f16_row((int64_t)(uintptr_t)src, (int64_t)(uintptr_t)dst, hd);
    uint8_t a8[8u * AMPK_A8_32_BYTES]; int rc = ampk_check_finite_f32(src, hd);
    if (rc == AMPK_OK) rc = m->tier->quant_a8_32(src, hd, a8);
    return rc != AMPK_OK ? rc : (int)ampk_tx_q8_row((int64_t)(uintptr_t)a8, (int64_t)(uintptr_t)dst, hd / 32u);
}

/* Execute the STEP program for `n` tokens at `pos` (skips terminal LOGITS/LOGIT_RULES when run_terminal == 0). */
AMPK_COLD_OP int ampk_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) {
    const uint8_t *ops = ampk_plan_ops_base(m); tx_ctx c; tx_init(&c, m, pos, n);
    for (c.op.first = m->step_first_op, c.op.count = m->step_op_count; c.op.idx < c.op.count; c.op.idx++) {
        ampk_op_rec *r = &c.op.r; int rc = AMPK_OK; ampk_decode_op_rec(ops + 64u * (c.op.first + c.op.idx), r);
        if (r->op == AMPK_OP_CROSS_ATTN) rc = ampk_exec_cross_attn(m, r->v, r->i[0], r->f0, n);
        else if (r->op == AMPK_OP_LOGIT_RULES) rc = run_terminal ? ampk_exec_logit_rules(m, pos + n) : AMPK_OK;
        else if (r->op != AMPK_OP_LOGITS || run_terminal) rc = tx_run(&c); /* Fused MATMULs advance idx. */
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
