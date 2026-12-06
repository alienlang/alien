#ifndef ALIEN_ML_RT_GEMM_H
#define ALIEN_ML_RT_GEMM_H

/* -------------------------------------------------------------------------
 * FP32 GEMM engine for GEMM, BMM, compiled plans, CPU_LINEAR_BIAS, and GEMM_EPI:
 * 2-D parallel tiling, full-width row tails, and all four transpose layouts.
 *
 * Covers row-major C = op(A) @ op(B) (all four trans_a/trans_b combinations) in f32
 * on AVX-512 builds with M >= RT_GEMM_NSPLIT_MAX_M and N >= 64 (per batch for BMM),
 * on the calling thread below RT_GEMM_POOL_MIN_WORK and as a 2-D grid of tiles on
 * the pool above it (whole batch matrices per worker when batches outnumber workers).
 * Decode rows (M < RT_GEMM_NSPLIT_MAX_M keep the dedicated GEMV and column-sharded
 * kernels), narrower products (N < 64), other dtypes, CUDA and every non-AVX-512
 * build keep rt_op_gemm / rt_gemm_dispatch unchanged.
 *
 * Numerics are those of rt_gemm_f32_tile: every output element is one FMA chain
 * over k = 0..K-1 in ascending order starting from +0, continued across K blocks
 * through C. A tile of any shape or transpose layout therefore produces the same
 * bits, so the 2-D partition, the row-tail kernels, the masked last column panel,
 * CPU_LINEAR_BIAS, GEMM_EPI, and compiled plans all agree bit for bit with the
 * row-sharded kernel in rt_ops.h.
 *
 * Why: rt_gemm_run gives each of T workers ceil(M / T) whole rows (or, for skinny
 * products, 32-column shards of all rows through the 32-column panel kernel), and
 * rt_op_bmm assigns at most one worker per batch matrix. Transposed inputs also
 * fell back to the 32-column panel (re-packing A^T on every column panel). Here
 * trans_b=1 transpose-packs 64-column panels of B^T once per K block with 8x8
 * register transposes, and trans_a=1 broadcasts 6-row strips directly from
 * contiguous rows of A^T (K x M) with zero packing of A; a 2-D grid over
 * 64-column panels (with full-width 1..5 row-tail kernels) avoids duplicate B
 * packing and uses all workers even when batch count < nthreads.
 *
 * Include after rt_ops.h (uses its row-sharding constants, rt_store_transpose8_f32,
 * and rt_op_gemm). The microkernels here call nothing in rt_ops.h's GEMM, so its
 * inlining of the panel kernels into rt_gemm_f32_tile (kept for N < 64 and
 * M < RT_GEMM_NSPLIT_MAX_M fallbacks) is unchanged.
 * ------------------------------------------------------------------------- */

#if defined(__AVX512F__)

/* Mask of the first min(rem, 16) lanes. */
static inline __mmask16 rt_gemm2_m16(int64_t rem) {
    return rem >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << rem) - 1u);
}

/* Store/load mask of column vector Q in a panel of W vectors whose last vector has mask ml. */
#define RT_GEMM2_MQ(Q, W) ((Q) == (W) - 1 ? ml : (__mmask16)0xFFFF)
/* Partial sums of column vector Q of row R read back from C. Lanes of the last vector past the
 * panel width repeat that vector's first column, as both op(B) packers do, so they replay a real
 * column's FMA chain whatever a compiler does with the FMA mask: no lane ever computes an
 * operation the reference kernels do not (an FP-trapping daemon would see +Inf * 0 otherwise). */
#define RT_GEMM2_CLOAD(R, Q, W)                                                 \
    (!full_ && (Q) == (W) - 1 ? _mm512_mask_loadu_ps(_mm512_set1_ps(c##R[16 * (Q)]), ml, c##R + 16 * (Q)) \
                            : _mm512_loadu_ps(c##R + 16 * (Q)))
/* One FMA of column vector Q; the last vector's is also masked by ml, so its padding lanes
 * keep their (real-column) value and the masked store drops them. Bodies for full panels
 * (full_: every lane of the last vector is a real column) skip both the mask and the copies. */
#define RT_GEMM2_FMA(R, Q, W)                                                   \
    r##R##Q = !full_ && (Q) == (W) - 1 ? _mm512_mask3_fmadd_ps(av, b##Q, r##R##Q, ml) \
                                     : _mm512_fmadd_ps(av, b##Q, r##R##Q)
/* Accumulators for row i + R over the W active column vectors: zero on the first K block,
 * otherwise the partial sums already stored in C. Vectors past W are never touched, and a
 * row pointer is only formed for an existing row (no pointer past the panel's end). */
#define RT_GEMM2_DECL(R, W)                                                     \
    float *c##R = c + (i + (R)) * ldc;                                          \
    const float *a##R = a + (i + (R)) * lda;                                    \
    __m512 r##R##0 = first_k ? z : RT_GEMM2_CLOAD(R, 0, W);                    \
    __m512 r##R##1 = first_k || (W) < 2 ? z : RT_GEMM2_CLOAD(R, 1, W);         \
    __m512 r##R##2 = first_k || (W) < 3 ? z : RT_GEMM2_CLOAD(R, 2, W);         \
    __m512 r##R##3 = first_k || (W) < 4 ? z : RT_GEMM2_CLOAD(R, 3, W)
#define RT_GEMM2_STEP(R, W)                                                     \
    do {                                                                        \
        __m512 av = _mm512_set1_ps(a##R[j]);                                    \
        RT_GEMM2_FMA(R, 0, W);                                                  \
        if ((W) >= 2) RT_GEMM2_FMA(R, 1, W);                                    \
        if ((W) >= 3) RT_GEMM2_FMA(R, 2, W);                                    \
        if ((W) >= 4) RT_GEMM2_FMA(R, 3, W);                                    \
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
#define RT_GEMM2_PANEL_BODY(W, F)                                               \
    do {                                                                        \
        const bool full_ = (F);                                                 \
        (void)full_;                                                            \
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

/* All mr rows of one packed panel of up to 64 columns for A^T (stored K x M, stride lda = M).
 * At each K step j, the 1..6 elements of the current row strip are contiguous at a + j * lda + i,
 * so no packing of A is needed while keeping the exact ascending-K FMA chain. */
#define RT_GEMM2_TA_DECL(R, W)                                                  \
    float *c##R = c + (i + (R)) * ldc;                                          \
    __m512 r##R##0 = first_k ? z : RT_GEMM2_CLOAD(R, 0, W);                    \
    __m512 r##R##1 = first_k || (W) < 2 ? z : RT_GEMM2_CLOAD(R, 1, W);         \
    __m512 r##R##2 = first_k || (W) < 3 ? z : RT_GEMM2_CLOAD(R, 2, W);         \
    __m512 r##R##3 = first_k || (W) < 4 ? z : RT_GEMM2_CLOAD(R, 3, W)
#define RT_GEMM2_TA_STEP(R, W)                                                  \
    do {                                                                        \
        __m512 av = _mm512_set1_ps(ap[(R)]);                                    \
        RT_GEMM2_FMA(R, 0, W);                                                  \
        if ((W) >= 2) RT_GEMM2_FMA(R, 1, W);                                    \
        if ((W) >= 3) RT_GEMM2_FMA(R, 2, W);                                    \
        if ((W) >= 4) RT_GEMM2_FMA(R, 3, W);                                    \
    } while (0)
#define RT_GEMM2_TA_PANEL_BODY(W, F)                                            \
    do {                                                                        \
        const bool full_ = (F);                                                 \
        (void)full_;                                                            \
        int64_t i = 0;                                                          \
        for (; i + 6 <= mr; i += 6) {                                           \
            RT_GEMM2_TA_DECL(0, W); RT_GEMM2_TA_DECL(1, W); RT_GEMM2_TA_DECL(2, W); \
            RT_GEMM2_TA_DECL(3, W); RT_GEMM2_TA_DECL(4, W); RT_GEMM2_TA_DECL(5, W); \
            for (int64_t j = 0; j < kc; ++j) {                                  \
                const float *ap = a + j * lda + i;                              \
                RT_GEMM2_BLOCK_LOAD(W);                                         \
                RT_GEMM2_TA_STEP(0, W); RT_GEMM2_TA_STEP(1, W); RT_GEMM2_TA_STEP(2, W); \
                RT_GEMM2_TA_STEP(3, W); RT_GEMM2_TA_STEP(4, W); RT_GEMM2_TA_STEP(5, W); \
            }                                                                   \
            RT_GEMM2_STORE(0, W); RT_GEMM2_STORE(1, W); RT_GEMM2_STORE(2, W);   \
            RT_GEMM2_STORE(3, W); RT_GEMM2_STORE(4, W); RT_GEMM2_STORE(5, W);   \
        }                                                                       \
        int64_t rem = mr - i;                                                   \
        if (rem >= 4) {                                                         \
            RT_GEMM2_TA_DECL(0, W); RT_GEMM2_TA_DECL(1, W); RT_GEMM2_TA_DECL(2, W); RT_GEMM2_TA_DECL(3, W); \
            if (rem == 5) {                                                     \
                RT_GEMM2_TA_DECL(4, W);                                         \
                for (int64_t j = 0; j < kc; ++j) {                              \
                    const float *ap = a + j * lda + i;                          \
                    RT_GEMM2_BLOCK_LOAD(W);                                     \
                    RT_GEMM2_TA_STEP(0, W); RT_GEMM2_TA_STEP(1, W); RT_GEMM2_TA_STEP(2, W); \
                    RT_GEMM2_TA_STEP(3, W); RT_GEMM2_TA_STEP(4, W);             \
                }                                                               \
                RT_GEMM2_STORE(4, W);                                           \
            } else {                                                            \
                for (int64_t j = 0; j < kc; ++j) {                              \
                    const float *ap = a + j * lda + i;                          \
                    RT_GEMM2_BLOCK_LOAD(W);                                     \
                    RT_GEMM2_TA_STEP(0, W); RT_GEMM2_TA_STEP(1, W); RT_GEMM2_TA_STEP(2, W); \
                    RT_GEMM2_TA_STEP(3, W);                                     \
                }                                                               \
            }                                                                   \
            RT_GEMM2_STORE(0, W); RT_GEMM2_STORE(1, W); RT_GEMM2_STORE(2, W); RT_GEMM2_STORE(3, W); \
        } else if (rem >= 2) {                                                  \
            RT_GEMM2_TA_DECL(0, W); RT_GEMM2_TA_DECL(1, W);                     \
            if (rem == 3) {                                                     \
                RT_GEMM2_TA_DECL(2, W);                                         \
                for (int64_t j = 0; j < kc; ++j) {                              \
                    const float *ap = a + j * lda + i;                          \
                    RT_GEMM2_BLOCK_LOAD(W);                                     \
                    RT_GEMM2_TA_STEP(0, W); RT_GEMM2_TA_STEP(1, W); RT_GEMM2_TA_STEP(2, W); \
                }                                                               \
                RT_GEMM2_STORE(2, W);                                           \
            } else {                                                            \
                for (int64_t j = 0; j < kc; ++j) {                              \
                    const float *ap = a + j * lda + i;                          \
                    RT_GEMM2_BLOCK_LOAD(W);                                     \
                    RT_GEMM2_TA_STEP(0, W); RT_GEMM2_TA_STEP(1, W);             \
                }                                                               \
            }                                                                   \
            RT_GEMM2_STORE(0, W); RT_GEMM2_STORE(1, W);                         \
        } else if (rem == 1) {                                                  \
            RT_GEMM2_TA_DECL(0, W);                                             \
            for (int64_t j = 0; j < kc; ++j) {                                  \
                const float *ap = a + j * lda + i;                              \
                RT_GEMM2_BLOCK_LOAD(W);                                         \
                RT_GEMM2_TA_STEP(0, W);                                         \
            }                                                                   \
            RT_GEMM2_STORE(0, W);                                               \
        }                                                                       \
    } while (0)

static void rt_gemm2_f32_panel64(const float * __restrict__ a, int64_t lda,
                                 const float * __restrict__ b,
                                 float * __restrict__ c, int64_t ldc,
                                 int64_t mr, int64_t kc, bool first_k, int w, __mmask16 ml) {
    const __m512 z = _mm512_setzero_ps();
    switch (w) {
        case 1: RT_GEMM2_PANEL_BODY(1, 0); break;
        case 2: RT_GEMM2_PANEL_BODY(2, 0); break;
        case 3: RT_GEMM2_PANEL_BODY(3, 0); break;
        default:
            if (ml == (__mmask16)0xFFFF) RT_GEMM2_PANEL_BODY(4, 1);
            else RT_GEMM2_PANEL_BODY(4, 0);
            break;
    }
}

static void rt_gemm2_f32_panel64_ta(const float * __restrict__ a, int64_t lda,
                                    const float * __restrict__ b,
                                    float * __restrict__ c, int64_t ldc,
                                    int64_t mr, int64_t kc, bool first_k, int w, __mmask16 ml) {
    const __m512 z = _mm512_setzero_ps();
    switch (w) {
        case 1: RT_GEMM2_TA_PANEL_BODY(1, 0); break;
        case 2: RT_GEMM2_TA_PANEL_BODY(2, 0); break;
        case 3: RT_GEMM2_TA_PANEL_BODY(3, 0); break;
        default:
            if (ml == (__mmask16)0xFFFF) RT_GEMM2_TA_PANEL_BODY(4, 1);
            else RT_GEMM2_TA_PANEL_BODY(4, 0);
            break;
    }
}
#undef RT_GEMM2_MQ
#undef RT_GEMM2_CLOAD
#undef RT_GEMM2_FMA
#undef RT_GEMM2_DECL
#undef RT_GEMM2_STEP
#undef RT_GEMM2_STORE
#undef RT_GEMM2_BLOCK_LOAD
#undef RT_GEMM2_PANEL_BODY
#undef RT_GEMM2_TA_DECL
#undef RT_GEMM2_TA_STEP
#undef RT_GEMM2_TA_PANEL_BODY

/* Transpose-packs nc rows x kc cols of B^T (row stride K) into packB (kc rows x 64 cols,
 * stride 64), filling columns [nc, 16 * w) with copies of column 16 * (w - 1), the last
 * vector's first column (see RT_GEMM2_CLOAD), so the padding lanes never hold uninitialized
 * stack bytes or a zero an infinite A element could meet. Row-outer 8x8 blocks keep at most
 * 8 input streams active. */
static inline void rt_gemm2_pack_bt(const float * __restrict__ src, int64_t K,
                                    float * __restrict__ dst, int64_t nc, int64_t kc, int w) {
    const int64_t r8 = nc & ~(int64_t)7;
    const int64_t c8 = kc & ~(int64_t)7;
    for (int64_t r = 0; r < r8; r += 8) {
        for (int64_t c = 0; c < c8; c += 8) {
            __m256 v[8];
            const float *sp = src + r * K + c;
            for (int i = 0; i < 8; ++i) v[i] = _mm256_loadu_ps(sp + i * K);
            rt_store_transpose8_f32(dst + c * 64 + r, 64, v);
        }
        for (int64_t c = c8; c < kc; ++c)
            for (int i = 0; i < 8; ++i) dst[c * 64 + r + i] = src[(r + i) * K + c];
    }
    for (int64_t r = r8; r < nc; ++r)
        for (int64_t c = 0; c < kc; ++c) dst[c * 64 + r] = src[r * K + c];
    const int64_t pad = (int64_t)w * 16;
    if (nc < pad) {
        const int64_t c0 = pad - 16;
        for (int64_t c = 0; c < kc; ++c)
            for (int64_t r = nc; r < pad; ++r) dst[c * 64 + r] = dst[c * 64 + c0];
    }
}

/* Adds bias[jc..jc+nc) in-place to C[m0..m1, jc..jc+nc) while the 64-col panel is cache-hot. */
static inline void rt_gemm2_add_bias_panel(float * __restrict__ c, int64_t ldc,
                                           const float * __restrict__ bias,
                                           int64_t mr, int w, __mmask16 ml) {
    const __m512 z = _mm512_setzero_ps();
    __m512 bv0 = _mm512_maskz_loadu_ps(w == 1 ? ml : (__mmask16)0xFFFF, bias);
    __m512 bv1 = w >= 2 ? _mm512_maskz_loadu_ps(w == 2 ? ml : (__mmask16)0xFFFF, bias + 16) : z;
    __m512 bv2 = w >= 3 ? _mm512_maskz_loadu_ps(w == 3 ? ml : (__mmask16)0xFFFF, bias + 32) : z;
    __m512 bv3 = w >= 4 ? _mm512_maskz_loadu_ps(ml, bias + 48) : z;
    for (int64_t r = 0; r < mr; ++r) {
        float *cr = c + r * ldc;
        __mmask16 m0 = w == 1 ? ml : (__mmask16)0xFFFF;
        _mm512_mask_storeu_ps(cr, m0, _mm512_add_ps(_mm512_maskz_loadu_ps(m0, cr), bv0));
        if (w >= 2) {
            __mmask16 m1 = w == 2 ? ml : (__mmask16)0xFFFF;
            _mm512_mask_storeu_ps(cr + 16, m1, _mm512_add_ps(_mm512_maskz_loadu_ps(m1, cr + 16), bv1));
        }
        if (w >= 3) {
            __mmask16 m2 = w == 3 ? ml : (__mmask16)0xFFFF;
            _mm512_mask_storeu_ps(cr + 32, m2, _mm512_add_ps(_mm512_maskz_loadu_ps(m2, cr + 32), bv2));
        }
        if (w >= 4)
            _mm512_mask_storeu_ps(cr + 48, ml, _mm512_add_ps(_mm512_maskz_loadu_ps(ml, cr + 48), bv3));
    }
}

/* Rows [m0, m1) x columns [n0, n1) of C = op(A) @ op(B) (+ optional bias): 64-column panels
 * of B (or B^T) packed once per K block and shared by every row of the tile. A narrower last
 * panel pads its last vector with copies of that vector's first column and is written through
 * column masks, so every column keeps the exact ascending-K FMA chain and no padding lane
 * computes anything a real column does not. */
static void rt_gemm2_f32_tile(const float *A, const float *B, const float *bias, float *C,
                              int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                              int64_t m0, int64_t m1, int64_t n0, int64_t n1) {
    if (m0 >= m1 || n0 >= n1 || K <= 0) return;
    enum { KC = 128 };
    _Alignas(64) float packB[KC * 64];
    const int64_t mr = m1 - m0;
    for (int64_t pc = 0; pc < K; pc += KC) {
        int64_t kc = K - pc < KC ? K - pc : KC;
        bool first_k = pc == 0;
        bool last_k = pc + kc == K;
        for (int64_t jc = n0; jc < n1; jc += 64) {
            int64_t nc = n1 - jc < 64 ? n1 - jc : 64;
            int w = (int)((nc + 15) / 16);
            __mmask16 ml = rt_gemm2_m16(nc - 16 * (w - 1));
            if (!trans_b) {
                for (int64_t j = 0; j < kc; ++j) {
                    const float *src = B + (pc + j) * N + jc;
                    for (int q = 0; q < w; ++q)
                        _mm512_store_ps(packB + j * 64 + 16 * q,
                                        q == w - 1 && ml != (__mmask16)0xFFFF
                                            ? _mm512_mask_loadu_ps(_mm512_set1_ps(src[16 * q]), ml, src + 16 * q)
                                            : _mm512_loadu_ps(src + 16 * q));
                }
            } else {
                rt_gemm2_pack_bt(B + jc * K + pc, K, packB, nc, kc, w);
            }
            if (!trans_a)
                rt_gemm2_f32_panel64(A + m0 * K + pc, K, packB, C + m0 * N + jc, N, mr, kc, first_k, w, ml);
            else
                rt_gemm2_f32_panel64_ta(A + pc * M + m0, M, packB, C + m0 * N + jc, N, mr, kc, first_k, w, ml);
            if (last_k && bias)
                rt_gemm2_add_bias_panel(C + m0 * N + jc, N, bias + jc, mr, w, ml);
        }
    }
}

/* One parallel product of nb batched matrices (strides mk, kn, mn), each a gm x gn grid of
 * tiles with balanced rows and 32-column units. */
typedef struct {
    const float *A, *B, *bias;
    float *C;
    int64_t M, N, K;
    bool trans_a, trans_b;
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
            rt_gemm2_f32_tile(g->A + bi * g->mk, g->B + bi * g->kn, g->bias, g->C + bi * g->mn,
                              g->M, g->N, g->K, g->trans_a, g->trans_b, m0, m1, n0, n1);
    }
}

/* Picks the grid with the smallest largest-tile cost over at most nt workers. Per K step a
 * tile costs rows * cols FMAs, a single leftover row runs at half rate (four FMA chains),
 * packing B panels adds ~4 * cols and streaming A adds ~2 * rows, so tall thin shards that
 * re-stream all of A, wide flat shards that re-pack all of B, narrow half-width panels and
 * badly balanced row blocks all lose. */
static void rt_gemm2_grid(int64_t M, int64_t N, int nt, RtGemm2Ctx *g) {
    int64_t un = (N + 31) / 32;
    double best = -1.0;
    for (int gm = 1; gm <= nt && (int64_t)gm <= M; ++gm) {
        int gn = nt / gm;
        if ((int64_t)gn > un) gn = (int)un;
        int64_t rows = (M + gm - 1) / gm, cols = 32 * ((un + gn - 1) / gn);
        if (cols > N) cols = N;
        double cost = (double)cols * ((double)rows + (rows % 6 == 1 ? 1.0 : 0.0)) +
                      4.0 * (double)cols + 2.0 * (double)rows;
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

/* The grid of rt_gemm2_f32_batched for nb > 1 batches: the per-batch grid with the smallest
 * makespan on nt workers, whose nb * gm * gn tiles run in ceil(tiles / nt) rounds (so batches
 * are split into tiles whenever that balances the workers). Per K step a tile costs
 * rows * cols FMAs, a single leftover row runs at half rate (four FMA chains), packing its
 * op(B) panels adds about pk * cols (a transposing pack costs more than a copy) and streaming
 * A about 2 * rows. A tile taller than 768 rows no longer keeps its 128-deep op(A) block in L2
 * next to the packed panel and C, so each further 64-column panel re-reads those rows from L3.
 * Ties keep fewer tiles. */
static void rt_gemm2_grid_batched(int64_t nb, int64_t M, int64_t N, int nt, bool tb, RtGemm2Ctx *g) {
    int64_t un = (N + 31) / 32;
    double pk = tb ? 12.0 : 4.0, best = -1.0;
    for (int gm = 1; gm <= nt && (int64_t)gm <= M; ++gm) {
        for (int gn = 1; gm * gn <= nt && (int64_t)gn <= un; ++gn) {
            int64_t rows = (M + gm - 1) / gm, cols = 32 * ((un + gn - 1) / gn);
            if (cols > N) cols = N;
            int64_t tiles = nb * gm * gn, rounds = (tiles + nt - 1) / nt, panels = (cols + 63) / 64;
            double spill = rows > 768 ? 8.0 * (double)rows * (double)(panels - 1) : 0.0;
            double cost = (double)rounds * ((double)cols * ((double)rows + (rows % 6 == 1 ? 1.0 : 0.0) + pk) +
                                            2.0 * (double)rows + spill);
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
}

/* Worker count a pooled product would use (initializes the pool like rt_cfo_sdpa_threads). */
static inline int rt_gemm2_threads(RtState *st) {
    rt_pool_init(&st->pool);
    return st->pool.nthreads > 1 ? st->pool.nthreads : 1;
}

/* True when this engine runs the product: AVX-512 f32 (any transpose layout) with at least
 * RT_GEMM_NSPLIT_MAX_M rows (decode rows keep the dedicated GEMV and its column shards)
 * and one 64-column panel. */
static inline bool rt_gemm2_f32_covers(int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b) {
    (void)trans_a;
    (void)trans_b;
    return M >= RT_GEMM_NSPLIT_MAX_M && N >= 64 && K >= 1;
}

/* Runs nb covered products (batch strides mk, kn, mn) on the calling thread below the
 * rt_gemm_run / rt_op_bmm work threshold, else on the pool as the grid rt_gemm2_grid (one
 * product) or rt_gemm2_grid_batched (batches) picks. */
static void rt_gemm2_f32_batched(RtState *st, const float *A, const float *B, const float *bias,
                                 float *C, int64_t nb, int64_t M, int64_t N, int64_t K,
                                 int64_t mk, int64_t kn, int64_t mn, bool trans_a, bool trans_b) {
    RtGemm2Ctx g = { A, B, bias, C, M, N, K, trans_a, trans_b, 1, 1, M, N, nb, mk, kn, mn };
    double work = (double)nb * (double)M * (double)N * (double)K;
    if (work >= RT_GEMM_POOL_MIN_WORK) {
        int nt = rt_gemm2_threads(st);
        if (nt > 1 && nb == 1) rt_gemm2_grid(M, N, nt, &g);
        else if (nt > 1) rt_gemm2_grid_batched(nb, M, N, nt, trans_b, &g);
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
        rt_gemm2_f32_batched(st, (const float *)a->host_ptr, (const float *)b->host_ptr, NULL,
                             (float *)st->slots[slot].host_ptr, 1, M, N, K, mk, kn, mn, trans_a, trans_b);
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
        rt_gemm2_f32_batched(st, (const float *)a->host_ptr, (const float *)b->host_ptr, NULL,
                             (float *)st->slots[slot].host_ptr, nb, M, N, K, mk, kn, mn, trans_a, trans_b);
        return true;
    }
#endif
    return rt_op_bmm(st, a, b, nb, M, N, K, trans_a, trans_b, out_h, errcode, errbuf, errsz);
}

#endif
