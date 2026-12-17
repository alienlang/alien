#ifndef ALIEN_ML_RT_CPU_PR1_OPS_H
#define ALIEN_ML_RT_CPU_PR1_OPS_H

/* -------------------------------------------------------------------------
 * Fused multi-threaded runtime-CPUID AVX-512/scalar CPU ops for PR #1 workloads:
 *   CPU_PAD_1D               x outer n pad_l pad_r is_reflect
 *   CPU_PAD_2D               x outer h w pad_h pad_w is_reflect
 *   CPU_ROPE_INTERLEAVED     x cos sin outer seq half_d cos_outer_stride
 *   CPU_SDPA_BIAS_FWD        q k v bias BH Sq Sk D is_causal scale b_bh_st b_sq_st b_sk_st
 *   CPU_CONV1D_FWD           x w bias_opt B Cin Lin Cout K stride pad groups
 *   CPU_CONV2D_FWD           x w bias_opt B Cin Hin Win Cout Kh Kw sh sw ph pw
 *   CPU_CONV_TRANSPOSE2D_FWD x w bias_opt B Cin Hin Win Cout Kh Kw ph pw
 *   CPU_ISTFT_F64            re im win n_fft hop center out_len
 *
 * Strictly IEEE-754 (no fast-math approximations). Uses runtime CPUID dispatch
 * (__attribute__((target("avx512f,avx512dq,avx512vl,fma")))) so standard portable
 * builds (without -march=native) execute full AVX-512 on AVX-512 CPUs and fall back
 * cleanly to portable C11 on older/non-x86 CPUs.
 * ------------------------------------------------------------------------- */

#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
#define RT_PR1_CAN_AVX512 1
#define RT_PR1_AVX512_FN __attribute__((target("avx512f,avx512dq,avx512vl,fma")))
static inline bool rt_pr1_has_avx512(void) { return rt_cfo_has_avx512(); }
static inline RT_PR1_AVX512_FN __mmask16 rt_pr1_m16(int64_t rem) {
    return rem >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << rem) - 1u);
}
#else
#define RT_PR1_CAN_AVX512 0
static inline bool rt_pr1_has_avx512(void) { return false; }
#endif

static inline RtSlot *rt_cfo_alloc_out(RtCfoCtx *c, RtDtype dt, int64_t n) {
    RtSlot *out = NULL;
    return rt_cfo_alloc(c, dt, n, false, &out) ? out : NULL;
}

/* ---- Portable scalar GEMM fallback (C += A[mc, kc] @ B[kc, nc]) ---------- */
static inline void rt_pr1_gemm_acc_scalar_f32(const float *A, int64_t lda,
                                              const float *B, int64_t ldb,
                                              float *C, int64_t ldc,
                                              int64_t mc, int64_t nc, int64_t kc) {
    for (int64_t i = 0; i < mc; ++i) {
        const float *ar = A + i * lda;
        float *cr = C + i * ldc;
        for (int64_t k = 0; k < kc; ++k) {
            float av = ar[k];
            const float *br = B + k * ldb;
            for (int64_t j = 0; j < nc; ++j) cr[j] += av * br[j];
        }
    }
}

/* Zeroes a rectangular [mc, nc] tile inside row-major C (stride ldc). */
static inline void rt_pr1_zero_tile_f32(float *C, int64_t ldc, int64_t mc, int64_t nc) {
    for (int64_t i = 0; i < mc; ++i) memset(C + i * ldc, 0, (size_t)nc * sizeof(float));
}

/* Adds broadcast bias[co0 + i] to row i of [mc, nc] tile in C (stride ldc). */
static void rt_pr1_add_bias_tile_f32(float *C, int64_t ldc, const float *bias,
                                     int64_t co0, int64_t mc, int64_t nc) {
    if (!bias) return;
    for (int64_t i = 0; i < mc; ++i) {
        float bv = bias[co0 + i];
        float *cr = C + i * ldc;
        for (int64_t j = 0; j < nc; ++j) cr[j] += bv;
    }
}

/* ---- Shared 6x64 1-pass L2-resident AVX-512 GEMM microkernel ------------- */
#if RT_PR1_CAN_AVX512
/* Single-pass C[0..mc, 0..64) = A[0..mc, 0..K) @ Bp[0..K, 0..64) (+ bias) with compile-time
 * ldb == 64 and 64-byte-aligned Bp (packed im2col panels in L2): zero split-line loads, zero spills! */
static __attribute__((noinline)) RT_PR1_AVX512_FN void rt_pr1_gemm64_packed_1pass_avx512(
                                              const float * __restrict__ A, int64_t lda,
                                              const float * __restrict__ Bp,
                                              float * __restrict__ C, int64_t ldc,
                                              const float * __restrict__ bias, int64_t co0,
                                              int64_t mc, int64_t K) {
    const __m512 vz = _mm512_setzero_ps();
    int64_t i = 0;
    for (; i + 6 <= mc; i += 6) {
        const float *a0 = A + (i + 0) * lda, *a1 = A + (i + 1) * lda, *a2 = A + (i + 2) * lda;
        const float *a3 = A + (i + 3) * lda, *a4 = A + (i + 4) * lda, *a5 = A + (i + 5) * lda;
        __m512 r00 = vz, r01 = vz, r02 = vz, r03 = vz;
        __m512 r10 = vz, r11 = vz, r12 = vz, r13 = vz;
        __m512 r20 = vz, r21 = vz, r22 = vz, r23 = vz;
        __m512 r30 = vz, r31 = vz, r32 = vz, r33 = vz;
        __m512 r40 = vz, r41 = vz, r42 = vz, r43 = vz;
        __m512 r50 = vz, r51 = vz, r52 = vz, r53 = vz;
#define RT_PR1_PKSTEP(KIDX) do { \
            const float *bp = Bp + ((KIDX) << 6); \
            __m512 b0 = _mm512_load_ps(bp), b1 = _mm512_load_ps(bp + 16); \
            __m512 b2 = _mm512_load_ps(bp + 32), b3 = _mm512_load_ps(bp + 48); \
            __m512 v0 = _mm512_set1_ps(a0[(KIDX)]); \
            r00 = _mm512_fmadd_ps(v0, b0, r00); r01 = _mm512_fmadd_ps(v0, b1, r01); \
            r02 = _mm512_fmadd_ps(v0, b2, r02); r03 = _mm512_fmadd_ps(v0, b3, r03); \
            __m512 v1 = _mm512_set1_ps(a1[(KIDX)]); \
            r10 = _mm512_fmadd_ps(v1, b0, r10); r11 = _mm512_fmadd_ps(v1, b1, r11); \
            r12 = _mm512_fmadd_ps(v1, b2, r12); r13 = _mm512_fmadd_ps(v1, b3, r13); \
            __m512 v2 = _mm512_set1_ps(a2[(KIDX)]); \
            r20 = _mm512_fmadd_ps(v2, b0, r20); r21 = _mm512_fmadd_ps(v2, b1, r21); \
            r22 = _mm512_fmadd_ps(v2, b2, r22); r23 = _mm512_fmadd_ps(v2, b3, r23); \
            __m512 v3 = _mm512_set1_ps(a3[(KIDX)]); \
            r30 = _mm512_fmadd_ps(v3, b0, r30); r31 = _mm512_fmadd_ps(v3, b1, r31); \
            r32 = _mm512_fmadd_ps(v3, b2, r32); r33 = _mm512_fmadd_ps(v3, b3, r33); \
            __m512 v4 = _mm512_set1_ps(a4[(KIDX)]); \
            r40 = _mm512_fmadd_ps(v4, b0, r40); r41 = _mm512_fmadd_ps(v4, b1, r41); \
            r42 = _mm512_fmadd_ps(v4, b2, r42); r43 = _mm512_fmadd_ps(v4, b3, r43); \
            __m512 v5 = _mm512_set1_ps(a5[(KIDX)]); \
            r50 = _mm512_fmadd_ps(v5, b0, r50); r51 = _mm512_fmadd_ps(v5, b1, r51); \
            r52 = _mm512_fmadd_ps(v5, b2, r52); r53 = _mm512_fmadd_ps(v5, b3, r53); \
        } while (0)
        int64_t k = 0;
        for (; k + 4 <= K; k += 4) {
            if (k + 8 < K) {
                _mm_prefetch((const char *)(Bp + ((k + 8) << 6)), _MM_HINT_T0);
                _mm_prefetch((const char *)(Bp + ((k + 8) << 6) + 32), _MM_HINT_T0);
            }
            RT_PR1_PKSTEP(k); RT_PR1_PKSTEP(k + 1); RT_PR1_PKSTEP(k + 2); RT_PR1_PKSTEP(k + 3);
        }
        for (; k < K; ++k) RT_PR1_PKSTEP(k);
#undef RT_PR1_PKSTEP
#define RT_PR1_PKST(R) do { \
            float *cr = C + (i + (R)) * ldc; \
            if (bias) { \
                __m512 vb = _mm512_set1_ps(bias[co0 + i + (R)]); \
                r##R##0 = _mm512_add_ps(r##R##0, vb); r##R##1 = _mm512_add_ps(r##R##1, vb); \
                r##R##2 = _mm512_add_ps(r##R##2, vb); r##R##3 = _mm512_add_ps(r##R##3, vb); \
            } \
            _mm512_storeu_ps(cr, r##R##0); _mm512_storeu_ps(cr + 16, r##R##1); \
            _mm512_storeu_ps(cr + 32, r##R##2); _mm512_storeu_ps(cr + 48, r##R##3); \
        } while (0)
        RT_PR1_PKST(0); RT_PR1_PKST(1); RT_PR1_PKST(2);
        RT_PR1_PKST(3); RT_PR1_PKST(4); RT_PR1_PKST(5);
#undef RT_PR1_PKST
    }
    for (; i + 4 <= mc; i += 4) {
        const float *a0 = A + (i + 0) * lda, *a1 = A + (i + 1) * lda;
        const float *a2 = A + (i + 2) * lda, *a3 = A + (i + 3) * lda;
        __m512 r00 = vz, r01 = vz, r02 = vz, r03 = vz;
        __m512 r10 = vz, r11 = vz, r12 = vz, r13 = vz;
        __m512 r20 = vz, r21 = vz, r22 = vz, r23 = vz;
        __m512 r30 = vz, r31 = vz, r32 = vz, r33 = vz;
        for (int64_t k = 0; k < K; ++k) {
            const float *bp = Bp + (k << 6);
            __m512 b0 = _mm512_load_ps(bp), b1 = _mm512_load_ps(bp + 16);
            __m512 b2 = _mm512_load_ps(bp + 32), b3 = _mm512_load_ps(bp + 48);
            __m512 v0 = _mm512_set1_ps(a0[k]), v1 = _mm512_set1_ps(a1[k]);
            __m512 v2 = _mm512_set1_ps(a2[k]), v3 = _mm512_set1_ps(a3[k]);
            r00 = _mm512_fmadd_ps(v0, b0, r00); r01 = _mm512_fmadd_ps(v0, b1, r01);
            r02 = _mm512_fmadd_ps(v0, b2, r02); r03 = _mm512_fmadd_ps(v0, b3, r03);
            r10 = _mm512_fmadd_ps(v1, b0, r10); r11 = _mm512_fmadd_ps(v1, b1, r11);
            r12 = _mm512_fmadd_ps(v1, b2, r12); r13 = _mm512_fmadd_ps(v1, b3, r13);
            r20 = _mm512_fmadd_ps(v2, b0, r20); r21 = _mm512_fmadd_ps(v2, b1, r21);
            r22 = _mm512_fmadd_ps(v2, b2, r22); r23 = _mm512_fmadd_ps(v2, b3, r23);
            r30 = _mm512_fmadd_ps(v3, b0, r30); r31 = _mm512_fmadd_ps(v3, b1, r31);
            r32 = _mm512_fmadd_ps(v3, b2, r32); r33 = _mm512_fmadd_ps(v3, b3, r33);
        }
#define RT_PR1_PKST4(R) do { \
            float *cr = C + (i + (R)) * ldc; \
            if (bias) { \
                __m512 vb = _mm512_set1_ps(bias[co0 + i + (R)]); \
                r##R##0 = _mm512_add_ps(r##R##0, vb); r##R##1 = _mm512_add_ps(r##R##1, vb); \
                r##R##2 = _mm512_add_ps(r##R##2, vb); r##R##3 = _mm512_add_ps(r##R##3, vb); \
            } \
            _mm512_storeu_ps(cr, r##R##0); _mm512_storeu_ps(cr + 16, r##R##1); \
            _mm512_storeu_ps(cr + 32, r##R##2); _mm512_storeu_ps(cr + 48, r##R##3); \
        } while (0)
        RT_PR1_PKST4(0); RT_PR1_PKST4(1); RT_PR1_PKST4(2); RT_PR1_PKST4(3);
#undef RT_PR1_PKST4
    }
    for (; i + 2 <= mc; i += 2) {
        const float *a0 = A + i * lda, *a1 = A + (i + 1) * lda;
        __m512 r00 = vz, r01 = vz, r02 = vz, r03 = vz;
        __m512 r10 = vz, r11 = vz, r12 = vz, r13 = vz;
        for (int64_t k = 0; k < K; ++k) {
            const float *bp = Bp + (k << 6);
            __m512 b0 = _mm512_loadu_ps(bp), b1 = _mm512_loadu_ps(bp + 16);
            __m512 b2 = _mm512_loadu_ps(bp + 32), b3 = _mm512_loadu_ps(bp + 48);
            __m512 v0 = _mm512_set1_ps(a0[k]), v1 = _mm512_set1_ps(a1[k]);
            r00 = _mm512_fmadd_ps(v0, b0, r00); r01 = _mm512_fmadd_ps(v0, b1, r01);
            r02 = _mm512_fmadd_ps(v0, b2, r02); r03 = _mm512_fmadd_ps(v0, b3, r03);
            r10 = _mm512_fmadd_ps(v1, b0, r10); r11 = _mm512_fmadd_ps(v1, b1, r11);
            r12 = _mm512_fmadd_ps(v1, b2, r12); r13 = _mm512_fmadd_ps(v1, b3, r13);
        }
        float *c0 = C + i * ldc, *c1 = C + (i + 1) * ldc;
        if (bias) {
            __m512 vb0 = _mm512_set1_ps(bias[co0 + i]), vb1 = _mm512_set1_ps(bias[co0 + i + 1]);
            r00 = _mm512_add_ps(r00, vb0); r01 = _mm512_add_ps(r01, vb0);
            r02 = _mm512_add_ps(r02, vb0); r03 = _mm512_add_ps(r03, vb0);
            r10 = _mm512_add_ps(r10, vb1); r11 = _mm512_add_ps(r11, vb1);
            r12 = _mm512_add_ps(r12, vb1); r13 = _mm512_add_ps(r13, vb1);
        }
        _mm512_storeu_ps(c0, r00); _mm512_storeu_ps(c0 + 16, r01);
        _mm512_storeu_ps(c0 + 32, r02); _mm512_storeu_ps(c0 + 48, r03);
        _mm512_storeu_ps(c1, r10); _mm512_storeu_ps(c1 + 16, r11);
        _mm512_storeu_ps(c1 + 32, r12); _mm512_storeu_ps(c1 + 48, r13);
    }
    for (; i < mc; ++i) {
        const float *a0 = A + i * lda;
        __m512 r00 = vz, r01 = vz, r02 = vz, r03 = vz;
        for (int64_t k = 0; k < K; ++k) {
            const float *bp = Bp + (k << 6);
            __m512 v0 = _mm512_set1_ps(a0[k]);
            r00 = _mm512_fmadd_ps(v0, _mm512_loadu_ps(bp), r00);
            r01 = _mm512_fmadd_ps(v0, _mm512_loadu_ps(bp + 16), r01);
            r02 = _mm512_fmadd_ps(v0, _mm512_loadu_ps(bp + 32), r02);
            r03 = _mm512_fmadd_ps(v0, _mm512_loadu_ps(bp + 48), r03);
        }
        float *c0 = C + i * ldc;
        if (bias) {
            __m512 vb = _mm512_set1_ps(bias[co0 + i]);
            r00 = _mm512_add_ps(r00, vb); r01 = _mm512_add_ps(r01, vb);
            r02 = _mm512_add_ps(r02, vb); r03 = _mm512_add_ps(r03, vb);
        }
        _mm512_storeu_ps(c0, r00); _mm512_storeu_ps(c0 + 16, r01);
        _mm512_storeu_ps(c0 + 32, r02); _mm512_storeu_ps(c0 + 48, r03);
    }
}

/* Accumulates C[0..mc, 0..nc) += A[0..mc, 0..kc) @ Bp[0..kc, 0..nc) for strided B or partial nc < 64. */
static __attribute__((noinline)) RT_PR1_AVX512_FN void rt_pr1_gemm64_kc_avx512(
                                    const float * __restrict__ A, int64_t lda,
                                    const float * __restrict__ Bp, int64_t ldb,
                                    float * __restrict__ C, int64_t ldc,
                                    const float * __restrict__ bias, int64_t co0,
                                    int64_t mc, int64_t nc, int64_t kc,
                                    bool first_k, bool last_k) {
    const int nv = (int)((nc + 15) >> 4);
    const __mmask16 mlast = rt_pr1_m16(nc - (int64_t)(nv - 1) * 16);
    const __mmask16 m0 = (nv == 1) ? mlast : (__mmask16)0xFFFFu;
    const __mmask16 m1 = (nv == 2) ? mlast : (nv > 2 ? (__mmask16)0xFFFFu : (__mmask16)0u);
    const __mmask16 m2 = (nv == 3) ? mlast : (nv > 3 ? (__mmask16)0xFFFFu : (__mmask16)0u);
    const __mmask16 m3 = (nv == 4) ? mlast : (__mmask16)0u;
    const __m512 vz = _mm512_setzero_ps();
    int64_t i = 0;
    if (nc == 64) {
        for (; i + 6 <= mc; i += 6) {
            const float *a0 = A + (i + 0) * lda, *a1 = A + (i + 1) * lda, *a2 = A + (i + 2) * lda;
            const float *a3 = A + (i + 3) * lda, *a4 = A + (i + 4) * lda, *a5 = A + (i + 5) * lda;
            float *c0 = C + (i + 0) * ldc, *c1 = C + (i + 1) * ldc, *c2 = C + (i + 2) * ldc;
            float *c3 = C + (i + 3) * ldc, *c4 = C + (i + 4) * ldc, *c5 = C + (i + 5) * ldc;
            __m512 r00 = first_k ? vz : _mm512_loadu_ps(c0),      r01 = first_k ? vz : _mm512_loadu_ps(c0 + 16);
            __m512 r02 = first_k ? vz : _mm512_loadu_ps(c0 + 32), r03 = first_k ? vz : _mm512_loadu_ps(c0 + 48);
            __m512 r10 = first_k ? vz : _mm512_loadu_ps(c1),      r11 = first_k ? vz : _mm512_loadu_ps(c1 + 16);
            __m512 r12 = first_k ? vz : _mm512_loadu_ps(c1 + 32), r13 = first_k ? vz : _mm512_loadu_ps(c1 + 48);
            __m512 r20 = first_k ? vz : _mm512_loadu_ps(c2),      r21 = first_k ? vz : _mm512_loadu_ps(c2 + 16);
            __m512 r22 = first_k ? vz : _mm512_loadu_ps(c2 + 32), r23 = first_k ? vz : _mm512_loadu_ps(c2 + 48);
            __m512 r30 = first_k ? vz : _mm512_loadu_ps(c3),      r31 = first_k ? vz : _mm512_loadu_ps(c3 + 16);
            __m512 r32 = first_k ? vz : _mm512_loadu_ps(c3 + 32), r33 = first_k ? vz : _mm512_loadu_ps(c3 + 48);
            __m512 r40 = first_k ? vz : _mm512_loadu_ps(c4),      r41 = first_k ? vz : _mm512_loadu_ps(c4 + 16);
            __m512 r42 = first_k ? vz : _mm512_loadu_ps(c4 + 32), r43 = first_k ? vz : _mm512_loadu_ps(c4 + 48);
            __m512 r50 = first_k ? vz : _mm512_loadu_ps(c5),      r51 = first_k ? vz : _mm512_loadu_ps(c5 + 16);
            __m512 r52 = first_k ? vz : _mm512_loadu_ps(c5 + 32), r53 = first_k ? vz : _mm512_loadu_ps(c5 + 48);
#define RT_PR1_KSTEP64(KIDX) do { \
                const float *bp = Bp + (KIDX) * ldb; \
                __m512 b0 = _mm512_loadu_ps(bp), b1 = _mm512_loadu_ps(bp + 16); \
                __m512 b2 = _mm512_loadu_ps(bp + 32), b3 = _mm512_loadu_ps(bp + 48); \
                __m512 v0 = _mm512_set1_ps(a0[(KIDX)]); \
                r00 = _mm512_fmadd_ps(v0, b0, r00); r01 = _mm512_fmadd_ps(v0, b1, r01); \
                r02 = _mm512_fmadd_ps(v0, b2, r02); r03 = _mm512_fmadd_ps(v0, b3, r03); \
                __m512 v1 = _mm512_set1_ps(a1[(KIDX)]); \
                r10 = _mm512_fmadd_ps(v1, b0, r10); r11 = _mm512_fmadd_ps(v1, b1, r11); \
                r12 = _mm512_fmadd_ps(v1, b2, r12); r13 = _mm512_fmadd_ps(v1, b3, r13); \
                __m512 v2 = _mm512_set1_ps(a2[(KIDX)]); \
                r20 = _mm512_fmadd_ps(v2, b0, r20); r21 = _mm512_fmadd_ps(v2, b1, r21); \
                r22 = _mm512_fmadd_ps(v2, b2, r22); r23 = _mm512_fmadd_ps(v2, b3, r23); \
                __m512 v3 = _mm512_set1_ps(a3[(KIDX)]); \
                r30 = _mm512_fmadd_ps(v3, b0, r30); r31 = _mm512_fmadd_ps(v3, b1, r31); \
                r32 = _mm512_fmadd_ps(v3, b2, r32); r33 = _mm512_fmadd_ps(v3, b3, r33); \
                __m512 v4 = _mm512_set1_ps(a4[(KIDX)]); \
                r40 = _mm512_fmadd_ps(v4, b0, r40); r41 = _mm512_fmadd_ps(v4, b1, r41); \
                r42 = _mm512_fmadd_ps(v4, b2, r42); r43 = _mm512_fmadd_ps(v4, b3, r43); \
                __m512 v5 = _mm512_set1_ps(a5[(KIDX)]); \
                r50 = _mm512_fmadd_ps(v5, b0, r50); r51 = _mm512_fmadd_ps(v5, b1, r51); \
                r52 = _mm512_fmadd_ps(v5, b2, r52); r53 = _mm512_fmadd_ps(v5, b3, r53); \
            } while (0)
            int64_t k = 0;
            for (; k + 4 <= kc; k += 4) {
                if (k + 8 < kc) {
                    _mm_prefetch((const char *)(Bp + (k + 8) * ldb), _MM_HINT_T0);
                    _mm_prefetch((const char *)(Bp + (k + 8) * ldb + 32), _MM_HINT_T0);
                }
                RT_PR1_KSTEP64(k); RT_PR1_KSTEP64(k + 1); RT_PR1_KSTEP64(k + 2); RT_PR1_KSTEP64(k + 3);
            }
            for (; k < kc; ++k) RT_PR1_KSTEP64(k);
#undef RT_PR1_KSTEP64
#define RT_PR1_ST64K(R, CP) do { \
                if (last_k && bias) { \
                    __m512 vb = _mm512_set1_ps(bias[co0 + i + (R)]); \
                    r##R##0 = _mm512_add_ps(r##R##0, vb); r##R##1 = _mm512_add_ps(r##R##1, vb); \
                    r##R##2 = _mm512_add_ps(r##R##2, vb); r##R##3 = _mm512_add_ps(r##R##3, vb); \
                } \
                _mm512_storeu_ps((CP),      r##R##0); _mm512_storeu_ps((CP) + 16, r##R##1); \
                _mm512_storeu_ps((CP) + 32, r##R##2); _mm512_storeu_ps((CP) + 48, r##R##3); \
            } while (0)
            RT_PR1_ST64K(0, c0); RT_PR1_ST64K(1, c1); RT_PR1_ST64K(2, c2);
            RT_PR1_ST64K(3, c3); RT_PR1_ST64K(4, c4); RT_PR1_ST64K(5, c5);
#undef RT_PR1_ST64K
        }
        /* Full-width 1..5 row tail keeping all 4 ZMM columns per row. */
        for (; i + 2 <= mc; i += 2) {
            const float *a0 = A + i * lda, *a1 = A + (i + 1) * lda;
            float *c0 = C + i * ldc, *c1 = C + (i + 1) * ldc;
            __m512 r00 = first_k ? vz : _mm512_loadu_ps(c0),      r01 = first_k ? vz : _mm512_loadu_ps(c0 + 16);
            __m512 r02 = first_k ? vz : _mm512_loadu_ps(c0 + 32), r03 = first_k ? vz : _mm512_loadu_ps(c0 + 48);
            __m512 r10 = first_k ? vz : _mm512_loadu_ps(c1),      r11 = first_k ? vz : _mm512_loadu_ps(c1 + 16);
            __m512 r12 = first_k ? vz : _mm512_loadu_ps(c1 + 32), r13 = first_k ? vz : _mm512_loadu_ps(c1 + 48);
            for (int64_t k = 0; k < kc; ++k) {
                const float *bp = Bp + k * ldb;
                __m512 b0 = _mm512_loadu_ps(bp), b1 = _mm512_loadu_ps(bp + 16);
                __m512 b2 = _mm512_loadu_ps(bp + 32), b3 = _mm512_loadu_ps(bp + 48);
                __m512 v0 = _mm512_set1_ps(a0[k]), v1 = _mm512_set1_ps(a1[k]);
                r00 = _mm512_fmadd_ps(v0, b0, r00); r01 = _mm512_fmadd_ps(v0, b1, r01);
                r02 = _mm512_fmadd_ps(v0, b2, r02); r03 = _mm512_fmadd_ps(v0, b3, r03);
                r10 = _mm512_fmadd_ps(v1, b0, r10); r11 = _mm512_fmadd_ps(v1, b1, r11);
                r12 = _mm512_fmadd_ps(v1, b2, r12); r13 = _mm512_fmadd_ps(v1, b3, r13);
            }
            if (last_k && bias) {
                __m512 vb0 = _mm512_set1_ps(bias[co0 + i]), vb1 = _mm512_set1_ps(bias[co0 + i + 1]);
                r00 = _mm512_add_ps(r00, vb0); r01 = _mm512_add_ps(r01, vb0);
                r02 = _mm512_add_ps(r02, vb0); r03 = _mm512_add_ps(r03, vb0);
                r10 = _mm512_add_ps(r10, vb1); r11 = _mm512_add_ps(r11, vb1);
                r12 = _mm512_add_ps(r12, vb1); r13 = _mm512_add_ps(r13, vb1);
            }
            _mm512_storeu_ps(c0, r00); _mm512_storeu_ps(c0 + 16, r01);
            _mm512_storeu_ps(c0 + 32, r02); _mm512_storeu_ps(c0 + 48, r03);
            _mm512_storeu_ps(c1, r10); _mm512_storeu_ps(c1 + 16, r11);
            _mm512_storeu_ps(c1 + 32, r12); _mm512_storeu_ps(c1 + 48, r13);
        }
        for (; i < mc; ++i) {
            const float *a0 = A + i * lda;
            float *c0 = C + i * ldc;
            __m512 r00 = first_k ? vz : _mm512_loadu_ps(c0),      r01 = first_k ? vz : _mm512_loadu_ps(c0 + 16);
            __m512 r02 = first_k ? vz : _mm512_loadu_ps(c0 + 32), r03 = first_k ? vz : _mm512_loadu_ps(c0 + 48);
            for (int64_t k = 0; k < kc; ++k) {
                const float *bp = Bp + k * ldb;
                __m512 v0 = _mm512_set1_ps(a0[k]);
                r00 = _mm512_fmadd_ps(v0, _mm512_loadu_ps(bp), r00);
                r01 = _mm512_fmadd_ps(v0, _mm512_loadu_ps(bp + 16), r01);
                r02 = _mm512_fmadd_ps(v0, _mm512_loadu_ps(bp + 32), r02);
                r03 = _mm512_fmadd_ps(v0, _mm512_loadu_ps(bp + 48), r03);
            }
            if (last_k && bias) {
                __m512 vb = _mm512_set1_ps(bias[co0 + i]);
                r00 = _mm512_add_ps(r00, vb); r01 = _mm512_add_ps(r01, vb);
                r02 = _mm512_add_ps(r02, vb); r03 = _mm512_add_ps(r03, vb);
            }
            _mm512_storeu_ps(c0, r00); _mm512_storeu_ps(c0 + 16, r01);
            _mm512_storeu_ps(c0 + 32, r02); _mm512_storeu_ps(c0 + 48, r03);
        }
        return;
    }
    /* Masked partial panel width (1 <= nc < 64) with 6-row strips. */
    for (; i + 6 <= mc; i += 6) {
        const float *a0 = A + (i + 0) * lda, *a1 = A + (i + 1) * lda, *a2 = A + (i + 2) * lda;
        const float *a3 = A + (i + 3) * lda, *a4 = A + (i + 4) * lda, *a5 = A + (i + 5) * lda;
        float *c0 = C + (i + 0) * ldc, *c1 = C + (i + 1) * ldc, *c2 = C + (i + 2) * ldc;
        float *c3 = C + (i + 3) * ldc, *c4 = C + (i + 4) * ldc, *c5 = C + (i + 5) * ldc;
        __m512 r00 = first_k ? vz : _mm512_maskz_loadu_ps(m0, c0);
        __m512 r01 = (first_k || nv < 2) ? vz : _mm512_maskz_loadu_ps(m1, c0 + 16);
        __m512 r02 = (first_k || nv < 3) ? vz : _mm512_maskz_loadu_ps(m2, c0 + 32);
        __m512 r03 = (first_k || nv < 4) ? vz : _mm512_maskz_loadu_ps(m3, c0 + 48);
        __m512 r10 = first_k ? vz : _mm512_maskz_loadu_ps(m0, c1);
        __m512 r11 = (first_k || nv < 2) ? vz : _mm512_maskz_loadu_ps(m1, c1 + 16);
        __m512 r12 = (first_k || nv < 3) ? vz : _mm512_maskz_loadu_ps(m2, c1 + 32);
        __m512 r13 = (first_k || nv < 4) ? vz : _mm512_maskz_loadu_ps(m3, c1 + 48);
        __m512 r20 = first_k ? vz : _mm512_maskz_loadu_ps(m0, c2);
        __m512 r21 = (first_k || nv < 2) ? vz : _mm512_maskz_loadu_ps(m1, c2 + 16);
        __m512 r22 = (first_k || nv < 3) ? vz : _mm512_maskz_loadu_ps(m2, c2 + 32);
        __m512 r23 = (first_k || nv < 4) ? vz : _mm512_maskz_loadu_ps(m3, c2 + 48);
        __m512 r30 = first_k ? vz : _mm512_maskz_loadu_ps(m0, c3);
        __m512 r31 = (first_k || nv < 2) ? vz : _mm512_maskz_loadu_ps(m1, c3 + 16);
        __m512 r32 = (first_k || nv < 3) ? vz : _mm512_maskz_loadu_ps(m2, c3 + 32);
        __m512 r33 = (first_k || nv < 4) ? vz : _mm512_maskz_loadu_ps(m3, c3 + 48);
        __m512 r40 = first_k ? vz : _mm512_maskz_loadu_ps(m0, c4);
        __m512 r41 = (first_k || nv < 2) ? vz : _mm512_maskz_loadu_ps(m1, c4 + 16);
        __m512 r42 = (first_k || nv < 3) ? vz : _mm512_maskz_loadu_ps(m2, c4 + 32);
        __m512 r43 = (first_k || nv < 4) ? vz : _mm512_maskz_loadu_ps(m3, c4 + 48);
        __m512 r50 = first_k ? vz : _mm512_maskz_loadu_ps(m0, c5);
        __m512 r51 = (first_k || nv < 2) ? vz : _mm512_maskz_loadu_ps(m1, c5 + 16);
        __m512 r52 = (first_k || nv < 3) ? vz : _mm512_maskz_loadu_ps(m2, c5 + 32);
        __m512 r53 = (first_k || nv < 4) ? vz : _mm512_maskz_loadu_ps(m3, c5 + 48);
        for (int64_t k = 0; k < kc; ++k) {
            const float *bp = Bp + k * ldb;
            __m512 b0 = _mm512_maskz_loadu_ps(m0, bp);
            __m512 b1 = nv >= 2 ? _mm512_maskz_loadu_ps(m1, bp + 16) : vz;
            __m512 b2 = nv >= 3 ? _mm512_maskz_loadu_ps(m2, bp + 32) : vz;
            __m512 b3 = nv >= 4 ? _mm512_maskz_loadu_ps(m3, bp + 48) : vz;
#define RT_PR1_PM(R, AV) do { \
                r##R##0 = _mm512_fmadd_ps((AV), b0, r##R##0); \
                if (nv >= 2) r##R##1 = _mm512_fmadd_ps((AV), b1, r##R##1); \
                if (nv >= 3) r##R##2 = _mm512_fmadd_ps((AV), b2, r##R##2); \
                if (nv >= 4) r##R##3 = _mm512_fmadd_ps((AV), b3, r##R##3); \
            } while (0)
            RT_PR1_PM(0, _mm512_set1_ps(a0[k])); RT_PR1_PM(1, _mm512_set1_ps(a1[k]));
            RT_PR1_PM(2, _mm512_set1_ps(a2[k])); RT_PR1_PM(3, _mm512_set1_ps(a3[k]));
            RT_PR1_PM(4, _mm512_set1_ps(a4[k])); RT_PR1_PM(5, _mm512_set1_ps(a5[k]));
#undef RT_PR1_PM
        }
#define RT_PR1_PST(R, CP) do { \
            if (last_k && bias) { \
                __m512 vb = _mm512_set1_ps(bias[co0 + i + (R)]); \
                r##R##0 = _mm512_add_ps(r##R##0, vb); \
                if (nv >= 2) r##R##1 = _mm512_add_ps(r##R##1, vb); \
                if (nv >= 3) r##R##2 = _mm512_add_ps(r##R##2, vb); \
                if (nv >= 4) r##R##3 = _mm512_add_ps(r##R##3, vb); \
            } \
            _mm512_mask_storeu_ps((CP), m0, r##R##0); \
            if (nv >= 2) _mm512_mask_storeu_ps((CP) + 16, m1, r##R##1); \
            if (nv >= 3) _mm512_mask_storeu_ps((CP) + 32, m2, r##R##2); \
            if (nv >= 4) _mm512_mask_storeu_ps((CP) + 48, m3, r##R##3); \
        } while (0)
        RT_PR1_PST(0, c0); RT_PR1_PST(1, c1); RT_PR1_PST(2, c2);
        RT_PR1_PST(3, c3); RT_PR1_PST(4, c4); RT_PR1_PST(5, c5);
#undef RT_PR1_PST
    }
    for (; i < mc; ++i) {
        const float *a0 = A + i * lda;
        float *c0 = C + i * ldc;
        __m512 r00 = first_k ? vz : _mm512_maskz_loadu_ps(m0, c0);
        __m512 r01 = (first_k || nv < 2) ? vz : _mm512_maskz_loadu_ps(m1, c0 + 16);
        __m512 r02 = (first_k || nv < 3) ? vz : _mm512_maskz_loadu_ps(m2, c0 + 32);
        __m512 r03 = (first_k || nv < 4) ? vz : _mm512_maskz_loadu_ps(m3, c0 + 48);
        for (int64_t k = 0; k < kc; ++k) {
            const float *bp = Bp + k * ldb;
            __m512 v0 = _mm512_set1_ps(a0[k]);
            r00 = _mm512_fmadd_ps(v0, _mm512_maskz_loadu_ps(m0, bp), r00);
            if (nv >= 2) r01 = _mm512_fmadd_ps(v0, _mm512_maskz_loadu_ps(m1, bp + 16), r01);
            if (nv >= 3) r02 = _mm512_fmadd_ps(v0, _mm512_maskz_loadu_ps(m2, bp + 32), r02);
            if (nv >= 4) r03 = _mm512_fmadd_ps(v0, _mm512_maskz_loadu_ps(m3, bp + 48), r03);
        }
        if (last_k && bias) {
            __m512 vb = _mm512_set1_ps(bias[co0 + i]);
            r00 = _mm512_add_ps(r00, vb);
            if (nv >= 2) r01 = _mm512_add_ps(r01, vb);
            if (nv >= 3) r02 = _mm512_add_ps(r02, vb);
            if (nv >= 4) r03 = _mm512_add_ps(r03, vb);
        }
        _mm512_mask_storeu_ps(c0, m0, r00);
        if (nv >= 2) _mm512_mask_storeu_ps(c0 + 16, m1, r01);
        if (nv >= 3) _mm512_mask_storeu_ps(c0 + 32, m2, r02);
        if (nv >= 4) _mm512_mask_storeu_ps(c0 + 48, m3, r03);
    }
}
#endif

static inline void rt_pr1_gemm_blocked_f32(const float *A, int64_t lda,
                                           const float *B, int64_t ldb,
                                           float *C, int64_t ldc,
                                           const float *bias, int64_t co0,
                                           int64_t mc, int64_t nc, int64_t K) {
#if RT_PR1_CAN_AVX512
    if (rt_pr1_has_avx512()) {
        if (nc == 64 && ldb == 64 && K <= 2048 && (((uintptr_t)B) & 63u) == 0u) {
            rt_pr1_gemm64_packed_1pass_avx512(A, lda, B, C, ldc, bias, co0, mc, K);
            return;
        }
        if (nc <= 64 && K <= 2048) {
            rt_pr1_gemm64_kc_avx512(A, lda, B, ldb, C, ldc, bias, co0, mc, nc, K, true, true);
            return;
        }
        const int64_t KC = 512;
        for (int64_t j0 = 0; j0 < nc; j0 += 64) {
            int64_t nj = nc - j0 < 64 ? nc - j0 : 64;
            for (int64_t k0 = 0; k0 < K; k0 += KC) {
                int64_t kc = K - k0 < KC ? K - k0 : KC;
                rt_pr1_gemm64_kc_avx512(A + k0, lda, B + k0 * ldb + j0, ldb, C + j0, ldc,
                                        bias, co0, mc, nj, kc, k0 == 0, k0 + kc >= K);
            }
        }
        return;
    }
#endif
    rt_pr1_zero_tile_f32(C, ldc, mc, nc);
    const int64_t KC = 512;
    for (int64_t k0 = 0; k0 < K; k0 += KC) {
        int64_t kc = K - k0 < KC ? K - k0 : KC;
        rt_pr1_gemm_acc_scalar_f32(A + k0, lda, B + k0 * ldb, ldb, C, ldc, mc, nc, kc);
    }
    rt_pr1_add_bias_tile_f32(C, ldc, bias, co0, mc, nc);
}

/* ---- 1. CPU_PAD_1D ------------------------------------------------------- */
typedef struct {
    const uint8_t *src;
    uint8_t *dst;
    int64_t outer, n, pad_l, pad_r, out_n;
    size_t es;
    bool reflect;
} RtPr1Pad1dArgs;

static inline void rt_pr1_pad1d_row(const uint8_t *sr, uint8_t *dr, int64_t n,
                                    int64_t pad_l, int64_t pad_r, size_t es, bool reflect) {
    if (!reflect) {
        if (pad_l > 0) memset(dr, 0, (size_t)pad_l * es);
        if (n > 0) memcpy(dr + (size_t)pad_l * es, sr, (size_t)n * es);
        if (pad_r > 0) memset(dr + (size_t)(pad_l + n) * es, 0, (size_t)pad_r * es);
    } else if (es == 4u) {
        const float *sf = (const float *)(const void *)sr;
        float *df = (float *)(void *)dr;
        for (int64_t i = 0; i < pad_l; ++i) df[i] = sf[pad_l - i];
        if (n > 0) memcpy(df + pad_l, sf, (size_t)n * sizeof(float));
        for (int64_t i = 0; i < pad_r; ++i) df[pad_l + n + i] = sf[n - 2 - i];
    } else if (es == 8u) {
        const double *sd = (const double *)(const void *)sr;
        double *dd = (double *)(void *)dr;
        for (int64_t i = 0; i < pad_l; ++i) dd[i] = sd[pad_l - i];
        if (n > 0) memcpy(dd + pad_l, sd, (size_t)n * sizeof(double));
        for (int64_t i = 0; i < pad_r; ++i) dd[pad_l + n + i] = sd[n - 2 - i];
    } else {
        for (int64_t i = 0; i < pad_l; ++i) memcpy(dr + (size_t)i * es, sr + (size_t)(pad_l - i) * es, es);
        if (n > 0) memcpy(dr + (size_t)pad_l * es, sr, (size_t)n * es);
        for (int64_t i = 0; i < pad_r; ++i)
            memcpy(dr + (size_t)(pad_l + n + i) * es, sr + (size_t)(n - 2 - i) * es, es);
    }
}

static void rt_pr1_pad1d_worker(void *arg, int tid, int nt) {
    const RtPr1Pad1dArgs *a = (const RtPr1Pad1dArgs *)arg;
    int64_t r0 = (a->outer * tid) / nt;
    int64_t r1 = (a->outer * (tid + 1)) / nt;
    size_t in_rb = (size_t)a->n * a->es;
    size_t out_rb = (size_t)a->out_n * a->es;
    for (int64_t r = r0; r < r1; ++r)
        rt_pr1_pad1d_row(a->src ? a->src + (size_t)r * in_rb : NULL, a->dst + (size_t)r * out_rb,
                         a->n, a->pad_l, a->pad_r, a->es, a->reflect);
}

static bool rt_cfo_pad_1d(RtCfoCtx *c) {
    if (c->ntoks != 7) return rt_cfo_fail(c, "ERR_PARSE", "CPU_PAD_1D expects x outer n pad_l pad_r is_reflect");
    RtSlot *x = NULL;
    if (!rt_cfo_ref(c, 1, &x)) return false;
    int64_t outer = 0, n = 0, pad_l = 0, pad_r = 0, refl = 0;
    if (!rt_parse_i64(c->toks[2], &outer) || !rt_parse_i64(c->toks[3], &n) ||
        !rt_parse_i64(c->toks[4], &pad_l) || !rt_parse_i64(c->toks[5], &pad_r) ||
        !rt_parse_i64(c->toks[6], &refl))
        return rt_cfo_fail(c, "ERR_PARSE", "bad CPU_PAD_1D args");
    size_t es = rt_dtype_size(x->dtype);
    int64_t in_el = 0, out_n = 0, out_el = 0;
    if (es == 0 || outer < 0 || n < 0 || pad_l < 0 || pad_r < 0 || (refl != 0 && refl != 1) ||
        (refl && (pad_l > 0 || pad_r > 0) && (pad_l >= n || pad_r >= n)) ||
        __builtin_add_overflow(n, pad_l, &out_n) || __builtin_add_overflow(out_n, pad_r, &out_n) ||
        !rt_lv_mul_i64(outer, n, &in_el) || in_el != x->numel ||
        !rt_lv_mul_i64(outer, out_n, &out_el))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid CPU_PAD_1D geometry");
    RtSlot *out = rt_cfo_alloc_out(c, x->dtype, out_el);
    if (!out) return false;
    if (out_el == 0) return true;
    RtPr1Pad1dArgs a = { (const uint8_t *)x->host_ptr, (uint8_t *)out->host_ptr,
                         outer, n, pad_l, pad_r, out_n, es, refl != 0 };
    rt_pool_init(&c->st->pool);
    int nt = c->st->pool.nthreads;
    if (nt > 1 && outer >= 2 && (uint64_t)out_el * es >= 131072u) {
        if (nt > outer) nt = (int)outer;
        rt_pool_run(&c->st->pool, nt, rt_pr1_pad1d_worker, &a);
    } else {
        rt_pr1_pad1d_worker(&a, 0, 1);
    }
    return true;
}

/* ---- 2. CPU_PAD_2D ------------------------------------------------------- */
typedef struct {
    const uint8_t *src;
    uint8_t *dst;
    int64_t outer, h, w, pad_h, pad_w, out_h, out_w;
    size_t es;
    bool reflect;
} RtPr1Pad2dArgs;

static void rt_pr1_pad2d_worker(void *arg, int tid, int nt) {
    const RtPr1Pad2dArgs *a = (const RtPr1Pad2dArgs *)arg;
    int64_t tot_rows = a->outer * a->out_h;
    int64_t r0 = (tot_rows * tid) / nt;
    int64_t r1 = (tot_rows * (tid + 1)) / nt;
    size_t in_rb = (size_t)a->w * a->es;
    size_t out_rb = (size_t)a->out_w * a->es;
    size_t in_plane = (size_t)a->h * in_rb;
    int64_t o = r0 / a->out_h, oh = r0 - o * a->out_h;
    for (int64_t row = r0; row < r1; ++row) {
        uint8_t *dr = a->dst + (size_t)row * out_rb;
        int64_t sh = oh - a->pad_h;
        if (!a->reflect && (sh < 0 || sh >= a->h)) {
            memset(dr, 0, out_rb);
        } else {
            if (a->reflect) {
                if (sh < 0) sh = -sh;
                else if (sh >= a->h) sh = 2 * a->h - 2 - sh;
            }
            const uint8_t *sr = a->src ? a->src + (size_t)o * in_plane + (size_t)sh * in_rb : NULL;
            rt_pr1_pad1d_row(sr, dr, a->w, a->pad_w, a->pad_w, a->es, a->reflect);
        }
        if (++oh == a->out_h) { oh = 0; ++o; }
    }
}

static bool rt_cfo_pad_2d(RtCfoCtx *c) {
    if (c->ntoks != 8) return rt_cfo_fail(c, "ERR_PARSE", "CPU_PAD_2D expects x outer h w pad_h pad_w is_reflect");
    RtSlot *x = NULL;
    if (!rt_cfo_ref(c, 1, &x)) return false;
    int64_t outer = 0, h = 0, w = 0, ph = 0, pw = 0, refl = 0;
    if (!rt_parse_i64(c->toks[2], &outer) || !rt_parse_i64(c->toks[3], &h) ||
        !rt_parse_i64(c->toks[4], &w) || !rt_parse_i64(c->toks[5], &ph) ||
        !rt_parse_i64(c->toks[6], &pw) || !rt_parse_i64(c->toks[7], &refl))
        return rt_cfo_fail(c, "ERR_PARSE", "bad CPU_PAD_2D args");
    size_t es = rt_dtype_size(x->dtype);
    int64_t oh = 0, ow = 0, hw = 0, ohw = 0, in_el = 0, out_el = 0;
    if (es == 0 || outer < 0 || h < 0 || w < 0 || ph < 0 || pw < 0 || (refl != 0 && refl != 1) ||
        (refl && ((ph > 0 && ph >= h) || (pw > 0 && pw >= w))) ||
        __builtin_add_overflow(h, ph, &oh) || __builtin_add_overflow(oh, ph, &oh) ||
        __builtin_add_overflow(w, pw, &ow) || __builtin_add_overflow(ow, pw, &ow) ||
        !rt_lv_mul_i64(h, w, &hw) || !rt_lv_mul_i64(outer, hw, &in_el) || in_el != x->numel ||
        !rt_lv_mul_i64(oh, ow, &ohw) || !rt_lv_mul_i64(outer, ohw, &out_el))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid CPU_PAD_2D geometry");
    RtSlot *out = rt_cfo_alloc_out(c, x->dtype, out_el);
    if (!out) return false;
    if (out_el == 0) return true;
    RtPr1Pad2dArgs a = { (const uint8_t *)x->host_ptr, (uint8_t *)out->host_ptr,
                         outer, h, w, ph, pw, oh, ow, es, refl != 0 };
    rt_pool_init(&c->st->pool);
    int nt = c->st->pool.nthreads;
    int64_t tot_rows = outer * oh;
    if (nt > 1 && tot_rows >= 4 && (uint64_t)out_el * es >= 131072u) {
        if (nt > tot_rows) nt = (int)tot_rows;
        rt_pool_run(&c->st->pool, nt, rt_pr1_pad2d_worker, &a);
    } else {
        rt_pr1_pad2d_worker(&a, 0, 1);
    }
    return true;
}

/* ---- 3. CPU_ROPE_INTERLEAVED --------------------------------------------- */
typedef struct {
    const void *x, *cs, *sn;
    void *out;
    int64_t outer, seq, half_d, cos_outer_stride;
    bool is_f64;
} RtPr1RopeArgs;

#if RT_PR1_CAN_AVX512
static RT_PR1_AVX512_FN void rt_pr1_rope_f32_avx512(const RtPr1RopeArgs *a, int64_t r0, int64_t r1) {
    int64_t hd = a->half_d, d = 2 * hd;
    const float *xp = (const float *)a->x;
    const float *cp = (const float *)a->cs;
    const float *sp = (const float *)a->sn;
    float *op = (float *)a->out;
    const __m512i idx_ev = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30);
    const __m512i idx_od = _mm512_setr_epi32(1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31);
    const __m512i idx_lo = _mm512_setr_epi32(0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23);
    const __m512i idx_hi = _mm512_setr_epi32(8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31);
    for (int64_t r = r0; r < r1; ++r) {
        int64_t o = r / a->seq, s = r - o * a->seq;
        const float *xr = xp + r * d;
        float *orow = op + r * d;
        const float *cr = cp + o * a->cos_outer_stride + s * hd;
        const float *sr = sp + o * a->cos_outer_stride + s * hd;
        int64_t j = 0;
        for (; j + 16 <= hd; j += 16) {
            __m512 v0 = _mm512_loadu_ps(xr + 2 * j);
            __m512 v1 = _mm512_loadu_ps(xr + 2 * j + 16);
            __m512 ev = _mm512_permutex2var_ps(v0, idx_ev, v1);
            __m512 od = _mm512_permutex2var_ps(v0, idx_od, v1);
            __m512 vc = _mm512_loadu_ps(cr + j);
            __m512 vs = _mm512_loadu_ps(sr + j);
            __m512 oe = _mm512_sub_ps(_mm512_mul_ps(ev, vc), _mm512_mul_ps(od, vs));
            __m512 oo = _mm512_add_ps(_mm512_mul_ps(ev, vs), _mm512_mul_ps(od, vc));
            _mm512_storeu_ps(orow + 2 * j, _mm512_permutex2var_ps(oe, idx_lo, oo));
            _mm512_storeu_ps(orow + 2 * j + 16, _mm512_permutex2var_ps(oe, idx_hi, oo));
        }
        for (; j < hd; ++j) {
            float ev = xr[2 * j], od = xr[2 * j + 1], cv = cr[j], sv = sr[j];
            orow[2 * j] = ev * cv - od * sv;
            orow[2 * j + 1] = ev * sv + od * cv;
        }
    }
}
#endif

static void rt_pr1_rope_worker(void *arg, int tid, int nt) {
    const RtPr1RopeArgs *a = (const RtPr1RopeArgs *)arg;
    int64_t tot = a->outer * a->seq;
    int64_t r0 = (tot * tid) / nt;
    int64_t r1 = (tot * (tid + 1)) / nt;
    int64_t hd = a->half_d, d = 2 * hd;
    if (!a->is_f64) {
#if RT_PR1_CAN_AVX512
        if (rt_pr1_has_avx512() && hd >= 16) {
            rt_pr1_rope_f32_avx512(a, r0, r1);
            return;
        }
#endif
        const float *xp = (const float *)a->x;
        const float *cp = (const float *)a->cs;
        const float *sp = (const float *)a->sn;
        float *op = (float *)a->out;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t o = r / a->seq, s = r - o * a->seq;
            const float *xr = xp + r * d;
            float *orow = op + r * d;
            const float *cr = cp + o * a->cos_outer_stride + s * hd;
            const float *sr = sp + o * a->cos_outer_stride + s * hd;
            for (int64_t j = 0; j < hd; ++j) {
                float ev = xr[2 * j], od = xr[2 * j + 1], cv = cr[j], sv = sr[j];
                orow[2 * j] = ev * cv - od * sv;
                orow[2 * j + 1] = ev * sv + od * cv;
            }
        }
    } else {
        const double *xp = (const double *)a->x;
        const double *cp = (const double *)a->cs;
        const double *sp = (const double *)a->sn;
        double *op = (double *)a->out;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t o = r / a->seq, s = r - o * a->seq;
            const double *xr = xp + r * d;
            double *orow = op + r * d;
            const double *cr = cp + o * a->cos_outer_stride + s * hd;
            const double *sr = sp + o * a->cos_outer_stride + s * hd;
            for (int64_t j = 0; j < hd; ++j) {
                double ev = xr[2 * j], od = xr[2 * j + 1], cv = cr[j], sv = sr[j];
                orow[2 * j] = ev * cv - od * sv;
                orow[2 * j + 1] = ev * sv + od * cv;
            }
        }
    }
}

static bool rt_cfo_rope_interleaved(RtCfoCtx *c) {
    if (c->ntoks != 8)
        return rt_cfo_fail(c, "ERR_PARSE", "CPU_ROPE_INTERLEAVED expects x cos sin outer seq half_d cos_outer_stride");
    RtSlot *x = NULL, *cs = NULL, *sn = NULL;
    if (!rt_cfo_ref(c, 1, &x) || !rt_cfo_ref(c, 2, &cs) || !rt_cfo_ref(c, 3, &sn)) return false;
    int64_t outer = 0, seq = 0, hd = 0, cos_os = 0;
    if (!rt_parse_i64(c->toks[4], &outer) || !rt_parse_i64(c->toks[5], &seq) ||
        !rt_parse_i64(c->toks[6], &hd) || !rt_parse_i64(c->toks[7], &cos_os))
        return rt_cfo_fail(c, "ERR_PARSE", "bad CPU_ROPE_INTERLEAVED args");
    if ((x->dtype != DT_F32 && x->dtype != DT_F64) || cs->dtype != x->dtype || sn->dtype != x->dtype)
        return rt_cfo_fail(c, "ERR_DTYPE", "CPU_ROPE_INTERLEAVED requires matching f32/f64 slots");
    int64_t tot = 0, d2 = 0, x_el = 0, shd = 0, need_cs = 0;
    if (outer < 0 || seq < 0 || hd < 1 || cos_os < 0 ||
        !rt_lv_mul_i64(hd, 2, &d2) ||
        !rt_lv_mul_i64(outer, seq, &tot) || !rt_lv_mul_i64(tot, d2, &x_el) || x_el != x->numel ||
        !rt_lv_mul_i64(seq, hd, &shd) ||
        (cos_os != 0 && cos_os != shd) ||
        (outer > 0 && seq > 0 && (!rt_lv_mul_i64(outer - 1, cos_os, &need_cs) ||
                                  __builtin_add_overflow(need_cs, shd, &need_cs) ||
                                  cs->numel < need_cs || sn->numel < need_cs)))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid CPU_ROPE_INTERLEAVED geometry");
    RtSlot *out = rt_cfo_alloc_out(c, x->dtype, x_el);
    if (!out) return false;
    if (x_el == 0) return true;
    RtPr1RopeArgs a = { x->host_ptr, cs->host_ptr, sn->host_ptr, out->host_ptr,
                        outer, seq, hd, cos_os, x->dtype == DT_F64 };
    rt_pool_init(&c->st->pool);
    int nt = c->st->pool.nthreads;
    if (nt > 1 && tot >= 4 && x_el >= 32768) {
        if (nt > tot) nt = (int)tot;
        rt_pool_run(&c->st->pool, nt, rt_pr1_rope_worker, &a);
    } else {
        rt_pr1_rope_worker(&a, 0, 1);
    }
    return true;
}

/* ---- 4. CPU_SDPA_BIAS_FWD ------------------------------------------------ */
typedef struct {
    const void *Q, *K, *V, *B;
    void *O;
    int64_t BH, Sq, Sk, D;
    int64_t b_bh_st, b_sq_st, b_sk_st;
    bool causal, is_f64;
    double scale;
    void *scratch;
    size_t spt;
} RtPr1SdpaBiasArgs;

static inline double rt_pr1_sdpa_bias_probs_f32(const RtPr1SdpaBiasArgs *a, const float *q, const float *K,
                                                const float *brow, int64_t jn, float *p, bool *all_ninf) {
    int64_t D = a->D, bsk = a->b_sk_st;
    float sc = (float)a->scale;
    *all_ninf = false;
    for (int64_t j = 0; j < jn; ++j)
        p[j] = rt_cfo_fdot_f32(q, K + j * D, D) * sc + brow[j * bsk];
    bool nn = false;
    float m = rt_cfo_rowmax_f32(p, jn, &nn);
    if (nn) return (double)NAN;
    if (m == -INFINITY) { *all_ninf = true; return 0.0; }
    if (isinf(m)) return (double)NAN;
    double inv = 1.0 / rt_cfo_exp_sub_f32(p, p, jn, m);
    rt_cfo_scale_f32(p, (float)inv, jn);
    return inv;
}

static void rt_pr1_sdpa_bias_worker(void *arg, int tid, int nt) {
    const RtPr1SdpaBiasArgs *a = (const RtPr1SdpaBiasArgs *)arg;
    int64_t tot = a->BH * a->Sq;
    int64_t r0 = (tot * tid) / nt;
    int64_t r1 = (tot * (tid + 1)) / nt;
    int64_t Sq = a->Sq, Sk = a->Sk, D = a->D;
    char *tb = (char *)a->scratch + (size_t)tid * a->spt;
    if (!a->is_f64) {
        const float *Qp = (const float *)a->Q, *Kp = (const float *)a->K;
        const float *Vp = (const float *)a->V, *Bp = (const float *)a->B;
        float *Op = (float *)a->O;
#if RT_PR1_CAN_AVX512
        if (rt_pr1_has_avx512() && Sk >= 64 && D <= 128 && Sk <= 4096) {
            int64_t npan = (Sk + 63) >> 6;
            size_t pb_floats = (size_t)(6 * npan * 64);
            float *pb = (float *)(void *)tb;
            float *kp_buf = pb + pb_floats;
            int64_t r = r0;
            while (r < r1) {
                int64_t bh = r / Sq, i0 = r - bh * Sq;
                int64_t i1 = Sq;
                if (bh * Sq + i1 > r1) i1 = r1 - bh * Sq;
                const float *Q = Qp + bh * Sq * D;
                const float *K = Kp + bh * Sk * D;
                const float *V = Vp + bh * Sk * D;
                const float *Bh = Bp + bh * a->b_bh_st;
                float *O = Op + bh * Sq * D;
                int64_t nkeys = Sk;
                if (a->causal) {
                    nkeys = i1 + (Sk - Sq);
                    if (nkeys < 0) nkeys = 0;
                    if (nkeys > Sk) nkeys = Sk;
                }
                if (nkeys == 0) {
                    memset(O + i0 * D, 0, (size_t)((i1 - i0) * D) * sizeof(float));
                } else {
                    rt_cfo_pack_k64_f32(K, nkeys, D, kp_buf);
                    rt_cfo_sdpa_6x64_rows_f32(Q, kp_buf, V, Bh, a->b_sq_st, a->b_sk_st, O, Sq, Sk, D,
                                              a->causal, (float)a->scale, i0, i1, pb);
                }
                r = bh * Sq + i1;
            }
            return;
        }
#endif
        float *p = (float *)tb;
        int64_t off = Sk - Sq;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r - bh * Sq;
            int64_t jn = Sk;
            if (a->causal) {
                jn = i + off + 1;
                if (jn < 0) jn = 0;
                if (jn > Sk) jn = Sk;
            }
            float *o = Op + r * D;
            if (jn == 0) { memset(o, 0, (size_t)D * sizeof(float)); continue; }
            const float *K = Kp + bh * Sk * D, *V = Vp + bh * Sk * D;
            const float *brow = Bp + bh * a->b_bh_st + i * a->b_sq_st;
            bool all_ninf = false;
            double inv = rt_pr1_sdpa_bias_probs_f32(a, Qp + r * D, K, brow, jn, p, &all_ninf);
            if (all_ninf) { memset(o, 0, (size_t)D * sizeof(float)); continue; }
            if (isnan(inv)) { for (int64_t d = 0; d < D; ++d) o[d] = (float)NAN; continue; }
            memset(o, 0, (size_t)D * sizeof(float));
            for (int64_t j = 0; j < jn; ++j) rt_cfo_axpy_f32(o, p[j], V + j * D, D);
            for (int64_t d = 0; d < D; ++d)
                if (!isfinite(o[d])) o[d] = (float)rt_cfo_sdpa_fix_col(V, true, p, jn, D, d, (double)o[d]);
        }
    } else {
        const double *Qp = (const double *)a->Q, *Kp = (const double *)a->K;
        const double *Vp = (const double *)a->V, *Bp = (const double *)a->B;
        double *Op = (double *)a->O;
        double *p = (double *)tb;
        int64_t off = Sk - Sq;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r - bh * Sq;
            int64_t jn = Sk;
            if (a->causal) {
                jn = i + off + 1;
                if (jn < 0) jn = 0;
                if (jn > Sk) jn = Sk;
            }
            if (jn == 0) { memset(Op + r * D, 0, (size_t)D * sizeof(double)); continue; }
            const double *q = Qp + r * D, *K = Kp + bh * Sk * D, *V = Vp + bh * Sk * D;
            const double *brow = Bp + bh * a->b_bh_st + i * a->b_sq_st;
            double m = -INFINITY;
            bool nn = false;
            for (int64_t j = 0; j < jn; ++j) {
                double s = 0.0;
                const double *kr = K + j * D;
                for (int64_t d = 0; d < D; ++d) s += q[d] * kr[d];
                double v = s * a->scale + brow[j * a->b_sk_st];
                p[j] = v;
                if (isnan(v)) nn = true;
                else if (v > m) m = v;
            }
            double *o = Op + r * D;
            if (nn || (isinf(m) && m > 0.0)) { for (int64_t d = 0; d < D; ++d) o[d] = NAN; continue; }
            if (m == -INFINITY) { memset(o, 0, (size_t)D * sizeof(double)); continue; }
            double sum = 0.0;
            for (int64_t j = 0; j < jn; ++j) { p[j] = exp(p[j] - m); sum += p[j]; }
            double inv = 1.0 / sum;
            for (int64_t j = 0; j < jn; ++j) p[j] *= inv;
            memset(o, 0, (size_t)D * sizeof(double));
            for (int64_t j = 0; j < jn; ++j) {
                double pj = p[j];
                const double *vr = V + j * D;
                for (int64_t d = 0; d < D; ++d) o[d] += pj * vr[d];
            }
            for (int64_t d = 0; d < D; ++d)
                if (!isfinite(o[d])) o[d] = rt_cfo_sdpa_fix_col(V, false, p, jn, D, d, o[d]);
        }
    }
}

static bool rt_cfo_sdpa_bias_fwd(RtCfoCtx *c) {
    if (c->ntoks != 14)
        return rt_cfo_fail(c, "ERR_PARSE", "CPU_SDPA_BIAS_FWD expects q k v bias BH Sq Sk D causal scale b_bh_st b_sq_st b_sk_st");
    RtSlot *qs = NULL, *ks = NULL, *vs = NULL, *bs = NULL;
    if (!rt_cfo_ref(c, 1, &qs) || !rt_cfo_ref(c, 2, &ks) || !rt_cfo_ref(c, 3, &vs) || !rt_cfo_ref(c, 4, &bs))
        return false;
    int64_t BH = 0, Sq = 0, Sk = 0, D = 0, causal = 0, b_bh = 0, b_sq = 0, b_sk = 0;
    double sc = 0.0;
    if (!rt_parse_i64(c->toks[5], &BH) || !rt_parse_i64(c->toks[6], &Sq) ||
        !rt_parse_i64(c->toks[7], &Sk) || !rt_parse_i64(c->toks[8], &D) ||
        !rt_parse_i64(c->toks[9], &causal) ||
        !rt_parse_i64(c->toks[11], &b_bh) || !rt_parse_i64(c->toks[12], &b_sq) ||
        !rt_parse_i64(c->toks[13], &b_sk))
        return rt_cfo_fail(c, "ERR_PARSE", "bad CPU_SDPA_BIAS_FWD args");
    if (!rt_cfo_f64(c, 10, &sc)) return false;
    if ((qs->dtype != DT_F32 && qs->dtype != DT_F64) || ks->dtype != qs->dtype ||
        vs->dtype != qs->dtype || bs->dtype != qs->dtype)
        return rt_cfo_fail(c, "ERR_DTYPE", "CPU_SDPA_BIAS_FWD requires matching f32/f64 slots");
    int64_t qel = 0, kel = 0, max_boff = 0, t1 = 0, t2 = 0, t3 = 0;
    if (BH < 1 || Sq < 1 || Sk < 1 || D < 1 || (causal != 0 && causal != 1) ||
        !isfinite(sc) || !(sc > 0.0) ||
        b_bh < 0 || b_sq < 0 || (b_sk != 0 && b_sk != 1) ||
        !rt_lv_mul_i64(BH, Sq, &t1) || !rt_lv_mul_i64(t1, D, &qel) || qel != qs->numel ||
        !rt_lv_mul_i64(BH, Sk, &t2) || !rt_lv_mul_i64(t2, D, &kel) || kel != ks->numel || kel != vs->numel ||
        !rt_lv_mul_i64(BH - 1, b_bh, &t1) || !rt_lv_mul_i64(Sq - 1, b_sq, &t2) ||
        !rt_lv_mul_i64(Sk - 1, b_sk, &t3) ||
        __builtin_add_overflow(t1, t2, &max_boff) || __builtin_add_overflow(max_boff, t3, &max_boff) ||
        max_boff >= bs->numel)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid CPU_SDPA_BIAS_FWD geometry");
    RtSlot *out = rt_cfo_alloc_out(c, qs->dtype, qel);
    if (!out) return false;
    rt_pool_init(&c->st->pool);
    int nt = c->st->pool.nthreads;
    int64_t tot_rows = BH * Sq;
    if (nt > tot_rows) nt = (int)tot_rows;
    if (tot_rows < 4 || (double)tot_rows * (double)Sk * (double)D < 65536.0) nt = 1;
    bool is_f64 = qs->dtype == DT_F64;
    size_t p_stride = (size_t)((Sk + 15) & ~(int64_t)15);
    size_t spt = is_f64 ? p_stride * sizeof(double) : 4u * p_stride * sizeof(float);
#if RT_PR1_CAN_AVX512
    if (rt_pr1_has_avx512() && !is_f64 && Sk >= 64 && D <= 128 && Sk <= 4096) {
        int64_t npan = (Sk + 63) >> 6;
        spt = (size_t)(npan * 64) * (size_t)(D + 6) * sizeof(float);
    }
#endif
    spt = (spt + 63u) & ~(size_t)63u;
    void *scr = rt_qd_scratch(c->st, (size_t)nt * spt);
    if (!scr) return rt_cfo_fail(c, "ERR_OOM", "CPU_SDPA_BIAS_FWD scratch OOM");
    RtPr1SdpaBiasArgs a = { qs->host_ptr, ks->host_ptr, vs->host_ptr, bs->host_ptr, out->host_ptr,
                            BH, Sq, Sk, D, b_bh, b_sq, b_sk, causal != 0, is_f64, sc, scr, spt };
    if (nt > 1) rt_pool_run(&c->st->pool, nt, rt_pr1_sdpa_bias_worker, &a);
    else rt_pr1_sdpa_bias_worker(&a, 0, 1);
    rt_qd_scratch_trim(c->st);
    return true;
}

/* ---- 5. CPU_CONV1D_FWD (Depthwise AVX-512 + Dense Tiled im2col+SGEMM) ---- */
typedef struct {
    int64_t lo, hi;
} RtPr1Nf1d;

typedef struct {
    int64_t kh_lo, kh_hi, kw_lo, kw_hi;
} RtPr1Nf2d;

/* Fast IEEE-754 exponent check for non-finite f32 values (Inf/NaN), trap-free on sNaN. */
#if RT_PR1_CAN_AVX512
static RT_PR1_AVX512_FN bool rt_pr1_has_any_nf_f32_avx512(const float *w, int64_t n) {
    const __m512i vexp = _mm512_set1_epi32(0x7f800000);
    int64_t i = 0;
    for (; i + 64 <= n; i += 64) {
        __m512i v0 = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i)), vexp);
        __m512i v1 = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i + 16)), vexp);
        __m512i v2 = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i + 32)), vexp);
        __m512i v3 = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i + 48)), vexp);
        __mmask16 m = (__mmask16)(_mm512_cmpeq_epi32_mask(v0, vexp) |
                                  _mm512_cmpeq_epi32_mask(v1, vexp) |
                                  _mm512_cmpeq_epi32_mask(v2, vexp) |
                                  _mm512_cmpeq_epi32_mask(v3, vexp));
        if (__builtin_expect(m != 0, 0)) return true;
    }
    for (; i + 16 <= n; i += 16) {
        __m512i v = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i)), vexp);
        if (__builtin_expect(_mm512_cmpeq_epi32_mask(v, vexp) != 0, 0)) return true;
    }
    for (; i < n; ++i) {
        uint32_t u = 0u;
        memcpy(&u, &w[i], sizeof(u));
        if (__builtin_expect((u & 0x7f800000u) == 0x7f800000u, 0)) return true;
    }
    return false;
}
#endif

static bool rt_pr1_has_any_nf_f32(const float *w, int64_t n) {
#if RT_PR1_CAN_AVX512
    if (rt_pr1_has_avx512() && n >= 16) return rt_pr1_has_any_nf_f32_avx512(w, n);
#endif
    for (int64_t i = 0; i < n; ++i) {
        uint32_t u = 0u;
        memcpy(&u, &w[i], sizeof(u));
        if (__builtin_expect((u & 0x7f800000u) == 0x7f800000u, 0)) return true;
    }
    return false;
}

/* Computes per-output-channel [lo, hi] non-finite weight bounds ONCE per call (O(|W|), independent of batch B).
 * Sets *out_bounds = NULL with zero allocation when all weights are finite; returns false only on OOM. */
static bool rt_pr1_scan_nf_1d(const float *w, int64_t Cout, int64_t inner_cin, int64_t K,
                              RtPr1Nf1d **out_bounds) {
    *out_bounds = NULL;
    int64_t stride_co = inner_cin * K;
    int64_t total = Cout * stride_co;
    if (__builtin_expect(!rt_pr1_has_any_nf_f32(w, total), 1)) return true;
    if ((size_t)Cout > SIZE_MAX / sizeof(RtPr1Nf1d)) return false;
    RtPr1Nf1d *b = (RtPr1Nf1d *)malloc((size_t)Cout * sizeof(RtPr1Nf1d));
    if (!b) return false;
    for (int64_t co = 0; co < Cout; ++co) {
        int64_t nf_lo = K, nf_hi = -1;
        const float *wco = w + co * stride_co;
        for (int64_t ci = 0; ci < inner_cin; ++ci) {
            const float *wr = wco + ci * K;
            for (int64_t k = 0; k < K; ++k) {
                if (__builtin_expect(!isfinite(wr[k]), 0)) {
                    if (k < nf_lo) nf_lo = k;
                    if (k > nf_hi) nf_hi = k;
                }
            }
        }
        b[co].lo = nf_lo;
        b[co].hi = nf_hi;
    }
    *out_bounds = b;
    return true;
}

/* Computes per-output-channel 2D non-finite weight bounding box ONCE per call (O(|W|), independent of batch B).
 * Sets *out_bounds = NULL with zero allocation when all weights are finite; returns false only on OOM. */
static bool rt_pr1_scan_nf_2d(const float *w, int64_t Cout, int64_t Cin, int64_t Kh, int64_t Kw,
                              RtPr1Nf2d **out_bounds) {
    *out_bounds = NULL;
    int64_t k2 = Kh * Kw;
    int64_t stride_co = Cin * k2;
    int64_t total = Cout * stride_co;
    if (__builtin_expect(!rt_pr1_has_any_nf_f32(w, total), 1)) return true;
    if ((size_t)Cout > SIZE_MAX / sizeof(RtPr1Nf2d)) return false;
    RtPr1Nf2d *b = (RtPr1Nf2d *)malloc((size_t)Cout * sizeof(RtPr1Nf2d));
    if (!b) return false;
    for (int64_t co = 0; co < Cout; ++co) {
        int64_t kh_lo = Kh, kh_hi = -1, kw_lo = Kw, kw_hi = -1;
        const float *wco = w + co * stride_co;
        for (int64_t ci = 0; ci < Cin; ++ci) {
            const float *wc = wco + ci * k2;
            for (int64_t kh = 0; kh < Kh; ++kh) {
                const float *wr = wc + kh * Kw;
                for (int64_t kw = 0; kw < Kw; ++kw) {
                    if (__builtin_expect(!isfinite(wr[kw]), 0)) {
                        if (kh < kh_lo) kh_lo = kh;
                        if (kh > kh_hi) kh_hi = kh;
                        if (kw < kw_lo) kw_lo = kw;
                        if (kw > kw_hi) kw_hi = kw;
                    }
                }
            }
        }
        b[co].kh_lo = kh_lo;
        b[co].kh_hi = kh_hi;
        b[co].kw_lo = kw_lo;
        b[co].kw_hi = kw_hi;
    }
    *out_bounds = b;
    return true;
}

typedef struct {
    const float *x, *w, *bias;
    float *y;
    int64_t B, Cin, Lin, Cout, K, Lout, stride, pad, groups;
    float *col_buf;
    size_t col_stride;
    const RtPr1Nf1d *nf_bounds;
} RtPr1Conv1dArgs;

#if RT_PR1_CAN_AVX512
static RT_PR1_AVX512_FN int64_t rt_pr1_conv1d_dw_interior_avx512(
                                    const float *xr, const float *wr, float *yr,
                                    int64_t K, int64_t pad, float bv, int64_t o_lo, int64_t o_hi) {
    __m512 vb = _mm512_set1_ps(bv);
    int64_t o = o_lo;
    for (; o + 16 <= o_hi; o += 16) {
        const float *xb = xr + (o - pad);
        __m512 acc = _mm512_mul_ps(_mm512_loadu_ps(xb), _mm512_set1_ps(wr[0]));
        for (int64_t k = 1; k < K; ++k)
            acc = _mm512_fmadd_ps(_mm512_loadu_ps(xb + k), _mm512_set1_ps(wr[k]), acc);
        _mm512_storeu_ps(yr + o, _mm512_add_ps(acc, vb));
    }
    return o;
}

static RT_PR1_AVX512_FN void rt_pr1_im2col_1d_s2_avx512(const float *p, float *dst,
                                                        int64_t nc, int64_t avail_src) {
    const __m512i even_idx = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30);
    int64_t j = 0;
    /* Each iteration reads p[2*j .. 2*j + 31], so require 2*(j + 16) <= avail_src to avoid any over-read! */
    for (; j + 16 <= nc && 2 * (j + 16) <= avail_src; j += 16) {
        __m512 v0 = _mm512_loadu_ps(p + 2 * j);
        __m512 v1 = _mm512_loadu_ps(p + 2 * j + 16);
        _mm512_storeu_ps(dst + j, _mm512_permutex2var_ps(v0, even_idx, v1));
    }
    for (; j < nc; ++j) dst[j] = p[2 * j];
}
#endif

static void rt_pr1_conv1d_dw_worker(void *arg, int tid, int nt) {
    const RtPr1Conv1dArgs *a = (const RtPr1Conv1dArgs *)arg;
    int64_t BC = a->B * a->Cin;
    int64_t c0 = (BC * tid) / nt;
    int64_t c1 = (BC * (tid + 1)) / nt;
    int64_t Lin = a->Lin, Lout = a->Lout, K = a->K, st = a->stride, pad = a->pad;
    /* Overflow-safe interior bounds [o_lo, o_hi) where [o*st - pad, o*st - pad + K) lies strictly inside [0, Lin). */
    int64_t o_lo = (pad == 0) ? 0 : (1 + (pad - 1) / st);
    int64_t o_hi = (Lin + pad < K) ? 0 : (1 + (Lin + pad - K) / st);
    if (o_lo < 0) o_lo = 0;
    if (o_lo > Lout) o_lo = Lout;
    if (o_hi < o_lo) o_hi = o_lo;
    if (o_hi > Lout) o_hi = Lout;
    bool use_avx512 = rt_pr1_has_avx512();
    for (int64_t bc = c0; bc < c1; ++bc) {
        int64_t ch = bc % a->Cin;
        const float *xr = a->x + bc * Lin;
        const float *wr = a->w + ch * K;
        float *yr = a->y + bc * Lout;
        float bv = a->bias ? a->bias[ch] : 0.0f;
        /* Per-channel non-finite weight bounds [nf_lo, nf_hi] computed once per call before worker dispatch. */
        int64_t nf_lo = K, nf_hi = -1;
        if (a->nf_bounds) {
            nf_lo = a->nf_bounds[ch].lo;
            nf_hi = a->nf_bounds[ch].hi;
        }
        bool has_nf = nf_hi >= 0;
        /* Left boundary (clipped tap interval [k0, k1) -> O(output * overlap) even for L=1, pad=K-1!) */
        for (int64_t o = 0; o < o_lo; ++o) {
            int64_t base = o * st - pad;
            int64_t k0 = base < 0 ? -base : 0;
            int64_t k1 = Lin - base < K ? Lin - base : K;
            if (__builtin_expect(has_nf && (k0 >= k1 || nf_lo < k0 || nf_hi >= k1), 0)) {
                yr[o] = (float)NAN;
                continue;
            }
            float acc = 0.0f;
            for (int64_t k = k0; k < k1; ++k) acc += xr[base + k] * wr[k];
            yr[o] = acc + bv;
        }
        /* Interior (zero bounds checks, runtime-dispatched AVX-512 16-wide for stride == 1!) */
        int64_t o = o_lo;
#if RT_PR1_CAN_AVX512
        if (st == 1 && use_avx512 && o_hi - o_lo >= 16)
            o = rt_pr1_conv1d_dw_interior_avx512(xr, wr, yr, K, pad, bv, o_lo, o_hi);
#else
        (void)use_avx512;
#endif
        for (; o < o_hi; ++o) {
            const float *xb = xr + (o * st - pad);
            float acc = xb[0] * wr[0];
            for (int64_t k = 1; k < K; ++k) acc += xb[k] * wr[k];
            yr[o] = acc + bv;
        }
        /* Right boundary (clipped tap interval [k0, k1) -> O(output * overlap)!) */
        for (int64_t o2 = o_hi; o2 < Lout; ++o2) {
            int64_t base = o2 * st - pad;
            int64_t k0 = base < 0 ? -base : 0;
            int64_t k1 = Lin - base < K ? Lin - base : K;
            if (__builtin_expect(has_nf && (k0 >= k1 || nf_lo < k0 || nf_hi >= k1), 0)) {
                yr[o2] = (float)NAN;
                continue;
            }
            float acc = 0.0f;
            for (int64_t k = k0; k < k1; ++k) acc += xr[base + k] * wr[k];
            yr[o2] = acc + bv;
        }
    }
}

/* Packs 1D im2col strip Col[kc, nc] for flat kernel rows [k0, k0 + kc) and output positions [o0, o0 + nc).
 * Uses contiguous memcpy for stride==1 and runtime-dispatched AVX-512 deinterleave for stride==2! */
static inline void rt_pr1_im2col_1d_strip(const float *xb, int64_t Lin,
                                          int64_t K, int64_t stride, int64_t pad,
                                          int64_t o0, int64_t nc, int64_t k0, int64_t kc,
                                          float *col) {
    bool use_avx512 = rt_pr1_has_avx512();
    int64_t ci = k0 / K, k = k0 - ci * K;
    for (int64_t r = 0; r < kc; ++r) {
        const float *xr = xb + ci * Lin;
        float *dst = col + r * nc;
        int64_t base0 = o0 * stride - pad + k;
        if (stride == 1) {
            if (base0 >= 0 && base0 + nc <= Lin) {
                memcpy(dst, xr + base0, (size_t)nc * sizeof(float));
            } else {
                for (int64_t j = 0; j < nc; ++j) {
                    int64_t ix = base0 + j;
                    dst[j] = (uint64_t)ix < (uint64_t)Lin ? xr[ix] : 0.0f;
                }
            }
        } else {
            if (base0 >= 0 && base0 + (nc - 1) * stride < Lin) {
                if (stride == 2) {
                    const float *p = xr + base0;
                    int64_t avail_src = Lin - base0;
#if RT_PR1_CAN_AVX512
                    if (use_avx512 && nc >= 16 && avail_src >= 32)
                        rt_pr1_im2col_1d_s2_avx512(p, dst, nc, avail_src);
                    else
#else
                    (void)use_avx512; (void)avail_src;
#endif
                    for (int64_t j = 0; j < nc; ++j) dst[j] = p[2 * j];
                } else {
                    for (int64_t j = 0; j < nc; ++j) dst[j] = xr[base0 + j * stride];
                }
            } else {
                for (int64_t j = 0; j < nc; ++j) {
                    int64_t ix = base0 + j * stride;
                    dst[j] = (uint64_t)ix < (uint64_t)Lin ? xr[ix] : 0.0f;
                }
            }
        }
        if (++k == K) { k = 0; ++ci; }
    }
}

static void rt_pr1_conv1d_dense_worker(void *arg, int tid, int nt) {
    const RtPr1Conv1dArgs *a = (const RtPr1Conv1dArgs *)arg;
    const int64_t NTILE = 64, KC = 2048;
    int64_t ntiles = (a->Lout + NTILE - 1) / NTILE;
    int64_t tot_jobs = a->B * ntiles;
    int64_t j0 = (tot_jobs * tid) / nt;
    int64_t j1 = (tot_jobs * (tid + 1)) / nt;
    int64_t KK = a->Cin * a->K;
    float *col = a->col_buf + (size_t)tid * a->col_stride;
    for (int64_t job = j0; job < j1; ++job) {
        int64_t b = job / ntiles;
        int64_t ti = job - b * ntiles;
        int64_t o0 = ti * NTILE;
        int64_t nc = a->Lout - o0 < NTILE ? a->Lout - o0 : NTILE;
        const float *xb = a->x + b * a->Cin * a->Lin;
        float *yb = a->y + b * a->Cout * a->Lout + o0;
        if (a->K == 1 && a->stride == 1 && a->pad == 0) {
            rt_pr1_gemm_blocked_f32(a->w, KK, xb + o0, a->Lin, yb, a->Lout, a->bias, 0, a->Cout, nc, KK);
        } else if (KK <= KC) {
            /* Single-pass L2-resident packed col[KK, nc] + zero-C-reload 6x64 AVX-512 GEMM! */
            rt_pr1_im2col_1d_strip(xb, a->Lin, a->K, a->stride, a->pad, o0, nc, 0, KK, col);
            rt_pr1_gemm_blocked_f32(a->w, KK, col, nc, yb, a->Lout, a->bias, 0, a->Cout, nc, KK);
        } else {
            for (int64_t k0 = 0; k0 < KK; k0 += KC) {
                int64_t kc = KK - k0 < KC ? KK - k0 : KC;
                rt_pr1_im2col_1d_strip(xb, a->Lin, a->K, a->stride, a->pad, o0, nc, k0, kc, col);
#if RT_PR1_CAN_AVX512
                if (rt_pr1_has_avx512()) {
                    rt_pr1_gemm64_kc_avx512(a->w + k0, KK, col, nc, yb, a->Lout, a->bias, 0,
                                            a->Cout, nc, kc, k0 == 0, k0 + kc >= KK);
                } else
#endif
                {
                    if (k0 == 0) rt_pr1_zero_tile_f32(yb, a->Lout, a->Cout, nc);
                    rt_pr1_gemm_acc_scalar_f32(a->w + k0, KK, col, nc, yb, a->Lout, a->Cout, nc, kc);
                    if (k0 + kc >= KK) rt_pr1_add_bias_tile_f32(yb, a->Lout, a->bias, 0, a->Cout, nc);
                }
            }
        }
    }
}

/* Exact O(1), overflow-free sum of active overlap taps along one 1D axis:
 * sum_{o=0}^{Lout-1} max(0, min(Lin, o*st - pad + K) - max(0, o*st - pad)), evaluated in exact 128-bit integer
 * arithmetic so extreme padding/stride geometries (e.g. pad=4e18) never suffer int64 overflow or float cancellation. */
static inline double rt_pr1_exact_act_taps_1d(int64_t Lin, int64_t K, int64_t st, int64_t pad, int64_t Lout) {
    __extension__ typedef __int128 rt_i128;
    __extension__ typedef unsigned __int128 rt_u128;
    if (Lin <= 0 || Lout <= 0 || K <= 0 || st <= 0) return 0.0;
    rt_i128 L128 = (rt_i128)Lin, Lo128 = (rt_i128)Lout, K128 = (rt_i128)K, st128 = (rt_i128)st, p128 = (rt_i128)pad;
    rt_i128 l = (p128 >= K128) ? ((rt_i128)1 + (p128 - K128) / st128) : (rt_i128)0;
    rt_i128 r = (rt_i128)1 + (L128 + p128 - (rt_i128)1) / st128;
    if (l < 0) l = 0;
    if (r > Lo128) r = Lo128;
    if (l >= r) return 0.0;
    /* sum_a = sum_{o in [l, r)} max(0, o*st - pad): positive iff o >= 1 + pad / st. */
    rt_i128 oa = (rt_i128)1 + p128 / st128;
    rt_i128 la = l > oa ? l : oa;
    rt_u128 sum_a = 0;
    if (la < r) {
        rt_u128 na = (rt_u128)(r - la);
        rt_u128 fa = (rt_u128)(la * st128 - p128);
        rt_u128 ea = (rt_u128)((r - (rt_i128)1) * st128 - p128);
        rt_u128 s2 = fa + ea;
        sum_a = (na & (rt_u128)1) ? ((s2 >> 1) * na) : (s2 * (na >> 1));
    }
    /* sum_b = sum_{o in [l, r)} min(Lin, o*st - pad + K): ramp for o < ob, capped at Lin for o >= ob. */
    rt_i128 ob = (L128 + p128 > K128) ? ((rt_i128)1 + (L128 + p128 - K128 - (rt_i128)1) / st128) : (rt_i128)0;
    rt_i128 rb = r < ob ? r : ob;
    rt_u128 sum_b = 0;
    if (l < rb) {
        rt_u128 nb = (rt_u128)(rb - l);
        rt_u128 fb = (rt_u128)(l * st128 - p128 + K128);
        rt_u128 eb = (rt_u128)((rb - (rt_i128)1) * st128 - p128 + K128);
        rt_u128 s2 = fb + eb;
        sum_b += (nb & (rt_u128)1) ? ((s2 >> 1) * nb) : (s2 * (nb >> 1));
    }
    rt_i128 lc = l > ob ? l : ob;
    if (lc < r) sum_b += (rt_u128)(r - lc) * (rt_u128)L128;
    return (sum_b > sum_a) ? (double)(sum_b - sum_a) : 0.0;
}

/* Direct clipped-overlap dense Conv1d worker for sparse-padding / zero-overlap shapes:
 * iterates strictly over active [k0, k1) taps with strictly in-bounds pointers and skips Cin when k0 >= k1! */
static void rt_pr1_conv1d_sparse_worker(void *arg, int tid, int nt) {
    const RtPr1Conv1dArgs *a = (const RtPr1Conv1dArgs *)arg;
    int64_t tot = a->B * a->Cout;
    int64_t j0 = (tot * tid) / nt;
    int64_t j1 = (tot * (tid + 1)) / nt;
    int64_t Lin = a->Lin, Lout = a->Lout, K = a->K, st = a->stride, pad = a->pad, Cin = a->Cin;
    for (int64_t job = j0; job < j1; ++job) {
        int64_t b = job / a->Cout;
        int64_t co = job - b * a->Cout;
        const float *xb = a->x + b * Cin * Lin;
        const float *wco = a->w + co * Cin * K;
        float *yb = a->y + (b * a->Cout + co) * Lout;
        float bv = a->bias ? a->bias[co] : 0.0f;
        /* Per-channel non-finite weight bounds [nf_lo, nf_hi] computed once per call before worker dispatch. */
        int64_t nf_lo = K, nf_hi = -1;
        if (a->nf_bounds) {
            nf_lo = a->nf_bounds[co].lo;
            nf_hi = a->nf_bounds[co].hi;
        }
        bool has_nf = nf_hi >= 0;
        for (int64_t o = 0; o < Lout; ++o) {
            int64_t base = o * st - pad;
            int64_t k0 = base < 0 ? -base : 0;
            int64_t k1 = Lin - base < K ? Lin - base : K;
            if (__builtin_expect(has_nf && (k0 >= k1 || nf_lo < k0 || nf_hi >= k1), 0)) {
                yb[o] = (float)NAN;
                continue;
            }
            float acc = 0.0f;
            if (k0 < k1) {
                int64_t len = k1 - k0;
                int64_t xoff = base + k0;
                for (int64_t ci = 0; ci < Cin; ++ci) {
                    const float *xr = xb + ci * Lin + xoff;
                    const float *wr = wco + ci * K + k0;
                    for (int64_t j = 0; j < len; ++j) acc += xr[j] * wr[j];
                }
            }
            yb[o] = acc + bv;
        }
    }
}

static bool rt_cfo_conv1d_fwd(RtCfoCtx *c) {
    if (c->ntoks != 12)
        return rt_cfo_fail(c, "ERR_PARSE", "CPU_CONV1D_FWD expects x w bias_opt B Cin Lin Cout K stride pad groups");
    RtSlot *xs = NULL, *ws = NULL, *bs = NULL;
    if (!rt_cfo_ref(c, 1, &xs) || !rt_cfo_ref(c, 2, &ws) || !rt_cfo_opt_ref(c, 3, &bs)) return false;
    int64_t B = 0, Cin = 0, Lin = 0, Cout = 0, K = 0, st = 0, pad = 0, grp = 0;
    if (!rt_parse_i64(c->toks[4], &B) || !rt_parse_i64(c->toks[5], &Cin) ||
        !rt_parse_i64(c->toks[6], &Lin) || !rt_parse_i64(c->toks[7], &Cout) ||
        !rt_parse_i64(c->toks[8], &K) || !rt_parse_i64(c->toks[9], &st) ||
        !rt_parse_i64(c->toks[10], &pad) || !rt_parse_i64(c->toks[11], &grp))
        return rt_cfo_fail(c, "ERR_PARSE", "bad CPU_CONV1D_FWD args");
    if (xs->dtype != DT_F32 || ws->dtype != DT_F32 || (bs && bs->dtype != DT_F32))
        return rt_cfo_fail(c, "ERR_DTYPE", "CPU_CONV1D_FWD requires f32 slots");
    bool is_dw = (grp == Cin && Cout == Cin);
    int64_t lp = 0, lout = 0, xel = 0, wel = 0, yel = 0, t1 = 0;
    if (B < 1 || Cin < 1 || Lin < 1 || Cout < 1 || K < 1 || st < 1 || pad < 0 ||
        (grp != 1 && !is_dw) ||
        __builtin_add_overflow(Lin, pad, &lp) || __builtin_add_overflow(lp, pad, &lp) || lp < K ||
        !rt_lv_mul_i64(B, Cin, &t1) || !rt_lv_mul_i64(t1, Lin, &xel) || xel != xs->numel ||
        !rt_lv_mul_i64(Cout, (Cin / grp), &t1) || !rt_lv_mul_i64(t1, K, &wel) || wel != ws->numel ||
        (bs && bs->numel != Cout))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid CPU_CONV1D_FWD geometry");
    lout = 1 + (lp - K) / st;
    if (!rt_lv_mul_i64(B, Cout, &t1) || !rt_lv_mul_i64(t1, lout, &yel))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_CONV1D_FWD output overflow");
    RtSlot *out = rt_cfo_alloc_out(c, DT_F32, yel);
    if (!out) return false;
    rt_pool_init(&c->st->pool);
    int nt = c->st->pool.nthreads;
    if (is_dw) {
        int64_t BC = B * Cin;
        if (nt > BC) nt = (int)BC;
        if (BC < 2 || (double)yel * (double)K < 32768.0) nt = 1;
        RtPr1Nf1d *nf_bounds = NULL;
        if (pad > 0 && !rt_pr1_scan_nf_1d((const float *)ws->host_ptr, Cout, 1, K, &nf_bounds))
            return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV1D_FWD nf_bounds OOM");
        RtPr1Conv1dArgs a = { (const float *)xs->host_ptr, (const float *)ws->host_ptr,
                              bs ? (const float *)bs->host_ptr : NULL, (float *)out->host_ptr,
                              B, Cin, Lin, Cout, K, lout, st, pad, grp, NULL, 0, nf_bounds };
        if (nt > 1) rt_pool_run(&c->st->pool, nt, rt_pr1_conv1d_dw_worker, &a);
        else rt_pr1_conv1d_dw_worker(&a, 0, 1);
        free(nf_bounds);
        return true;
    }
    /* Sparse-overlap direct clipped path: route pure-padding shapes (act_taps == 0) and truly sparse shapes
     * via a flat 16x GEMM-vs-scalar threshold so small-channel full-padding filter banks stay on AVX-512 GEMM! */
    double act_taps_1d = rt_pr1_exact_act_taps_1d(Lin, K, st, pad, lout);
    if (act_taps_1d == 0.0 || 16.0 * act_taps_1d < (double)lout * (double)K) {
        int64_t tot_jobs = B * Cout;
        if (nt > tot_jobs) nt = (int)tot_jobs;
        if (tot_jobs < 2 || (double)tot_jobs * (double)Cin * act_taps_1d < 65536.0) nt = 1;
        RtPr1Nf1d *nf_bounds = NULL;
        if (pad > 0 && !rt_pr1_scan_nf_1d((const float *)ws->host_ptr, Cout, Cin, K, &nf_bounds))
            return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV1D_FWD nf_bounds OOM");
        RtPr1Conv1dArgs a = { (const float *)xs->host_ptr, (const float *)ws->host_ptr,
                              bs ? (const float *)bs->host_ptr : NULL, (float *)out->host_ptr,
                              B, Cin, Lin, Cout, K, lout, st, pad, grp, NULL, 0, nf_bounds };
        if (nt > 1) rt_pool_run(&c->st->pool, nt, rt_pr1_conv1d_sparse_worker, &a);
        else rt_pr1_conv1d_sparse_worker(&a, 0, 1);
        free(nf_bounds);
        return true;
    }
    const int64_t NTILE = 64;
    int64_t ntiles = (lout + NTILE - 1) / NTILE;
    int64_t tot_jobs = B * ntiles;
    if (nt > tot_jobs) nt = (int)tot_jobs;
    if (tot_jobs < 2 || (double)yel * (double)(Cin * K) < 65536.0) nt = 1;
    bool need_col = !(K == 1 && st == 1 && pad == 0);
    int64_t kc_max = (Cin * K) < 2048 ? (Cin * K) : 2048;
    size_t col_stride = need_col ? (((size_t)kc_max * (size_t)NTILE + 15u) & ~(size_t)15u) : 0u;
    void *raw_col = need_col ? rt_qd_scratch(c->st, (size_t)nt * col_stride * sizeof(float) + 64u) : NULL;
    if (need_col && !raw_col) return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV1D_FWD scratch OOM");
    float *col_buf = raw_col ? (float *)(void *)(((uintptr_t)raw_col + 63u) & ~(uintptr_t)63u) : NULL;
    RtPr1Conv1dArgs a = { (const float *)xs->host_ptr, (const float *)ws->host_ptr,
                          bs ? (const float *)bs->host_ptr : NULL, (float *)out->host_ptr,
                          B, Cin, Lin, Cout, K, lout, st, pad, grp, col_buf, col_stride, NULL };
    if (nt > 1) rt_pool_run(&c->st->pool, nt, rt_pr1_conv1d_dense_worker, &a);
    else rt_pr1_conv1d_dense_worker(&a, 0, 1);
    return true;
}

/* ---- 6 & 7. CPU_CONV2D_FWD + CPU_CONV_TRANSPOSE2D_FWD -------------------- */
typedef struct {
    const float *x, *w, *bias;
    float *y;
    int64_t B, Cin, Hin, Win, Cout, Kh, Kw, sh, sw, ph, pw, Hout, Wout;
    float *col_buf;
    size_t col_stride;
    int64_t ntile_s, co_tile;
    const RtPr1Nf2d *nf_bounds;
} RtPr1Conv2dArgs;

static inline void rt_pr1_im2col_2d_strip(const float *xb, int64_t Hin, int64_t Win,
                                          int64_t Kh, int64_t Kw, int64_t sh, int64_t sw,
                                          int64_t ph, int64_t pw, int64_t Wout,
                                          int64_t s0, int64_t nc, int64_t k0, int64_t kc,
                                          float *col);

static void rt_pr1_conv2d_gemm_co_worker(void *arg, int tid, int nt) {
    const RtPr1Conv2dArgs *a = (const RtPr1Conv2dArgs *)arg;
    int64_t Sout = a->Hout * a->Wout, NTILE = a->ntile_s;
    int64_t ns = (Sout + NTILE - 1) / NTILE;
    int64_t KK = a->Cin * a->Kh * a->Kw;
    /* Split Cout evenly across all nt threads in multiples of 6 (matching 6x64 microkernel).
     * Each thread packs into its own private L2-resident col strip (zero cross-core L2 snoops,
     * single thread-pool barrier, 100% balanced across all nt cores!). */
    int64_t n6 = (a->Cout + 5) / 6;
    int64_t g0 = (n6 * tid) / nt, g1 = (n6 * (tid + 1)) / nt;
    int64_t co0 = g0 * 6, co1 = g1 * 6;
    if (co1 > a->Cout) co1 = a->Cout;
    if (co0 >= co1) return;
    int64_t mc = co1 - co0;
    float *col = a->col_buf + (size_t)tid * a->col_stride;
    for (int64_t b = 0; b < a->B; ++b) {
        const float *xb = a->x + b * a->Cin * a->Hin * a->Win;
        for (int64_t si = 0; si < ns; ++si) {
            int64_t s0 = si * NTILE;
            int64_t nc = Sout - s0 < NTILE ? Sout - s0 : NTILE;
            rt_pr1_im2col_2d_strip(xb, a->Hin, a->Win, a->Kh, a->Kw, a->sh, a->sw,
                                   a->ph, a->pw, a->Wout, s0, nc, 0, KK, col);
            float *yb = a->y + (b * a->Cout + co0) * Sout + s0;
            rt_pr1_gemm_blocked_f32(a->w + co0 * KK, KK, col, nc, yb, Sout, a->bias, co0, mc, nc, KK);
        }
    }
}

/* Packs 2D im2col strip Col[kc, nc] for flat kernel rows [k0, k0 + kc) and output pixels [s0, s0 + nc).
 * Uses AVX-512 16x16 in-register transpose for Kw==16 non-overlapping patchify convolutions,
 * and contiguous row memcpy for stride-1 convolutions. */
#if RT_PR1_CAN_AVX512
static __attribute__((noinline)) RT_PR1_AVX512_FN void rt_pr1_im2col_patch16_avx512(
                                              const float *xb, int64_t Hin, int64_t Win,
                                              int64_t Cin, int64_t Kh, int64_t sh,
                                              int64_t Wout, int64_t s0, int64_t nc,
                                              float *col) {
    int64_t hw = Hin * Win, k2 = Kh * 16;
    int64_t oh_a[64], iw_a[64];
    for (int64_t j = 0; j < nc; ++j) {
        int64_t s = s0 + j;
        int64_t oh = s / Wout, ow = s - oh * Wout;
        oh_a[j] = oh * sh;
        iw_a[j] = ow * 16;
    }
    for (int64_t ci = 0; ci < Cin; ++ci) {
        const float *xp = xb + ci * hw;
        for (int64_t kh = 0; kh < Kh; ++kh) {
            float *cbase = col + (ci * k2 + kh * 16) * nc;
            int64_t j = 0;
            for (; j + 16 <= nc; j += 16) {
                __m512 r[16], t[16], u[16], v[16];
                for (int q = 0; q < 16; ++q)
                    r[q] = _mm512_loadu_ps(xp + (oh_a[j + q] + kh) * Win + iw_a[j + q]);
                for (int q = 0; q < 8; ++q) {
                    t[2 * q]     = _mm512_unpacklo_ps(r[2 * q], r[2 * q + 1]);
                    t[2 * q + 1] = _mm512_unpackhi_ps(r[2 * q], r[2 * q + 1]);
                }
                for (int q = 0; q < 4; ++q) {
                    u[4 * q + 0] = _mm512_shuffle_ps(t[4 * q + 0], t[4 * q + 2], 0x44);
                    u[4 * q + 1] = _mm512_shuffle_ps(t[4 * q + 0], t[4 * q + 2], 0xEE);
                    u[4 * q + 2] = _mm512_shuffle_ps(t[4 * q + 1], t[4 * q + 3], 0x44);
                    u[4 * q + 3] = _mm512_shuffle_ps(t[4 * q + 1], t[4 * q + 3], 0xEE);
                }
                for (int q = 0; q < 4; ++q) {
                    v[q + 0]  = _mm512_shuffle_f32x4(u[q],     u[q + 4],  0x88);
                    v[q + 4]  = _mm512_shuffle_f32x4(u[q],     u[q + 4],  0xDD);
                    v[q + 8]  = _mm512_shuffle_f32x4(u[q + 8], u[q + 12], 0x88);
                    v[q + 12] = _mm512_shuffle_f32x4(u[q + 8], u[q + 12], 0xDD);
                }
                for (int q = 0; q < 4; ++q) {
                    _mm512_storeu_ps(cbase + (0 * 4 + q) * nc + j, _mm512_shuffle_f32x4(v[q],     v[q + 8],  0x88));
                    _mm512_storeu_ps(cbase + (1 * 4 + q) * nc + j, _mm512_shuffle_f32x4(v[q + 4], v[q + 12], 0x88));
                    _mm512_storeu_ps(cbase + (2 * 4 + q) * nc + j, _mm512_shuffle_f32x4(v[q],     v[q + 8],  0xDD));
                    _mm512_storeu_ps(cbase + (3 * 4 + q) * nc + j, _mm512_shuffle_f32x4(v[q + 4], v[q + 12], 0xDD));
                }
            }
            for (; j < nc; ++j) {
                const float *xs = xp + (oh_a[j] + kh) * Win + iw_a[j];
                for (int kw = 0; kw < 16; ++kw) cbase[kw * nc + j] = xs[kw];
            }
        }
    }
}
#endif

static inline void rt_pr1_im2col_2d_strip(const float *xb, int64_t Hin, int64_t Win,
                                          int64_t Kh, int64_t Kw, int64_t sh, int64_t sw,
                                          int64_t ph, int64_t pw, int64_t Wout,
                                          int64_t s0, int64_t nc, int64_t k0, int64_t kc,
                                          float *col) {
    int64_t hw = Hin * Win, k2 = Kh * Kw;
    int64_t oh0 = s0 / Wout, ow0 = s0 - oh0 * Wout;
#if RT_PR1_CAN_AVX512
    if (ph == 0 && pw == 0 && Kw == 16 && sw == 16 && sh == Kh && k0 == 0 && (kc % k2) == 0 && nc <= 64 && rt_pr1_has_avx512()) {
        rt_pr1_im2col_patch16_avx512(xb, Hin, Win, kc / k2, Kh, sh, Wout, s0, nc, col);
        return;
    }
#endif
    /* Fast path for non-overlapping patchify convolutions (e.g. ViT 16x16 stride 16):
     * gathers each (ci, kh) row into a tiny L1-resident tmp[nc, Kw] buffer via inline copy
     * (zero libc memcpy call overhead!) then writes col[r, 0..nc) sequentially. */
    if (ph == 0 && pw == 0 && sh == Kh && sw == Kw && k0 == 0 && (kc % k2) == 0 && nc <= 64 && Kw <= 32) {
        int64_t cin_n = kc / k2;
        float tmp[64 * 32];
        int64_t oh_a[64], iw_a[64];
        for (int64_t j = 0; j < nc; ++j) {
            int64_t s = s0 + j;
            int64_t oh = s / Wout, ow = s - oh * Wout;
            oh_a[j] = oh * sh;
            iw_a[j] = ow * sw;
        }
        for (int64_t ci2 = 0; ci2 < cin_n; ++ci2) {
            const float *xp = xb + ci2 * hw;
            for (int64_t kh2 = 0; kh2 < Kh; ++kh2) {
                for (int64_t j = 0; j < nc; ++j) {
                    const float *xs = xp + (oh_a[j] + kh2) * Win + iw_a[j];
                    float *td = tmp + j * Kw;
                    for (int64_t kw2 = 0; kw2 < Kw; ++kw2) td[kw2] = xs[kw2];
                }
                float *cbase = col + (ci2 * k2 + kh2 * Kw) * nc;
                for (int64_t kw2 = 0; kw2 < Kw; ++kw2) {
                    float *dst = cbase + kw2 * nc;
                    for (int64_t j = 0; j < nc; ++j) dst[j] = tmp[j * Kw + kw2];
                }
            }
        }
        return;
    }
    int64_t ci = k0 / k2, remk = k0 - ci * k2;
    int64_t kh = remk / Kw, kw = remk - kh * Kw;
    for (int64_t r = 0; r < kc; ++r) {
        const float *xp = xb + ci * hw;
        float *dst = col + r * nc;
        if (sw == 1) {
            int64_t oh = oh0, ow = ow0, pos = 0;
            while (pos < nc) {
                int64_t seg = Wout - ow;
                if (seg > nc - pos) seg = nc - pos;
                int64_t ih = oh * sh - ph + kh;
                if ((uint64_t)ih >= (uint64_t)Hin) {
                    memset(dst + pos, 0, (size_t)seg * sizeof(float));
                } else {
                    const float *xr = xp + ih * Win;
                    int64_t iw0 = ow - pw + kw;
                    int64_t lo = iw0 < 0 ? -iw0 : 0;
                    if (lo > seg) lo = seg;
                    if (lo > 0) memset(dst + pos, 0, (size_t)lo * sizeof(float));
                    int64_t hi = iw0 + seg > Win ? Win - iw0 : seg;
                    if (hi < lo) hi = lo;
                    if (hi > lo) memcpy(dst + pos + lo, xr + (iw0 + lo), (size_t)(hi - lo) * sizeof(float));
                    if (hi < seg) memset(dst + pos + hi, 0, (size_t)(seg - hi) * sizeof(float));
                }
                pos += seg;
                ow = 0;
                ++oh;
            }
        } else if (ph == 0 && pw == 0) {
            int64_t oh = oh0, ow = ow0, pos = 0;
            while (pos < nc) {
                int64_t seg = Wout - ow;
                if (seg > nc - pos) seg = nc - pos;
                const float *xr = xp + (oh * sh + kh) * Win + kw;
                float *dp = dst + pos;
                int64_t iw = ow * sw;
                for (int64_t j = 0; j < seg; ++j, iw += sw) dp[j] = xr[iw];
                pos += seg;
                ow = 0;
                ++oh;
            }
        } else {
            int64_t oh = oh0, ow = ow0;
            for (int64_t j = 0; j < nc; ++j) {
                int64_t ih = oh * sh - ph + kh;
                int64_t iw = ow * sw - pw + kw;
                dst[j] = ((uint64_t)ih < (uint64_t)Hin && (uint64_t)iw < (uint64_t)Win)
                             ? xp[ih * Win + iw] : 0.0f;
                if (++ow == Wout) { ow = 0; ++oh; }
            }
        }
        if (++kw == Kw) { kw = 0; if (++kh == Kh) { kh = 0; ++ci; } }
    }
}

static void rt_pr1_conv2d_worker(void *arg, int tid, int nt) {
    const RtPr1Conv2dArgs *a = (const RtPr1Conv2dArgs *)arg;
    int64_t Sout = a->Hout * a->Wout;
    int64_t NTILE = a->ntile_s;
    int64_t ns = (Sout + NTILE - 1) / NTILE;
    int64_t nco = (a->Cout + a->co_tile - 1) / a->co_tile;
    int64_t KK = a->Cin * a->Kh * a->Kw;
    bool is_1x1 = (a->Kh == 1 && a->Kw == 1 && a->sh == 1 && a->sw == 1 && a->ph == 0 && a->pw == 0);
    if (is_1x1) {
        int64_t tot_jobs = a->B * nco * ns;
        int64_t j0 = (tot_jobs * tid) / nt;
        int64_t j1 = (tot_jobs * (tid + 1)) / nt;
        for (int64_t job = j0; job < j1; ++job) {
            int64_t tmp = job / ns, si = job - tmp * ns;
            int64_t b = tmp / nco, ci = tmp - b * nco;
            int64_t co0 = ci * a->co_tile;
            int64_t mc = a->Cout - co0 < a->co_tile ? a->Cout - co0 : a->co_tile;
            int64_t s0 = si * NTILE;
            int64_t nc = Sout - s0 < NTILE ? Sout - s0 : NTILE;
            const float *xb = a->x + b * a->Cin * Sout + s0;
            float *yb = a->y + b * a->Cout * Sout + co0 * Sout + s0;
            rt_pr1_gemm_blocked_f32(a->w + co0 * KK, KK, xb, Sout, yb, Sout, a->bias, co0, mc, nc, KK);
        }
        return;
    }
    int64_t tot_jobs = a->B * nco * ns;
    int64_t j0 = (tot_jobs * tid) / nt;
    int64_t j1 = (tot_jobs * (tid + 1)) / nt;
    float *col = a->col_buf + (size_t)tid * a->col_stride;
    if (nco == 1) {
        /* Single-pass L2-resident im2col + 6x64 AVX-512 GEMM when KK <= 2048 (zero C reload, zero DTLB thrash!). */
        const int64_t KC = 2048;
        for (int64_t job = j0; job < j1; ++job) {
            int64_t b = job / ns, si = job - b * ns;
            int64_t s0 = si * NTILE;
            int64_t nc = Sout - s0 < NTILE ? Sout - s0 : NTILE;
            const float *xb = a->x + b * a->Cin * a->Hin * a->Win;
            float *yb = a->y + b * a->Cout * Sout + s0;
            if (KK <= KC) {
                rt_pr1_im2col_2d_strip(xb, a->Hin, a->Win, a->Kh, a->Kw, a->sh, a->sw,
                                       a->ph, a->pw, a->Wout, s0, nc, 0, KK, col);
                rt_pr1_gemm_blocked_f32(a->w, KK, col, nc, yb, Sout, a->bias, 0, a->Cout, nc, KK);
            } else {
                for (int64_t k0 = 0; k0 < KK; k0 += KC) {
                    int64_t kc = KK - k0 < KC ? KK - k0 : KC;
                    rt_pr1_im2col_2d_strip(xb, a->Hin, a->Win, a->Kh, a->Kw, a->sh, a->sw,
                                           a->ph, a->pw, a->Wout, s0, nc, k0, kc, col);
#if RT_PR1_CAN_AVX512
                    if (rt_pr1_has_avx512()) {
                        rt_pr1_gemm64_kc_avx512(a->w + k0, KK, col, nc, yb, Sout, a->bias, 0,
                                                a->Cout, nc, kc, k0 == 0, k0 + kc >= KK);
                    } else
#endif
                    {
                        if (k0 == 0) rt_pr1_zero_tile_f32(yb, Sout, a->Cout, nc);
                        rt_pr1_gemm_acc_scalar_f32(a->w + k0, KK, col, nc, yb, Sout, a->Cout, nc, kc);
                        if (k0 + kc >= KK) rt_pr1_add_bias_tile_f32(yb, Sout, a->bias, 0, a->Cout, nc);
                    }
                }
            }
        }
        return;
    }
    /* Multiple co_tiles per spatial panel (e.g. ViT patchify N=196, Cout=768).
     * When KK <= KC (2048), pack full col once per spatial panel; when KK > KC, tile K by KC to bound scratch! */
    const int64_t KC = 2048;
    int64_t last_b = -1, last_si = -1;
    for (int64_t job = j0; job < j1; ++job) {
        int64_t tmp = job / nco, ci = job - tmp * nco;
        int64_t b = tmp / ns, si = tmp - b * ns;
        int64_t co0 = ci * a->co_tile;
        int64_t mc = a->Cout - co0 < a->co_tile ? a->Cout - co0 : a->co_tile;
        int64_t s0 = si * NTILE;
        int64_t nc = Sout - s0 < NTILE ? Sout - s0 : NTILE;
        const float *xb = a->x + b * a->Cin * a->Hin * a->Win;
        float *yb = a->y + b * a->Cout * Sout + co0 * Sout + s0;
        if (KK <= KC) {
            if (b != last_b || si != last_si) {
                rt_pr1_im2col_2d_strip(xb, a->Hin, a->Win, a->Kh, a->Kw, a->sh, a->sw,
                                       a->ph, a->pw, a->Wout, s0, nc, 0, KK, col);
                last_b = b; last_si = si;
            }
            rt_pr1_gemm_blocked_f32(a->w + co0 * KK, KK, col, nc, yb, Sout, a->bias, co0, mc, nc, KK);
        } else {
            for (int64_t k0 = 0; k0 < KK; k0 += KC) {
                int64_t kc = KK - k0 < KC ? KK - k0 : KC;
                rt_pr1_im2col_2d_strip(xb, a->Hin, a->Win, a->Kh, a->Kw, a->sh, a->sw,
                                       a->ph, a->pw, a->Wout, s0, nc, k0, kc, col);
#if RT_PR1_CAN_AVX512
                if (rt_pr1_has_avx512()) {
                    rt_pr1_gemm64_kc_avx512(a->w + co0 * KK + k0, KK, col, nc, yb, Sout, a->bias, co0,
                                            mc, nc, kc, k0 == 0, k0 + kc >= KK);
                } else
#endif
                {
                    if (k0 == 0) rt_pr1_zero_tile_f32(yb, Sout, mc, nc);
                    rt_pr1_gemm_acc_scalar_f32(a->w + co0 * KK + k0, KK, col, nc, yb, Sout, mc, nc, kc);
                    if (k0 + kc >= KK) rt_pr1_add_bias_tile_f32(yb, Sout, a->bias, co0, mc, nc);
                }
            }
        }
    }
}

/* Direct clipped-overlap dense Conv2d worker for sparse-padding / zero-overlap shapes:
 * iterates strictly over active [kh0, kh1) x [kw0, kw1) taps with strictly in-bounds pointers and skips Cin on 0 overlap! */
static void rt_pr1_conv2d_sparse_worker(void *arg, int tid, int nt) {
    const RtPr1Conv2dArgs *a = (const RtPr1Conv2dArgs *)arg;
    int64_t tot = a->B * a->Cout;
    int64_t j0 = (tot * tid) / nt;
    int64_t j1 = (tot * (tid + 1)) / nt;
    int64_t Hin = a->Hin, Win = a->Win, Hout = a->Hout, Wout = a->Wout;
    int64_t Kh = a->Kh, Kw = a->Kw, sh = a->sh, sw = a->sw, ph = a->ph, pw = a->pw;
    int64_t Cin = a->Cin, hw = Hin * Win, k2 = Kh * Kw, sout = Hout * Wout;
    for (int64_t job = j0; job < j1; ++job) {
        int64_t b = job / a->Cout;
        int64_t co = job - b * a->Cout;
        const float *xb = a->x + b * Cin * hw;
        const float *wco = a->w + co * Cin * k2;
        float *yb = a->y + (b * a->Cout + co) * sout;
        float bv = a->bias ? a->bias[co] : 0.0f;
        /* Per-channel 2D non-finite weight bounding box computed once per call before worker dispatch. */
        int64_t nf_kh_lo = Kh, nf_kh_hi = -1, nf_kw_lo = Kw, nf_kw_hi = -1;
        if (a->nf_bounds) {
            nf_kh_lo = a->nf_bounds[co].kh_lo;
            nf_kh_hi = a->nf_bounds[co].kh_hi;
            nf_kw_lo = a->nf_bounds[co].kw_lo;
            nf_kw_hi = a->nf_bounds[co].kw_hi;
        }
        bool has_nf = nf_kh_hi >= 0;
        for (int64_t oh = 0; oh < Hout; ++oh) {
            int64_t ih0 = oh * sh - ph;
            int64_t kh0 = ih0 < 0 ? -ih0 : 0;
            int64_t kh1 = Hin - ih0 < Kh ? Hin - ih0 : Kh;
            float *yr = yb + oh * Wout;
            if (kh0 >= kh1) {
                float fill_v = has_nf ? (float)NAN : bv;
                for (int64_t ow = 0; ow < Wout; ++ow) yr[ow] = fill_v;
                continue;
            }
            bool row_nf = has_nf && (nf_kh_lo < kh0 || nf_kh_hi >= kh1);
            if (__builtin_expect(row_nf, 0)) {
                for (int64_t ow = 0; ow < Wout; ++ow) yr[ow] = (float)NAN;
                continue;
            }
            for (int64_t ow = 0; ow < Wout; ++ow) {
                int64_t iw0 = ow * sw - pw;
                int64_t kw0 = iw0 < 0 ? -iw0 : 0;
                int64_t kw1 = Win - iw0 < Kw ? Win - iw0 : Kw;
                if (__builtin_expect(has_nf && (kw0 >= kw1 || nf_kw_lo < kw0 || nf_kw_hi >= kw1), 0)) {
                    yr[ow] = (float)NAN;
                    continue;
                }
                float acc = 0.0f;
                if (kw0 < kw1) {
                    int64_t wlen = kw1 - kw0;
                    int64_t xw_off = iw0 + kw0;
                    for (int64_t ci = 0; ci < Cin; ++ci) {
                        const float *xc = xb + ci * hw;
                        const float *wc = wco + ci * k2;
                        for (int64_t kh = kh0; kh < kh1; ++kh) {
                            const float *xr = xc + (ih0 + kh) * Win + xw_off;
                            const float *wr = wc + kh * Kw + kw0;
                            for (int64_t j = 0; j < wlen; ++j) acc += xr[j] * wr[j];
                        }
                    }
                }
                yr[ow] = acc + bv;
            }
        }
    }
}

static bool rt_pr1_run_conv2d_f32_ex(RtCfoCtx *c, const float *xp, const float *wp, const float *bp,
                                     int64_t B, int64_t Cin, int64_t Hin, int64_t Win,
                                     int64_t Cout, int64_t Kh, int64_t Kw,
                                     int64_t sh, int64_t sw, int64_t ph, int64_t pw,
                                     size_t scratch_prefix_bytes) {
    int64_t hp = 0, wp2 = 0, hout = 0, wout = 0, sout = 0, t1 = 0, yel = 0, k2 = 0, KK = 0, wel = 0;
    if (B < 1 || Cin < 1 || Hin < 1 || Win < 1 || Cout < 1 || Kh < 1 || Kw < 1 ||
        sh < 1 || sw < 1 || ph < 0 || pw < 0 ||
        __builtin_add_overflow(Hin, ph, &hp) || __builtin_add_overflow(hp, ph, &hp) || hp < Kh ||
        __builtin_add_overflow(Win, pw, &wp2) || __builtin_add_overflow(wp2, pw, &wp2) || wp2 < Kw ||
        !rt_lv_mul_i64(Kh, Kw, &k2) || !rt_lv_mul_i64(Cin, k2, &KK) || !rt_lv_mul_i64(Cout, KK, &wel))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid conv2d spatial dimensions");
    (void)wel;
    hout = 1 + (hp - Kh) / sh;
    wout = 1 + (wp2 - Kw) / sw;
    if (!rt_lv_mul_i64(hout, wout, &sout) || !rt_lv_mul_i64(B, Cout, &t1) || !rt_lv_mul_i64(t1, sout, &yel))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "conv2d output overflow");
    RtSlot *out = rt_cfo_alloc_out(c, DT_F32, yel);
    if (!out) return false;
    rt_pool_init(&c->st->pool);
    int nt = c->st->pool.nthreads;
    /* Sparse-overlap direct clipped path: route pure-padding shapes (act_taps == 0) and truly sparse shapes
     * via a flat 16x GEMM-vs-scalar threshold so small-channel full-padding filter banks stay on AVX-512 GEMM! */
    double act_h = rt_pr1_exact_act_taps_1d(Hin, Kh, sh, ph, hout);
    double act_w = rt_pr1_exact_act_taps_1d(Win, Kw, sw, pw, wout);
    double act_taps_2d = act_h * act_w;
    if (act_taps_2d == 0.0 || 16.0 * act_taps_2d < (double)sout * (double)k2) {
        int64_t tot_jobs = B * Cout;
        if (nt > tot_jobs) nt = (int)tot_jobs;
        if (tot_jobs < 2 || (double)tot_jobs * (double)Cin * act_taps_2d < 65536.0) nt = 1;
        RtPr1Nf2d *nf_bounds = NULL;
        if ((ph > 0 || pw > 0) && !rt_pr1_scan_nf_2d(wp, Cout, Cin, Kh, Kw, &nf_bounds)) {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV2D_FWD nf_bounds OOM");
        }
        RtPr1Conv2dArgs a = { xp, wp, bp, (float *)out->host_ptr,
                              B, Cin, Hin, Win, Cout, Kh, Kw, sh, sw, ph, pw, hout, wout,
                              NULL, 0u, 0, 0, nf_bounds };
        if (nt > 1) rt_pool_run(&c->st->pool, nt, rt_pr1_conv2d_sparse_worker, &a);
        else rt_pr1_conv2d_sparse_worker(&a, 0, 1);
        free(nf_bounds);
        rt_qd_scratch_trim(c->st);
        return true;
    }
    bool is_1x1 = (Kh == 1 && Kw == 1 && sh == 1 && sw == 1 && ph == 0 && pw == 0);
    int64_t ntile_s = 64;
    int64_t ns = (sout + ntile_s - 1) / ntile_s;
    /* General-purpose Cout-balanced single-barrier path for small spatial / large Cout
     * (e.g. ViT patchify 14x14=196 Cout=768, late ResNet 14x14/7x7): each thread packs panels into
     * its own L2-resident col buffer (zero cross-core L2 snoops, 100% 6-row balanced across all nt cores!). */
    if (!is_1x1 && KK <= 2048 && B * ns < 2 * nt && Cout >= 6 * nt) {
        size_t p_stride = (((size_t)KK * (size_t)ntile_s + 15u) & ~(size_t)15u);
        size_t tot_col_bytes = (size_t)nt * p_stride * sizeof(float);
        uint8_t *raw = (uint8_t *)rt_qd_scratch(c->st, scratch_prefix_bytes + tot_col_bytes + 64u);
        if (!raw) return rt_cfo_fail(c, "ERR_OOM", "conv2d co scratch OOM");
        float *col_buf = (float *)(void *)(((uintptr_t)(raw + scratch_prefix_bytes) + 63u) & ~(uintptr_t)63u);
        RtPr1Conv2dArgs a = { xp, wp, bp, (float *)out->host_ptr,
                              B, Cin, Hin, Win, Cout, Kh, Kw, sh, sw, ph, pw, hout, wout,
                              col_buf, p_stride, ntile_s, Cout, NULL };
        if (nt > 1) rt_pool_run(&c->st->pool, nt, rt_pr1_conv2d_gemm_co_worker, &a);
        else rt_pr1_conv2d_gemm_co_worker(&a, 0, 1);
        rt_qd_scratch_trim(c->st);
        return true;
    }
    int64_t co_tile = is_1x1 ? 32 : (B * ns >= 2 * nt ? Cout : (Cout >= 128 ? ((Cout + 2 * nt - 1) / (2 * nt) + 5) / 6 * 6 : (Cout >= 32 ? 16 : Cout)));
    if (co_tile < 6) co_tile = 6;
    if (co_tile > Cout) co_tile = Cout;
    int64_t nco = (Cout + co_tile - 1) / co_tile;
    int64_t tot_jobs = B * nco * ns;
    if (nt > tot_jobs) nt = (int)tot_jobs;
    if (tot_jobs < 2 || (double)yel * (double)KK < 65536.0) nt = 1;
    int64_t kc_cap = KK < 2048 ? KK : 2048;
    size_t col_stride = is_1x1 ? 0u : (((size_t)kc_cap * (size_t)ntile_s + 15u) & ~(size_t)15u);
    size_t col_bytes = is_1x1 ? 0u : (size_t)nt * col_stride * sizeof(float);
    uint8_t *scr = (col_bytes > 0u) ? (uint8_t *)rt_qd_scratch(c->st, scratch_prefix_bytes + col_bytes + 64u) : NULL;
    if (col_bytes > 0u && !scr) return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV2D_FWD scratch OOM");
    float *col_buf = col_bytes > 0u ? (float *)(void *)(((uintptr_t)(scr + scratch_prefix_bytes) + 63u) & ~(uintptr_t)63u) : NULL;
    RtPr1Conv2dArgs a = { xp, wp, bp, (float *)out->host_ptr,
                          B, Cin, Hin, Win, Cout, Kh, Kw, sh, sw, ph, pw, hout, wout,
                          col_buf, col_stride, ntile_s, co_tile, NULL };
    if (nt > 1) rt_pool_run(&c->st->pool, nt, rt_pr1_conv2d_worker, &a);
    else rt_pr1_conv2d_worker(&a, 0, 1);
    rt_qd_scratch_trim(c->st);
    return true;
}

static bool rt_pr1_run_conv2d_f32(RtCfoCtx *c, const float *xp, const float *wp, const float *bp,
                                  int64_t B, int64_t Cin, int64_t Hin, int64_t Win,
                                  int64_t Cout, int64_t Kh, int64_t Kw,
                                  int64_t sh, int64_t sw, int64_t ph, int64_t pw) {
    return rt_pr1_run_conv2d_f32_ex(c, xp, wp, bp, B, Cin, Hin, Win, Cout, Kh, Kw, sh, sw, ph, pw, 0u);
}

static bool rt_cfo_conv2d_fwd(RtCfoCtx *c) {
    if (c->ntoks != 15)
        return rt_cfo_fail(c, "ERR_PARSE", "CPU_CONV2D_FWD expects x w bias_opt B Cin Hin Win Cout Kh Kw sh sw ph pw");
    RtSlot *xs = NULL, *ws = NULL, *bs = NULL;
    if (!rt_cfo_ref(c, 1, &xs) || !rt_cfo_ref(c, 2, &ws) || !rt_cfo_opt_ref(c, 3, &bs)) return false;
    int64_t B = 0, Cin = 0, Hin = 0, Win = 0, Cout = 0, Kh = 0, Kw = 0, sh = 0, sw = 0, ph = 0, pw = 0;
    if (!rt_parse_i64(c->toks[4], &B) || !rt_parse_i64(c->toks[5], &Cin) ||
        !rt_parse_i64(c->toks[6], &Hin) || !rt_parse_i64(c->toks[7], &Win) ||
        !rt_parse_i64(c->toks[8], &Cout) || !rt_parse_i64(c->toks[9], &Kh) ||
        !rt_parse_i64(c->toks[10], &Kw) || !rt_parse_i64(c->toks[11], &sh) ||
        !rt_parse_i64(c->toks[12], &sw) || !rt_parse_i64(c->toks[13], &ph) ||
        !rt_parse_i64(c->toks[14], &pw))
        return rt_cfo_fail(c, "ERR_PARSE", "bad CPU_CONV2D_FWD args");
    if (xs->dtype != DT_F32 || ws->dtype != DT_F32 || (bs && bs->dtype != DT_F32))
        return rt_cfo_fail(c, "ERR_DTYPE", "CPU_CONV2D_FWD requires f32 slots");
    int64_t xel = 0, wel = 0, t1 = 0, t2 = 0;
    if (B < 1 || Cin < 1 || Hin < 1 || Win < 1 || Cout < 1 || Kh < 1 || Kw < 1 ||
        sh < 1 || sw < 1 || ph < 0 || pw < 0 ||
        !rt_lv_mul_i64(B, Cin, &t1) || !rt_lv_mul_i64(Hin, Win, &t2) || !rt_lv_mul_i64(t1, t2, &xel) || xel != xs->numel ||
        !rt_lv_mul_i64(Cout, Cin, &t1) || !rt_lv_mul_i64(Kh, Kw, &t2) || !rt_lv_mul_i64(t1, t2, &wel) || wel != ws->numel ||
        (bs && bs->numel != Cout))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_CONV2D_FWD shape mismatch");
    return rt_pr1_run_conv2d_f32(c, (const float *)xs->host_ptr, (const float *)ws->host_ptr,
                                 bs ? (const float *)bs->host_ptr : NULL,
                                 B, Cin, Hin, Win, Cout, Kh, Kw, sh, sw, ph, pw);
}

typedef struct {
    const float *wsrc;
    float *wf;
    int64_t Cin, Cout, k2;
    int nonfinite[64];
} RtPr1WFlipArgs;

static void rt_pr1_wflip_worker(void *arg, int tid, int nt) {
    RtPr1WFlipArgs *a = (RtPr1WFlipArgs *)arg;
    int64_t co0 = (a->Cout * tid) / nt;
    int64_t co1 = (a->Cout * (tid + 1)) / nt;
    int64_t k2 = a->k2;
    int nf = 0;
    for (int64_t co = co0; co < co1; ++co) {
        for (int64_t ci = 0; ci < a->Cin; ++ci) {
            const float *sr = a->wsrc + (ci * a->Cout + co) * k2;
            float *dr = a->wf + (co * a->Cin + ci) * k2;
            for (int64_t k = 0; k < k2; ++k) {
                float v = sr[k2 - 1 - k];
                if (!isfinite(v)) nf = 1;
                dr[k] = v;
            }
        }
    }
    a->nonfinite[tid] = nf;
}

typedef struct {
    const float *x, *w, *bias;
    float *y;
    int64_t B, Cin, Hin, Win, Cout, Kh, Kw, ph, pw, Hout, Wout;
} RtPr1ConvT2dCol2imArgs;

/* Overlap-aware Theta(B * Cin * Cout * active_overlap_taps) ConvTranspose2d worker (stride=1):
 * zero-initializes Y[b, co], scatters each valid input pixel x[b, ci, ih, iw] into
 * Y[b, co, ih + kh - ph, iw + kw - pw] over clipped kernel bounds, then adds bias[co] post-accumulation
 * (preserving exact cancellation e.g. +2^24 + (-2^24) + bias and avoiding artificial padded-zero * Inf/NaN!). */
static void rt_pr1_conv_t2d_col2im_worker(void *arg, int tid, int nt) {
    const RtPr1ConvT2dCol2imArgs *a = (const RtPr1ConvT2dCol2imArgs *)arg;
    int64_t tot = a->B * a->Cout;
    int64_t j0 = (tot * tid) / nt;
    int64_t j1 = (tot * (tid + 1)) / nt;
    int64_t sin_hw = a->Hin * a->Win;
    int64_t sout_hw = a->Hout * a->Wout;
    int64_t k2 = a->Kh * a->Kw;
    for (int64_t job = j0; job < j1; ++job) {
        int64_t b = job / a->Cout;
        int64_t co = job - b * a->Cout;
        float *yb = a->y + (b * a->Cout + co) * sout_hw;
        memset(yb, 0, (size_t)sout_hw * sizeof(float));
        const float *xb = a->x + b * a->Cin * sin_hw;
        for (int64_t ci = 0; ci < a->Cin; ++ci) {
            const float *xc = xb + ci * sin_hw;
            const float *wc = a->w + (ci * a->Cout + co) * k2;
            for (int64_t ih = 0; ih < a->Hin; ++ih) {
                int64_t kh_lo = a->ph - ih;
                if (kh_lo < 0) kh_lo = 0;
                int64_t kh_hi = a->Hout + a->ph - ih;
                if (kh_hi > a->Kh) kh_hi = a->Kh;
                for (int64_t iw = 0; iw < a->Win; ++iw) {
                    float xv = xc[ih * a->Win + iw];
                    int64_t kw_lo = a->pw - iw;
                    if (kw_lo < 0) kw_lo = 0;
                    int64_t kw_hi = a->Wout + a->pw - iw;
                    if (kw_hi > a->Kw) kw_hi = a->Kw;
                    int64_t ox_off = iw - a->pw;
                    for (int64_t kh = kh_lo; kh < kh_hi; ++kh) {
                        float *yr = yb + (ih + kh - a->ph) * a->Wout;
                        const float *wr = wc + kh * a->Kw;
                        for (int64_t kw = kw_lo; kw < kw_hi; ++kw) yr[ox_off + kw] += xv * wr[kw];
                    }
                }
            }
        }
        if (a->bias) {
            float bv = a->bias[co];
            for (int64_t s = 0; s < sout_hw; ++s) yb[s] += bv;
        }
    }
}

static bool rt_cfo_conv_transpose2d_fwd(RtCfoCtx *c) {
    if (c->ntoks != 13)
        return rt_cfo_fail(c, "ERR_PARSE", "CPU_CONV_TRANSPOSE2D_FWD expects x w bias_opt B Cin Hin Win Cout Kh Kw ph pw");
    RtSlot *xs = NULL, *ws = NULL, *bs = NULL;
    if (!rt_cfo_ref(c, 1, &xs) || !rt_cfo_ref(c, 2, &ws) || !rt_cfo_opt_ref(c, 3, &bs)) return false;
    int64_t B = 0, Cin = 0, Hin = 0, Win = 0, Cout = 0, Kh = 0, Kw = 0, ph = 0, pw = 0;
    if (!rt_parse_i64(c->toks[4], &B) || !rt_parse_i64(c->toks[5], &Cin) ||
        !rt_parse_i64(c->toks[6], &Hin) || !rt_parse_i64(c->toks[7], &Win) ||
        !rt_parse_i64(c->toks[8], &Cout) || !rt_parse_i64(c->toks[9], &Kh) ||
        !rt_parse_i64(c->toks[10], &Kw) || !rt_parse_i64(c->toks[11], &ph) ||
        !rt_parse_i64(c->toks[12], &pw))
        return rt_cfo_fail(c, "ERR_PARSE", "bad CPU_CONV_TRANSPOSE2D_FWD args");
    if (xs->dtype != DT_F32 || ws->dtype != DT_F32 || (bs && bs->dtype != DT_F32))
        return rt_cfo_fail(c, "ERR_DTYPE", "CPU_CONV_TRANSPOSE2D_FWD requires f32 slots");
    int64_t xel = 0, wel = 0, t1 = 0, t2 = 0, k2 = 0, kk = 0;
    if (B < 1 || Cin < 1 || Hin < 1 || Win < 1 || Cout < 1 || Kh < 1 || Kw < 1 ||
        ph < 0 || pw < 0 || ph > Kh - 1 || pw > Kw - 1 ||
        !rt_lv_mul_i64(B, Cin, &t1) || !rt_lv_mul_i64(Hin, Win, &t2) || !rt_lv_mul_i64(t1, t2, &xel) || xel != xs->numel ||
        !rt_lv_mul_i64(Kh, Kw, &k2) || !rt_lv_mul_i64(Cin, k2, &kk) ||
        !rt_lv_mul_i64(Cout, kk, &wel) || wel != ws->numel ||
        (bs && bs->numel != Cout))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_CONV_TRANSPOSE2D_FWD shape mismatch");
    int64_t ph2 = (Kh - 1) - ph, pw2 = (Kw - 1) - pw;
    int64_t hout = 0, wout = 0, sout = 0, sin_hw = 0, yel = 0;
    if (__builtin_add_overflow(Hin, ph2, &hout) || __builtin_add_overflow(hout, ph2, &hout) ||
        __builtin_sub_overflow(hout, Kh - 1, &hout) ||
        __builtin_add_overflow(Win, pw2, &wout) || __builtin_add_overflow(wout, pw2, &wout) ||
        __builtin_sub_overflow(wout, Kw - 1, &wout) ||
        hout < 1 || wout < 1 || !rt_lv_mul_i64(Hin, Win, &sin_hw) ||
        !rt_lv_mul_i64(hout, wout, &sout) || !rt_lv_mul_i64(B, Cout, &t1) || !rt_lv_mul_i64(t1, sout, &yel))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_CONV_TRANSPOSE2D_FWD output overflow");
    rt_pool_init(&c->st->pool);
    int nt = c->st->pool.nthreads;
    /* Guarantee strictly Theta(B * Cin * Cout * active_overlap_taps) work for ALL shapes:
     * when active scatter taps (Hin*min(Kh,Hout) * Win*min(Kw,Wout)) are < 0.5 * (Hout*Wout*Kh*Kw)
     * (large kernel / small input OR heavily cropped center-only kernels like 1x1 * 1023x1023 ph=511),
     * scatter only contributing taps instead of O(Hout*Wout*Kh*Kw) flipped-im2col + wflip! */
    int64_t kh_act = Kh < hout ? Kh : hout;
    int64_t kw_act = Kw < wout ? Kw : wout;
    double act_taps = (double)Hin * (double)kh_act * (double)Win * (double)kw_act;
    if (2.0 * act_taps < (double)sout * (double)k2) {
        RtSlot *out = rt_cfo_alloc_out(c, DT_F32, yel);
        if (!out) return false;
        int64_t tot_jobs = B * Cout;
        int nt_c = nt;
        if (nt_c > tot_jobs) nt_c = (int)tot_jobs;
        if (tot_jobs < 2 || (double)tot_jobs * (double)Cin * act_taps < 65536.0) nt_c = 1;
        RtPr1ConvT2dCol2imArgs a = {
            (const float *)xs->host_ptr, (const float *)ws->host_ptr,
            bs ? (const float *)bs->host_ptr : NULL, (float *)out->host_ptr,
            B, Cin, Hin, Win, Cout, Kh, Kw, ph, pw, hout, wout
        };
        if (nt_c > 1) rt_pool_run(&c->st->pool, nt_c, rt_pr1_conv_t2d_col2im_worker, &a);
        else rt_pr1_conv_t2d_col2im_worker(&a, 0, 1);
        return true;
    }
    /* When 2.0 * act_taps >= sout * k2, flipped-conv2d has identical Theta(active_overlap_taps)
     * complexity and uses L2-packed AVX-512 GEMM. During the weight flip we also detect any
     * non-finite weights at zero extra memory traffic; if ph2 > 0 || pw2 > 0 and any weight is
     * Inf/NaN, route to col2im scatter so artificial im2col zero-padding never evaluates 0 * Inf/NaN! */
    size_t wf_bytes = ((size_t)wel * sizeof(float) + 63u) & ~(size_t)63u;
    int64_t kc_cap = kk < 2048 ? kk : 2048;
    size_t col_stride = (((size_t)kc_cap * 64u + 15u) & ~(size_t)15u);
    size_t col_bytes = (size_t)(nt > 0 ? nt : 1) * col_stride * sizeof(float);
    uint8_t *scr = (uint8_t *)rt_qd_scratch(c->st, wf_bytes + col_bytes + 64u);
    if (!scr) return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV_TRANSPOSE2D_FWD scratch OOM");
    float *wf = (float *)(void *)scr;
    RtPr1WFlipArgs fa;
    memset(&fa, 0, sizeof(fa));
    fa.wsrc = (const float *)ws->host_ptr;
    fa.wf = wf;
    fa.Cin = Cin;
    fa.Cout = Cout;
    fa.k2 = k2;
    int nt_f = nt;
    if (nt_f > Cout) nt_f = (int)Cout;
    int nt_used = (wel < 8192 || nt_f < 2) ? 1 : nt_f;
    if (nt_used == 1) rt_pr1_wflip_worker(&fa, 0, 1);
    else rt_pool_run(&c->st->pool, nt_used, rt_pr1_wflip_worker, &fa);
    if (ph2 > 0 || pw2 > 0) {
        int has_nf = 0;
        for (int t = 0; t < nt_used; ++t) has_nf |= fa.nonfinite[t];
        if (has_nf) {
            RtSlot *out = rt_cfo_alloc_out(c, DT_F32, yel);
            if (!out) { rt_qd_scratch_trim(c->st); return false; }
            int64_t tot_jobs = B * Cout;
            int nt_c = nt;
            if (nt_c > tot_jobs) nt_c = (int)tot_jobs;
            if (tot_jobs < 2 || (double)tot_jobs * (double)Cin * act_taps < 65536.0) nt_c = 1;
            RtPr1ConvT2dCol2imArgs a = {
                (const float *)xs->host_ptr, (const float *)ws->host_ptr,
                bs ? (const float *)bs->host_ptr : NULL, (float *)out->host_ptr,
                B, Cin, Hin, Win, Cout, Kh, Kw, ph, pw, hout, wout
            };
            if (nt_c > 1) rt_pool_run(&c->st->pool, nt_c, rt_pr1_conv_t2d_col2im_worker, &a);
            else rt_pr1_conv_t2d_col2im_worker(&a, 0, 1);
            rt_qd_scratch_trim(c->st);
            return true;
        }
    }
    return rt_pr1_run_conv2d_f32_ex(c, (const float *)xs->host_ptr, wf,
                                    bs ? (const float *)bs->host_ptr : NULL,
                                    B, Cin, Hin, Win, Cout, Kh, Kw, 1, 1, ph2, pw2, wf_bytes);
}

/* ---- 8. CPU_ISTFT_F64 (8-frame AVX-512 Radix-4/2 Stockham IRFFT + OLA) --- */
static bool rt_pr1_istft_ensure_tw(RtState *st, int64_t n_fft) {
    if (st->istft_tw_nfft == n_fft && st->istft_tw_buf) return true;
    int64_t M = n_fft >> 1;
    size_t ndoubles = (size_t)(4 * M + 16);
    double *tw = (double *)malloc(ndoubles * sizeof(double));
    if (!tw) return false;
    const double two_pi = 6.283185307179586476925286766559;
    double inv_n = two_pi / (double)n_fft;
    for (int64_t k = 0; k < M; ++k) {
        if (k == 0) { tw[k] = 1.0; tw[M + k] = 0.0; }
        else { double ang = inv_n * (double)k; tw[k] = cos(ang); tw[M + k] = sin(ang); }
    }
    double *st_tw = tw + 2 * M;
    for (int64_t m = M; m >= 4; m >>= 2) {
        int64_t q = m >> 2;
        double inv_m = two_pi / (double)m;
        for (int64_t j = 0; j < q; ++j) {
            double a1 = inv_m * (double)j;
            double a2 = a1 * 2.0;
            double a3 = a1 * 3.0;
            *st_tw++ = (j == 0) ? 1.0 : cos(a1);
            *st_tw++ = (j == 0) ? 0.0 : sin(a1);
            *st_tw++ = (j == 0) ? 1.0 : ((2 * j == q) ? 0.0 : cos(a2));
            *st_tw++ = (j == 0) ? 0.0 : ((2 * j == q) ? 1.0 : sin(a2));
            *st_tw++ = (j == 0) ? 1.0 : cos(a3);
            *st_tw++ = (j == 0) ? 0.0 : sin(a3);
        }
    }
    free(st->istft_tw_buf);
    st->istft_tw_buf = tw;
    st->istft_tw_nfft = n_fft;
    return true;
}

typedef struct {
    const double *re, *im;
    const double *win_scaled;
    const double *tw;
    const double *inv_per, *inv_left, *inv_right;
    double *out;
    double *ola_bufs[64];
    int64_t f0_t[64], f1_t[64], base_t[64], end_t[64];
    double *fft_bufs[64];
    double *seam_buf;
    int32_t *seam_slot; /* length n_frames: index into seam_buf, or -1 if non-seam frame */
    int bad_flags[64];
    int extreme_flags[64];
    int out_bad_flags[64];
    int64_t n_frames, n_bins, n_fft, hop, raw_len, trim, out_len, int_lo, int_hi;
    int nt_eff;
} RtPr1IstftArgs;

/* Portable scalar half-size Real-IFFT (Radix-4/2 DIF Stockham) on optional pre-scaled inputs (s_in = 2^-fe).
 * Writes un-windowed (ar, ai) or windowed OLA depending on ola_dst != NULL; flags extreme bins (|v|>1e150 or 0<|v|<1e-150). */
static void rt_pr1_istft_irfft_core(const double *re_f, const double *im_f, double s_in,
                                    const double *tw, int64_t n_fft, double *bufA, double *bufB,
                                    double **out_ar, double **out_ai, int *bad_out, int *extreme_out) {
    int64_t M = n_fft >> 1;
    const double *ucos = tw, *usin = tw + M;
    double *ar = bufA, *ai = bufA + M;
    double *br = bufB, *bi = bufB + M;
    int bad = 0, ext = 0;
    double fmax = 0.0, fmin_nz = DBL_MAX;
#define RT_PR1_CHK_BIN(V) do { \
        double _av = fabs((V)); \
        if (!isfinite((V))) bad = 1; \
        else if (extreme_out) { \
            if (_av > 1.0e150 || (_av > 0.0 && _av < 1.0e-150)) ext = 1; \
            if (_av > fmax) fmax = _av; \
            if (_av > 0.0 && _av < fmin_nz) fmin_nz = _av; \
        } \
    } while (0)
    double x0 = re_f[0], y0 = im_f[0], xm = re_f[M], ym = im_f[M];
    RT_PR1_CHK_BIN(x0); RT_PR1_CHK_BIN(y0); RT_PR1_CHK_BIN(xm); RT_PR1_CHK_BIN(ym);
    x0 *= s_in; xm *= s_in;
    ar[0] = 0.5 * x0 + 0.5 * xm;
    ai[0] = 0.5 * x0 - 0.5 * xm;
    if (M >= 2) {
        int64_t hm = M >> 1;
        for (int64_t k = 1; k < hm; ++k) {
            int64_t mk = M - k;
            double xr1 = re_f[k], xi1 = im_f[k], xr2 = re_f[mk], xi2 = im_f[mk];
            RT_PR1_CHK_BIN(xr1); RT_PR1_CHK_BIN(xi1); RT_PR1_CHK_BIN(xr2); RT_PR1_CHK_BIN(xi2);
            xr1 *= s_in; xi1 *= s_in; xr2 *= s_in; xi2 *= s_in;
            double er = 0.5 * xr1 + 0.5 * xr2, ei = 0.5 * xi1 - 0.5 * xi2;
            double dr = 0.5 * xr1 - 0.5 * xr2, di = 0.5 * xi1 + 0.5 * xi2;
            double c = ucos[k], s = usin[k];
            double tr = s * dr + c * di, ti = c * dr - s * di;
            ar[k] = er - tr;  ai[k] = ei + ti;
            ar[mk] = er + tr; ai[mk] = -ei + ti;
        }
        double xh = re_f[hm], yh = im_f[hm];
        RT_PR1_CHK_BIN(xh); RT_PR1_CHK_BIN(yh);
        ar[hm] = xh * s_in; ai[hm] = -(yh * s_in);
    }
#undef RT_PR1_CHK_BIN
    if (bad) { *bad_out = 1; return; }
    if (extreme_out && (ext || (fmin_nz < DBL_MAX && fmax > fmin_nz * 0x1p447))) { *extreme_out = 1; return; }
    const double *st_tw = tw + 2 * M;
    int64_t s = 1, m = M;
    while (m >= 4) {
        int64_t q = m >> 2;
        for (int64_t j = 0; j < q; ++j) {
            double w1r = st_tw[0], w1i = st_tw[1];
            double w2r = st_tw[2], w2i = st_tw[3];
            double w3r = st_tw[4], w3i = st_tw[5];
            st_tw += 6;
            int64_t i0b = j * s, i1b = (j + q) * s, i2b = (j + 2 * q) * s, i3b = (j + 3 * q) * s;
            int64_t o0b = (4 * j + 0) * s, o1b = (4 * j + 1) * s;
            int64_t o2b = (4 * j + 2) * s, o3b = (4 * j + 3) * s;
            if (j == 0) {
                for (int64_t k = 0; k < s; ++k) {
                    double a0r = ar[i0b + k], a0i = ai[i0b + k];
                    double a1r = ar[i1b + k], a1i = ai[i1b + k];
                    double a2r = ar[i2b + k], a2i = ai[i2b + k];
                    double a3r = ar[i3b + k], a3i = ai[i3b + k];
                    double t0r = a0r + a2r, t0i = a0i + a2i;
                    double t1r = a0r - a2r, t1i = a0i - a2i;
                    double t2r = a1r + a3r, t2i = a1i + a3i;
                    double t3r = a1r - a3r, t3i = a1i - a3i;
                    br[o0b + k] = t0r + t2r; bi[o0b + k] = t0i + t2i;
                    br[o1b + k] = t1r - t3i; bi[o1b + k] = t1i + t3r;
                    br[o2b + k] = t0r - t2r; bi[o2b + k] = t0i - t2i;
                    br[o3b + k] = t1r + t3i; bi[o3b + k] = t1i - t3r;
                }
            } else {
                for (int64_t k = 0; k < s; ++k) {
                    double a0r = ar[i0b + k], a0i = ai[i0b + k];
                    double a1r = ar[i1b + k], a1i = ai[i1b + k];
                    double a2r = ar[i2b + k], a2i = ai[i2b + k];
                    double a3r = ar[i3b + k], a3i = ai[i3b + k];
                    double t0r = a0r + a2r, t0i = a0i + a2i;
                    double t1r = a0r - a2r, t1i = a0i - a2i;
                    double t2r = a1r + a3r, t2i = a1i + a3i;
                    double t3r = a1r - a3r, t3i = a1i - a3i;
                    double b1r = t1r - t3i, b1i = t1i + t3r;
                    double b2r = t0r - t2r, b2i = t0i - t2i;
                    double b3r = t1r + t3i, b3i = t1i - t3r;
                    br[o0b + k] = t0r + t2r; bi[o0b + k] = t0i + t2i;
                    br[o1b + k] = b1r * w1r - b1i * w1i; bi[o1b + k] = b1r * w1i + b1i * w1r;
                    br[o2b + k] = b2r * w2r - b2i * w2i; bi[o2b + k] = b2r * w2i + b2i * w2r;
                    br[o3b + k] = b3r * w3r - b3i * w3i; bi[o3b + k] = b3r * w3i + b3i * w3r;
                }
            }
        }
        double *tr = ar, *ti = ai; ar = br; ai = bi; br = tr; bi = ti;
        s <<= 2; m >>= 2;
    }
    if (m == 2) {
        for (int64_t k = 0; k < s; ++k) {
            double a0r = ar[k], a0i = ai[k], a1r = ar[s + k], a1i = ai[s + k];
            br[k] = a0r + a1r;     bi[k] = a0i + a1i;
            br[s + k] = a0r - a1r; bi[s + k] = a0i - a1i;
        }
        ar = br; ai = bi;
    }
    *out_ar = ar; *out_ai = ai;
}

static void rt_pr1_istft_frame_scalar(const double *re_f, const double *im_f,
                                      const double *win_sc, const double *tw,
                                      int64_t n_fft, double *bufA, double *bufB,
                                      double *ola_dst, double *seam_dst,
                                      int *bad_out, int *extreme_out) {
    double *ar = NULL, *ai = NULL;
    rt_pr1_istft_irfft_core(re_f, im_f, 1.0, tw, n_fft, bufA, bufB, &ar, &ai, bad_out, extreme_out);
    if (*bad_out || (extreme_out && *extreme_out)) return;
    int64_t M = n_fft >> 1;
    for (int64_t n = 0; n < M; ++n) {
        double v0 = ar[n] * win_sc[2 * n];
        double v1 = ai[n] * win_sc[2 * n + 1];
        ola_dst[2 * n]     += v0;
        ola_dst[2 * n + 1] += v1;
        if (seam_dst) { seam_dst[2 * n] = v0; seam_dst[2 * n + 1] = v1; }
    }
}

#if RT_PR1_CAN_AVX512
/* In-register 8x8 f64 AVX-512 transpose (24 shuffle/unpack instructions, zero spills). */
#define RT_PR1_T8X8_PD(r0, r1, r2, r3, r4, r5, r6, r7) do { \
    __m512d _t0 = _mm512_unpacklo_pd((r0), (r1)), _t1 = _mm512_unpackhi_pd((r0), (r1)); \
    __m512d _t2 = _mm512_unpacklo_pd((r2), (r3)), _t3 = _mm512_unpackhi_pd((r2), (r3)); \
    __m512d _t4 = _mm512_unpacklo_pd((r4), (r5)), _t5 = _mm512_unpackhi_pd((r4), (r5)); \
    __m512d _t6 = _mm512_unpacklo_pd((r6), (r7)), _t7 = _mm512_unpackhi_pd((r6), (r7)); \
    __m512d _u0 = _mm512_shuffle_f64x2(_t0, _t2, 0x44), _u1 = _mm512_shuffle_f64x2(_t0, _t2, 0xEE); \
    __m512d _u2 = _mm512_shuffle_f64x2(_t1, _t3, 0x44), _u3 = _mm512_shuffle_f64x2(_t1, _t3, 0xEE); \
    __m512d _u4 = _mm512_shuffle_f64x2(_t4, _t6, 0x44), _u5 = _mm512_shuffle_f64x2(_t4, _t6, 0xEE); \
    __m512d _u6 = _mm512_shuffle_f64x2(_t5, _t7, 0x44), _u7 = _mm512_shuffle_f64x2(_t5, _t7, 0xEE); \
    (r0) = _mm512_shuffle_f64x2(_u0, _u4, 0x88); (r1) = _mm512_shuffle_f64x2(_u2, _u6, 0x88); \
    (r2) = _mm512_shuffle_f64x2(_u0, _u4, 0xDD); (r3) = _mm512_shuffle_f64x2(_u2, _u6, 0xDD); \
    (r4) = _mm512_shuffle_f64x2(_u1, _u5, 0x88); (r5) = _mm512_shuffle_f64x2(_u3, _u7, 0x88); \
    (r6) = _mm512_shuffle_f64x2(_u1, _u5, 0xDD); (r7) = _mm512_shuffle_f64x2(_u3, _u7, 0xDD); \
} while (0)

/* 8-frame batched SoA AVX-512 Radix-4/2 Stockham Real-IFFT + window + overlap-add (zero cross-lane shuffles in FFT!). */
static __attribute__((noinline)) RT_PR1_AVX512_FN void rt_pr1_istft_batch8_avx512(
    const double * __restrict__ re, const double * __restrict__ im,
    int64_t n_bins, int64_t n_fft, int64_t hop, int64_t f_start,
    const double * __restrict__ win_sc, const double * __restrict__ tw,
    double * __restrict__ bufA, double * __restrict__ bufB,
    double * __restrict__ ola_base, int64_t base_pos,
    double *const * __restrict__ seam_ptrs, int *bad_out, int *extreme_out) {
    int64_t M = n_fft >> 1;
    int64_t hm = M >> 1;
    const double *ucos = tw, *usin = tw + M;
    double *ar = bufA, *ai = bufA + M * 8;
    double *br = bufB, *bi = bufB + M * 8;
    const double *rf[8], *imf[8];
    for (int f = 0; f < 8; ++f) {
        rf[f] = re + (f_start + f) * n_bins;
        imf[f] = im + (f_start + f) * n_bins;
    }
    const __m512d vhalf = _mm512_set1_pd(0.5);
    const __m512d vzero = _mm512_setzero_pd();
    const __m512d vhi = _mm512_set1_pd(1.0e150);
    const __m512d vlo = _mm512_set1_pd(1.0e-150);
    const __m512d vabsm = _mm512_castsi512_pd(_mm512_set1_epi64((long long)0x7FFFFFFFFFFFFFFFULL));
    __m512d vfmax = vzero, vfmin_nz = _mm512_set1_pd(DBL_MAX);
    __mmask8 bad_m = 0, ext_m = 0;
#define RT_PR1_VCHK(V) do { \
        bad_m |= _mm512_fpclass_pd_mask((V), 0x99); \
        __m512d _va = _mm512_and_pd((V), vabsm); \
        __mmask8 _nz = _mm512_cmp_pd_mask(_va, vzero, _CMP_GT_OQ); \
        vfmax = _mm512_max_pd(vfmax, _va); \
        vfmin_nz = _mm512_mask_min_pd(vfmin_nz, _nz, vfmin_nz, _va); \
        ext_m |= _mm512_cmp_pd_mask(_va, vhi, _CMP_GT_OQ) | \
                 (_nz & _mm512_cmp_pd_mask(_va, vlo, _CMP_LT_OQ)); \
    } while (0)
    /* 1. Pack DC (k=0), Nyquist (M), and half-Nyquist (k=hm) across 8 frames. */
    {
        double tx0[8], ty0[8], txm[8], tym[8], txh[8], tyh[8];
        for (int f = 0; f < 8; ++f) {
            tx0[f] = rf[f][0]; ty0[f] = imf[f][0];
            txm[f] = rf[f][M]; tym[f] = imf[f][M];
            txh[f] = rf[f][hm]; tyh[f] = imf[f][hm];
        }
        __m512d vx0 = _mm512_loadu_pd(tx0), vy0 = _mm512_loadu_pd(ty0);
        __m512d vxm = _mm512_loadu_pd(txm), vym = _mm512_loadu_pd(tym);
        __m512d vxh = _mm512_loadu_pd(txh), vyh = _mm512_loadu_pd(tyh);
        RT_PR1_VCHK(vx0); RT_PR1_VCHK(vy0); RT_PR1_VCHK(vxm); RT_PR1_VCHK(vym); RT_PR1_VCHK(vxh); RT_PR1_VCHK(vyh);
        _mm512_store_pd(ar, _mm512_add_pd(_mm512_mul_pd(vhalf, vx0), _mm512_mul_pd(vhalf, vxm)));
        _mm512_store_pd(ai, _mm512_sub_pd(_mm512_mul_pd(vhalf, vx0), _mm512_mul_pd(vhalf, vxm)));
        _mm512_store_pd(ar + hm * 8, vxh);
        _mm512_store_pd(ai + hm * 8, _mm512_sub_pd(vzero, vyh));
    }
    /* 2. Vectorized 8x8-transposed Real-IFFT unpack for k in [1 .. hm-1] paired with M - k! */
    int64_t k = 1;
    for (; k + 8 <= hm; k += 8) {
        int64_t mk_lo = M - k - 7;
        __m512d r0 = _mm512_loadu_pd(rf[0] + k), r1 = _mm512_loadu_pd(rf[1] + k);
        __m512d r2 = _mm512_loadu_pd(rf[2] + k), r3 = _mm512_loadu_pd(rf[3] + k);
        __m512d r4 = _mm512_loadu_pd(rf[4] + k), r5 = _mm512_loadu_pd(rf[5] + k);
        __m512d r6 = _mm512_loadu_pd(rf[6] + k), r7 = _mm512_loadu_pd(rf[7] + k);
        RT_PR1_T8X8_PD(r0, r1, r2, r3, r4, r5, r6, r7);
        __m512d i0 = _mm512_loadu_pd(imf[0] + k), i1 = _mm512_loadu_pd(imf[1] + k);
        __m512d i2 = _mm512_loadu_pd(imf[2] + k), i3 = _mm512_loadu_pd(imf[3] + k);
        __m512d i4 = _mm512_loadu_pd(imf[4] + k), i5 = _mm512_loadu_pd(imf[5] + k);
        __m512d i6 = _mm512_loadu_pd(imf[6] + k), i7 = _mm512_loadu_pd(imf[7] + k);
        RT_PR1_T8X8_PD(i0, i1, i2, i3, i4, i5, i6, i7);
        __m512d mr0 = _mm512_loadu_pd(rf[0] + mk_lo), mr1 = _mm512_loadu_pd(rf[1] + mk_lo);
        __m512d mr2 = _mm512_loadu_pd(rf[2] + mk_lo), mr3 = _mm512_loadu_pd(rf[3] + mk_lo);
        __m512d mr4 = _mm512_loadu_pd(rf[4] + mk_lo), mr5 = _mm512_loadu_pd(rf[5] + mk_lo);
        __m512d mr6 = _mm512_loadu_pd(rf[6] + mk_lo), mr7 = _mm512_loadu_pd(rf[7] + mk_lo);
        RT_PR1_T8X8_PD(mr0, mr1, mr2, mr3, mr4, mr5, mr6, mr7);
        __m512d mi0 = _mm512_loadu_pd(imf[0] + mk_lo), mi1 = _mm512_loadu_pd(imf[1] + mk_lo);
        __m512d mi2 = _mm512_loadu_pd(imf[2] + mk_lo), mi3 = _mm512_loadu_pd(imf[3] + mk_lo);
        __m512d mi4 = _mm512_loadu_pd(imf[4] + mk_lo), mi5 = _mm512_loadu_pd(imf[5] + mk_lo);
        __m512d mi6 = _mm512_loadu_pd(imf[6] + mk_lo), mi7 = _mm512_loadu_pd(imf[7] + mk_lo);
        RT_PR1_T8X8_PD(mi0, mi1, mi2, mi3, mi4, mi5, mi6, mi7);
        __m512d xr[8] = { r0, r1, r2, r3, r4, r5, r6, r7 };
        __m512d xi[8] = { i0, i1, i2, i3, i4, i5, i6, i7 };
        __m512d yr[8] = { mr7, mr6, mr5, mr4, mr3, mr2, mr1, mr0 };
        __m512d yi[8] = { mi7, mi6, mi5, mi4, mi3, mi2, mi1, mi0 };
        for (int t = 0; t < 8; ++t) {
            int64_t kk = k + t, mk = M - kk;
            RT_PR1_VCHK(xr[t]); RT_PR1_VCHK(xi[t]); RT_PR1_VCHK(yr[t]); RT_PR1_VCHK(yi[t]);
            __m512d er = _mm512_add_pd(_mm512_mul_pd(vhalf, xr[t]), _mm512_mul_pd(vhalf, yr[t]));
            __m512d ei = _mm512_sub_pd(_mm512_mul_pd(vhalf, xi[t]), _mm512_mul_pd(vhalf, yi[t]));
            __m512d dr = _mm512_sub_pd(_mm512_mul_pd(vhalf, xr[t]), _mm512_mul_pd(vhalf, yr[t]));
            __m512d di = _mm512_add_pd(_mm512_mul_pd(vhalf, xi[t]), _mm512_mul_pd(vhalf, yi[t]));
            __m512d vc = _mm512_set1_pd(ucos[kk]), vs = _mm512_set1_pd(usin[kk]);
            __m512d tr = _mm512_add_pd(_mm512_mul_pd(vs, dr), _mm512_mul_pd(vc, di));
            __m512d ti = _mm512_sub_pd(_mm512_mul_pd(vc, dr), _mm512_mul_pd(vs, di));
            _mm512_store_pd(ar + kk * 8, _mm512_sub_pd(er, tr));
            _mm512_store_pd(ai + kk * 8, _mm512_add_pd(ei, ti));
            _mm512_store_pd(ar + mk * 8, _mm512_add_pd(er, tr));
            _mm512_store_pd(ai + mk * 8, _mm512_sub_pd(ti, ei));
        }
    }
    for (; k < hm; ++k) {
        int64_t mk = M - k;
        double tr1[8], ti1[8], tr2[8], ti2[8];
        for (int f = 0; f < 8; ++f) {
            tr1[f] = rf[f][k]; ti1[f] = imf[f][k];
            tr2[f] = rf[f][mk]; ti2[f] = imf[f][mk];
        }
        __m512d xr1 = _mm512_loadu_pd(tr1), xi1 = _mm512_loadu_pd(ti1);
        __m512d xr2 = _mm512_loadu_pd(tr2), xi2 = _mm512_loadu_pd(ti2);
        RT_PR1_VCHK(xr1); RT_PR1_VCHK(xi1); RT_PR1_VCHK(xr2); RT_PR1_VCHK(xi2);
        __m512d er = _mm512_add_pd(_mm512_mul_pd(vhalf, xr1), _mm512_mul_pd(vhalf, xr2));
        __m512d ei = _mm512_sub_pd(_mm512_mul_pd(vhalf, xi1), _mm512_mul_pd(vhalf, xi2));
        __m512d dr = _mm512_sub_pd(_mm512_mul_pd(vhalf, xr1), _mm512_mul_pd(vhalf, xr2));
        __m512d di = _mm512_add_pd(_mm512_mul_pd(vhalf, xi1), _mm512_mul_pd(vhalf, xi2));
        __m512d vc = _mm512_set1_pd(ucos[k]), vs = _mm512_set1_pd(usin[k]);
        __m512d tr = _mm512_add_pd(_mm512_mul_pd(vs, dr), _mm512_mul_pd(vc, di));
        __m512d ti = _mm512_sub_pd(_mm512_mul_pd(vc, dr), _mm512_mul_pd(vs, di));
        _mm512_store_pd(ar + k * 8, _mm512_sub_pd(er, tr));
        _mm512_store_pd(ai + k * 8, _mm512_add_pd(ei, ti));
        _mm512_store_pd(ar + mk * 8, _mm512_add_pd(er, tr));
        _mm512_store_pd(ai + mk * 8, _mm512_sub_pd(ti, ei));
    }
#undef RT_PR1_VCHK
    ext_m |= _mm512_cmp_pd_mask(vfmax, _mm512_mul_pd(vfmin_nz, _mm512_set1_pd(0x1p447)), _CMP_GT_OQ);
    if (__builtin_expect(bad_m != 0, 0)) { *bad_out = 1; return; }
    if (__builtin_expect(ext_m != 0, 0)) { *extreme_out = 1; return; }
    /* 3. Pure vertical 8-frame Radix-4 / Radix-2 DIF Stockham IFFT (zero cross-lane shuffles!). */
    const double *st_tw = tw + 2 * M;
    int64_t s = 1, m = M;
    while (m >= 4) {
        int64_t q = m >> 2;
        for (int64_t j = 0; j < q; ++j) {
            __m512d w1r = _mm512_set1_pd(st_tw[0]), w1i = _mm512_set1_pd(st_tw[1]);
            __m512d w2r = _mm512_set1_pd(st_tw[2]), w2i = _mm512_set1_pd(st_tw[3]);
            __m512d w3r = _mm512_set1_pd(st_tw[4]), w3i = _mm512_set1_pd(st_tw[5]);
            st_tw += 6;
            int64_t i0b = j * s * 8, i1b = (j + q) * s * 8;
            int64_t i2b = (j + 2 * q) * s * 8, i3b = (j + 3 * q) * s * 8;
            int64_t o0b = (4 * j + 0) * s * 8, o1b = (4 * j + 1) * s * 8;
            int64_t o2b = (4 * j + 2) * s * 8, o3b = (4 * j + 3) * s * 8;
            if (j == 0) {
                for (int64_t kk = 0; kk < s * 8; kk += 8) {
                    __m512d a0r = _mm512_load_pd(ar + i0b + kk), a0i = _mm512_load_pd(ai + i0b + kk);
                    __m512d a1r = _mm512_load_pd(ar + i1b + kk), a1i = _mm512_load_pd(ai + i1b + kk);
                    __m512d a2r = _mm512_load_pd(ar + i2b + kk), a2i = _mm512_load_pd(ai + i2b + kk);
                    __m512d a3r = _mm512_load_pd(ar + i3b + kk), a3i = _mm512_load_pd(ai + i3b + kk);
                    __m512d t0r = _mm512_add_pd(a0r, a2r), t0i = _mm512_add_pd(a0i, a2i);
                    __m512d t1r = _mm512_sub_pd(a0r, a2r), t1i = _mm512_sub_pd(a0i, a2i);
                    __m512d t2r = _mm512_add_pd(a1r, a3r), t2i = _mm512_add_pd(a1i, a3i);
                    __m512d t3r = _mm512_sub_pd(a1r, a3r), t3i = _mm512_sub_pd(a1i, a3i);
                    _mm512_store_pd(br + o0b + kk, _mm512_add_pd(t0r, t2r));
                    _mm512_store_pd(bi + o0b + kk, _mm512_add_pd(t0i, t2i));
                    _mm512_store_pd(br + o1b + kk, _mm512_sub_pd(t1r, t3i));
                    _mm512_store_pd(bi + o1b + kk, _mm512_add_pd(t1i, t3r));
                    _mm512_store_pd(br + o2b + kk, _mm512_sub_pd(t0r, t2r));
                    _mm512_store_pd(bi + o2b + kk, _mm512_sub_pd(t0i, t2i));
                    _mm512_store_pd(br + o3b + kk, _mm512_add_pd(t1r, t3i));
                    _mm512_store_pd(bi + o3b + kk, _mm512_sub_pd(t1i, t3r));
                }
            } else {
                for (int64_t kk = 0; kk < s * 8; kk += 8) {
                    __m512d a0r = _mm512_load_pd(ar + i0b + kk), a0i = _mm512_load_pd(ai + i0b + kk);
                    __m512d a1r = _mm512_load_pd(ar + i1b + kk), a1i = _mm512_load_pd(ai + i1b + kk);
                    __m512d a2r = _mm512_load_pd(ar + i2b + kk), a2i = _mm512_load_pd(ai + i2b + kk);
                    __m512d a3r = _mm512_load_pd(ar + i3b + kk), a3i = _mm512_load_pd(ai + i3b + kk);
                    __m512d t0r = _mm512_add_pd(a0r, a2r), t0i = _mm512_add_pd(a0i, a2i);
                    __m512d t1r = _mm512_sub_pd(a0r, a2r), t1i = _mm512_sub_pd(a0i, a2i);
                    __m512d t2r = _mm512_add_pd(a1r, a3r), t2i = _mm512_add_pd(a1i, a3i);
                    __m512d t3r = _mm512_sub_pd(a1r, a3r), t3i = _mm512_sub_pd(a1i, a3i);
                    __m512d b1r = _mm512_sub_pd(t1r, t3i), b1i = _mm512_add_pd(t1i, t3r);
                    __m512d b2r = _mm512_sub_pd(t0r, t2r), b2i = _mm512_sub_pd(t0i, t2i);
                    __m512d b3r = _mm512_add_pd(t1r, t3i), b3i = _mm512_sub_pd(t1i, t3r);
                    _mm512_store_pd(br + o0b + kk, _mm512_add_pd(t0r, t2r));
                    _mm512_store_pd(bi + o0b + kk, _mm512_add_pd(t0i, t2i));
                    _mm512_store_pd(br + o1b + kk, _mm512_sub_pd(_mm512_mul_pd(b1r, w1r), _mm512_mul_pd(b1i, w1i)));
                    _mm512_store_pd(bi + o1b + kk, _mm512_add_pd(_mm512_mul_pd(b1r, w1i), _mm512_mul_pd(b1i, w1r)));
                    _mm512_store_pd(br + o2b + kk, _mm512_sub_pd(_mm512_mul_pd(b2r, w2r), _mm512_mul_pd(b2i, w2i)));
                    _mm512_store_pd(bi + o2b + kk, _mm512_add_pd(_mm512_mul_pd(b2r, w2i), _mm512_mul_pd(b2i, w2r)));
                    _mm512_store_pd(br + o3b + kk, _mm512_sub_pd(_mm512_mul_pd(b3r, w3r), _mm512_mul_pd(b3i, w3i)));
                    _mm512_store_pd(bi + o3b + kk, _mm512_add_pd(_mm512_mul_pd(b3r, w3i), _mm512_mul_pd(b3i, w3r)));
                }
            }
        }
        double *tr = ar, *ti = ai; ar = br; ai = bi; br = tr; bi = ti;
        s <<= 2; m >>= 2;
    }
    if (m == 2) {
        int64_t sh = s * 8;
        for (int64_t kk = 0; kk < sh; kk += 8) {
            __m512d a0r = _mm512_load_pd(ar + kk),      a0i = _mm512_load_pd(ai + kk);
            __m512d a1r = _mm512_load_pd(ar + sh + kk), a1i = _mm512_load_pd(ai + sh + kk);
            _mm512_store_pd(br + kk,      _mm512_add_pd(a0r, a1r));
            _mm512_store_pd(bi + kk,      _mm512_add_pd(a0i, a1i));
            _mm512_store_pd(br + sh + kk, _mm512_sub_pd(a0r, a1r));
            _mm512_store_pd(bi + sh + kk, _mm512_sub_pd(a0i, a1i));
        }
        ar = br; ai = bi;
    }
    /* 4. Window + 8x8 transpose + interleave into the free ping-pong buffer, then OLA in strict
     * ascending frame order f = 0..7 (contiguous L1/L2 streams + bitwise thread-count determinism!). */
    double *tmp_f = (ar == bufA) ? bufB : bufA;
    const __m512i idx_lo = _mm512_setr_epi64(0, 1, 8, 9, 2, 3, 10, 11);
    const __m512i idx_hi = _mm512_setr_epi64(4, 5, 12, 13, 6, 7, 14, 15);
    for (int64_t n = 0; n < M; n += 8) {
        __m512d e0 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 0) * 8), _mm512_set1_pd(win_sc[2 * (n + 0)]));
        __m512d e1 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 1) * 8), _mm512_set1_pd(win_sc[2 * (n + 1)]));
        __m512d e2 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 2) * 8), _mm512_set1_pd(win_sc[2 * (n + 2)]));
        __m512d e3 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 3) * 8), _mm512_set1_pd(win_sc[2 * (n + 3)]));
        __m512d e4 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 4) * 8), _mm512_set1_pd(win_sc[2 * (n + 4)]));
        __m512d e5 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 5) * 8), _mm512_set1_pd(win_sc[2 * (n + 5)]));
        __m512d e6 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 6) * 8), _mm512_set1_pd(win_sc[2 * (n + 6)]));
        __m512d e7 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 7) * 8), _mm512_set1_pd(win_sc[2 * (n + 7)]));
        RT_PR1_T8X8_PD(e0, e1, e2, e3, e4, e5, e6, e7);
        __m512d o0 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 0) * 8), _mm512_set1_pd(win_sc[2 * (n + 0) + 1]));
        __m512d o1 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 1) * 8), _mm512_set1_pd(win_sc[2 * (n + 1) + 1]));
        __m512d o2 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 2) * 8), _mm512_set1_pd(win_sc[2 * (n + 2) + 1]));
        __m512d o3 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 3) * 8), _mm512_set1_pd(win_sc[2 * (n + 3) + 1]));
        __m512d o4 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 4) * 8), _mm512_set1_pd(win_sc[2 * (n + 4) + 1]));
        __m512d o5 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 5) * 8), _mm512_set1_pd(win_sc[2 * (n + 5) + 1]));
        __m512d o6 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 6) * 8), _mm512_set1_pd(win_sc[2 * (n + 6) + 1]));
        __m512d o7 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 7) * 8), _mm512_set1_pd(win_sc[2 * (n + 7) + 1]));
        RT_PR1_T8X8_PD(o0, o1, o2, o3, o4, o5, o6, o7);
        __m512d ev[8] = { e0, e1, e2, e3, e4, e5, e6, e7 };
        __m512d od[8] = { o0, o1, o2, o3, o4, o5, o6, o7 };
        int64_t off = 2 * n;
        for (int f = 0; f < 8; ++f) {
            __m512d lp = _mm512_unpacklo_pd(ev[f], od[f]);
            __m512d hp = _mm512_unpackhi_pd(ev[f], od[f]);
            double *td = tmp_f + (size_t)f * (size_t)n_fft + off;
            _mm512_store_pd(td,     _mm512_permutex2var_pd(lp, idx_lo, hp));
            _mm512_store_pd(td + 8, _mm512_permutex2var_pd(lp, idx_hi, hp));
        }
    }
    for (int f = 0; f < 8; ++f) {
        const double *src = tmp_f + (size_t)f * (size_t)n_fft;
        double *dst = ola_base + ((f_start + f) * hop - base_pos);
        for (int64_t off = 0; off < n_fft; off += 8)
            _mm512_storeu_pd(dst + off, _mm512_add_pd(_mm512_loadu_pd(dst + off), _mm512_load_pd(src + off)));
        if (seam_ptrs && seam_ptrs[f])
            memcpy(seam_ptrs[f], src, (size_t)n_fft * sizeof(double));
    }
}
#undef RT_PR1_T8X8_PD

static RT_PR1_AVX512_FN void rt_pr1_istft_norm_chunk_avx512(
    double * __restrict__ out, const double * __restrict__ src,
    const double * __restrict__ inv_per, int64_t hop, int64_t pos0, int64_t len, int *out_bad) {
    int64_t r = pos0 % hop;
    int64_t i = 0;
    __mmask8 bm = 0;
    while (i < len) {
        int64_t seg = hop - r;
        if (seg > len - i) seg = len - i;
        int64_t j = 0;
        for (; j + 8 <= seg; j += 8) {
            __m512d vs = _mm512_loadu_pd(src + i + j);
            __m512d vi = _mm512_loadu_pd(inv_per + r + j);
            __m512d vp = _mm512_mul_pd(vs, vi);
            bm |= _mm512_fpclass_pd_mask(vp, 0x99);
            _mm512_storeu_pd(out + i + j, vp);
        }
        for (; j < seg; ++j) {
            double v = src[i + j] * inv_per[r + j];
            if (!isfinite(v)) *out_bad = 1;
            out[i + j] = v;
        }
        i += seg;
        r = 0;
    }
    if (bm != 0) *out_bad = 1;
}
#endif

/* Pass 1: each worker zeroes its private OLA span and runs batched IRFFT + OLA on frames [f0, f1). */
static void rt_pr1_istft_pass1_worker(void *arg, int tid, int nt) {
    (void)nt;
    RtPr1IstftArgs *a = (RtPr1IstftArgs *)arg;
    if (tid >= a->nt_eff) return;
    int64_t f0 = a->f0_t[tid], f1 = a->f1_t[tid];
    int64_t base = a->base_t[tid], end = a->end_t[tid];
    double *ola = a->ola_bufs[tid];
    memset(ola, 0, (size_t)(end - base) * sizeof(double));
    int64_t M = a->n_fft >> 1;
    double *bufA = a->fft_bufs[tid];
    double *bufB = bufA + 16 * M;
    int bad = 0, ext = 0;
    int64_t f = f0;
#if RT_PR1_CAN_AVX512
    if (rt_pr1_has_avx512() && M >= 16) {
        for (; f + 8 <= f1; f += 8) {
            double *sp[8];
            bool any_s = false;
            if (a->seam_slot) {
                for (int u = 0; u < 8; ++u) {
                    int32_t sl = a->seam_slot[f + u];
                    sp[u] = sl >= 0 ? (a->seam_buf + (size_t)sl * (size_t)a->n_fft) : NULL;
                    if (sl >= 0) any_s = true;
                }
            }
            rt_pr1_istft_batch8_avx512(a->re, a->im, a->n_bins, a->n_fft, a->hop, f,
                                       a->win_scaled, a->tw, bufA, bufB, ola, base,
                                       any_s ? sp : NULL, &bad, &ext);
            if (__builtin_expect(bad != 0, 0)) { a->bad_flags[tid] = 1; return; }
            if (__builtin_expect(ext != 0, 0)) { a->extreme_flags[tid] = 1; return; }
        }
    }
#endif
    for (; f < f1; ++f) {
        double *sd = (a->seam_slot && a->seam_slot[f] >= 0)
            ? (a->seam_buf + (size_t)a->seam_slot[f] * (size_t)a->n_fft) : NULL;
        rt_pr1_istft_frame_scalar(a->re + f * a->n_bins, a->im + f * a->n_bins,
                                  a->win_scaled, a->tw, a->n_fft, bufA, bufB,
                                  ola + (f * a->hop - base), sd, &bad, &ext);
        if (__builtin_expect(bad != 0, 0)) { a->bad_flags[tid] = 1; return; }
        if (__builtin_expect(ext != 0, 0)) { a->extreme_flags[tid] = 1; return; }
    }
    a->bad_flags[tid] = bad;
    a->extreme_flags[tid] = ext;
}

/* Pass 2: each worker normalizes disjoint output slice [o0, o1); seam samples sum saved frames in exact
 * ascending frame order so results are bit-for-bit identical for any thread count (1, 2, 4, 8, 16, ...). */
static void rt_pr1_istft_pass2_worker(void *arg, int tid, int nt) {
    RtPr1IstftArgs *a = (RtPr1IstftArgs *)arg;
    int64_t o0 = (a->out_len * tid) / nt;
    int64_t o1 = (a->out_len * (tid + 1)) / nt;
    if (o0 >= o1) return;
    bool use_avx512 = rt_pr1_has_avx512();
    int obad = 0;
    int64_t pos = a->trim + o0;
    int64_t pos_end = a->trim + o1;
    while (pos < pos_end) {
        int cover[64], ncov = 0;
        int64_t next_chg = pos_end;
        for (int t = 0; t < a->nt_eff; ++t) {
            if (a->base_t[t] <= pos && pos < a->end_t[t]) {
                cover[ncov++] = t;
                if (a->end_t[t] < next_chg) next_chg = a->end_t[t];
            } else if (a->base_t[t] > pos && a->base_t[t] < next_chg) {
                next_chg = a->base_t[t];
            }
        }
        bool is_int = (pos >= a->int_lo && pos < a->int_hi);
        if (pos < a->int_lo && a->int_lo < next_chg) next_chg = a->int_lo;
        if (is_int && a->int_hi < next_chg) next_chg = a->int_hi;
        int64_t seg = next_chg - pos;
        double *dst = a->out + (pos - a->trim);
        if (ncov == 1 && is_int) {
            int t = cover[0];
            const double *src = a->ola_bufs[t] + (pos - a->base_t[t]);
#if RT_PR1_CAN_AVX512
            if (use_avx512 && seg >= 8) {
                rt_pr1_istft_norm_chunk_avx512(dst, src, a->inv_per, a->hop, pos, seg, &obad);
            } else
#else
            (void)use_avx512;
#endif
            {
                int64_t r = pos % a->hop;
                for (int64_t i = 0; i < seg; ++i) {
                    double v = src[i] * a->inv_per[r];
                    if (!isfinite(v)) obad = 1;
                    dst[i] = v;
                    if (++r == a->hop) r = 0;
                }
            }
        } else if (ncov == 1) {
            int t = cover[0];
            const double *src = a->ola_bufs[t] + (pos - a->base_t[t]);
            for (int64_t i = 0; i < seg; ++i) {
                int64_t p = pos + i;
                double inv = (p < a->int_lo) ? a->inv_left[p - a->trim] : a->inv_right[p - a->int_hi];
                double v = src[i] * inv;
                if (!isfinite(v)) obad = 1;
                dst[i] = v;
            }
        } else {
            /* Seam between workers: sum saved boundary frames in strict ascending order f = fl..fh! */
            for (int64_t i = 0; i < seg; ++i) {
                int64_t p = pos + i;
                int64_t fl = p < a->n_fft ? 0 : (p - a->n_fft + a->hop) / a->hop;
                int64_t fh = p / a->hop;
                if (fh >= a->n_frames) fh = a->n_frames - 1;
                double acc = 0.0;
                for (int64_t ff = fl; ff <= fh; ++ff) {
                    int32_t sl = a->seam_slot[ff];
                    acc += a->seam_buf[(size_t)sl * (size_t)a->n_fft + (size_t)(p - ff * a->hop)];
                }
                double inv = (p >= a->int_lo && p < a->int_hi)
                    ? a->inv_per[p % a->hop]
                    : (p < a->int_lo ? a->inv_left[p - a->trim] : a->inv_right[p - a->int_hi]);
                double v = acc * inv;
                if (!isfinite(v)) obad = 1;
                dst[i] = v;
            }
        }
        pos = next_chg;
    }
    a->out_bad_flags[tid] = obad;
}

/* Strictly O(n_fft) 5-band locally scaled NOLA + per-frame exponent-scaled Stockham IRFFT + per-sample
 * (mantissa, exponent) OLA fallback for extreme window dynamic ranges (e.g. [1e200, 1, 1, 1]) or
 * extreme spectrum magnitudes (e.g. 4-point+ DBL_MAX frames, subnormals). 100% deterministic! */
static bool rt_pr1_istft_safe_extreme(RtCfoCtx *c, const double *re, const double *im,
                                      const double *wsrc, int64_t win_sz, int64_t n_frames,
                                      int64_t n_bins, int64_t n_fft, int64_t hop, int64_t raw_len,
                                      int64_t trim, int64_t eff_len, bool center, const double *tw) {
    int64_t M = n_fft >> 1;
    int64_t wpad_l = (n_fft - win_sz) >> 1;
    const int OLA_NB = 64;
    size_t d_n = (size_t)(25 * n_fft + 4 * M + 2 * n_bins + (OLA_NB + 1) * eff_len + 64);
    size_t i_n = (size_t)(eff_len + 32);
    uint8_t *scr = (uint8_t *)rt_qd_scratch(c->st, d_n * sizeof(double) + i_n * sizeof(int32_t) + 256u);
    if (!scr) return rt_cfo_fail(c, "ERR_OOM", "CPU_ISTFT_F64 extreme scratch OOM");
    double *p = (double *)(void *)(((uintptr_t)scr + 63u) & ~(uintptr_t)63u);
    double *wpad = p; p += n_fft;
    double *mpref = p; p += n_fft;
    double *msuff = p; p += n_fft;
    double *mkpref = p; p += n_fft;
    double *mksuff = p; p += n_fft;
    double *bpref[5], *bsuff[5], *bkpref[5], *bksuff[5];
    for (int b = 0; b < 5; ++b) {
        bpref[b] = p; p += n_fft;
        bsuff[b] = p; p += n_fft;
        bkpref[b] = p; p += n_fft;
        bksuff[b] = p; p += n_fft;
    }
    double *bufA = p; p += 2 * M;
    double *bufB = p; p += 2 * M;
    double *re_b = p; p += n_bins;
    double *im_b = p; p += n_bins;
    double *eloc = p; p += eff_len;
    double *ola_b = p; p += (int64_t)OLA_NB * eff_len;
    int32_t *ew_arr = (int32_t *)(void *)(((uintptr_t)p + 63u) & ~(uintptr_t)63u);
    memset(ola_b, 0, (size_t)((int64_t)OLA_NB * eff_len) * sizeof(double));
    memset(wpad, 0, (size_t)n_fft * sizeof(double));
    for (int64_t i = 0; i < win_sz; ++i) wpad[wpad_l + i] = wsrc[i];
    /* Build O(n_fft) K-block max-|w| tables + 5 exponent-band K-block sum-(w*2^-bc)^2 tables! */
    for (int64_t i = 0; i < n_fft; ++i) {
        double av = fabs(wpad[i]);
        double pm = (i >= hop) ? mpref[i - hop] : 0.0;
        mpref[i] = av > pm ? av : pm;
        double km = (i >= hop && ((i / hop) % n_frames) != 0) ? mkpref[i - hop] : 0.0;
        mkpref[i] = av > km ? av : km;
    }
    for (int64_t i = n_fft - 1; i >= 0; --i) {
        double av = fabs(wpad[i]);
        double sm = (i + hop < n_fft) ? msuff[i + hop] : 0.0;
        msuff[i] = av > sm ? av : sm;
        double km = (i + hop < n_fft && (((i / hop) + 1) % n_frames) != 0) ? mksuff[i + hop] : 0.0;
        mksuff[i] = av > km ? av : km;
    }
    for (int b = 0; b < 5; ++b) {
        int bc = -960 + 480 * b;
        double hi_cut = (bc + 280 <= 1023) ? ldexp(1.0, bc + 280) : DBL_MAX;
        for (int64_t i = 0; i < n_fft; ++i) {
            double av = fabs(wpad[i]);
            double ws = (av > 0.0 && av <= hi_cut) ? ldexp(wpad[i], -bc) : 0.0;
            double sq = ws * ws;
            bpref[b][i] = (i >= hop) ? (bpref[b][i - hop] + sq) : sq;
            bkpref[b][i] = (i >= hop && ((i / hop) % n_frames) != 0) ? (bkpref[b][i - hop] + sq) : sq;
        }
        for (int64_t i = n_fft - 1; i >= 0; --i) {
            double av = fabs(wpad[i]);
            double ws = (av > 0.0 && av <= hi_cut) ? ldexp(wpad[i], -bc) : 0.0;
            double sq = ws * ws;
            bsuff[b][i] = (i + hop < n_fft) ? (bsuff[b][i + hop] + sq) : sq;
            bksuff[b][i] = (i + hop < n_fft && (((i / hop) + 1) % n_frames) != 0) ? (bksuff[b][i + hop] + sq) : sq;
        }
    }
    const double nola_sqrt = 3.1622776601683795e-6;
    for (int64_t i = 0; i < eff_len; ++i) {
        int64_t pos = trim + i;
        int64_t fl = pos < n_fft ? 0 : (pos - n_fft + hop) / hop;
        int64_t fh = pos / hop;
        if (fh >= n_frames) fh = n_frames - 1;
        int64_t tap_lo = pos - fh * hop;
        int64_t tap_hi = pos - fl * hop;
        double sp = 0.0;
        if (tap_lo < hop) sp = mpref[tap_hi];
        else if (tap_hi + hop >= n_fft) sp = msuff[tap_lo];
        else if (((tap_lo / hop) % n_frames) == 0) sp = mkpref[tap_hi];
        else sp = mksuff[tap_lo] > mkpref[tap_hi] ? mksuff[tap_lo] : mkpref[tap_hi];
        double e_l = 0.0;
        int ew = 0;
        if (sp > 0.0) {
            ew = ilogb(sp);
            int b = (ew + 1200) / 480;
            if (b < 0) b = 0;
            if (b > 4) b = 4;
            int bc = -960 + 480 * b;
            double eb = (tap_lo < hop) ? bpref[b][tap_hi]
                        : (tap_hi + hop >= n_fft ? bsuff[b][tap_lo]
                           : ((((tap_lo / hop) % n_frames) == 0) ? bkpref[b][tap_hi]
                              : (bksuff[b][tap_lo] + bkpref[b][tap_hi])));
            e_l = ldexp(eb, 2 * (bc - ew));
        }
        bool ok_nola = (e_l > 0.0) && (ew > -18 || sqrt(e_l) * ldexp(1.0, ew) > nola_sqrt);
        if (ok_nola) {
            eloc[i] = e_l;
            ew_arr[i] = (int32_t)ew;
        } else if (!center && (pos == 0 || pos == raw_len - 1) && e_l == 0.0) {
            eloc[i] = 0.0;
            ew_arr[i] = 0;
        } else {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 NOLA violated");
        }
    }
    double inv_m = 1.0 / (double)M;
    for (int64_t f = 0; f < n_frames; ++f) {
        const double *rf = re + f * n_bins, *imf = im + f * n_bins;
        double fmax = 0.0, fmin_nz = DBL_MAX;
        for (int64_t k = 0; k <= M; ++k) {
            if (!isfinite(rf[k]) || !isfinite(imf[k])) {
                rt_qd_scratch_trim(c->st);
                return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 non-finite spectrum");
            }
            double ar0 = fabs(rf[k]), ai0 = fabs(imf[k]);
            if (ar0 > fmax) fmax = ar0;
            if (ai0 > fmax) fmax = ai0;
            if (ar0 > 0.0 && ar0 < fmin_nz) fmin_nz = ar0;
            if (ai0 > 0.0 && ai0 < fmin_nz) fmin_nz = ai0;
        }
        if (fmax == 0.0) continue;
        bool multi_band = (fmin_nz < DBL_MAX) && (ilogb(fmax) - ilogb(fmin_nz) >= 448);
        int64_t fbase = f * hop;
        double hi_cap = HUGE_VAL;
        for (int band = 0; band < 7; ++band) {
            double bmax = 0.0;
            if (!multi_band) {
                bmax = fmax;
            } else {
                for (int64_t k = 0; k <= M; ++k) {
                    double ar0 = fabs(rf[k]), ai0 = fabs(imf[k]);
                    if (ar0 > 0.0 && ar0 < hi_cap && ar0 > bmax) bmax = ar0;
                    if (ai0 > 0.0 && ai0 < hi_cap && ai0 > bmax) bmax = ai0;
                }
                if (bmax == 0.0) break;
            }
            int fe = ilogb(bmax);
            if (fe < -1022) fe = -1022;
            double lo_cut = (multi_band && fe > -626) ? ldexp(1.0, fe - 448) : 0.0;
            const double *src_r = rf, *src_i = imf;
            if (multi_band) {
                for (int64_t k = 0; k <= M; ++k) {
                    double ar0 = fabs(rf[k]), ai0 = fabs(imf[k]);
                    re_b[k] = (ar0 >= lo_cut && ar0 < hi_cap) ? rf[k] : 0.0;
                    im_b[k] = (ai0 >= lo_cut && ai0 < hi_cap) ? imf[k] : 0.0;
                }
                src_r = re_b;
                src_i = im_b;
            }
            double s_in = ldexp(1.0, -fe);
            int bad = 0;
            double *ar = NULL, *ai = NULL;
            rt_pr1_istft_irfft_core(src_r, src_i, s_in, tw, n_fft, bufA, bufB, &ar, &ai, &bad, NULL);
            if (bad) { rt_qd_scratch_trim(c->st); return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 non-finite spectrum"); }
            for (int64_t n = 0; n < M; ++n) {
                double xs[2] = { ar[n] * inv_m, ai[n] * inv_m };
                for (int u = 0; u < 2; ++u) {
                    int64_t j = 2 * n + u;
                    int64_t pos = fbase + j;
                    if (pos < trim || pos >= trim + eff_len) continue;
                    int64_t idx = pos - trim;
                    if (eloc[idx] == 0.0) continue;
                    double wv = wpad[j];
                    if (wv == 0.0 || xs[u] == 0.0) continue;
                    int we = ilogb(wv);
                    double wm = ldexp(wv, -we);
                    double tm = xs[u] * wm;
                    if (tm == 0.0) continue;
                    int te = ilogb(tm);
                    double tnorm = ldexp(tm, -te);
                    int true_e = (fe + we) - 2 * (int)ew_arr[idx] + te;
                    if (true_e < -1144) continue;
                    int bi = (true_e + 1144) / 52;
                    if (bi < 0) bi = 0;
                    if (bi >= OLA_NB) bi = OLA_NB - 1;
                    int bc = -1144 + 52 * bi;
                    ola_b[idx * OLA_NB + bi] += ldexp(tnorm, true_e - bc);
                }
            }
            if (!multi_band || lo_cut == 0.0) break;
            hi_cap = lo_cut;
        }
    }
    RtSlot *out = rt_cfo_alloc_out(c, DT_F64, eff_len);
    if (!out) { rt_qd_scratch_trim(c->st); return false; }
    double *dst = (double *)out->host_ptr;
    for (int64_t i = 0; i < eff_len; ++i) {
        if (eloc[i] == 0.0) {
            dst[i] = 0.0;
            continue;
        }
        const double *ob = ola_b + i * OLA_NB;
        double acc_m = 0.0;
        int acc_e = 0;
        for (int bi = OLA_NB - 1; bi >= 0; --bi) {
            double bv = ob[bi];
            if (bv == 0.0) continue;
            int bc = -1144 + 52 * bi;
            if (acc_m == 0.0) {
                int be = ilogb(bv);
                acc_m = ldexp(bv, -be);
                acc_e = bc + be;
            } else {
                int sh = bc - acc_e;
                if (sh > -1074) acc_m += ldexp(bv, sh);
                if (acc_m == 0.0) { acc_e = 0; }
                else {
                    int ae = ilogb(acc_m);
                    acc_m = ldexp(acc_m, -ae);
                    acc_e += ae;
                }
            }
        }
        if (acc_m == 0.0) {
            dst[i] = 0.0;
        } else {
            double v = ldexp(acc_m / eloc[i], acc_e);
            if (!isfinite(v)) {
                rt_qd_scratch_trim(c->st);
                return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 output overflow");
            }
            dst[i] = v;
        }
    }
    rt_qd_scratch_trim(c->st);
    return true;
}

static bool rt_cfo_istft_f64(RtCfoCtx *c) {
    if (c->ntoks != 8)
        return rt_cfo_fail(c, "ERR_PARSE", "CPU_ISTFT_F64 expects re im win n_fft hop center out_len");
    RtSlot *res = NULL, *ims = NULL, *ws = NULL;
    if (!rt_cfo_ref(c, 1, &res) || !rt_cfo_ref(c, 2, &ims) || !rt_cfo_ref(c, 3, &ws)) return false;
    int64_t n_fft = 0, hop = 0, center = 0, req_len = 0;
    if (!rt_parse_i64(c->toks[4], &n_fft) || !rt_parse_i64(c->toks[5], &hop) ||
        !rt_parse_i64(c->toks[6], &center) || !rt_parse_i64(c->toks[7], &req_len))
        return rt_cfo_fail(c, "ERR_PARSE", "bad CPU_ISTFT_F64 args");
    if (res->dtype != DT_F64 || ims->dtype != DT_F64 || ws->dtype != DT_F64)
        return rt_cfo_fail(c, "ERR_DTYPE", "CPU_ISTFT_F64 requires f64 slots");
    if (n_fft < 2 || n_fft > 65536 || (n_fft & (n_fft - 1)) != 0 ||
        hop < 1 || hop > n_fft || (center != 0 && center != 1) || req_len < 0)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid CPU_ISTFT_F64 parameters");
    int64_t win_sz = ws->numel;
    if (win_sz < 1 || win_sz > n_fft)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid CPU_ISTFT_F64 window length");
    int64_t n_bins = (n_fft >> 1) + 1;
    if (res->numel <= 0 || res->numel != ims->numel || (res->numel % n_bins) != 0)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 spectrum size mismatch");
    int64_t n_frames = res->numel / n_bins;
    int64_t span = 0, raw_len = 0;
    if (!rt_lv_mul_i64(n_frames - 1, hop, &span) || __builtin_add_overflow(n_fft, span, &raw_len))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 length overflow");
    int64_t trim = center ? (n_fft >> 1) : 0;
    if (raw_len < 2 * trim)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 invalid output length");
    int64_t avail = raw_len - 2 * trim;
    int64_t eff_len = (req_len > 0) ? req_len : avail;
    if (eff_len < 1 || eff_len > raw_len - trim)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 invalid output length");
    if (!rt_pr1_istft_ensure_tw(c->st, n_fft))
        return rt_cfo_fail(c, "ERR_OOM", "CPU_ISTFT_F64 twiddle OOM");
    rt_pool_init(&c->st->pool);
    int nt = c->st->pool.nthreads;
    if (nt > 64) nt = 64;
    int nt_eff = nt;
    if (nt_eff > n_frames) nt_eff = (int)n_frames;
    if (n_frames < 8 || (double)n_frames * (double)n_fft < 16384.0) nt_eff = 1;
    int64_t k_ov = (n_fft - 1) / hop;
    if (nt_eff > 1 && (int64_t)(2 * nt_eff) * k_ov * n_fft > (int64_t)(4 * 1024 * 1024)) nt_eff = 1;
    int64_t M = n_fft >> 1;
    int64_t int_lo = n_fft - hop;
    int64_t int_hi = (n_frames - 1) * hop;
    if (int_lo < trim) int_lo = trim;
    if (int_hi > trim + eff_len) int_hi = trim + eff_len;
    if (int_hi < int_lo) { int_lo = trim + eff_len; int_hi = int_lo; }
    int64_t left_n = int_lo - trim;
    int64_t right_n = (trim + eff_len) - int_hi;
    int64_t f0_t[64], f1_t[64], base_t[64], end_t[64];
    size_t tot_ola_d = 0;
    for (int t = 0; t < nt_eff; ++t) {
        f0_t[t] = (n_frames * t) / nt_eff;
        f1_t[t] = (n_frames * (t + 1)) / nt_eff;
        base_t[t] = f0_t[t] * hop;
        end_t[t] = (f1_t[t] - 1) * hop + n_fft;
        tot_ola_d += (size_t)(end_t[t] - base_t[t]) + 16u;
    }
    /* Count seam frames needed for exact ascending-order thread-count determinism. */
    int64_t n_seam_frames = 0;
    if (nt_eff > 1) {
        for (int t = 0; t < nt_eff; ++t) {
            int64_t l_cnt = (t > 0) ? (f1_t[t] - f0_t[t] < k_ov ? f1_t[t] - f0_t[t] : k_ov) : 0;
            int64_t r_start = (t + 1 < nt_eff) ? (f1_t[t] - k_ov > f0_t[t] + l_cnt ? f1_t[t] - k_ov : f0_t[t] + l_cnt) : f1_t[t];
            n_seam_frames += l_cnt + (f1_t[t] - r_start);
        }
    }
    /* Compute total scratch needed (zero per-call malloc via rt_qd_scratch). */
    size_t hdr_d = (size_t)(6 * n_fft + hop + left_n + right_n + 64);
    size_t fft_per_t = (size_t)(32 * M + 16);
    size_t seam_d = (size_t)n_seam_frames * (size_t)n_fft + 16u;
    size_t seam_slot_bytes = (nt_eff > 1) ? ((size_t)n_frames * sizeof(int32_t) + 64u) : 0u;
    size_t tot_bytes = (hdr_d + (size_t)nt_eff * fft_per_t + tot_ola_d + seam_d) * sizeof(double) + seam_slot_bytes + 256u;
    uint8_t *scr = (uint8_t *)rt_qd_scratch(c->st, tot_bytes);
    if (!scr) return rt_cfo_fail(c, "ERR_OOM", "CPU_ISTFT_F64 scratch OOM");
    double *p = (double *)(void *)(((uintptr_t)scr + 63u) & ~(uintptr_t)63u);
    double *win_norm = p; p += n_fft;
    double *win_sc   = p; p += n_fft;
    double *pref     = p; p += n_fft;
    double *suff     = p; p += n_fft;
    double *kpref    = p; p += n_fft;
    double *ksuff    = p; p += n_fft;
    double *inv_per  = p; p += hop;
    double *inv_left = p; p += left_n;
    double *inv_right = p; p += right_n;
    /* Center-pad window, check finiteness, and detect huge window dynamic range (e.g. [1e200, 1, 1, 1]). */
    const double *wsrc = (const double *)ws->host_ptr;
    int64_t wpad_l = (n_fft - win_sz) >> 1;
    memset(win_norm, 0, (size_t)n_fft * sizeof(double));
    double wmax = 0.0, wmin_pos = DBL_MAX;
    for (int64_t i = 0; i < win_sz; ++i) {
        double v = wsrc[i];
        if (!isfinite(v)) { rt_qd_scratch_trim(c->st); return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 non-finite window"); }
        double av = fabs(v);
        if (av > wmax) wmax = av;
        if (av > 0.0 && av < wmin_pos) wmin_pos = av;
    }
    if (!(wmax > 0.0)) { rt_qd_scratch_trim(c->st); return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 zero window energy"); }
    if (wmax > 1.0e150 || wmax < 1.0e-150 || (wmin_pos < DBL_MAX && (!(wmax / wmin_pos <= 1.0e100)))) {
        return rt_pr1_istft_safe_extreme(c, (const double *)res->host_ptr, (const double *)ims->host_ptr,
                                         wsrc, win_sz, n_frames, n_bins, n_fft, hop, raw_len,
                                         trim, eff_len, center != 0, c->st->istft_tw_buf);
    }
    double inv_m = 1.0 / (double)M;
    for (int64_t i = 0; i < win_sz; ++i) win_norm[wpad_l + i] = wsrc[i] / wmax;
    for (int64_t i = 0; i < n_fft; ++i) win_sc[i] = win_norm[i] * inv_m;
    /* Zero-subtraction O(n_fft) per-residue prefix/suffix AND K-block (K=n_frames) prefix/suffix sums! */
    for (int64_t i = 0; i < n_fft; ++i) {
        double sq = win_norm[i] * win_norm[i];
        pref[i] = (i >= hop) ? (pref[i - hop] + sq) : sq;
        kpref[i] = (i >= hop && ((i / hop) % n_frames) != 0) ? (kpref[i - hop] + sq) : sq;
    }
    for (int64_t i = n_fft - 1; i >= 0; --i) {
        double sq = win_norm[i] * win_norm[i];
        suff[i] = (i + hop < n_fft) ? (suff[i + hop] + sq) : sq;
        ksuff[i] = (i + hop < n_fft && (((i / hop) + 1) % n_frames) != 0) ? (ksuff[i + hop] + sq) : sq;
    }
    const double nola_sqrt = 3.1622776601683795e-6; /* sqrt(1e-11): overflow-safe for wmax=1e200 & rejects [10, 1e-8]! */
    /* Periodic interior energy: validate ONLY residues r that actually appear in [int_lo, int_hi)! */
    for (int64_t r = 0; r < hop; ++r) inv_per[r] = 0.0;
    if (int_hi > int_lo) {
        int64_t span_int = int_hi - int_lo;
        int64_t ncheck = span_int < hop ? span_int : hop;
        for (int64_t k = 0; k < ncheck; ++k) {
            int64_t r = (int_lo + k) % hop;
            double e_norm = (r < n_fft) ? suff[r] : 0.0;
            bool ok_nola = (e_norm > 0.0) && (sqrt(e_norm) * wmax > nola_sqrt);
            if (!ok_nola) { rt_qd_scratch_trim(c->st); return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 NOLA violated"); }
            double iv = (1.0 / e_norm) / wmax;
            if (!isfinite(iv)) { rt_qd_scratch_trim(c->st); return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 window energy overflow"); }
            inv_per[r] = iv;
        }
    }
    /* Zero-subtraction O(1)-per-sample boundary NOLA using pref/suff/kpref/ksuff (strictly O(n_fft) total!). */
    for (int64_t i = 0; i < left_n; ++i) {
        int64_t pos = trim + i;
        int64_t fl = pos < n_fft ? 0 : (pos - n_fft + hop) / hop;
        int64_t fh = pos / hop;
        if (fh >= n_frames) fh = n_frames - 1;
        int64_t tap_lo = pos - fh * hop;
        int64_t tap_hi = pos - fl * hop;
        double e_norm = (tap_lo < hop) ? pref[tap_hi]
                        : (tap_hi + hop >= n_fft ? suff[tap_lo]
                           : (((tap_lo / hop) % n_frames == 0) ? kpref[tap_hi] : (ksuff[tap_lo] + kpref[tap_hi])));
        bool ok_nola = (e_norm > 0.0) && (sqrt(e_norm) * wmax > nola_sqrt);
        if (ok_nola) {
            double iv = (1.0 / e_norm) / wmax;
            if (!isfinite(iv)) { rt_qd_scratch_trim(c->st); return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 window energy overflow"); }
            inv_left[i] = iv;
        } else if (!center && (pos == 0 || pos == raw_len - 1) && e_norm == 0.0) {
            inv_left[i] = 0.0;
        } else {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 NOLA violated");
        }
    }
    for (int64_t i = 0; i < right_n; ++i) {
        int64_t pos = int_hi + i;
        int64_t fl = pos < n_fft ? 0 : (pos - n_fft + hop) / hop;
        int64_t fh = pos / hop;
        if (fh >= n_frames) fh = n_frames - 1;
        int64_t tap_lo = pos - fh * hop;
        int64_t tap_hi = pos - fl * hop;
        double e_norm = (tap_lo < hop) ? pref[tap_hi]
                        : (tap_hi + hop >= n_fft ? suff[tap_lo]
                           : (((tap_lo / hop) % n_frames == 0) ? kpref[tap_hi] : (ksuff[tap_lo] + kpref[tap_hi])));
        bool ok_nola = (e_norm > 0.0) && (sqrt(e_norm) * wmax > nola_sqrt);
        if (ok_nola) {
            double iv = (1.0 / e_norm) / wmax;
            if (!isfinite(iv)) { rt_qd_scratch_trim(c->st); return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 window energy overflow"); }
            inv_right[i] = iv;
        } else if (!center && (pos == 0 || pos == raw_len - 1) && e_norm == 0.0) {
            inv_right[i] = 0.0;
        } else {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 NOLA violated");
        }
    }
    RtPr1IstftArgs a;
    memset(&a, 0, sizeof(a));
    a.re = (const double *)res->host_ptr;
    a.im = (const double *)ims->host_ptr;
    a.win_scaled = win_sc;
    a.tw = c->st->istft_tw_buf;
    a.inv_per = inv_per;
    a.inv_left = inv_left;
    a.inv_right = inv_right;
    a.out = NULL;
    a.n_frames = n_frames; a.n_bins = n_bins; a.n_fft = n_fft; a.hop = hop;
    a.raw_len = raw_len; a.trim = trim; a.out_len = eff_len;
    a.int_lo = int_lo; a.int_hi = int_hi; a.nt_eff = nt_eff;
    for (int t = 0; t < nt_eff; ++t) {
        a.f0_t[t] = f0_t[t]; a.f1_t[t] = f1_t[t];
        a.base_t[t] = base_t[t]; a.end_t[t] = end_t[t];
        p = (double *)(void *)(((uintptr_t)p + 63u) & ~(uintptr_t)63u);
        a.fft_bufs[t] = p; p += fft_per_t;
        p = (double *)(void *)(((uintptr_t)p + 63u) & ~(uintptr_t)63u);
        a.ola_bufs[t] = p; p += (size_t)(end_t[t] - base_t[t]);
    }
    if (nt_eff > 1 && n_seam_frames > 0) {
        p = (double *)(void *)(((uintptr_t)p + 63u) & ~(uintptr_t)63u);
        a.seam_buf = p; p += (size_t)n_seam_frames * (size_t)n_fft;
        a.seam_slot = (int32_t *)(void *)(((uintptr_t)p + 63u) & ~(uintptr_t)63u);
        for (int64_t ff = 0; ff < n_frames; ++ff) a.seam_slot[ff] = -1;
        int32_t scnt = 0;
        for (int t = 0; t < nt_eff; ++t) {
            if (t > 0) {
                int64_t lim = f0_t[t] + k_ov < f1_t[t] ? f0_t[t] + k_ov : f1_t[t];
                for (int64_t ff = f0_t[t]; ff < lim; ++ff)
                    if (a.seam_slot[ff] < 0) a.seam_slot[ff] = scnt++;
            }
            if (t + 1 < nt_eff) {
                int64_t st_f = f1_t[t] - k_ov > f0_t[t] ? f1_t[t] - k_ov : f0_t[t];
                for (int64_t ff = st_f; ff < f1_t[t]; ++ff)
                    if (a.seam_slot[ff] < 0) a.seam_slot[ff] = scnt++;
            }
        }
    }
    if (nt_eff > 1) rt_pool_run(&c->st->pool, nt_eff, rt_pr1_istft_pass1_worker, &a);
    else rt_pr1_istft_pass1_worker(&a, 0, 1);
    bool any_extreme = false;
    for (int t = 0; t < nt_eff; ++t) {
        if (a.bad_flags[t]) {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 non-finite spectrum");
        }
        if (a.extreme_flags[t]) any_extreme = true;
    }
    if (__builtin_expect(any_extreme, 0)) {
        return rt_pr1_istft_safe_extreme(c, (const double *)res->host_ptr, (const double *)ims->host_ptr,
                                         wsrc, win_sz, n_frames, n_bins, n_fft, hop, raw_len,
                                         trim, eff_len, center != 0, c->st->istft_tw_buf);
    }
    RtSlot *out = rt_cfo_alloc_out(c, DT_F64, eff_len);
    if (!out) { rt_qd_scratch_trim(c->st); return false; }
    a.out = (double *)out->host_ptr;
    int nt2 = nt;
    if (eff_len < 4096) nt2 = 1;
    if (nt2 > 1) rt_pool_run(&c->st->pool, nt2, rt_pr1_istft_pass2_worker, &a);
    else rt_pr1_istft_pass2_worker(&a, 0, 1);
    for (int t = 0; t < nt2; ++t) {
        if (a.out_bad_flags[t]) {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 output overflow");
        }
    }
    rt_qd_scratch_trim(c->st);
    return true;
}

#endif
