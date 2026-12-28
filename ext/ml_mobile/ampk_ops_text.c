/* Function-pointer boundary of the text STEP operators. The program walk, planning and arithmetic live in ampk_ops_text_s.als.
 * Typed Alien-S cannot call a function pointer or take the address of a leaf, so this file runs the CPU tier kernels,
 * the worker pool and the stack recorder for it, and hands ampk_tx_work to the pool. */
#include "ampk_rt_internal.h"

/* Results of ampk_tx_next and ampk_tx_work from TX_RUN on. Smaller values are AMPK_OK or an error. */
enum { TX_RUN = 16, TX_QUANT_32, TX_QUANT_256, TX_Q8_L2_RG, TX_Q4_K_4R, TX_Q6_K_4R, TX_Q4_K_MT, TX_Q6_K_MT, TX_Q8_L2, TX_Q4_L2,
       TX_Q8_L1, TX_Q4_L1, TX_Q8_L1_MT, TX_Q4_L1_MT, TX_Q8_4R, TX_Q8, TX_Q4, TX_F32, TX_RULES, TX_F16, TX_F16_SUM };
enum { TX_SERIAL = 2, TX_JOB_LANES = 552 };

/* Tx and Job of ampk_ops_text_s.als, which rejects a different size. Only the leaves use the unnamed words. */
typedef struct { uint64_t total, dyn, words[100]; } tx_op;
typedef struct {
    const uint8_t *p, *q; uint8_t *dst; uint64_t ps, qs, hs, qst, g, ng, m, nb, words[15]; const uint8_t *a[16]; float y[TX_JOB_LANES];
} tx_job;
/* The layouts and numbers that ampk_ops_text_s.als spells out. Field k of Job is 8-byte word k after the leading pointers. */
#define TX_J(f, k) (offsetof(tx_job, f) == ((3u * sizeof(void *) + 7u) & ~(size_t)7u) + 8u * (k))
#define TX_R(f, k) (offsetof(ampk_op_rec, f) == 4u * (k))
#define TX_T(f, k) (offsetof(ampk_ten_ref, f) == 4u * (k))
_Static_assert(offsetof(tx_op, total) == 0u && offsetof(tx_op, dyn) == 8u && sizeof(tx_op) == 816u, "Tx");
_Static_assert(offsetof(tx_job, p) == 0u && offsetof(tx_job, q) == sizeof(void *) && offsetof(tx_job, dst) == 2u * sizeof(void *) && TX_J(ps, 0u) && TX_J(qs, 1u) &&
    TX_J(hs, 2u) && TX_J(qst, 3u) && TX_J(g, 4u) && TX_J(ng, 5u) && TX_J(m, 6u) && TX_J(nb, 7u) && TX_J(words, 8u) && TX_J(a, 23u) &&
    offsetof(tx_job, y) == offsetof(tx_job, a) + sizeof(((tx_job *)0)->a) && sizeof(tx_job) == offsetof(tx_job, y) + 2208u, "Job");
_Static_assert(_Generic(&((tx_job *)0)->a, const uint8_t *(*)[16]: 1, default: 0), "Job.a has 16 activation pointers");
_Static_assert(TX_JOB_LANES == 552, "Job.y has 552 lanes");
_Static_assert(AMPK_ROPE_NORMAL == 1, "normal RoPE mode");
_Static_assert(TX_R(op, 0u) && TX_R(fl, 1u) && TX_R(n_ops, 2u) && TX_R(v, 3u) && TX_R(i, 9u) && TX_R(f0, 15u) && sizeof(ampk_op_rec) == 64u && TX_T(dt, 0u) && TX_T(layout, 1u) &&
    TX_T(d0, 2u) && TX_T(rows, 3u) && TX_T(q, 4u) && offsetof(ampk_ten_ref, s) == 16u + sizeof(void *) && sizeof(ampk_ten_ref) == 16u + 2u * sizeof(void *), "ampk_op_rec and Ten");
_Static_assert(AMPK_M_EMBED == 44 && AMPK_M_HEADS == 52 && AMPK_M_KV_HEADS == 56 && AMPK_M_HEAD_DIM == 60 && AMPK_M_KV_FORMAT == 76 && AMPK_M_ROPE_MODE == 80 && AMPK_M_T_SRC == 88 && AMPK_ROWS_N == 1 &&
    AMPK_ROWS_ONE == 2 && AMPK_OPF_QUANT_A8_32 == 1 && AMPK_OPF_QUANT_A8_256 == 2 && AMPK_OPF_BIAS == 4 && AMPK_OPF_FUSED_ROPE == 8 && AMPK_LAYOUT_GGUF == 0 && AMPK_LAYOUT_I4 == 1 &&
    AMPK_LAYOUT_I8 == 2 && AMPK_LAYOUT_SPLIT == 3 && AMPK_DT_F32 == 0 && AMPK_DT_F16 == 1 && AMPK_DT_Q4_0 == 2 && AMPK_DT_Q8_0 == 8 && AMPK_DT_Q4_K == 12 && AMPK_DT_Q6_K == 14 &&
    AMPK_O_OPCODE == 0 && AMPK_O_FLAGS == 2 && AMPK_O_OPERANDS == 4 && AMPK_O_VIEWS == 8 && AMPK_O_INTS == 32 && AMPK_O_F32 == 56, "format");
_Static_assert(AMPK_OP_EMBED == 1 && AMPK_OP_RMSNORM == 2 && AMPK_OP_LAYERNORM == 3 && AMPK_OP_HEAD_RMSNORM == 4 && AMPK_OP_QUANT_A8 == 5 && AMPK_OP_MATMUL == 6 && AMPK_OP_ADD == 7 &&
    AMPK_OP_MUL == 8 && AMPK_OP_SILU == 9 && AMPK_OP_SWIGLU == 10 && AMPK_OP_GELU == 11 && AMPK_OP_POS_EMBED == 17 && AMPK_OP_ROPE == 18 && AMPK_OP_KV_WRITE == 19 && AMPK_OP_ATTN == 20 &&
    AMPK_OP_LOGITS == 21 && AMPK_OP_LOGIT_RULES == 22 && AMPK_OP_CROSS_ATTN == 28, "operators");
_Static_assert(TX_RUN == 16 && TX_QUANT_32 == 17 && TX_QUANT_256 == 18 && TX_Q8_L2_RG == 19 && TX_Q4_K_4R == 20 && TX_Q6_K_4R == 21 && TX_Q4_K_MT == 22 && TX_Q6_K_MT == 23 && TX_Q8_L2 == 24 &&
    TX_Q4_L2 == 25 && TX_Q8_L1 == 26 && TX_Q4_L1 == 27 && TX_Q8_L1_MT == 28 && TX_Q4_L1_MT == 29 && TX_Q8_4R == 30 && TX_Q8 == 31 && TX_Q4 == 32 && TX_F32 == 33 && TX_RULES == 34 && TX_F16 == 35 && TX_F16_SUM == 36 &&
    TX_SERIAL == 2, "kernels");
typedef struct { const ampk_model *m; tx_op op; } tx_ctx;
AMPK_INTERNAL int64_t ampk_tx_init(AMPK_RW, AMPK_RO, int64_t rec, int64_t pos, int64_t n, int64_t last), ampk_tx_next(AMPK_RW),
    ampk_tx_start(AMPK_RW, int64_t tid, int64_t begin, int64_t end), ampk_tx_work(AMPK_RO, AMPK_RW, int64_t y);

#if defined(__wasm__)
/* The binary16 kernels that ampk_half_wasm_s.als asks for, in the Section 5.5 order with zero FMA. This one sums g rows over nb lanes
 * for m queries, weighted by q[64 * query + row]. */
static void f16_sums(tx_job *j) {
    const float *w = (const float *)(const void *)j->q; size_t n = (size_t)j->nb, g = (size_t)j->g, m = (size_t)j->m, ps = (size_t)j->ps;
#if defined(AMPK_HAVE_V4)
    AMPK_NO_UNROLL for (size_t d = 0u; d < n; d += 8u) {
        ampk_v4f o[8], x[2], e = ampk_v4f_splat(0.0f); const uint8_t *p = j->p + 2u * d; for (size_t k = 0u; k < 2u * m; k++) o[k] = e;
        AMPK_NO_UNROLL for (size_t i = 0u; i < g; i++, p += ps) {
            ampk_v4f_f16x8_arith(p, &x[0], &x[1]);
            for (size_t k = 0u; k < 2u * m; k++) { if (k % 2u == 0u) e = ampk_v4f_splat(w[32u * k + i]); o[k] = ampk_v4f_add(o[k], ampk_v4f_mul(e, x[k % 2u])); }
        }
        for (size_t k = 0u; k < 2u * m; k++) ampk_v4f_st(j->y + 64u * (k / 2u) + 4u * (k % 2u) + d, o[k]);
    }
#else
    for (size_t k = 0u; k < m; k++) for (size_t d = 0u; d < n; d++) {
        float s = 0.0f; for (size_t i = 0u; i < g; i++) s = s + w[64u * k + i] * ampk_f16_to_f32(ampk_load_u16(j->p + i * ps + 2u * d));
        j->y[64u * k + d] = s;
    }
#endif
}
/* Dots of g rows with m activation rows of nb lanes: row i by activation row k gives y[k * hs + i]. */
static void f16_dots(tx_job *j) {
    size_t n = (size_t)j->nb, g = (size_t)j->g, m = (size_t)j->m, ps = (size_t)j->ps, hs = (size_t)j->hs, i = 0u;
#if defined(AMPK_HAVE_V4)
    /* Two or three activation rows fill a tile of four with copies, whose results land in rows of y that nobody reads. */
    for (size_t k = m; k > 1u && k < 4u; k++) j->a[k] = j->a[0];
    if (m > 1u && n % 8u == 0u) for (; i < g; i++) {
        float r[8]; ampk_v4f a[4], b[4], u, v; for (int k = 0; k < 4; k++) a[k] = b[k] = ampk_v4f_splat(0.0f);
        AMPK_NO_UNROLL for (size_t e = 0u; e < n; e += 8u) {
            ampk_v4f_f16x8_arith(j->p + i * ps + 2u * e, &u, &v);
            for (int k = 0; k < 4; k++) {
                const float *x = (const float *)(const void *)j->a[k] + e; a[k] = ampk_v4f_add(a[k], ampk_v4f_mul(u, ampk_v4f_ld(x))); b[k] = ampk_v4f_add(b[k], ampk_v4f_mul(v, ampk_v4f_ld(x + 4)));
            }
        }
        for (size_t k = 0u; k < 4u; k++) { ampk_v4f_st(r, a[k]); ampk_v4f_st(r + 4, b[k]); j->y[k * hs + i] = ampk_reduce8_f32(r); }
    }
#endif
    for (; i < g; i++) for (size_t k = 0u; k < m; k++) j->y[k * hs + i] = ampk_dot_f16_f32(j->p + i * ps, (const float *)(const void *)j->a[k], n);
}
#endif

/* Run the tier kernel a leaf asked for. Batched kernels take ng groups of g rows at strides ps and qs. A kernel for one row runs over
 * the g rows of a single group, and row i of activation row k gives y[k * hs + i]. */
AMPK_NOINLINE int tx_call(const ampk_tier *t, int64_t fn, tx_job *j) {
    const uint8_t *p = j->p, *q = j->q, *const *a = j->a; float *y = j->y; int single = fn >= TX_Q8;
    size_t g = (size_t)j->g, m = (size_t)j->m, nb = (size_t)j->nb, ps = (size_t)j->ps, qs = (size_t)j->qs, hs = (size_t)j->hs, qst = (size_t)j->qst, n = (size_t)j->ng;
    if (fn <= TX_QUANT_256) return (int)(fn == TX_QUANT_32 ? t->quant_a8_32 : t->quant_a8_256)((const float *)(const void *)p, nb, j->dst);
    if (fn == TX_Q8_L2_RG) { t->dot_q8_0_l2_rg(p, q, 8u * ps, 8u * qs, n, a, m, nb, y); return AMPK_OK; }
    if (fn <= TX_Q6_K_4R) { (fn == TX_Q4_K_4R ? t->dot_q4_k_4r : t->dot_q6_k_4r)(p, hs, ps, q, qst, qs, n, a, m, nb, y); return AMPK_OK; }
#if defined(__wasm__)
    if (fn == TX_F16) { f16_dots(j); return AMPK_OK; }
    if (fn == TX_F16_SUM) { f16_sums(j); return AMPK_OK; }
#endif
    if (single) { n = g; g = 1u; }
    for (; n > 0u; n--, p += g * ps, q += g * qs, y += single ? 1u : m * g) switch (fn) {
        case TX_Q4_K_MT: case TX_Q6_K_MT: (fn == TX_Q4_K_MT ? t->dot_q4_k_mt : t->dot_q6_k_mt)(p, hs, q, qst, a, m, nb, y); break;
        case TX_Q8_L1: case TX_Q4_L1: (fn == TX_Q8_L1 ? t->dot_q8_0_l1 : t->dot_q4_0_l1)(p, q, a[0], nb, y); break;
        case TX_Q8_L2: case TX_Q4_L2: case TX_Q8_L1_MT: case TX_Q4_L1_MT:
            (fn == TX_Q8_L2 ? t->dot_q8_0_l2 : fn == TX_Q4_L2 ? t->dot_q4_0_l2 : fn == TX_Q8_L1_MT ? t->dot_q8_0_l1_mt : t->dot_q4_0_l1_mt)(p, q, a, m, nb, y); break;
        case TX_Q8_4R: for (size_t k = 0u; k < m; k++) t->dot_q8_0_4r(p, ps, a[k], nb, y + 4u * k); break;
        case TX_F32: for (size_t k = 0u; k < m; k++) y[k * hs] = t->dot_f32((const float *)(const void *)p, (const float *)(const void *)a[k], nb); break;
        default: for (size_t k = 0u; k < m; k++) y[k * hs] = (fn == TX_Q8 ? t->dot_q8_0 : t->dot_q4_0)(p, a[k], nb);
    }
    return AMPK_OK;
}

/* Bytes that a worker may use below its own frame. On AArch64 the audits hold an I8MM call chain to 8192 and any other tier to 4096 with
 * -fstack-usage, and each C frame of this file to 3072 with -Wframe-larger-than. They do not measure the frames of ampk_ops_text_s.als. */
#define AMPK_BATCH_KERNEL_STACK_BOUND 8192u
/* Pool task: advance one job over items [begin, end), running each kernel it asks for. A pool thread first records how deep
 * the kernels under this frame can reach (matmulProbeSp in MlMobilePlanProofs.lean). */
static int tx_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const tx_ctx *c = (const tx_ctx *)p; const ampk_model *m = c->m; tx_job j;
#if !defined(__wasm__)
    uintptr_t sp = (uintptr_t)&j;
    if (m->record_sp && m->pool && tid > 0u) m->record_sp(m->pool, tid, (sp > AMPK_BATCH_KERNEL_STACK_BOUND) ? (sp - AMPK_BATCH_KERNEL_STACK_BOUND) : 0u);
#endif
    int64_t rc = ampk_tx_start(&j, sizeof j, tid, begin, end);
    while (rc == AMPK_OK && (rc = ampk_tx_work(&c->op, sizeof c->op, &j, sizeof j, (int64_t)(uintptr_t)j.y)) > TX_RUN) rc = tx_call(m->tier, rc, &j);
    return (int)rc;
}
AMPK_COLD_OP int ampk_run_par(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx, int dyn) {
    if (total == 0u) return AMPK_OK;
#if !defined(__wasm__)
    ampk_par_run_fn pr = (dyn && m->par_run_dyn) ? m->par_run_dyn : m->par_run;
    if (pr && m->pool && m->eff_threads > 1u && total > 1u) return pr(m->pool, total, fn, ctx);
#else
    (void)m; (void)dyn;
#endif
    return fn(ctx, 0u, 0u, total);
}

AMPK_COLD_OP int ampk_exec_ops(const ampk_model *m, const ampk_op_rec *r, uint32_t pos, uint32_t n, int run_terminal) {
    tx_ctx c; c.m = m; int64_t rc = ampk_tx_init(&c.op, sizeof c.op, m, sizeof *m, (int64_t)(uintptr_t)r, pos, n, run_terminal);
    while (rc == AMPK_OK && (rc = ampk_tx_next(&c.op, sizeof c.op)) >= TX_RUN)
        rc = (rc == TX_RULES) ? ampk_exec_logit_rules((ampk_model *)(uintptr_t)m, pos + n) : (c.op.dyn == TX_SERIAL) ? tx_worker(&c, 0u, 0u, (uint32_t)c.op.total)
           : ampk_run_par(m, (uint32_t)c.op.total, tx_worker, &c, (int)c.op.dyn);
    return (int)rc;
}
AMPK_COLD_OP int ampk_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) { return ampk_exec_ops(m, NULL, pos, n, run_terminal); }

/* Store one KV head row in binary16 or Q8_0 (Section 5.7). Any other kv_fmt is AMPK_ERR_UNSUPPORTED and stores nothing. */
AMPK_COLD_OP int ampk_store_kv_row(const ampk_model *m, const float *src, uint8_t *dst, uint32_t hd, uint32_t kv_fmt) {
    uint8_t a8[8u * AMPK_A8_32_BYTES]; int rc = (int)ampk_tx_kv_row((int64_t)(uintptr_t)src, (int64_t)(uintptr_t)dst, hd, kv_fmt);
    if (rc == TX_QUANT_32 && (rc = (int)m->tier->quant_a8_32(src, hd, a8)) == AMPK_OK) rc = (int)ampk_tx_q8_row((int64_t)(uintptr_t)a8, (int64_t)(uintptr_t)dst, hd / 32u);
    return rc;
}
