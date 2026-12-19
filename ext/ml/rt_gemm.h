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
    if (j + 4 < kc) {                                                           \
        _mm_prefetch((const char *)((uintptr_t)bp + 4u * 256u), _MM_HINT_T0);   \
        if ((W) >= 3)                                                           \
            _mm_prefetch((const char *)((uintptr_t)bp + 4u * 256u + 128u), _MM_HINT_T0); \
    }                                                                           \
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

/* -------------------------------------------------------------------------
 * Resident inference weight repacks (CPU_WPACK) and the packed FP32 GEMM/GEMV.
 *
 * Why: an inference engine multiplies every resident [N, K] projection weight (stored
 * row-major, used as B^T with trans_b = 1) by fresh activations on every step. The
 * generic GEMM engine above re-transposes 64-column panels of B^T on every call, which
 * costs as much as the FMAs for prefill-sized M, and decode GEMV streams 32-column
 * shards through rt_ops.h. Like oneDNN's _reorder_linear_weight, CPU_WPACK lays a
 * resident weight out once in the order the microkernels consume it and registers the
 * repack against the source handle, so later GEMM / QGEMM ops on that weight (verb,
 * batch, or compiled plan) run the packed kernels with zero per-call packing.
 *
 * Registry contract:
 *   - An entry maps (state, source handle) -> (pack handle, format). Both handles carry
 *     slot generations, so a freed and reused slot can never match a stale entry. The
 *     pack is an ordinary u8 slot owned by the caller: FREE releases it, and the next
 *     lookup that finds its handle dead drops the entry (the source then takes its
 *     default path again). Every hit re-checks the source pointer, shape and, for
 *     quantized weights, the scale tensor it was packed with by handle (generation
 *     included) as well as pointer: a freed scale slot whose host block the pool hands to
 *     a new scale tensor at the same address must not match a q4 pack that baked the old
 *     scales in. A pack is a snapshot of the
 *     weight's values when CPU_WPACK ran: resident projection weights are immutable in the
 *     inference engines that bind them, and a caller that rewrites a weight in place (no
 *     dense GEMM operand verb does) must free and rebuild its pack.
 *   - Formats: f32 (exact: every output is the same ascending-K FMA chain from +0 as the
 *     GEMM engine above, so packed and unpacked products are bit-identical; single-row products
 *     keep the unpacked GEMV), bf16 (an
 *     explicit reduced-precision binding: weights rounded to bf16 once, activations
 *     rounded to bf16 per call, fp32 vdpbf16ps accumulation, like PyTorch bf16 Linear),
 *     q8_vnni, q4_g32 and q8_0 (see rt_cpu_fused_ops.h).
 *   - Lookups take a mutex only while the table is non-empty; an empty registry costs
 *     one relaxed atomic load per GEMM.
 * ------------------------------------------------------------------------- */

enum { RT_WPACK_F32 = 1, RT_WPACK_BF16 = 2, RT_WPACK_Q8 = 3, RT_WPACK_Q4 = 4, RT_WPACK_Q80 = 5 };
#define RT_WPACK_CAP 8192
#define RT_WPACK_NR 32

typedef struct {
    const RtState *st;
    uint64_t seed; /* st->handle_seed: a new session at a reused RtState address never matches */
    uint64_t src_h;
    uint64_t pack_h;
    uint64_t aux_h; /* scale slot handle (generation included), 0 for unscaled formats */
    const void *src_ptr;
    const void *aux_ptr;
    int64_t n, k;
    int fmt;
    int state; /* 0 empty, 1 live, 2 tombstone */
} RtWPackEnt;

static RtWPackEnt rt_wpack_tab[RT_WPACK_CAP];
static pthread_mutex_t rt_wpack_mu = PTHREAD_MUTEX_INITIALIZER;
static _Atomic int rt_wpack_live;

/* Handle of a live slot (slots carry their generation). Checks address range via uintptr_t before subtracting
 * so foreign stack/static RtSlot structs (e.g. dlpack plan_run_ptrs) never cause pointer-subtraction UB. */
static inline uint64_t rt_wpack_slot_handle(const RtState *st, const RtSlot *s) {
    if (!st || !s) return 0;
    uintptr_t base = (uintptr_t)&st->slots[0];
    uintptr_t end  = (uintptr_t)&st->slots[RT_MAX_SLOTS];
    uintptr_t cur  = (uintptr_t)s;
    if (cur < base || cur >= end || ((cur - base) % sizeof(RtSlot)) != 0) return 0;
    return rt_make_handle((int)((cur - base) / sizeof(RtSlot)), s->gen);
}

static inline size_t rt_wpack_hash(const RtState *st, uint64_t h) {
    uint64_t z = h ^ ((uint64_t)(uintptr_t)st * UINT64_C(0x9E3779B97F4A7C15));
    z ^= z >> 31;
    z *= UINT64_C(0xbf58476d1ce4e5b9);
    z ^= z >> 29;
    return (size_t)(z & (RT_WPACK_CAP - 1));
}

/* Index of the live entry for (st, src_h), or -1. Caller holds rt_wpack_mu. */
static int rt_wpack_find_locked(const RtState *st, uint64_t src_h) {
    size_t i = rt_wpack_hash(st, src_h);
    for (int probe = 0; probe < RT_WPACK_CAP; ++probe, i = (i + 1) & (RT_WPACK_CAP - 1)) {
        RtWPackEnt *e = &rt_wpack_tab[i];
        if (e->state == 0) return -1;
        if (e->state == 1 && e->st == st && e->seed == st->handle_seed && e->src_h == src_h) return (int)i;
    }
    return -1;
}

/* Registers (or replaces) the pack for a source handle and its optional scale slot aux; false when the
 * table is full. */
static bool rt_wpack_register(RtState *st, uint64_t src_h, const void *src_ptr, const RtSlot *aux,
                              uint64_t pack_h, int fmt, int64_t n, int64_t k) {
    uint64_t aux_h = aux ? rt_wpack_slot_handle(st, aux) : 0;
    const void *aux_ptr = aux ? aux->host_ptr : NULL;
    pthread_mutex_lock(&rt_wpack_mu);
    /* Retire entries of this RtState whose pack or source was freed or that belong to an earlier
     * session at the same address, so long-lived sessions that repack never fill the table with
     * dead entries; an all-dead table drops its tombstones. Entries of other live RtStates are
     * left alone (their slots cannot be inspected safely from here), so the table bounds them
     * and a full table fails CPU_WPACK closed with ERR_OOM. */
    for (int i = 0; i < RT_WPACK_CAP; ++i) {
        RtWPackEnt *e = &rt_wpack_tab[i];
        if (e->state == 1 && e->st == st &&
            (e->seed != st->handle_seed || !rt_lookup_handle(st, e->pack_h) || !rt_lookup_handle(st, e->src_h) ||
             (e->aux_h && !rt_lookup_handle(st, e->aux_h)))) {
            e->state = 2;
            atomic_fetch_sub_explicit(&rt_wpack_live, 1, memory_order_relaxed);
        }
    }
    if (atomic_load_explicit(&rt_wpack_live, memory_order_relaxed) == 0) memset(rt_wpack_tab, 0, sizeof(rt_wpack_tab));
    int at = rt_wpack_find_locked(st, src_h);
    if (at < 0) {
        size_t i = rt_wpack_hash(st, src_h);
        for (int probe = 0; probe < RT_WPACK_CAP; ++probe, i = (i + 1) & (RT_WPACK_CAP - 1)) {
            if (rt_wpack_tab[i].state != 1) { at = (int)i; break; }
        }
        if (at >= 0) atomic_fetch_add_explicit(&rt_wpack_live, 1, memory_order_relaxed);
    }
    if (at >= 0) {
        RtWPackEnt e = { st, st->handle_seed, src_h, pack_h, aux_h, src_ptr, aux_ptr, n, k, fmt, 1 };
        rt_wpack_tab[at] = e;
    }
    pthread_mutex_unlock(&rt_wpack_mu);
    return at >= 0;
}

/* Retires every live entry of st (of every state when st is NULL) and clears an all-dead table. Session
 * teardown (rt_cleanup_all) and a fork child's abandoned runtime (alien_ml_rt_lib.c) release theirs here:
 * the retirement in rt_wpack_register only reaches entries of the registering state, so a destroyed
 * session's entries otherwise stayed live until a later session reused its RtState address, and in-process
 * session churn filled the table until every CPU_WPACK failed with ERR_OOM.
 * An empty registry returns before the lock, like rt_wpack_lookup: every transition of rt_wpack_live to 0
 * zeroes the table under rt_wpack_mu (here, in rt_wpack_register and in rt_wpack_lookup), so a zero count
 * means there is nothing to retire and nothing to clear, and a session that never packed weights (every
 * CUDA session, and every teardown and fork of a process that never called CPU_WPACK) no longer reads and
 * dirties the 576 KiB of .bss the scan and the memset touch (288 minor faults per call, measured).
 * The relaxed load cannot miss entries of st: an entry is only created under rt_wpack_mu by a thread of its
 * own session, which synchronizes with this teardown (the session's pool is shut down and g_ffi_mu is
 * released and retaken before destroy runs), and the st == NULL caller runs in a fork child whose prepare
 * handler held g_ffi_mu, alone on the forking thread. Entries of other live sessions are not ours to
 * retire. */
static void rt_wpack_release_state(const RtState *st) {
    if (atomic_load_explicit(&rt_wpack_live, memory_order_relaxed) == 0) return;
    pthread_mutex_lock(&rt_wpack_mu);
    for (int i = 0; i < RT_WPACK_CAP; ++i) {
        RtWPackEnt *e = &rt_wpack_tab[i];
        if (e->state == 1 && (st == NULL || e->st == st)) {
            e->state = 2;
            atomic_fetch_sub_explicit(&rt_wpack_live, 1, memory_order_relaxed);
        }
    }
    if (atomic_load_explicit(&rt_wpack_live, memory_order_relaxed) == 0) memset(rt_wpack_tab, 0, sizeof(rt_wpack_tab));
    pthread_mutex_unlock(&rt_wpack_mu);
}

/* Retires any weight-pack entry in st whose source, pack, or scale pointer matches an overwritten CPU slot. */
static void rt_wpack_invalidate_slot(const RtState *st, uint64_t h, const void *ptr) {
    if (!st || st->is_cuda || atomic_load_explicit(&rt_wpack_live, memory_order_relaxed) == 0) return;
    pthread_mutex_lock(&rt_wpack_mu);
    for (int i = 0; i < RT_WPACK_CAP; ++i) {
        RtWPackEnt *e = &rt_wpack_tab[i];
        if (e->state == 1 && e->st == st &&
            (e->src_h == h || e->pack_h == h || (e->aux_h && e->aux_h == h) || (ptr && e->aux_ptr == ptr))) {
            e->state = 2;
            atomic_fetch_sub_explicit(&rt_wpack_live, 1, memory_order_relaxed);
        }
    }
    if (atomic_load_explicit(&rt_wpack_live, memory_order_relaxed) == 0) memset(rt_wpack_tab, 0, sizeof(rt_wpack_tab));
    pthread_mutex_unlock(&rt_wpack_mu);
}

/* Returns the packed bytes registered for source slot src (validated against its pointer, shape,
 * format and the handle and pointer of its scale slot aux, NULL for unscaled formats), or NULL. A
 * dead pack handle drops its entry. */
static const uint8_t *rt_wpack_lookup(RtState *st, const RtSlot *src, int fmt, int64_t n, int64_t k,
                                      const RtSlot *aux, int *fmt_out) {
    if (atomic_load_explicit(&rt_wpack_live, memory_order_relaxed) == 0 || !src || src->is_cuda) return NULL;
    uint64_t src_h = rt_wpack_slot_handle(st, src);
    uint64_t aux_h = aux ? rt_wpack_slot_handle(st, aux) : 0;
    const void *aux_ptr = aux ? aux->host_ptr : NULL;
    const uint8_t *out = NULL;
    pthread_mutex_lock(&rt_wpack_mu);
    int at = rt_wpack_find_locked(st, src_h);
    if (at >= 0) {
        RtWPackEnt *e = &rt_wpack_tab[at];
        RtSlot *ps = rt_lookup_handle(st, e->pack_h);
        if (!ps || ps->is_cuda || !ps->host_ptr) {
            e->state = 2;
            if (atomic_fetch_sub_explicit(&rt_wpack_live, 1, memory_order_relaxed) == 1)
                memset(rt_wpack_tab, 0, sizeof(rt_wpack_tab));
        } else if (e->src_ptr == src->host_ptr && e->n == n && e->k == k && e->aux_ptr == aux_ptr &&
                   e->aux_h == aux_h && (fmt == 0 || e->fmt == fmt)) {
            out = (const uint8_t *)ps->host_ptr;
            if (fmt_out) *fmt_out = e->fmt;
        }
    }
    pthread_mutex_unlock(&rt_wpack_mu);
    return out;
}

/* Packed panel geometry shared by the f32 and bf16 formats: ceil(N / 32) panels. */
static inline int64_t rt_wpack_panels(int64_t n) { return rt_wp_ceil(n, RT_WPACK_NR); }

/* Bytes of an f32 pack: panels x K x 32 floats. */
static inline bool rt_wpack_f32_bytes(int64_t n, int64_t k, int64_t *out) {
    int64_t t = 0;
    return !__builtin_mul_overflow(rt_wpack_panels(n), k, &t) &&
           !__builtin_mul_overflow(t, (int64_t)(RT_WPACK_NR * 4), out);
}

#if defined(__AVX512F__)
typedef struct {
    const float *src;
    uint8_t *dst;
    int64_t n, k;
} RtWPackF32Job;

/* Transposes 32-row panels of the [N, K] weight into [panel][k][32] with zero-padded columns. */
static void rt_wpack_f32_task(void *ctx, int tid, int nt) {
    const RtWPackF32Job *j = (const RtWPackF32Job *)ctx;
    int64_t np = rt_wpack_panels(j->n);
    int64_t p0 = np * tid / nt, p1 = np * (tid + 1) / nt;
    for (int64_t p = p0; p < p1; ++p) {
        float *dst = (float *)(void *)(j->dst + (size_t)p * (size_t)j->k * RT_WPACK_NR * 4u);
        int64_t r0 = p * RT_WPACK_NR;
        int64_t nr = j->n - r0 < RT_WPACK_NR ? j->n - r0 : RT_WPACK_NR;
        for (int64_t c0 = 0; c0 < j->k; c0 += 64) {
            int64_t c1 = c0 + 64 < j->k ? c0 + 64 : j->k;
            for (int64_t r = 0; r < RT_WPACK_NR; ++r) {
                const float *srow = r < nr ? j->src + (r0 + r) * j->k : NULL;
                for (int64_t c = c0; c < c1; ++c) dst[c * RT_WPACK_NR + r] = srow ? srow[c] : 0.0f;
            }
        }
    }
}

/* Register-blocked MR x 32 f32 microkernel over kc steps of a packed panel: every output keeps the
 * ascending-K FMA chain (resumed from C when !first), so blocking never changes a bit.
 * Capped at MR <= 8 so power-of-2 activation strides (e.g. K = 2048 -> 8 KiB) never exceed the
 * 8-way L1d set associativity; 4-step unrolling removes per-step branch/prefetch overhead. */
#define RT_WP_F32_UKR(MR)                                                                        \
    static void rt_wp_f32_ukr_##MR(const float * restrict a, int64_t lda,                        \
                                   const float * restrict w, float * restrict c,                 \
                                   int64_t ldc, int64_t kc, bool first, __mmask16 m0,            \
                                   __mmask16 m1) {                                               \
        __m512 acc0[MR], acc1[MR];                                                               \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                   \
            acc0[r] = first ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(m0, c + r * ldc);      \
            acc1[r] = (first || !m1) ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(m1, c + r * ldc + 16); \
        }                                                                                        \
        int64_t kk = 0;                                                                          \
        int64_t kmain = kc > 16 ? kc - 16 : 0;                                                   \
        for (; kk + 2 <= kmain; kk += 2) {                                                       \
            if ((kk & 3) == 0) {                                                                 \
                _mm_prefetch((const char *)(w + (kk + 8) * RT_WPACK_NR), _MM_HINT_T0);           \
                _mm_prefetch((const char *)(w + (kk + 8) * RT_WPACK_NR + 16), _MM_HINT_T0);      \
            }                                                                                    \
            _Pragma("GCC unroll 2") for (int u = 0; u < 2; ++u) {                                \
                const float *wu = w + (kk + u) * RT_WPACK_NR;                                    \
                __m512 w0 = _mm512_loadu_ps(wu);                                                 \
                __m512 w1 = _mm512_loadu_ps(wu + 16);                                            \
                _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                           \
                    __m512 av = _mm512_set1_ps(a[r * lda + kk + u]);                             \
                    acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]);                                  \
                    acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]);                                  \
                }                                                                                \
            }                                                                                    \
        }                                                                                        \
        for (; kk < kc; ++kk) {                                                                  \
            __m512 w0 = _mm512_loadu_ps(w + kk * RT_WPACK_NR);                                   \
            __m512 w1 = _mm512_loadu_ps(w + kk * RT_WPACK_NR + 16);                              \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                __m512 av = _mm512_set1_ps(a[r * lda + kk]);                                     \
                acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]);                                      \
                acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]);                                      \
            }                                                                                    \
        }                                                                                        \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                   \
            _mm512_mask_storeu_ps(c + r * ldc, m0, acc0[r]);                                     \
            if (m1) _mm512_mask_storeu_ps(c + r * ldc + 16, m1, acc1[r]);                        \
        }                                                                                        \
    }
RT_WP_F32_UKR(1)
RT_WP_F32_UKR(2)
RT_WP_F32_UKR(3)
RT_WP_F32_UKR(4)
RT_WP_F32_UKR(5)
RT_WP_F32_UKR(6)
RT_WP_F32_UKR(7)
RT_WP_F32_UKR(8)
#undef RT_WP_F32_UKR

typedef void (*RtWpF32Ukr)(const float *, int64_t, const float *, float *, int64_t, int64_t, bool,
                           __mmask16, __mmask16);
static const RtWpF32Ukr rt_wp_f32_ukrs[9] = {
    NULL, rt_wp_f32_ukr_1, rt_wp_f32_ukr_2, rt_wp_f32_ukr_3, rt_wp_f32_ukr_4, rt_wp_f32_ukr_5,
    rt_wp_f32_ukr_6, rt_wp_f32_ukr_7, rt_wp_f32_ukr_8
};

/* Register-blocked MR x 64 f32 microkernel over two adjacent full 32-column packed panels (wa, wb).
 * Why: pairing two 32-column panels keeps 24 accumulators at MR = 6 (<= 8-way L1d associativity,
 * avoiding 12-way L1d set thrashing when K is a multiple of 1024/2048 floats), halves activation
 * broadcasts (6 broadcasts + 4 weight loads = 10 loads per 24 FMAs vs 14 in 12x32), and halves
 * passes over A while reusing the exact [panel32][K][32] pack layout and bit-exact FMA chains. */
#define RT_WP_F32_UKR64(MR)                                                                      \
    static void rt_wp_f32_ukr64_##MR(const float * restrict a, int64_t lda,                      \
                                     const float * restrict wa, const float * restrict wb,       \
                                     float * restrict c, int64_t ldc, int64_t kc, bool first) {  \
        __m512 acc0[MR], acc1[MR], acc2[MR], acc3[MR];                                           \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                   \
            acc0[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc);                \
            acc1[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 16);           \
            acc2[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 32);           \
            acc3[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 48);           \
        }                                                                                        \
        int64_t kk = 0;                                                                          \
        int64_t kmain = kc > 16 ? kc - 16 : 0;                                                   \
        for (; kk + 2 <= kmain; kk += 2) {                                                       \
            _mm_prefetch((const char *)(wa + (kk + 8) * RT_WPACK_NR), _MM_HINT_T0);              \
            _mm_prefetch((const char *)(wa + (kk + 8) * RT_WPACK_NR + 16), _MM_HINT_T0);         \
            _mm_prefetch((const char *)(wb + (kk + 8) * RT_WPACK_NR), _MM_HINT_T0);              \
            _mm_prefetch((const char *)(wb + (kk + 8) * RT_WPACK_NR + 16), _MM_HINT_T0);         \
            _Pragma("GCC unroll 2") for (int u = 0; u < 2; ++u) {                                \
                const float *wau = wa + (kk + u) * RT_WPACK_NR;                                  \
                const float *wbu = wb + (kk + u) * RT_WPACK_NR;                                  \
                __m512 w0 = _mm512_loadu_ps(wau);                                                \
                __m512 w1 = _mm512_loadu_ps(wau + 16);                                           \
                __m512 w2 = _mm512_loadu_ps(wbu);                                                \
                __m512 w3 = _mm512_loadu_ps(wbu + 16);                                           \
                _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                           \
                    __m512 av = _mm512_set1_ps(a[r * lda + kk + u]);                             \
                    acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]);                                  \
                    acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]);                                  \
                    acc2[r] = _mm512_fmadd_ps(av, w2, acc2[r]);                                  \
                    acc3[r] = _mm512_fmadd_ps(av, w3, acc3[r]);                                  \
                }                                                                                \
            }                                                                                    \
        }                                                                                        \
        for (; kk < kc; ++kk) {                                                                  \
            const float *wau = wa + kk * RT_WPACK_NR;                                            \
            const float *wbu = wb + kk * RT_WPACK_NR;                                            \
            __m512 w0 = _mm512_loadu_ps(wau);                                                    \
            __m512 w1 = _mm512_loadu_ps(wau + 16);                                               \
            __m512 w2 = _mm512_loadu_ps(wbu);                                                    \
            __m512 w3 = _mm512_loadu_ps(wbu + 16);                                               \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                __m512 av = _mm512_set1_ps(a[r * lda + kk]);                                     \
                acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]);                                      \
                acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]);                                      \
                acc2[r] = _mm512_fmadd_ps(av, w2, acc2[r]);                                      \
                acc3[r] = _mm512_fmadd_ps(av, w3, acc3[r]);                                      \
            }                                                                                    \
        }                                                                                        \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                   \
            _mm512_storeu_ps(c + r * ldc, acc0[r]);                                              \
            _mm512_storeu_ps(c + r * ldc + 16, acc1[r]);                                         \
            _mm512_storeu_ps(c + r * ldc + 32, acc2[r]);                                         \
            _mm512_storeu_ps(c + r * ldc + 48, acc3[r]);                                         \
        }                                                                                        \
    }
RT_WP_F32_UKR64(1)
RT_WP_F32_UKR64(2)
RT_WP_F32_UKR64(3)
RT_WP_F32_UKR64(4)
RT_WP_F32_UKR64(5)
RT_WP_F32_UKR64(6)
#undef RT_WP_F32_UKR64

typedef void (*RtWpF32Ukr64)(const float *, int64_t, const float *, const float *, float *,
                             int64_t, int64_t, bool);
static const RtWpF32Ukr64 rt_wp_f32_ukrs64[7] = {
    NULL, rt_wp_f32_ukr64_1, rt_wp_f32_ukr64_2, rt_wp_f32_ukr64_3, rt_wp_f32_ukr64_4,
    rt_wp_f32_ukr64_5, rt_wp_f32_ukr64_6
};

/* Splits m rows into near-equal strips of at most mr_max: a balanced strip keeps every block near
 * the 24-accumulator peak instead of leaving one short tail strip. Returns the number of strips. */
static inline int64_t rt_wp_row_strips(int64_t m, int64_t mr_max) {
    return (m + mr_max - 1) / mr_max;
}

/* Masks for the valid columns [0, nc) of a 32-column panel. */
static inline void rt_wp_masks(int64_t nc, __mmask16 *m0, __mmask16 *m1) {
    *m0 = nc >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << nc) - 1u);
    *m1 = nc >= 32 ? (__mmask16)0xFFFF : nc <= 16 ? (__mmask16)0 : (__mmask16)((1u << (nc - 16)) - 1u);
}

typedef struct {
    const float *a;
    const float *wp;
    float *c;
    int64_t m, n, k;
    int64_t kc;
    RtWpEpiFn epi;
    const void *epi_ctx;
    int64_t chunk_u;      /* > 0: decode-sized dynamic 64-col unit chunk size claimed via atomic next */
    _Atomic int64_t next; /* next unclaimed 64-col unit when chunk_u > 0 */
} RtWpF32Gemm;

/* Runs one single 32-column panel p over [k0, k0 + kc) and applies the epilogue on the final chunk. */
static void rt_wp_f32_panel32_kc(const RtWpF32Gemm *g, int64_t p, int64_t k0, int64_t kc,
                                 int64_t strips32) {
    int64_t c0 = p * RT_WPACK_NR;
    int64_t nc = g->n - c0 < RT_WPACK_NR ? g->n - c0 : RT_WPACK_NR;
    __mmask16 m0, m1;
    rt_wp_masks(nc, &m0, &m1);
    const float *wp = g->wp + (size_t)p * (size_t)g->k * RT_WPACK_NR + (size_t)k0 * RT_WPACK_NR;
    for (int64_t s = 0; s < strips32; ++s) {
        int64_t r0 = g->m * s / strips32, r1 = g->m * (s + 1) / strips32;
        rt_wp_f32_ukrs[r1 - r0](g->a + r0 * g->k + k0, g->k, wp, g->c + r0 * g->n + c0, g->n,
                               kc, k0 == 0, m0, m1);
    }
    if (g->epi && k0 + kc >= g->k) g->epi(g->epi_ctx, g->m, c0, c0 + nc);
}

/* Runs one full 64-column pair [p, p+1] over [k0, k0 + kc) and applies the epilogue on the final chunk. */
static void rt_wp_f32_pair64_kc(const RtWpF32Gemm *g, int64_t p, int64_t k0, int64_t kc,
                                int64_t strips64) {
    int64_t c0 = p * RT_WPACK_NR;
    const float *wa = g->wp + (size_t)p * (size_t)g->k * RT_WPACK_NR + (size_t)k0 * RT_WPACK_NR;
    const float *wb = wa + (size_t)g->k * RT_WPACK_NR;
    for (int64_t s = 0; s < strips64; ++s) {
        int64_t r0 = g->m * s / strips64, r1 = g->m * (s + 1) / strips64;
        rt_wp_f32_ukrs64[r1 - r0](g->a + r0 * g->k + k0, g->k, wa, wb, g->c + r0 * g->n + c0,
                                  g->n, kc, k0 == 0);
    }
    if (g->epi && k0 + kc >= g->k) g->epi(g->epi_ctx, g->m, c0, c0 + 2 * RT_WPACK_NR);
}

/* Runs 32-column panel range [p0, p1) for one K chunk [k0, k0 + kc), pairing full 64-col panels. */
static void rt_wp_f32_range_kc(const RtWpF32Gemm *g, int64_t p0, int64_t p1, int64_t k0, int64_t kc,
                               int64_t strips64, int64_t strips32) {
    for (int64_t p = p0; p < p1;) {
        int64_t c0 = p * RT_WPACK_NR;
        if (p + 1 < p1 && g->n - c0 >= 2 * RT_WPACK_NR) {
            rt_wp_f32_pair64_kc(g, p, k0, kc, strips64);
            p += 2;
        } else {
            rt_wp_f32_panel32_kc(g, p, k0, kc, strips32);
            p += 1;
        }
    }
}

/* One worker's share: K blocked outer in 2048-step chunks (keeping the active A slice L2/L3-shared
 * across all workers), pairing adjacent 32-column panels into 6x64 microkernels. Decode-sized
 * products (m <= 12, chunk_u > 0) claim 64-col units dynamically to avoid barrier stragglers;
 * larger products keep one contiguous 64-col-aligned panel range per worker for hugepage locality. */
static void rt_wp_f32_task(void *ctx, int tid, int nt) {
    RtWpF32Gemm *g = (RtWpF32Gemm *)ctx;
    int64_t np = rt_wpack_panels(g->n);
    int64_t strips64 = rt_wp_row_strips(g->m, 6);
    int64_t strips32 = rt_wp_row_strips(g->m, 8);
    if (g->chunk_u > 0) {
        int64_t nu = (np + 1) / 2;
        for (;;) {
            int64_t u0 = atomic_fetch_add_explicit(&g->next, g->chunk_u, memory_order_relaxed);
            if (u0 >= nu) return;
            int64_t u1 = nu - u0 < g->chunk_u ? nu : u0 + g->chunk_u;
            int64_t p0 = u0 * 2;
            int64_t p1 = u1 * 2 < np ? u1 * 2 : np;
            rt_wp_f32_range_kc(g, p0, p1, 0, g->k, strips64, strips32);
        }
    }
    int64_t p0, p1;
    if (np >= 2 * (int64_t)nt) {
        int64_t nu = (np + 1) / 2;
        int64_t u0 = nu * tid / nt, u1 = nu * (tid + 1) / nt;
        p0 = u0 * 2;
        p1 = u1 * 2 < np ? u1 * 2 : np;
    } else {
        p0 = np * tid / nt;
        p1 = np * (tid + 1) / nt;
    }
    for (int64_t k0 = 0; k0 < g->k; k0 += g->kc) {
        int64_t kc = g->k - k0 < g->kc ? g->k - k0 : g->kc;
        rt_wp_f32_range_kc(g, p0, p1, k0, kc, strips64, strips32);
    }
}

/* Workers for a packed product: one per panel up to the pool width, capped for decode-sized
 * products by rt_wp_decode_cap; tiny products stay on the calling thread. */
static inline int rt_wp_threads(RtState *st, int64_t m, int64_t n, int64_t k) {
    double work = (double)m * (double)n * (double)k;
    if (work < 262144.0) return 1;
    int nt = rt_gemm2_threads(st);
    int64_t np = rt_wpack_panels(n);
    return rt_wp_decode_cap(np < nt ? (int)np : nt, m, 4.0 * (double)n * (double)k);
}

/* C[M, N] = A[M, K] @ W^T over an f32 pack, then epi (when set) on each finished column block. */
static void rt_wp_f32_gemm_epi(RtState *st, const float *a, const float *wp, float *c,
                               int64_t m, int64_t n, int64_t k, RtWpEpiFn epi, const void *epi_ctx) {
    int nt = rt_wp_threads(st, m, n, k);
    int64_t np = rt_wpack_panels(n);
    int64_t nu = (np + 1) / 2;
    int64_t chunk_u = (nt > 1 && m <= 12 && nu >= 2 * (int64_t)nt) ? 1 : 0;
    RtWpF32Gemm g = { a, wp, c, m, n, k, m <= 12 ? k : 2048, epi, epi_ctx, chunk_u, 0 };
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_wp_f32_task, &g);
    else rt_wp_f32_task(&g, 0, 1);
}

/* C[M, N] = A[M, K] @ W^T over an f32 pack. */
static void rt_wp_f32_gemm(RtState *st, const float *a, const float *wp, float *c,
                           int64_t m, int64_t n, int64_t k) {
    rt_wp_f32_gemm_epi(st, a, wp, c, m, n, k, NULL, NULL);
}
#endif

/* Builds an f32 pack of the [n, k] weight src into dst (rt_wpack_f32_bytes bytes). */
static bool rt_wpack_build_f32(RtState *st, const float *src, uint8_t *dst, int64_t n, int64_t k) {
#if defined(__AVX512F__)
    int64_t bytes = 0;
    if (rt_wpack_f32_bytes(n, k, &bytes)) rt_wp_hugepage_hint(dst, (size_t)bytes);
    RtWPackF32Job j = { src, dst, n, k };
    int nt = rt_gemm2_threads(st);
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_wpack_f32_task, &j);
    else rt_wpack_f32_task(&j, 0, 1);
    return true;
#else
    (void)st; (void)src; (void)dst; (void)n; (void)k;
    return false;
#endif
}

/* GEMM hook: A[M, K] f32 @ B^T where B is a registered [N, K] weight. Returns false (no output
 * allocated) when B has no pack or the product is not the packed layout. */
static bool rt_wpack_gemm_try(RtState *st, const RtSlot *a, const RtSlot *b,
                              int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                              uint64_t *out_h, bool *ok, char *errcode, char *errbuf, size_t errsz) {
    int64_t mk = 0, nk = 0, mn = 0;
    if (st->is_cuda || !a || !b || a->is_cuda || trans_a || !trans_b || a->dtype != DT_F32 ||
        b->dtype != DT_F32 || M <= 0 || N <= 0 || K <= 0 || __builtin_mul_overflow(M, K, &mk) ||
        __builtin_mul_overflow(N, K, &nk) || __builtin_mul_overflow(M, N, &mn) ||
        a->numel != mk || b->numel != nk)
        return false;
    int fmt = 0;
    const uint8_t *wp = rt_wpack_lookup(st, b, 0, N, K, NULL, &fmt);
    if (!wp || (fmt != RT_WPACK_F32 && fmt != RT_WPACK_BF16)) return false;
    /* A single f32 row keeps rt_ops.h's column-sharded GEMV: it streams the row-major weight as
     * fast as the panel layout does and adapts its worker count to the pool, and decode output
     * then matches the unpacked engine bit for bit. Packs serve f32 products from 2 rows up. */
    if (fmt == RT_WPACK_F32 && M == 1) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, mn, false, out_h, errbuf, errsz);
    if (slot < 0) {
        *ok = rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
        return true;
    }
    float *c = (float *)st->slots[slot].host_ptr;
    bool done = false;
#if defined(__AVX512F__)
    if (fmt == RT_WPACK_F32) {
        rt_wp_f32_gemm(st, (const float *)a->host_ptr, (const float *)(const void *)wp, c, M, N, K);
        done = true;
    }
#endif
    if (fmt == RT_WPACK_BF16) done = rt_wp_bf16_gemm(st, (const float *)a->host_ptr, wp, c, M, N, K);
    if (!done) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        *ok = rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED", "packed GEMM unavailable on this build");
        return true;
    }
    *ok = true;
    return true;
}

/* GEMM verb: covered f32 products run on the engine above with rt_op_gemm's validation and
 * uninitialized f32 output; every other dtype, layout, shape or error defers to rt_op_gemm. */
static bool rt_gemm2_op(RtState *st, const RtSlot *a, const RtSlot *b,
                        int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    bool wp_ok = false;
    if (rt_wpack_gemm_try(st, a, b, M, N, K, trans_a, trans_b, out_h, &wp_ok, errcode, errbuf, errsz))
        return wp_ok;
#if defined(__AVX512F__)
    if (!st->is_cuda && a && b && !a->is_cuda && !b->is_cuda &&
        a->dtype == DT_F32 && !trans_a && trans_b && M >= 2 && M <= 8)
        return rt_op_gemm(st, a, b, M, N, K, false, true, out_h, errcode, errbuf, errsz);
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
