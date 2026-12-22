#ifndef ALIEN_ML_RT_GEMM_H
#define ALIEN_ML_RT_GEMM_H

#include <stddef.h>

/* -------------------------------------------------------------------------
 * FP32 GEMM engine & CPU_WPACK resident weight-pack registry (thin C + AVX-512 shell).
 *
 * All 2-D tile grid planning, tile coordinate mapping, overflow-safe shape validation,
 * CPU_WPACK hash-table registry ops, packed f32 32-column panel transposition, B^T tail/pad
 * packing, and panel-mask/worker partitioning live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_gemm_leaves.aln). Irreducible AVX-512F/AVX2 microkernels and pthread
 * pool/mutex dispatch stay here with identical FMA chains and zero perf regression.
 * ------------------------------------------------------------------------- */

enum { RT_WPACK_F32 = 1, RT_WPACK_BF16 = 2, RT_WPACK_Q8 = 3, RT_WPACK_Q4 = 4, RT_WPACK_Q80 = 5 };
#define RT_WPACK_CAP 8192
#define RT_WPACK_OWN_BKTS 1024
#define RT_WPACK_NR 32

/* Pinned flat layouts matching struct-layout definitions in rt_gemm_leaves.aln. */
typedef struct { int64_t m, n, k, nb, gm, gn, rows, cols; } RtGemm2GridPlan;
typedef struct { int64_t bi, m0, m1, n0, n1; } RtGemm2TileOut;
typedef struct { int64_t mk, bmk, kn, bkn, mn, bmn; } RtGemm2ShapeOut;
typedef struct {
    const RtState *st;
    uint64_t seed, src_h, pack_h, aux_h;
    const void *src_ptr, *aux_ptr;
    int64_t n, k;
    int fmt, state; /* 0 empty, 1 live */
} RtWPackEnt;
typedef struct {
    uint32_t hi_water, free_head, pad0, pad1;
    uint32_t bkt_pri[RT_WPACK_CAP];
    uint32_t bkt_own[RT_WPACK_OWN_BKTS];
    uint32_t bkt_pak[RT_WPACK_CAP];
    uint32_t bkt_ah[RT_WPACK_CAP];
    uint32_t bkt_ap[RT_WPACK_CAP];
    uint32_t free_next[RT_WPACK_CAP];
    uint32_t prev[5 * RT_WPACK_CAP];
    uint32_t next[5 * RT_WPACK_CAP];
    RtWPackEnt tab[RT_WPACK_CAP];
} RtWPackReg;
typedef struct { int64_t n, k, p0, p1; } RtWPackF32JobPlan;
typedef struct { int64_t k, nc, kc, w; } RtPackBtArgs;
typedef struct { int64_t m, n, k, np, nu, strips64, strips32, chunk_u, kc; } RtWpGemmPlan;

_Static_assert(sizeof(RtGemm2GridPlan) == 64 && offsetof(RtGemm2GridPlan, cols) == 56, "GemmGridPlan layout");
_Static_assert(sizeof(RtGemm2TileOut) == 40 && offsetof(RtGemm2TileOut, n1) == 32, "GemmTileOut layout");
_Static_assert(sizeof(RtGemm2ShapeOut) == 48 && offsetof(RtGemm2ShapeOut, bmn) == 40, "GemmShapeOut layout");
_Static_assert(sizeof(RtWPackEnt) == 80 && offsetof(RtWPackEnt, st) == 0 &&
               offsetof(RtWPackEnt, src_h) == 16 && offsetof(RtWPackEnt, src_ptr) == 40 &&
               offsetof(RtWPackEnt, n) == 56 && offsetof(RtWPackEnt, fmt) == 72 &&
               offsetof(RtWPackEnt, state) == 76, "WPackEnt layout");
_Static_assert(offsetof(RtWPackReg, bkt_pri) == 16 && offsetof(RtWPackReg, bkt_own) == 32784 &&
               offsetof(RtWPackReg, bkt_pak) == 36880 && offsetof(RtWPackReg, bkt_ah) == 69648 &&
               offsetof(RtWPackReg, bkt_ap) == 102416 && offsetof(RtWPackReg, free_next) == 135184 &&
               offsetof(RtWPackReg, prev) == 167952 && offsetof(RtWPackReg, next) == 331792 &&
               offsetof(RtWPackReg, tab) == 495632 && sizeof(RtWPackReg) == 1150992, "RtWPackReg layout");
_Static_assert(sizeof(RtWPackF32JobPlan) == 32 && sizeof(RtPackBtArgs) == 32 &&
               sizeof(RtWpGemmPlan) == 72 && offsetof(RtWpGemmPlan, kc) == 64, "Pack/WpGemmPlan layouts");

#ifdef ALIEN_ML_HAVE_NEON_GEMM_LEAVES
extern int64_t gemm_as_work_ge(int64_t nb, int64_t m, int64_t n, int64_t k, int64_t min_work);
extern int64_t gemm_as_f32_covers(int64_t m, int64_t n, int64_t k, int64_t nsplit_max_m);
extern int64_t gemm_as_plan_grid(uint8_t *plan, int64_t plan_len, int64_t nt, int64_t tb);
extern int64_t gemm_as_tile_bounds(const uint8_t *plan, int64_t plan_len, int64_t tile, uint8_t *out, int64_t out_len);
extern int64_t gemm_as_validate_shapes(const uint8_t *plan, int64_t plan_len, int64_t a_numel, int64_t b_numel, uint8_t *out, int64_t out_len);
extern int64_t gemm_as_wpack_slot_handle(int64_t base, int64_t end, int64_t cur, int64_t stride, int64_t gen);
extern int64_t gemm_as_wpack_find(const uint8_t *reg, int64_t reg_len, int64_t st_addr, int64_t seed, int64_t src_h);
extern int64_t gemm_as_wpack_insert(uint8_t *reg, int64_t reg_len, const uint8_t *req, int64_t req_len);
extern int64_t gemm_as_wpack_unlink(uint8_t *reg, int64_t reg_len, int64_t slot);
extern int64_t gemm_as_wpack_owner_next(const uint8_t *reg, int64_t reg_len, int64_t st_addr, int64_t prev_slot);
extern int64_t gemm_as_wpack_match(const uint8_t *reg, int64_t reg_len, int64_t at, const uint8_t *req, int64_t req_len);
extern int64_t gemm_as_wpack_release(uint8_t *reg, int64_t reg_len, int64_t st_addr);
extern int64_t gemm_as_wpack_invalidate(uint8_t *reg, int64_t reg_len, const uint8_t *req, int64_t req_len);
extern int64_t gemm_as_wpack_f32_bytes(int64_t n, int64_t k);
extern int64_t gemm_as_wp_masks(int64_t nc);
extern int64_t gemm_as_wp_plan(uint8_t *plan, int64_t plan_len, int64_t nt);
extern int64_t gemm_as_wp_worker_range(int64_t np, int64_t tid, int64_t nt);
extern int64_t gemm_as_wpack_f32_pack_range(const uint8_t *src, int64_t src_len, uint8_t *dst, int64_t dst_len, const uint8_t *job, int64_t job_len);
extern int64_t gemm_as_pack_bt_tail_pad(const uint8_t *src, int64_t src_len, uint8_t *dst, int64_t dst_len, const uint8_t *args, int64_t args_len);
#else
#error "ext/ml/rt_gemm.h requires -DALIEN_ML_HAVE_NEON_GEMM_LEAVES + rt_gemm_leaves.o"
#endif

#if defined(__AVX512F__)

static inline __mmask16 rt_gemm2_m16(int64_t rem) {
    return rem >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << rem) - 1u);
}

/* Store/load mask of column vector Q in a panel of W vectors whose last vector has mask ml. */
#define RT_GEMM2_MQ(Q, W) ((Q) == (W) - 1 ? ml : (__mmask16)0xFFFF)
/* Partial sums of column vector Q of row R read back from C. Lanes of the last vector past the
 * panel width repeat that vector's first column, as both op(B) packers do, so they replay a real
 * column's FMA chain whatever a compiler does with the FMA mask: no lane ever computes an
 * operation the reference kernels do not (an FP-trapping daemon would see +Inf * 0 otherwise). */
#define RT_GEMM2_CLOAD(R, Q, W) \
    (!full_ && (Q) == (W) - 1 ? _mm512_mask_loadu_ps(_mm512_set1_ps(c##R[16 * (Q)]), ml, c##R + 16 * (Q)) \
                              : _mm512_loadu_ps(c##R + 16 * (Q)))
/* One FMA of column vector Q; the last vector's is also masked by ml, so its padding lanes
 * keep their (real-column) value and the masked store drops them. Bodies for full panels
 * (full_: every lane of the last vector is a real column) skip both the mask and the copies. */
#define RT_GEMM2_FMA(R, Q, W) \
    r##R##Q = !full_ && (Q) == (W) - 1 ? _mm512_mask3_fmadd_ps(av, b##Q, r##R##Q, ml) \
                                       : _mm512_fmadd_ps(av, b##Q, r##R##Q)
#define RT_GEMM2_DECL(R, W, TA) \
    float *c##R = c + (i + (R)) * ldc; \
    const float *a##R = (TA) ? NULL : a + (i + (R)) * lda; (void)a##R; \
    __m512 r##R##0 = first_k ? z : RT_GEMM2_CLOAD(R, 0, W); \
    __m512 r##R##1 = first_k || (W) < 2 ? z : RT_GEMM2_CLOAD(R, 1, W); \
    __m512 r##R##2 = first_k || (W) < 3 ? z : RT_GEMM2_CLOAD(R, 2, W); \
    __m512 r##R##3 = first_k || (W) < 4 ? z : RT_GEMM2_CLOAD(R, 3, W)
#define RT_GEMM2_STEP(R, W, TA) do { \
    __m512 av = _mm512_set1_ps((TA) ? ap[(R)] : a##R[j]); \
    RT_GEMM2_FMA(R, 0, W); \
    if ((W) >= 2) RT_GEMM2_FMA(R, 1, W); \
    if ((W) >= 3) RT_GEMM2_FMA(R, 2, W); \
    if ((W) >= 4) RT_GEMM2_FMA(R, 3, W); \
} while (0)
#define RT_GEMM2_STORE(R, W) do { \
    _mm512_mask_storeu_ps(c##R, RT_GEMM2_MQ(0, W), r##R##0); \
    if ((W) >= 2) _mm512_mask_storeu_ps(c##R + 16, RT_GEMM2_MQ(1, W), r##R##1); \
    if ((W) >= 3) _mm512_mask_storeu_ps(c##R + 32, RT_GEMM2_MQ(2, W), r##R##2); \
    if ((W) >= 4) _mm512_mask_storeu_ps(c##R + 48, RT_GEMM2_MQ(3, W), r##R##3); \
} while (0)
#define RT_GEMM2_BLOCK_LOAD(W, TA) \
    const float *ap = (TA) ? a + j * lda + i : NULL; (void)ap; \
    const float *bp = b + j * 64; \
    if (j + 4 < kc) { \
        _mm_prefetch((const char *)((uintptr_t)bp + 4u * 256u), _MM_HINT_T0); \
        if ((W) >= 3) _mm_prefetch((const char *)((uintptr_t)bp + 4u * 256u + 128u), _MM_HINT_T0); \
    } \
    __m512 b0 = _mm512_load_ps(bp); \
    __m512 b1 = (W) >= 2 ? _mm512_load_ps(bp + 16) : z; \
    __m512 b2 = (W) >= 3 ? _mm512_load_ps(bp + 32) : z; \
    __m512 b3 = (W) >= 4 ? _mm512_load_ps(bp + 48) : z; \
    (void)b1; (void)b2; (void)b3
#define RT_GEMM2_BODY(W, F, TA) do { \
    const bool full_ = (F); (void)full_; \
    int64_t i = 0; \
    for (; i + 6 <= mr; i += 6) { \
        RT_GEMM2_DECL(0, W, TA); RT_GEMM2_DECL(1, W, TA); RT_GEMM2_DECL(2, W, TA); \
        RT_GEMM2_DECL(3, W, TA); RT_GEMM2_DECL(4, W, TA); RT_GEMM2_DECL(5, W, TA); \
        for (int64_t j = 0; j < kc; ++j) { \
            RT_GEMM2_BLOCK_LOAD(W, TA); \
            RT_GEMM2_STEP(0, W, TA); RT_GEMM2_STEP(1, W, TA); RT_GEMM2_STEP(2, W, TA); \
            RT_GEMM2_STEP(3, W, TA); RT_GEMM2_STEP(4, W, TA); RT_GEMM2_STEP(5, W, TA); \
        } \
        RT_GEMM2_STORE(0, W); RT_GEMM2_STORE(1, W); RT_GEMM2_STORE(2, W); \
        RT_GEMM2_STORE(3, W); RT_GEMM2_STORE(4, W); RT_GEMM2_STORE(5, W); \
    } \
    int64_t rem = mr - i; \
    if (rem >= 4) { \
        RT_GEMM2_DECL(0, W, TA); RT_GEMM2_DECL(1, W, TA); RT_GEMM2_DECL(2, W, TA); RT_GEMM2_DECL(3, W, TA); \
        if (rem == 5) { \
            RT_GEMM2_DECL(4, W, TA); \
            for (int64_t j = 0; j < kc; ++j) { \
                RT_GEMM2_BLOCK_LOAD(W, TA); \
                RT_GEMM2_STEP(0, W, TA); RT_GEMM2_STEP(1, W, TA); RT_GEMM2_STEP(2, W, TA); \
                RT_GEMM2_STEP(3, W, TA); RT_GEMM2_STEP(4, W, TA); \
            } \
            RT_GEMM2_STORE(4, W); \
        } else { \
            for (int64_t j = 0; j < kc; ++j) { \
                RT_GEMM2_BLOCK_LOAD(W, TA); \
                RT_GEMM2_STEP(0, W, TA); RT_GEMM2_STEP(1, W, TA); RT_GEMM2_STEP(2, W, TA); \
                RT_GEMM2_STEP(3, W, TA); \
            } \
        } \
        RT_GEMM2_STORE(0, W); RT_GEMM2_STORE(1, W); RT_GEMM2_STORE(2, W); RT_GEMM2_STORE(3, W); \
    } else if (rem >= 2) { \
        RT_GEMM2_DECL(0, W, TA); RT_GEMM2_DECL(1, W, TA); \
        if (rem == 3) { \
            RT_GEMM2_DECL(2, W, TA); \
            for (int64_t j = 0; j < kc; ++j) { \
                RT_GEMM2_BLOCK_LOAD(W, TA); \
                RT_GEMM2_STEP(0, W, TA); RT_GEMM2_STEP(1, W, TA); RT_GEMM2_STEP(2, W, TA); \
            } \
            RT_GEMM2_STORE(2, W); \
        } else { \
            for (int64_t j = 0; j < kc; ++j) { \
                RT_GEMM2_BLOCK_LOAD(W, TA); \
                RT_GEMM2_STEP(0, W, TA); RT_GEMM2_STEP(1, W, TA); \
            } \
        } \
        RT_GEMM2_STORE(0, W); RT_GEMM2_STORE(1, W); \
    } else if (rem == 1) { \
        RT_GEMM2_DECL(0, W, TA); \
        for (int64_t j = 0; j < kc; ++j) { RT_GEMM2_BLOCK_LOAD(W, TA); RT_GEMM2_STEP(0, W, TA); } \
        RT_GEMM2_STORE(0, W); \
    } \
} while (0)

static void rt_gemm2_f32_panel64(const float * __restrict__ a, int64_t lda, const float * __restrict__ b,
                                 float * __restrict__ c, int64_t ldc, int64_t mr, int64_t kc,
                                 bool first_k, int w, __mmask16 ml) {
    const __m512 z = _mm512_setzero_ps();
    switch (w) {
        case 1: RT_GEMM2_BODY(1, 0, 0); break;
        case 2: RT_GEMM2_BODY(2, 0, 0); break;
        case 3: RT_GEMM2_BODY(3, 0, 0); break;
        default: if (ml == (__mmask16)0xFFFF) RT_GEMM2_BODY(4, 1, 0); else RT_GEMM2_BODY(4, 0, 0); break;
    }
}

static void rt_gemm2_f32_panel64_ta(const float * __restrict__ a, int64_t lda, const float * __restrict__ b,
                                    float * __restrict__ c, int64_t ldc, int64_t mr, int64_t kc,
                                    bool first_k, int w, __mmask16 ml) {
    const __m512 z = _mm512_setzero_ps();
    switch (w) {
        case 1: RT_GEMM2_BODY(1, 0, 1); break;
        case 2: RT_GEMM2_BODY(2, 0, 1); break;
        case 3: RT_GEMM2_BODY(3, 0, 1); break;
        default: if (ml == (__mmask16)0xFFFF) RT_GEMM2_BODY(4, 1, 1); else RT_GEMM2_BODY(4, 0, 1); break;
    }
}
#undef RT_GEMM2_MQ
#undef RT_GEMM2_CLOAD
#undef RT_GEMM2_FMA
#undef RT_GEMM2_DECL
#undef RT_GEMM2_STEP
#undef RT_GEMM2_STORE
#undef RT_GEMM2_BLOCK_LOAD
#undef RT_GEMM2_BODY

/* Transpose-packs nc rows x kc cols of B^T (row stride K) into packB (kc rows x 64 cols,
 * stride 64), filling columns [nc, 16 * w) with copies of column 16 * (w - 1), the last
 * vector's first column (see RT_GEMM2_CLOAD), so the padding lanes never hold uninitialized
 * stack bytes or a zero an infinite A element could meet. Row-outer 8x8 blocks keep at most
 * 8 input streams active; tails and column padding delegate to Typed Alien-S. */
static inline void rt_gemm2_pack_bt(const float * __restrict__ src, int64_t K,
                                    float * __restrict__ dst, int64_t nc, int64_t kc, int w) {
    const int64_t r8 = nc & ~(int64_t)7, c8 = kc & ~(int64_t)7;
    for (int64_t r = 0; r < r8; r += 8) {
        for (int64_t c = 0; c < c8; c += 8) {
            __m256 v[8];
            const float *sp = src + r * K + c;
            for (int i = 0; i < 8; ++i) v[i] = _mm256_loadu_ps(sp + i * K);
            rt_store_transpose8_f32(dst + c * 64 + r, 64, v);
        }
    }
    if (r8 < nc || c8 < kc || nc < (int64_t)w * 16) {
        RtPackBtArgs args = { K, nc, kc, (int64_t)w };
        int64_t src_b = (nc > 0 && kc > 0) ? ((nc - 1) * K + kc) * 4 : 0;
        (void)gemm_as_pack_bt_tail_pad((const uint8_t *)src, src_b, (uint8_t *)dst,
                                       kc * 64 * 4, (const uint8_t *)&args, (int64_t)sizeof(args));
    }
}

static inline void rt_gemm2_add_bias_panel(float * __restrict__ c, int64_t ldc,
                                           const float * __restrict__ bias,
                                           int64_t mr, int w, __mmask16 ml) {
    const __m512 z = _mm512_setzero_ps();
    __mmask16 m0 = w == 1 ? ml : (__mmask16)0xFFFF;
    __mmask16 m1 = w == 2 ? ml : (__mmask16)0xFFFF;
    __mmask16 m2 = w == 3 ? ml : (__mmask16)0xFFFF;
    __m512 bv0 = _mm512_maskz_loadu_ps(m0, bias);
    __m512 bv1 = w >= 2 ? _mm512_maskz_loadu_ps(m1, bias + 16) : z;
    __m512 bv2 = w >= 3 ? _mm512_maskz_loadu_ps(m2, bias + 32) : z;
    __m512 bv3 = w >= 4 ? _mm512_maskz_loadu_ps(ml, bias + 48) : z;
    for (int64_t r = 0; r < mr; ++r) {
        float *cr = c + r * ldc;
        _mm512_mask_storeu_ps(cr, m0, _mm512_add_ps(_mm512_maskz_loadu_ps(m0, cr), bv0));
        if (w >= 2) _mm512_mask_storeu_ps(cr + 16, m1, _mm512_add_ps(_mm512_maskz_loadu_ps(m1, cr + 16), bv1));
        if (w >= 3) _mm512_mask_storeu_ps(cr + 32, m2, _mm512_add_ps(_mm512_maskz_loadu_ps(m2, cr + 32), bv2));
        if (w >= 4) _mm512_mask_storeu_ps(cr + 48, ml, _mm512_add_ps(_mm512_maskz_loadu_ps(ml, cr + 48), bv3));
    }
}

static void rt_gemm2_f32_tile(const float *A, const float *B, const float *bias, float *C,
                              int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                              int64_t m0, int64_t m1, int64_t n0, int64_t n1) {
    if (m0 >= m1 || n0 >= n1 || K <= 0) return;
    enum { KC = 128 };
    _Alignas(64) float packB[KC * 64];
    const int64_t mr = m1 - m0;
    for (int64_t pc = 0; pc < K; pc += KC) {
        int64_t kc = K - pc < KC ? K - pc : KC;
        bool first_k = pc == 0, last_k = pc + kc == K;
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
            if (last_k && bias) rt_gemm2_add_bias_panel(C + m0 * N + jc, N, bias + jc, mr, w, ml);
        }
    }
}

typedef struct {
    const float *A, *B, *bias;
    float *C;
    int64_t M, N, K;
    bool trans_a, trans_b;
    int gm, gn;
    int64_t rows, cols;
    int64_t nb, mk, kn, mn;
} RtGemm2Ctx;

static void rt_gemm2_task(void *ctx, int tid, int nthreads) {
    const RtGemm2Ctx *g = (const RtGemm2Ctx *)ctx;
    RtGemm2GridPlan plan = { g->M, g->N, g->K, g->nb, g->gm, g->gn, g->rows, g->cols };
    int64_t total = g->nb * (int64_t)g->gm * g->gn;
    for (int64_t t = tid; t < total; t += nthreads) {
        RtGemm2TileOut out;
        if (gemm_as_tile_bounds((const uint8_t *)&plan, (int64_t)sizeof(plan), t,
                                (uint8_t *)&out, (int64_t)sizeof(out)))
            rt_gemm2_f32_tile(g->A + out.bi * g->mk, g->B + out.bi * g->kn, g->bias, g->C + out.bi * g->mn,
                              g->M, g->N, g->K, g->trans_a, g->trans_b, out.m0, out.m1, out.n0, out.n1);
    }
}

static void rt_gemm2_grid(int64_t M, int64_t N, int nt, RtGemm2Ctx *g) {
    RtGemm2GridPlan plan = { M, N, g->K, 1, 1, 1, M, N };
    (void)gemm_as_plan_grid((uint8_t *)&plan, (int64_t)sizeof(plan), nt, 0);
    g->gm = (int)plan.gm; g->gn = (int)plan.gn; g->rows = plan.rows; g->cols = plan.cols;
}

static inline int rt_gemm2_threads(RtState *st) {
    rt_pool_init(&st->pool);
    return st->pool.nthreads > 1 ? st->pool.nthreads : 1;
}

static inline bool rt_gemm2_f32_covers(int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b) {
    (void)trans_a; (void)trans_b;
    return gemm_as_f32_covers(M, N, K, RT_GEMM_NSPLIT_MAX_M) != 0;
}

static void rt_gemm2_f32_batched(RtState *st, const float *A, const float *B, const float *bias,
                                 float *C, int64_t nb, int64_t M, int64_t N, int64_t K,
                                 int64_t mk, int64_t kn, int64_t mn, bool trans_a, bool trans_b) {
    RtGemm2Ctx g = { A, B, bias, C, M, N, K, trans_a, trans_b, 1, 1, M, N, nb, mk, kn, mn };
    if (gemm_as_work_ge(nb, M, N, K, (int64_t)RT_GEMM_POOL_MIN_WORK)) {
        int nt = rt_gemm2_threads(st);
        RtGemm2GridPlan plan = { M, N, K, nb, 1, 1, M, N };
        int64_t tasks = gemm_as_plan_grid((uint8_t *)&plan, (int64_t)sizeof(plan), nt, trans_b ? 1 : 0);
        g.gm = (int)plan.gm; g.gn = (int)plan.gn; g.rows = plan.rows; g.cols = plan.cols;
        if (tasks > 1) {
            rt_pool_run(&st->pool, tasks < nt ? (int)tasks : nt, rt_gemm2_task, &g);
            return;
        }
    }
    rt_gemm2_task(&g, 0, 1);
}
#endif

/* -------------------------------------------------------------------------
 * Resident inference weight-pack registry (CPU_WPACK): mutex + handle checks in C,
 * hash probing, insertion, matching, session release, invalidation & sizing in Alien-S.
 * ------------------------------------------------------------------------- */

static RtWPackReg rt_wpack_reg;
static pthread_mutex_t rt_wpack_mu = PTHREAD_MUTEX_INITIALIZER;
static _Atomic int rt_wpack_live;

static inline uint64_t rt_wpack_slot_handle(const RtState *st, const RtSlot *s) {
    if (!st || !s) return 0;
    return (uint64_t)gemm_as_wpack_slot_handle((int64_t)(uintptr_t)&st->slots[0],
                                               (int64_t)(uintptr_t)&st->slots[RT_MAX_SLOTS],
                                               (int64_t)(uintptr_t)s, (int64_t)sizeof(RtSlot),
                                               (int64_t)s->gen);
}

static void rt_wpack_sweep_owner_locked(RtState *st) {
    int64_t cur = gemm_as_wpack_owner_next((const uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg),
                                           (int64_t)(uintptr_t)st, -1);
    while (cur >= 0) {
        int64_t nxt = gemm_as_wpack_owner_next((const uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg),
                                               (int64_t)(uintptr_t)st, cur);
        const RtWPackEnt *e = &rt_wpack_reg.tab[cur];
        if (e->seed != st->handle_seed || !rt_lookup_handle(st, e->pack_h) || !rt_lookup_handle(st, e->src_h) ||
            (e->aux_h && !rt_lookup_handle(st, e->aux_h))) {
            if (gemm_as_wpack_unlink((uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg), cur))
                atomic_fetch_sub_explicit(&rt_wpack_live, 1, memory_order_relaxed);
        }
        cur = nxt;
    }
}

/* O(1) amortized registration: inserts directly via indexed hash chains and sweeps stale entries only on capacity full. */
static bool rt_wpack_register(RtState *st, uint64_t src_h, const void *src_ptr, const RtSlot *aux,
                              uint64_t pack_h, int fmt, int64_t n, int64_t k) {
    uint64_t aux_h = aux ? rt_wpack_slot_handle(st, aux) : 0;
    const void *aux_ptr = aux ? aux->host_ptr : NULL;
    RtWPackEnt req = { st, st->handle_seed, src_h, pack_h, aux_h, src_ptr, aux_ptr, n, k, fmt, 1 };
    pthread_mutex_lock(&rt_wpack_mu);
    int64_t res = gemm_as_wpack_insert((uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg),
                                       (const uint8_t *)&req, (int64_t)sizeof(req));
    if (res < 0) {
        rt_wpack_sweep_owner_locked(st);
        res = gemm_as_wpack_insert((uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg),
                                   (const uint8_t *)&req, (int64_t)sizeof(req));
    }
    if (res >= 0 && (res & 1)) atomic_fetch_add_explicit(&rt_wpack_live, 1, memory_order_relaxed);
    pthread_mutex_unlock(&rt_wpack_mu);
    return res >= 0;
}

static void rt_wpack_release_state(const RtState *st) {
    if (atomic_load_explicit(&rt_wpack_live, memory_order_relaxed) == 0) return;
    pthread_mutex_lock(&rt_wpack_mu);
    int64_t r = gemm_as_wpack_release((uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg),
                                      (int64_t)(uintptr_t)st);
    if (r > 0) atomic_fetch_sub_explicit(&rt_wpack_live, (int)r, memory_order_relaxed);
    pthread_mutex_unlock(&rt_wpack_mu);
}

static void rt_wpack_invalidate_slot(const RtState *st, uint64_t h, const void *ptr) {
    if (!st || st->is_cuda || atomic_load_explicit(&rt_wpack_live, memory_order_relaxed) == 0) return;
    pthread_mutex_lock(&rt_wpack_mu);
    RtWPackEnt req = { st, 0, h, 0, 0, NULL, ptr, 0, 0, 0, 0 };
    int64_t r = gemm_as_wpack_invalidate((uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg),
                                         (const uint8_t *)&req, (int64_t)sizeof(req));
    if (r > 0) atomic_fetch_sub_explicit(&rt_wpack_live, (int)r, memory_order_relaxed);
    pthread_mutex_unlock(&rt_wpack_mu);
}

static const uint8_t *rt_wpack_lookup(RtState *st, const RtSlot *src, int fmt, int64_t n, int64_t k,
                                      const RtSlot *aux, int *fmt_out) {
    if (atomic_load_explicit(&rt_wpack_live, memory_order_relaxed) == 0 || !src || src->is_cuda) return NULL;
    uint64_t src_h = rt_wpack_slot_handle(st, src);
    uint64_t aux_h = aux ? rt_wpack_slot_handle(st, aux) : 0;
    const void *aux_ptr = aux ? aux->host_ptr : NULL;
    const uint8_t *out = NULL;
    pthread_mutex_lock(&rt_wpack_mu);
    int64_t at = gemm_as_wpack_find((const uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg),
                                    (int64_t)(uintptr_t)st, (int64_t)st->handle_seed, (int64_t)src_h);
    if (at >= 0) {
        RtWPackEnt *e = &rt_wpack_reg.tab[at];
        RtSlot *ps = rt_lookup_handle(st, e->pack_h);
        if (!ps || ps->is_cuda || !ps->host_ptr) {
            if (gemm_as_wpack_unlink((uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg), at))
                atomic_fetch_sub_explicit(&rt_wpack_live, 1, memory_order_relaxed);
        } else {
            RtWPackEnt req = { st, st->handle_seed, src_h, 0, aux_h, src->host_ptr, aux_ptr, n, k, fmt, 1 };
            int64_t mfmt = gemm_as_wpack_match((const uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg),
                                               at, (const uint8_t *)&req, (int64_t)sizeof(req));
            if (mfmt > 0) {
                out = (const uint8_t *)ps->host_ptr;
                if (fmt_out) *fmt_out = (int)mfmt;
            }
        }
    }
    pthread_mutex_unlock(&rt_wpack_mu);
    return out;
}

static inline int64_t rt_wpack_panels(int64_t n) { return rt_wp_ceil(n, RT_WPACK_NR); }

static inline bool rt_wpack_f32_bytes(int64_t n, int64_t k, int64_t *out) {
    int64_t b = gemm_as_wpack_f32_bytes(n, k);
    if (b < 0) return false;
    *out = b;
    return true;
}

#if defined(__AVX512F__)
typedef struct { const float *src; uint8_t *dst; int64_t n, k; } RtWPackF32Job;

static void rt_wpack_f32_task(void *ctx, int tid, int nt) {
    const RtWPackF32Job *j = (const RtWPackF32Job *)ctx;
    int64_t np = rt_wpack_panels(j->n);
    RtWPackF32JobPlan jp = { j->n, j->k, np * tid / nt, np * (tid + 1) / nt };
    (void)gemm_as_wpack_f32_pack_range((const uint8_t *)j->src, j->n * j->k * 4,
                                       j->dst, np * j->k * RT_WPACK_NR * 4,
                                       (const uint8_t *)&jp, (int64_t)sizeof(jp));
}

#define RT_WP_F32_UKR(MR) \
    static void rt_wp_f32_ukr_##MR(const float * restrict a, int64_t lda, const float * restrict w, \
                                   float * restrict c, int64_t ldc, int64_t kc, bool first, \
                                   __mmask16 m0, __mmask16 m1) { \
        __m512 acc0[MR], acc1[MR]; \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
            acc0[r] = first ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(m0, c + r * ldc); \
            acc1[r] = (first || !m1) ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(m1, c + r * ldc + 16); \
        } \
        int64_t kk = 0, kmain = kc > 16 ? kc - 16 : 0; \
        for (; kk + 2 <= kmain; kk += 2) { \
            if ((kk & 3) == 0) { \
                _mm_prefetch((const char *)(w + (kk + 8) * RT_WPACK_NR), _MM_HINT_T0); \
                _mm_prefetch((const char *)(w + (kk + 8) * RT_WPACK_NR + 16), _MM_HINT_T0); \
            } \
            _Pragma("GCC unroll 2") for (int u = 0; u < 2; ++u) { \
                const float *wu = w + (kk + u) * RT_WPACK_NR; \
                __m512 w0 = _mm512_loadu_ps(wu), w1 = _mm512_loadu_ps(wu + 16); \
                _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
                    __m512 av = _mm512_set1_ps(a[r * lda + kk + u]); \
                    acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]); \
                    acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]); \
                } \
            } \
        } \
        for (; kk < kc; ++kk) { \
            __m512 w0 = _mm512_loadu_ps(w + kk * RT_WPACK_NR), w1 = _mm512_loadu_ps(w + kk * RT_WPACK_NR + 16); \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
                __m512 av = _mm512_set1_ps(a[r * lda + kk]); \
                acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]); \
                acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]); \
            } \
        } \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
            _mm512_mask_storeu_ps(c + r * ldc, m0, acc0[r]); \
            if (m1) _mm512_mask_storeu_ps(c + r * ldc + 16, m1, acc1[r]); \
        } \
    }
RT_WP_F32_UKR(1) RT_WP_F32_UKR(2) RT_WP_F32_UKR(3) RT_WP_F32_UKR(4)
RT_WP_F32_UKR(5) RT_WP_F32_UKR(6) RT_WP_F32_UKR(7) RT_WP_F32_UKR(8)
#undef RT_WP_F32_UKR

typedef void (*RtWpF32Ukr)(const float *, int64_t, const float *, float *, int64_t, int64_t, bool, __mmask16, __mmask16);
static const RtWpF32Ukr rt_wp_f32_ukrs[9] = {
    NULL, rt_wp_f32_ukr_1, rt_wp_f32_ukr_2, rt_wp_f32_ukr_3, rt_wp_f32_ukr_4,
    rt_wp_f32_ukr_5, rt_wp_f32_ukr_6, rt_wp_f32_ukr_7, rt_wp_f32_ukr_8
};

#define RT_WP_F32_UKR64(MR) \
    static void rt_wp_f32_ukr64_##MR(const float * restrict a, int64_t lda, \
                                     const float * restrict wa, const float * restrict wb, \
                                     float * restrict c, int64_t ldc, int64_t kc, bool first) { \
        __m512 acc0[MR], acc1[MR], acc2[MR], acc3[MR]; \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
            acc0[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc); \
            acc1[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 16); \
            acc2[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 32); \
            acc3[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 48); \
        } \
        int64_t kk = 0, kmain = kc > 16 ? kc - 16 : 0; \
        for (; kk + 2 <= kmain; kk += 2) { \
            _mm_prefetch((const char *)(wa + (kk + 8) * RT_WPACK_NR), _MM_HINT_T0); \
            _mm_prefetch((const char *)(wa + (kk + 8) * RT_WPACK_NR + 16), _MM_HINT_T0); \
            _mm_prefetch((const char *)(wb + (kk + 8) * RT_WPACK_NR), _MM_HINT_T0); \
            _mm_prefetch((const char *)(wb + (kk + 8) * RT_WPACK_NR + 16), _MM_HINT_T0); \
            _Pragma("GCC unroll 2") for (int u = 0; u < 2; ++u) { \
                const float *wau = wa + (kk + u) * RT_WPACK_NR, *wbu = wb + (kk + u) * RT_WPACK_NR; \
                __m512 w0 = _mm512_loadu_ps(wau), w1 = _mm512_loadu_ps(wau + 16); \
                __m512 w2 = _mm512_loadu_ps(wbu), w3 = _mm512_loadu_ps(wbu + 16); \
                _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
                    __m512 av = _mm512_set1_ps(a[r * lda + kk + u]); \
                    acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]); acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]); \
                    acc2[r] = _mm512_fmadd_ps(av, w2, acc2[r]); acc3[r] = _mm512_fmadd_ps(av, w3, acc3[r]); \
                } \
            } \
        } \
        for (; kk < kc; ++kk) { \
            const float *wau = wa + kk * RT_WPACK_NR, *wbu = wb + kk * RT_WPACK_NR; \
            __m512 w0 = _mm512_loadu_ps(wau), w1 = _mm512_loadu_ps(wau + 16); \
            __m512 w2 = _mm512_loadu_ps(wbu), w3 = _mm512_loadu_ps(wbu + 16); \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
                __m512 av = _mm512_set1_ps(a[r * lda + kk]); \
                acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]); acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]); \
                acc2[r] = _mm512_fmadd_ps(av, w2, acc2[r]); acc3[r] = _mm512_fmadd_ps(av, w3, acc3[r]); \
            } \
        } \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
            _mm512_storeu_ps(c + r * ldc, acc0[r]); _mm512_storeu_ps(c + r * ldc + 16, acc1[r]); \
            _mm512_storeu_ps(c + r * ldc + 32, acc2[r]); _mm512_storeu_ps(c + r * ldc + 48, acc3[r]); \
        } \
    }
RT_WP_F32_UKR64(1) RT_WP_F32_UKR64(2) RT_WP_F32_UKR64(3)
RT_WP_F32_UKR64(4) RT_WP_F32_UKR64(5) RT_WP_F32_UKR64(6)
#undef RT_WP_F32_UKR64

typedef void (*RtWpF32Ukr64)(const float *, int64_t, const float *, const float *, float *, int64_t, int64_t, bool);
static const RtWpF32Ukr64 rt_wp_f32_ukrs64[7] = {
    NULL, rt_wp_f32_ukr64_1, rt_wp_f32_ukr64_2, rt_wp_f32_ukr64_3,
    rt_wp_f32_ukr64_4, rt_wp_f32_ukr64_5, rt_wp_f32_ukr64_6
};

typedef struct {
    const float *a, *wp;
    float *c;
    RtWpGemmPlan plan;
    RtWpEpiFn epi;
    const void *epi_ctx;
    _Atomic int64_t next;
} RtWpF32Gemm;

static void rt_wp_f32_panel32_kc(const RtWpF32Gemm *g, int64_t p, int64_t k0, int64_t kc) {
    int64_t c0 = p * RT_WPACK_NR, nc = g->plan.n - c0 < RT_WPACK_NR ? g->plan.n - c0 : RT_WPACK_NR;
    uint32_t mp = (uint32_t)gemm_as_wp_masks(nc);
    __mmask16 m0 = (__mmask16)(mp & 0xFFFFu), m1 = (__mmask16)(mp >> 16);
    const float *wp = g->wp + (size_t)p * (size_t)g->plan.k * RT_WPACK_NR + (size_t)k0 * RT_WPACK_NR;
    for (int64_t s = 0; s < g->plan.strips32; ++s) {
        int64_t r0 = g->plan.m * s / g->plan.strips32, r1 = g->plan.m * (s + 1) / g->plan.strips32;
        rt_wp_f32_ukrs[r1 - r0](g->a + r0 * g->plan.k + k0, g->plan.k, wp,
                                g->c + r0 * g->plan.n + c0, g->plan.n, kc, k0 == 0, m0, m1);
    }
    if (g->epi && k0 + kc >= g->plan.k) g->epi(g->epi_ctx, g->plan.m, c0, c0 + nc);
}

static void rt_wp_f32_pair64_kc(const RtWpF32Gemm *g, int64_t p, int64_t k0, int64_t kc) {
    int64_t c0 = p * RT_WPACK_NR;
    const float *wa = g->wp + (size_t)p * (size_t)g->plan.k * RT_WPACK_NR + (size_t)k0 * RT_WPACK_NR;
    const float *wb = wa + (size_t)g->plan.k * RT_WPACK_NR;
    for (int64_t s = 0; s < g->plan.strips64; ++s) {
        int64_t r0 = g->plan.m * s / g->plan.strips64, r1 = g->plan.m * (s + 1) / g->plan.strips64;
        rt_wp_f32_ukrs64[r1 - r0](g->a + r0 * g->plan.k + k0, g->plan.k, wa, wb,
                                  g->c + r0 * g->plan.n + c0, g->plan.n, kc, k0 == 0);
    }
    if (g->epi && k0 + kc >= g->plan.k) g->epi(g->epi_ctx, g->plan.m, c0, c0 + 2 * RT_WPACK_NR);
}

static void rt_wp_f32_range_kc(const RtWpF32Gemm *g, int64_t p0, int64_t p1, int64_t k0, int64_t kc) {
    for (int64_t p = p0; p < p1;) {
        if (p + 1 < p1 && g->plan.n - p * RT_WPACK_NR >= 2 * RT_WPACK_NR) {
            rt_wp_f32_pair64_kc(g, p, k0, kc); p += 2;
        } else {
            rt_wp_f32_panel32_kc(g, p, k0, kc); p += 1;
        }
    }
}

static void rt_wp_f32_task(void *ctx, int tid, int nt) {
    RtWpF32Gemm *g = (RtWpF32Gemm *)ctx;
    if (g->plan.chunk_u > 0) {
        for (;;) {
            int64_t u0 = atomic_fetch_add_explicit(&g->next, g->plan.chunk_u, memory_order_relaxed);
            if (u0 >= g->plan.nu) return;
            int64_t u1 = g->plan.nu - u0 < g->plan.chunk_u ? g->plan.nu : u0 + g->plan.chunk_u;
            int64_t p1 = u1 * 2 < g->plan.np ? u1 * 2 : g->plan.np;
            rt_wp_f32_range_kc(g, u0 * 2, p1, 0, g->plan.k);
        }
    }
    uint64_t pr = (uint64_t)gemm_as_wp_worker_range(g->plan.np, tid, nt);
    int64_t p0 = (int64_t)(pr >> 32), p1 = (int64_t)(pr & 0xFFFFFFFFu);
    for (int64_t k0 = 0; k0 < g->plan.k; k0 += g->plan.kc) {
        int64_t kc = g->plan.k - k0 < g->plan.kc ? g->plan.k - k0 : g->plan.kc;
        rt_wp_f32_range_kc(g, p0, p1, k0, kc);
    }
}

static inline int rt_wp_threads(RtState *st, int64_t m, int64_t n, int64_t k) {
    if (!gemm_as_work_ge(1, m, n, k, 262144)) return 1;
    int nt = rt_gemm2_threads(st);
    int64_t np = rt_wpack_panels(n);
    return rt_wp_decode_cap(np < nt ? (int)np : nt, m, 4.0 * (double)n * (double)k);
}

static void rt_wp_f32_gemm_epi(RtState *st, const float *a, const float *wp, float *c,
                               int64_t m, int64_t n, int64_t k, RtWpEpiFn epi, const void *epi_ctx) {
    int nt = rt_wp_threads(st, m, n, k);
    RtWpGemmPlan plan = { m, n, k, 0, 0, 0, 0, 0, 0 };
    (void)gemm_as_wp_plan((uint8_t *)&plan, (int64_t)sizeof(plan), nt);
    RtWpF32Gemm g = { a, wp, c, plan, epi, epi_ctx, 0 };
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_wp_f32_task, &g);
    else rt_wp_f32_task(&g, 0, 1);
}

static void rt_wp_f32_gemm(RtState *st, const float *a, const float *wp, float *c,
                           int64_t m, int64_t n, int64_t k) {
    rt_wp_f32_gemm_epi(st, a, wp, c, m, n, k, NULL, NULL);
}
#endif

static bool rt_wpack_build_f32(RtState *st, const float *src, uint8_t *dst, int64_t n, int64_t k) {
#if defined(__AVX512F__)
    int64_t bytes = 0;
    if (!rt_wpack_f32_bytes(n, k, &bytes)) return false;
    rt_wp_hugepage_hint(dst, (size_t)bytes);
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

static bool rt_wpack_gemm_try(RtState *st, const RtSlot *a, const RtSlot *b,
                              int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                              uint64_t *out_h, bool *ok, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || !a || !b || a->is_cuda || trans_a || !trans_b ||
        a->dtype != DT_F32 || b->dtype != DT_F32)
        return false;
    RtGemm2GridPlan gp = { M, N, K, 1, 1, 0, 0, 0 }; /* gm=1 => exact numel equality */
    RtGemm2ShapeOut so;
    if (!gemm_as_validate_shapes((const uint8_t *)&gp, (int64_t)sizeof(gp),
                                 a->numel, b->numel, (uint8_t *)&so, (int64_t)sizeof(so)))
        return false;
    int fmt = 0;
    const uint8_t *wp = rt_wpack_lookup(st, b, 0, N, K, NULL, &fmt);
    if (!wp || (fmt != RT_WPACK_F32 && fmt != RT_WPACK_BF16)) return false;
    if (fmt == RT_WPACK_F32 && M == 1) return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, so.mn, false, out_h, errbuf, errsz);
    if (slot < 0) { *ok = rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", ""); return true; }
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

#if defined(__AVX512F__)
static bool rt_gemm2_try_alloc_batched(RtState *st, const RtSlot *a, const RtSlot *b,
                                       int64_t nb, int64_t M, int64_t N, int64_t K,
                                       bool trans_a, bool trans_b, uint64_t *out_h, bool *ok,
                                       char *errcode, char *errbuf, size_t errsz) {
    RtGemm2GridPlan gp = { M, N, K, nb, 0, 0, 0, 0 };
    RtGemm2ShapeOut so;
    if (st->is_cuda || !a || !b || a->is_cuda || b->is_cuda ||
        a->dtype != DT_F32 || b->dtype != DT_F32 ||
        !rt_gemm2_f32_covers(M, N, K, trans_a, trans_b) ||
        !gemm_as_validate_shapes((const uint8_t *)&gp, (int64_t)sizeof(gp),
                                 a->numel, b->numel, (uint8_t *)&so, (int64_t)sizeof(so)))
        return false;
    int slot = rt_alloc_slot_ex(st, DT_F32, so.bmn, false, out_h, errbuf, errsz);
    if (slot < 0) { *ok = rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", ""); return true; }
    rt_gemm2_f32_batched(st, (const float *)a->host_ptr, (const float *)b->host_ptr, NULL,
                         (float *)st->slots[slot].host_ptr, nb, M, N, K, so.mk, so.kn, so.mn, trans_a, trans_b);
    *ok = true;
    return true;
}
#endif

static bool rt_gemm2_op(RtState *st, const RtSlot *a, const RtSlot *b,
                        int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    bool ok = false;
    if (rt_wpack_gemm_try(st, a, b, M, N, K, trans_a, trans_b, out_h, &ok, errcode, errbuf, errsz))
        return ok;
#if defined(__AVX512F__)
    if (!st->is_cuda && a && b && !a->is_cuda && !b->is_cuda &&
        a->dtype == DT_F32 && !trans_a && trans_b && M >= 2 && M <= 8)
        return rt_op_gemm(st, a, b, M, N, K, false, true, out_h, errcode, errbuf, errsz);
    if (rt_gemm2_try_alloc_batched(st, a, b, 1, M, N, K, trans_a, trans_b, out_h, &ok, errcode, errbuf, errsz))
        return ok;
#endif
    return rt_op_gemm(st, a, b, M, N, K, trans_a, trans_b, out_h, errcode, errbuf, errsz);
}

static bool rt_gemm2_bmm_op(RtState *st, const RtSlot *a, const RtSlot *b,
                            int64_t nb, int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                            uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
#if defined(__AVX512F__)
    bool ok = false;
    if (rt_gemm2_try_alloc_batched(st, a, b, nb, M, N, K, trans_a, trans_b, out_h, &ok, errcode, errbuf, errsz))
        return ok;
#endif
    return rt_op_bmm(st, a, b, nb, M, N, K, trans_a, trans_b, out_h, errcode, errbuf, errsz);
}

#endif
