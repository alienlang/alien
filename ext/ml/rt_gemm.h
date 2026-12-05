#ifndef ALIEN_ML_RT_GEMM_H
#define ALIEN_ML_RT_GEMM_H

/* -------------------------------------------------------------------------
 * FP32 GEMM engine for the GEMM and BMM verbs: 2-D parallel tiling and full-width row tails.
 *
 * Covers row-major C = A @ B (no transposes) in f32 on AVX-512 builds with
 * M >= RT_GEMM_NSPLIT_MAX_M and N >= 64 (per batch for BMM), on the calling
 * thread below RT_GEMM_POOL_MIN_WORK and as a 2-D grid of tiles on the pool
 * above it (whole batch matrices per worker when batches outnumber workers).
 * Decode rows (M < RT_GEMM_NSPLIT_MAX_M keep the dedicated GEMV), narrower or
 * transposed products, other dtypes, CUDA and every non-AVX-512 build keep
 * rt_op_gemm unchanged.
 *
 * Numerics are those of rt_gemm_f32_tile: every output element is one FMA chain
 * over k = 0..K-1 in ascending order starting from +0, continued across K blocks
 * through C. A tile of any shape therefore produces the same bits, so the 2-D
 * partition, the row-tail kernels and the masked last column panel below all
 * agree bit for bit with the row-sharded kernel (and with CPU_LINEAR_BIAS and the
 * compiled plans, which keep using rt_gemm_dispatch).
 *
 * Why: rt_gemm_run gives each of T workers ceil(M / T) whole rows (or, for skinny
 * products, 32-column shards of all rows through the same tile kernels). A
 * 256-row product on 8 workers leaves 32-row shards, i.e. five 6-row strips plus
 * 2 rows that fall back to the 2-accumulator single-row path (a quarter of peak),
 * and every worker packs all of B. A 2 x 4 grid of 128-row blocks and 64-column
 * panels (with a 2-row tail kernel at full FMA rate) removes both costs; the grid
 * search below also reproduces the column shards where those are cheaper.
 *
 * Include after rt_ops.h (uses its row-sharding constants and rt_op_gemm). The
 * kernels here call nothing in rt_ops.h's GEMM, so its inlining of the panel
 * kernels into rt_gemm_f32_tile (which compiled plans keep using) is unchanged.
 * ------------------------------------------------------------------------- */

#if defined(__AVX512F__)

/* Mask of the first min(rem, 16) lanes. */
static inline __mmask16 rt_gemm2_m16(int64_t rem) {
    return rem >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << rem) - 1u);
}

/* Store/load mask of column vector Q in a panel of W vectors whose last vector has mask ml. */
#define RT_GEMM2_MQ(Q, W) ((Q) == (W) - 1 ? ml : (__mmask16)0xFFFF)
/* Accumulators for row i + R over the W active column vectors: zero on the first K block,
 * otherwise the partial sums already stored in C. Vectors past W are never touched, and a
 * row pointer is only formed for an existing row (no pointer past the panel's end). */
#define RT_GEMM2_DECL(R, W)                                                     \
    float *c##R = c + (i + (R)) * ldc;                                          \
    const float *a##R = a + (i + (R)) * lda;                                    \
    __m512 r##R##0 = first_k ? z : _mm512_maskz_loadu_ps(RT_GEMM2_MQ(0, W), c##R);             \
    __m512 r##R##1 = first_k || (W) < 2 ? z : _mm512_maskz_loadu_ps(RT_GEMM2_MQ(1, W), c##R + 16); \
    __m512 r##R##2 = first_k || (W) < 3 ? z : _mm512_maskz_loadu_ps(RT_GEMM2_MQ(2, W), c##R + 32); \
    __m512 r##R##3 = first_k || (W) < 4 ? z : _mm512_maskz_loadu_ps(RT_GEMM2_MQ(3, W), c##R + 48)
#define RT_GEMM2_STEP(R, W)                                                     \
    do {                                                                        \
        __m512 av = _mm512_set1_ps(a##R[j]);                                    \
        r##R##0 = _mm512_fmadd_ps(av, b0, r##R##0);                             \
        if ((W) >= 2) r##R##1 = _mm512_fmadd_ps(av, b1, r##R##1);               \
        if ((W) >= 3) r##R##2 = _mm512_fmadd_ps(av, b2, r##R##2);               \
        if ((W) >= 4) r##R##3 = _mm512_fmadd_ps(av, b3, r##R##3);               \
    } while (0)
#define RT_GEMM2_STORE(R, W)                                                    \
    do {                                                                        \
        _mm512_mask_storeu_ps(c##R, RT_GEMM2_MQ(0, W), r##R##0);                \
        if ((W) >= 2) _mm512_mask_storeu_ps(c##R + 16, RT_GEMM2_MQ(1, W), r##R##1); \
        if ((W) >= 3) _mm512_mask_storeu_ps(c##R + 32, RT_GEMM2_MQ(2, W), r##R##2); \
        if ((W) >= 4) _mm512_mask_storeu_ps(c##R + 48, RT_GEMM2_MQ(3, W), r##R##3); \
    } while (0)
#define RT_GEMM2_BLOCK_LOAD(W)                                                  \
    const float *bp = b + j * 64;                                               \
    __m512 b0 = _mm512_load_ps(bp);                                             \
    __m512 b1 = (W) >= 2 ? _mm512_load_ps(bp + 16) : z;                         \
    __m512 b2 = (W) >= 3 ? _mm512_load_ps(bp + 32) : z;                         \
    __m512 b3 = (W) >= 4 ? _mm512_load_ps(bp + 48) : z;                         \
    (void)b1; (void)b2; (void)b3
/* Every row of one packed panel with W column vectors: 6-row strips (24 accumulators at
 * W = 4, the rt_gemm_f32_panel64_avx512 register block), then the 1..5 remaining rows
 * keeping all W vectors per row, so even two rows run 2 * W independent FMA chains (the
 * generic kernel's single-row path has two). Rows are indexed from the panel base. */
#define RT_GEMM2_PANEL_BODY(W)                                                  \
    do {                                                                        \
        int64_t i = 0;                                                          \
        for (; i + 6 <= mr; i += 6) {                                           \
            RT_GEMM2_DECL(0, W); RT_GEMM2_DECL(1, W); RT_GEMM2_DECL(2, W);      \
            RT_GEMM2_DECL(3, W); RT_GEMM2_DECL(4, W); RT_GEMM2_DECL(5, W);      \
            for (int64_t j = 0; j < kc; ++j) {                                  \
                RT_GEMM2_BLOCK_LOAD(W);                                         \
                RT_GEMM2_STEP(0, W); RT_GEMM2_STEP(1, W); RT_GEMM2_STEP(2, W);  \
                RT_GEMM2_STEP(3, W); RT_GEMM2_STEP(4, W); RT_GEMM2_STEP(5, W);  \
            }                                                                   \
            RT_GEMM2_STORE(0, W); RT_GEMM2_STORE(1, W); RT_GEMM2_STORE(2, W);   \
            RT_GEMM2_STORE(3, W); RT_GEMM2_STORE(4, W); RT_GEMM2_STORE(5, W);   \
        }                                                                       \
        int64_t rem = mr - i;                                                   \
        if (rem >= 4) {                                                         \
            RT_GEMM2_DECL(0, W); RT_GEMM2_DECL(1, W); RT_GEMM2_DECL(2, W); RT_GEMM2_DECL(3, W); \
            if (rem == 5) {                                                     \
                RT_GEMM2_DECL(4, W);                                            \
                for (int64_t j = 0; j < kc; ++j) {                              \
                    RT_GEMM2_BLOCK_LOAD(W);                                     \
                    RT_GEMM2_STEP(0, W); RT_GEMM2_STEP(1, W); RT_GEMM2_STEP(2, W); \
                    RT_GEMM2_STEP(3, W); RT_GEMM2_STEP(4, W);                   \
                }                                                               \
                RT_GEMM2_STORE(4, W);                                           \
            } else {                                                            \
                for (int64_t j = 0; j < kc; ++j) {                              \
                    RT_GEMM2_BLOCK_LOAD(W);                                     \
                    RT_GEMM2_STEP(0, W); RT_GEMM2_STEP(1, W); RT_GEMM2_STEP(2, W); \
                    RT_GEMM2_STEP(3, W);                                        \
                }                                                               \
            }                                                                   \
            RT_GEMM2_STORE(0, W); RT_GEMM2_STORE(1, W); RT_GEMM2_STORE(2, W); RT_GEMM2_STORE(3, W); \
        } else if (rem >= 2) {                                                  \
            RT_GEMM2_DECL(0, W); RT_GEMM2_DECL(1, W);                           \
            if (rem == 3) {                                                     \
                RT_GEMM2_DECL(2, W);                                            \
                for (int64_t j = 0; j < kc; ++j) {                              \
                    RT_GEMM2_BLOCK_LOAD(W);                                     \
                    RT_GEMM2_STEP(0, W); RT_GEMM2_STEP(1, W); RT_GEMM2_STEP(2, W); \
                }                                                               \
                RT_GEMM2_STORE(2, W);                                           \
            } else {                                                            \
                for (int64_t j = 0; j < kc; ++j) {                              \
                    RT_GEMM2_BLOCK_LOAD(W);                                     \
                    RT_GEMM2_STEP(0, W); RT_GEMM2_STEP(1, W);                   \
                }                                                               \
            }                                                                   \
            RT_GEMM2_STORE(0, W); RT_GEMM2_STORE(1, W);                         \
        } else if (rem == 1) {                                                  \
            RT_GEMM2_DECL(0, W);                                                \
            for (int64_t j = 0; j < kc; ++j) {                                  \
                RT_GEMM2_BLOCK_LOAD(W);                                         \
                RT_GEMM2_STEP(0, W);                                            \
            }                                                                   \
            RT_GEMM2_STORE(0, W);                                               \
        }                                                                       \
    } while (0)

/* All mr rows of one packed panel of up to 64 columns: w = 1..4 column vectors, the last
 * one masked by ml (B is zero-padded past the panel width). Every element is the same
 * ascending-K FMA chain from +0 (first K block) or from its partial sum in C. */
static void rt_gemm2_f32_panel64(const float * __restrict__ a, int64_t lda,
                                 const float * __restrict__ b,
                                 float * __restrict__ c, int64_t ldc,
                                 int64_t mr, int64_t kc, bool first_k, int w, __mmask16 ml) {
    const __m512 z = _mm512_setzero_ps();
    switch (w) {
        case 1: RT_GEMM2_PANEL_BODY(1); break;
        case 2: RT_GEMM2_PANEL_BODY(2); break;
        case 3: RT_GEMM2_PANEL_BODY(3); break;
        default: RT_GEMM2_PANEL_BODY(4); break;
    }
}
#undef RT_GEMM2_MQ
#undef RT_GEMM2_DECL
#undef RT_GEMM2_STEP
#undef RT_GEMM2_STORE
#undef RT_GEMM2_BLOCK_LOAD
#undef RT_GEMM2_PANEL_BODY

/* Rows [m0, m1) x columns [n0, n1) of C = A @ B: 64-column panels of B packed once per K
 * block and shared by every row of the tile. A narrower last panel is zero-padded in the
 * pack and written through column masks, so every column keeps the same FMA chain. */
static void rt_gemm2_f32_tile(const float *A, const float *B, float *C,
                              int64_t N, int64_t K,
                              int64_t m0, int64_t m1, int64_t n0, int64_t n1) {
    if (m0 >= m1 || n0 >= n1 || K <= 0) return;
    enum { KC = 128 };
    _Alignas(64) float packB[KC * 64];
    for (int64_t pc = 0; pc < K; pc += KC) {
        int64_t kc = K - pc < KC ? K - pc : KC;
        bool first_k = pc == 0;
        for (int64_t jc = n0; jc < n1; jc += 64) {
            int64_t nc = n1 - jc < 64 ? n1 - jc : 64;
            int w = (int)((nc + 15) / 16);
            __mmask16 ml = rt_gemm2_m16(nc - 16 * (w - 1));
            for (int64_t j = 0; j < kc; ++j) {
                const float *src = B + (pc + j) * N + jc;
                for (int q = 0; q < w; ++q)
                    _mm512_store_ps(packB + j * 64 + 16 * q,
                                    _mm512_maskz_loadu_ps(q == w - 1 ? ml : (__mmask16)0xFFFF, src + 16 * q));
            }
            rt_gemm2_f32_panel64(A + m0 * K + pc, K, packB, C + m0 * N + jc, N, m1 - m0, kc, first_k, w, ml);
        }
    }
}

/* One parallel product of nb batched matrices (strides mk, kn, mn), each a gm x gn grid of
 * tiles with balanced rows and 32-column units. */
typedef struct {
    const float *A, *B;
    float *C;
    int64_t M, N, K;
    int gm, gn;
    int64_t rows, cols;
    int64_t nb, mk, kn, mn;
} RtGemm2Ctx;

/* Workers take tiles tid, tid + nthreads, ... of every batch, so any pool width covers the
 * whole set; each tile writes its own block of C. */
static void rt_gemm2_task(void *ctx, int tid, int nthreads) {
    const RtGemm2Ctx *g = (const RtGemm2Ctx *)ctx;
    int64_t per = (int64_t)g->gm * g->gn;
    for (int64_t t = tid; t < g->nb * per; t += nthreads) {
        int64_t bi = t / per, tt = t % per;
        int64_t m0 = (tt / g->gn) * g->rows, n0 = (tt % g->gn) * g->cols;
        int64_t m1 = m0 + g->rows < g->M ? m0 + g->rows : g->M;
        int64_t n1 = n0 + g->cols < g->N ? n0 + g->cols : g->N;
        if (m0 < m1 && n0 < n1)
            rt_gemm2_f32_tile(g->A + bi * g->mk, g->B + bi * g->kn, g->C + bi * g->mn, g->N, g->K,
                              m0, m1, n0, n1);
    }
}

/* Picks the grid with the smallest largest-tile cost over at most nt workers. Per K step a
 * tile costs rows * cols FMAs, a single leftover row runs at half rate (four FMA chains),
 * and packing its B panels adds about 4 * cols, so tall thin shards that re-pack all of B,
 * idle column panels and badly balanced row blocks all lose. */
static void rt_gemm2_grid(int64_t M, int64_t N, int nt, RtGemm2Ctx *g) {
    int64_t un = (N + 31) / 32;
    double best = -1.0;
    for (int gm = 1; gm <= nt && (int64_t)gm <= M; ++gm) {
        int gn = nt / gm;
        if ((int64_t)gn > un) gn = (int)un;
        int64_t rows = (M + gm - 1) / gm, cols = 32 * ((un + gn - 1) / gn);
        if (cols > N) cols = N;
        double cost = (double)cols * ((double)rows + (rows % 6 == 1 ? 1.0 : 0.0) + 4.0);
        if (best < 0.0 || cost < best ||
            (cost == best && (int64_t)gm * gn < (int64_t)g->gm * g->gn)) {
            best = cost;
            g->gm = gm;
            g->gn = gn;
            g->rows = rows;
            g->cols = cols;
        }
    }
}

/* Worker count a pooled product would use (initializes the pool like rt_cfo_sdpa_threads). */
static inline int rt_gemm2_threads(RtState *st) {
    rt_pool_init(&st->pool);
    return st->pool.nthreads > 1 ? st->pool.nthreads : 1;
}

/* True when this engine runs the product: AVX-512 f32 without transposes, at least
 * RT_GEMM_NSPLIT_MAX_M rows (decode rows keep the dedicated GEMV and its column shards)
 * and one 64-column panel. */
static inline bool rt_gemm2_f32_covers(int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b) {
    return !trans_a && !trans_b && M >= RT_GEMM_NSPLIT_MAX_M && N >= 64 && K >= 1;
}

/* Runs nb covered products (batch strides mk, kn, mn) on the calling thread below the
 * rt_gemm_run / rt_op_bmm work threshold, else on the pool: whole matrices per worker when
 * there are at least as many batches as workers, otherwise a grid over the spare workers. */
static void rt_gemm2_f32_batched(RtState *st, const float *A, const float *B, float *C, int64_t nb,
                                 int64_t M, int64_t N, int64_t K, int64_t mk, int64_t kn, int64_t mn) {
    RtGemm2Ctx g = { A, B, C, M, N, K, 1, 1, M, N, nb, mk, kn, mn };
    double work = (double)nb * (double)M * (double)N * (double)K;
    if (work >= RT_GEMM_POOL_MIN_WORK) {
        int nt = rt_gemm2_threads(st);
        if (nb < nt) rt_gemm2_grid(M, N, (int)(nt / nb), &g);
        int64_t tasks = nb * g.gm * g.gn;
        if (tasks > 1) {
            rt_pool_run(&st->pool, tasks < nt ? (int)tasks : nt, rt_gemm2_task, &g);
            return;
        }
    }
    rt_gemm2_task(&g, 0, 1);
}
#endif

/* GEMM verb: covered f32 products run on the engine above with rt_op_gemm's validation and
 * uninitialized f32 output; every other dtype, layout, shape or error defers to rt_op_gemm. */
static bool rt_gemm2_op(RtState *st, const RtSlot *a, const RtSlot *b,
                        int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
#if defined(__AVX512F__)
    int64_t mk = 0, kn = 0, mn = 0;
    if (!st->is_cuda && a && b && !a->is_cuda && !b->is_cuda &&
        a->dtype == DT_F32 && b->dtype == DT_F32 &&
        M > 0 && N > 0 && K > 0 &&
        !__builtin_mul_overflow(M, K, &mk) && !__builtin_mul_overflow(K, N, &kn) &&
        !__builtin_mul_overflow(M, N, &mn) && a->numel >= mk && b->numel >= kn &&
        rt_gemm2_f32_covers(M, N, K, trans_a, trans_b)) {
        int slot = rt_alloc_slot_ex(st, DT_F32, mn, false, out_h, errbuf, errsz);
        if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
        rt_gemm2_f32_batched(st, (const float *)a->host_ptr, (const float *)b->host_ptr,
                             (float *)st->slots[slot].host_ptr, 1, M, N, K, mk, kn, mn);
        return true;
    }
#endif
    return rt_op_gemm(st, a, b, M, N, K, trans_a, trans_b, out_h, errcode, errbuf, errsz);
}

/* BMM verb: covered f32 batches run on the same engine with rt_op_bmm's validation and
 * uninitialized f32 output (every batch element keeps its FMA chain); everything else,
 * including empty products and errors, defers to rt_op_bmm. */
static bool rt_gemm2_bmm_op(RtState *st, const RtSlot *a, const RtSlot *b,
                            int64_t nb, int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                            uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
#if defined(__AVX512F__)
    int64_t mk = 0, bmk = 0, kn = 0, bkn = 0, mn = 0, bmn = 0;
    if (!st->is_cuda && a && b && !a->is_cuda && !b->is_cuda &&
        a->dtype == DT_F32 && b->dtype == DT_F32 &&
        nb > 0 && M > 0 && N > 0 && K > 0 &&
        !__builtin_mul_overflow(M, K, &mk) && !__builtin_mul_overflow(nb, mk, &bmk) &&
        !__builtin_mul_overflow(K, N, &kn) && !__builtin_mul_overflow(nb, kn, &bkn) &&
        !__builtin_mul_overflow(M, N, &mn) && !__builtin_mul_overflow(nb, mn, &bmn) &&
        a->numel >= bmk && b->numel >= bkn &&
        rt_gemm2_f32_covers(M, N, K, trans_a, trans_b)) {
        int slot = rt_alloc_slot_ex(st, DT_F32, bmn, false, out_h, errbuf, errsz);
        if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
        rt_gemm2_f32_batched(st, (const float *)a->host_ptr, (const float *)b->host_ptr,
                             (float *)st->slots[slot].host_ptr, nb, M, N, K, mk, kn, mn);
        return true;
    }
#endif
    return rt_op_bmm(st, a, b, nb, M, N, K, trans_a, trans_b, out_h, errcode, errbuf, errsz);
}

#endif
