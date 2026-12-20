#define _POSIX_C_SOURCE 200809L

#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "rt_ffi_api.h"
#include "rt_dlpack.h"

/* Minimal stub types to unit-test static inline rt_cuda_sm90a_dense_bshd_attn_fwd host guards directly. */
#define ALIEN_ML_RT_COMMON_H
typedef int CUresult;
typedef int CUdevice;
typedef void *CUcontext;
typedef uint64_t CUdeviceptr;
typedef void *CUmodule;
typedef void *CUfunction;
typedef void *CUstream;
#define CUDA_SUCCESS 0
typedef struct {
    bool is_cuda;
    bool poisoned;
    uint64_t cuda_launches;
    struct {
        bool loaded, is_mock, is_capturing, capture_stuck;
        CUdevice dev;
        CUcontext ctx;
        void *dl_handle;
        CUstream stream;
        void *sm90a_wgmma;
        CUmodule hsoc_rms_mod;
        CUfunction hsoc_rms_d8192;
        CUfunction hsoc_rms_gen;
        int8_t hsoc_rms_state;
        uint64_t hsoc_rms_launches;
        uint64_t hsoc_gg_launches;
        uint64_t hsoc_fa3_bf16_launches;
        uint64_t hsoc_fa3_fp8_launches;
        uint64_t legacy_gg_tma_launches;
        uint64_t legacy_gg_fb_launches;
        uint64_t legacy_fa3_bf16_launches;
        uint64_t legacy_fa3_fp8_launches;
        CUresult (*cuDeviceGetAttribute)(int *, int, CUdevice);
        CUresult (*cuModuleLoadDataEx)(CUmodule *, const void *, unsigned int, void *, void **);
        CUresult (*cuModuleUnload)(CUmodule);
        CUresult (*cuModuleGetFunction)(CUfunction *, CUmodule, const char *);
        CUresult (*cuFuncSetAttribute)(CUfunction, int, int);
        CUresult (*cuLaunchKernel)(CUfunction, unsigned int, unsigned int, unsigned int,
                                   unsigned int, unsigned int, unsigned int, unsigned int,
                                   CUstream, void **, void **);
    } cu;
} RtState;
#define RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE 1
static inline bool rt_cublas_defer_stuck_handle(void *h) { (void)h; return true; }
#include "rt_cuda_sm90a_wgmma.h"

#define CHECK(cond)                                                                     \
    do {                                                                                \
        if (!(cond)) {                                                                  \
            fprintf(stderr, "FAIL %s:%d: %s (last_err=%s)\n", __FILE__, __LINE__,       \
                    #cond, alien_ml_ffi_last_error());                                  \
            exit(1);                                                                    \
        }                                                                               \
    } while (0)

static uint16_t f32_to_bf16(float x) {
    uint32_t u;
    memcpy(&u, &x, sizeof(u));
    if ((u & 0x7fffffffu) > 0x7f800000u) return (uint16_t)((u >> 16) | 0x0040u);
    uint32_t lsb = (u >> 16) & 1u;
    u += 0x7fffu + lsb;
    return (uint16_t)(u >> 16);
}

static float bf16_to_f32(uint16_t h) {
    uint32_t u = ((uint32_t)h) << 16;
    float f;
    memcpy(&f, &u, sizeof(f));
    return f;
}

static float ref_e4m3_to_f32(uint8_t b) {
    int sign = (b & 0x80u) ? -1 : 1;
    int exp = (b >> 3) & 0x0fu;
    int man = b & 0x07u;
    if (exp == 15 && man == 7) return NAN;
    if (exp == 0) {
        if (man == 0) return sign < 0 ? -0.0f : 0.0f;
        return (float)sign * ldexpf((float)man, -9);
    }
    return (float)sign * ldexpf(1.0f + (float)man / 8.0f, exp - 7);
}

static uint8_t ref_f32_to_e4m3(float x) {
    if (isnan(x)) return 0x7fu;
    uint32_t u;
    memcpy(&u, &x, sizeof(u));
    uint8_t sign = (uint8_t)((u >> 24) & 0x80u);
    double ax = fabs((double)x);
    if (ax >= 448.0) return (uint8_t)(sign | 0x7eu);
    int best_code = 0;
    double best_err = 1e300;
    for (int c = 0; c <= 0x7e; ++c) {
        double v = fabs((double)ref_e4m3_to_f32((uint8_t)c));
        double err = fabs(ax - v);
        if (err < best_err - 1e-15 ||
            (fabs(err - best_err) <= 1e-15 && ((c & 1) == 0) && ((best_code & 1) != 0))) {
            best_err = err;
            best_code = c;
        }
    }
    return (uint8_t)(sign | best_code);
}

static uint64_t up_buf(RtFfiState *st, int32_t dt, const void *src, int64_t numel) {
    uint64_t h = 0;
    CHECK(alien_ml_ffi_upload(st, dt, src, numel, &h) == RT_FFI_OK && h != 0);
    return h;
}

static uint64_t up_zeros(RtFfiState *st, int32_t dt, int64_t numel, size_t eb) {
    size_t n = (size_t)(numel > 0 ? numel : 1) * eb;
    void *z = calloc(1, n);
    CHECK(z != NULL);
    uint64_t h = up_buf(st, dt, numel > 0 ? z : NULL, numel);
    free(z);
    return h;
}

static void dl_buf(RtFfiState *st, uint64_t h, void *dst, size_t nbytes) {
    uint64_t got = 0;
    CHECK(alien_ml_ffi_download(st, h, dst, nbytes, &got) == RT_FFI_OK && got == nbytes);
}

static double ref_silu(double x) {
    if (x < -88.0) return 0.0;
    return x / (1.0 + exp(-x));
}

static double ref_gelu_tanh(double x) {
    double inner = 0.7978845608028654 * (x + 0.044715 * x * x * x);
    return 0.5 * x * (1.0 + tanh(inner));
}

static float det_val(int64_t idx, float scale) {
    uint64_t x = (uint64_t)idx * 6364136223846793005ULL + 1442695040888963407ULL;
    double u = (double)((x >> 11) & 0x1fffffULL) / (double)0x1fffffULL;
    return (float)((u * 2.0 - 1.0) * (double)scale);
}

/* 1. Verify P1 Jagged Attention CPU parity across D=64/128/192/256, BF16/E4M3,
 *    Softmax/HSTU Full/Causal, GQA, Cross-Attn, empty seqs, clamped offsets & NULL LSE. */
static void test_cpu_jagged_attn(RtFfiState *st) {
    struct AttnCase {
        int head_dim;
        int32_t in_dt;
        int32_t out_dt;
        int64_t H;
        int64_t H_kv;
        uint32_t mode;
        int B;
        int qlens[4];
        int klens[4];
        bool with_lse;
    } cases[] = {
        { 64,  RT_FFI_BF16, RT_FFI_BF16, 4, 2, RT_FFI_WGMMA_ATTN_SOFTMAX_CAUSAL, 4, {0, 3, 5, 2}, {0, 3, 5, 2}, true },
        { 128, RT_FFI_BF16, RT_FFI_BF16, 2, 2, RT_FFI_WGMMA_ATTN_SOFTMAX_FULL,   3, {2, 4, 1},    {6, 3, 5},    true },
        { 192, RT_FFI_BF16, RT_FFI_BF16, 2, 1, RT_FFI_WGMMA_ATTN_SOFTMAX_CAUSAL, 2, {5, 2},       {3, 4},       true },
        { 256, RT_FFI_BF16, RT_FFI_BF16, 4, 2, RT_FFI_WGMMA_ATTN_HSTU_CAUSAL,    3, {4, 1, 3},    {4, 0, 3},    true },
        { 64,  RT_FFI_U8,   RT_FFI_BF16, 4, 2, RT_FFI_WGMMA_ATTN_SOFTMAX_CAUSAL, 2, {3, 4},       {3, 4},       true },
        { 128, RT_FFI_U8,   RT_FFI_BF16, 2, 2, RT_FFI_WGMMA_ATTN_HSTU_FULL,      2, {2, 3},       {4, 3},       false },
        { 192, RT_FFI_U8,   RT_FFI_U8,   2, 1, RT_FFI_WGMMA_ATTN_SOFTMAX_FULL,   2, {3, 2},       {5, 2},       true },
        { 256, RT_FFI_U8,   RT_FFI_U8,   2, 2, RT_FFI_WGMMA_ATTN_HSTU_CAUSAL,    2, {3, 2},       {3, 2},       false },
    };

    for (size_t ci = 0; ci < sizeof(cases) / sizeof(cases[0]); ++ci) {
        const struct AttnCase *tc = &cases[ci];
        int32_t cu_q[5] = {0}, cu_k[5] = {0};
        int64_t tot_q = 0, tot_k = 0, max_q = 0;
        for (int b = 0; b < tc->B; ++b) {
            tot_q += tc->qlens[b];
            tot_k += tc->klens[b];
            if (tc->qlens[b] > max_q) max_q = tc->qlens[b];
            cu_q[b + 1] = (int32_t)tot_q;
            cu_k[b + 1] = (int32_t)tot_k;
        }
        int64_t D = tc->head_dim;
        int64_t qn = tot_q * tc->H * D;
        int64_t kvn = tot_k * tc->H_kv * D;
        bool in_fp8 = (tc->in_dt == RT_FFI_U8);
        bool out_fp8 = (tc->out_dt == RT_FFI_U8);

        double *qf = (double *)malloc((size_t)qn * sizeof(double));
        double *kf = (double *)malloc((size_t)(kvn > 0 ? kvn : 1) * sizeof(double));
        double *vf = (double *)malloc((size_t)(kvn > 0 ? kvn : 1) * sizeof(double));
        void *q_raw = malloc((size_t)qn * (in_fp8 ? 1u : 2u));
        void *k_raw = malloc((size_t)(kvn > 0 ? kvn : 1) * (in_fp8 ? 1u : 2u));
        void *v_raw = malloc((size_t)(kvn > 0 ? kvn : 1) * (in_fp8 ? 1u : 2u));
        CHECK(qf && kf && vf && q_raw && k_raw && v_raw);

        for (int64_t i = 0; i < qn; ++i) {
            float v = det_val((int64_t)ci * 100000 + i, 0.5f);
            if (in_fp8) {
                uint8_t c = ref_f32_to_e4m3(v);
                ((uint8_t *)q_raw)[i] = c;
                qf[i] = (double)ref_e4m3_to_f32(c);
            } else {
                uint16_t b = f32_to_bf16(v);
                ((uint16_t *)q_raw)[i] = b;
                qf[i] = (double)bf16_to_f32(b);
            }
        }
        for (int64_t i = 0; i < kvn; ++i) {
            float vk = det_val((int64_t)ci * 200000 + i, 0.5f);
            float vv = det_val((int64_t)ci * 300000 + i, 0.5f);
            if (in_fp8) {
                uint8_t ck = ref_f32_to_e4m3(vk), cv = ref_f32_to_e4m3(vv);
                ((uint8_t *)k_raw)[i] = ck;
                ((uint8_t *)v_raw)[i] = cv;
                kf[i] = (double)ref_e4m3_to_f32(ck);
                vf[i] = (double)ref_e4m3_to_f32(cv);
            } else {
                uint16_t bk = f32_to_bf16(vk), bv = f32_to_bf16(vv);
                ((uint16_t *)k_raw)[i] = bk;
                ((uint16_t *)v_raw)[i] = bv;
                kf[i] = (double)bf16_to_f32(bk);
                vf[i] = (double)bf16_to_f32(bv);
            }
        }

        uint64_t hq = up_buf(st, tc->in_dt, q_raw, qn);
        uint64_t hk = up_buf(st, tc->in_dt, kvn > 0 ? k_raw : NULL, kvn);
        uint64_t hv = up_buf(st, tc->in_dt, kvn > 0 ? v_raw : NULL, kvn);
        uint64_t hcuq = up_buf(st, RT_FFI_I32, cu_q, tc->B + 1);
        uint64_t hcuk = up_buf(st, RT_FFI_I32, cu_k, tc->B + 1);
        uint64_t hout = up_zeros(st, tc->out_dt, qn, out_fp8 ? 1u : 2u);
        uint64_t hlse = 0;
        float *lse_init = NULL;
        if (tc->with_lse) {
            lse_init = (float *)malloc((size_t)(tc->H * tot_q) * sizeof(float));
            CHECK(lse_init != NULL);
            for (int64_t i = 0; i < tc->H * tot_q; ++i) lse_init[i] = 42.5f;
            hlse = up_buf(st, RT_FFI_F32, lse_init, tc->H * tot_q);
        }

        float eff_scale = 1.0f / sqrtf((float)D);
        float out_scale = (tc->mode & 2u) ? (1.0f / (float)(max_q > 0 ? max_q : 1)) : 0.85f;
        RtFfiWgmmaJaggedAttnDesc d;
        memset(&d, 0, sizeof(d));
        d.q_h = hq;
        d.k_h = hk;
        d.v_h = hv;
        d.cu_q_h = hcuq;
        d.cu_k_h = hcuk;
        d.out_h = hout;
        d.lse_h = hlse;
        d.B = tc->B;
        d.total_q = tot_q;
        d.total_k = tot_k;
        d.max_q = max_q;
        d.H = tc->H;
        d.H_kv = tc->H_kv;
        d.head_dim = tc->head_dim;
        d.mode = tc->mode;
        d.eff_scale = eff_scale;
        d.out_scale = out_scale;

        CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &d) == RT_FFI_OK);

        void *out_got = malloc((size_t)qn * (out_fp8 ? 1u : 2u));
        float *lse_got = tc->with_lse ? (float *)malloc((size_t)(tc->H * tot_q) * sizeof(float)) : NULL;
        CHECK(out_got && (!tc->with_lse || lse_got));
        dl_buf(st, hout, out_got, (size_t)qn * (out_fp8 ? 1u : 2u));
        if (tc->with_lse) dl_buf(st, hlse, lse_got, (size_t)(tc->H * tot_q) * sizeof(float));

        /* Independent reference verification. */
        bool causal = (tc->mode & 1u) != 0u;
        bool hstu = (tc->mode & 2u) != 0u;
        int64_t gqa = tc->H / tc->H_kv;
        for (int b = 0; b < tc->B; ++b) {
            int64_t qs = cu_q[b], qe = cu_q[b + 1], lq = qe - qs;
            int64_t ks = cu_k[b], ke = cu_k[b + 1], lk = ke - ks;
            for (int64_t h = 0; h < tc->H; ++h) {
                int64_t hkv = h / gqa;
                for (int64_t qi = 0; qi < lq; ++qi) {
                    int64_t qtok = qs + qi;
                    int64_t k_lim = lk;
                    if (causal) {
                        int64_t mv = qi + lk - lq + 1;
                        if (mv < 0) k_lim = 0;
                        else if (mv < k_lim) k_lim = mv;
                    }
                    double expected_o[256] = {0};
                    float expected_lse = -INFINITY;
                    if (k_lim > 0) {
                        if (hstu) {
                            for (int64_t ki = 0; ki < k_lim; ++ki) {
                                double dot = 0.0;
                                for (int64_t dd = 0; dd < D; ++dd) {
                                    dot += qf[(qtok * tc->H + h) * D + dd] *
                                           kf[((ks + ki) * tc->H_kv + hkv) * D + dd];
                                }
                                double p = ref_silu(dot * (double)eff_scale);
                                for (int64_t dd = 0; dd < D; ++dd) {
                                    expected_o[dd] += p * vf[((ks + ki) * tc->H_kv + hkv) * D + dd];
                                }
                            }
                            for (int64_t dd = 0; dd < D; ++dd) expected_o[dd] *= (double)out_scale;
                        } else {
                            double sc[64];
                            CHECK(k_lim <= 64);
                            double m = -INFINITY;
                            for (int64_t ki = 0; ki < k_lim; ++ki) {
                                double dot = 0.0;
                                for (int64_t dd = 0; dd < D; ++dd) {
                                    dot += qf[(qtok * tc->H + h) * D + dd] *
                                           kf[((ks + ki) * tc->H_kv + hkv) * D + dd];
                                }
                                sc[ki] = dot * (double)eff_scale;
                                if (sc[ki] > m) m = sc[ki];
                            }
                            double sw = 0.0;
                            for (int64_t ki = 0; ki < k_lim; ++ki) {
                                sc[ki] = exp(sc[ki] - m);
                                sw += sc[ki];
                            }
                            expected_lse = (float)(m + log(sw));
                            for (int64_t ki = 0; ki < k_lim; ++ki) {
                                double p = sc[ki] / sw;
                                for (int64_t dd = 0; dd < D; ++dd) {
                                    expected_o[dd] += p * vf[((ks + ki) * tc->H_kv + hkv) * D + dd];
                                }
                            }
                            for (int64_t dd = 0; dd < D; ++dd) expected_o[dd] *= (double)out_scale;
                        }
                    }
                    for (int64_t dd = 0; dd < D; ++dd) {
                        int64_t idx = (qtok * tc->H + h) * D + dd;
                        if (out_fp8) {
                            uint8_t exp_u = ref_f32_to_e4m3((float)expected_o[dd]);
                            uint8_t got_u = ((const uint8_t *)out_got)[idx];
                            CHECK(exp_u == got_u);
                        } else {
                            uint16_t exp_b = f32_to_bf16((float)expected_o[dd]);
                            uint16_t got_b = ((const uint16_t *)out_got)[idx];
                            CHECK(fabsf(bf16_to_f32(exp_b) - bf16_to_f32(got_b)) <= 1e-4f);
                        }
                    }
                    if (tc->with_lse) {
                        float got_l = lse_got[h * tot_q + qtok];
                        if (hstu) {
                            /* HSTU must leave LSE buffer untouched (matches PTX). */
                            CHECK(got_l == 42.5f);
                        } else if (isinf(expected_lse) && expected_lse < 0.0f) {
                            CHECK(isinf(got_l) && got_l < 0.0f);
                        } else {
                            CHECK(fabsf(got_l - expected_lse) < 1e-5f);
                        }
                    }
                }
            }
        }

        CHECK(alien_ml_ffi_free(st, hq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hv) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hcuq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hcuk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hout) == RT_FFI_OK);
        if (hlse) CHECK(alien_ml_ffi_free(st, hlse) == RT_FFI_OK);
        free(qf); free(kf); free(vf);
        free(q_raw); free(k_raw); free(v_raw);
        free(out_got); free(lse_got); free(lse_init);
    }

    /* Edge case: total_k == 0 & clamped out-of-range offsets. */
    {
        int32_t cu_q[3] = { -5, 2, 99 };
        int32_t cu_k[3] = { -1, 0, 10 };
        uint64_t hq = up_zeros(st, RT_FFI_BF16, 3 * 2 * 64, 2);
        uint64_t hk = up_zeros(st, RT_FFI_BF16, 0, 2);
        uint64_t hv = up_zeros(st, RT_FFI_BF16, 0, 2);
        uint64_t hcuq = up_buf(st, RT_FFI_I32, cu_q, 3);
        uint64_t hcuk = up_buf(st, RT_FFI_I32, cu_k, 3);
        uint16_t out_init[3 * 2 * 64];
        for (size_t i = 0; i < 3 * 2 * 64; ++i) out_init[i] = f32_to_bf16(9.0f);
        uint64_t hout = up_buf(st, RT_FFI_BF16, out_init, 3 * 2 * 64);
        float lse_init[6] = { 1, 2, 3, 4, 5, 6 };
        uint64_t hlse = up_buf(st, RT_FFI_F32, lse_init, 6);

        RtFfiWgmmaJaggedAttnDesc d;
        memset(&d, 0, sizeof(d));
        d.q_h = hq; d.k_h = hk; d.v_h = hv;
        d.cu_q_h = hcuq; d.cu_k_h = hcuk;
        d.out_h = hout; d.lse_h = hlse;
        d.B = 2; d.total_q = 3; d.total_k = 0; d.max_q = 2;
        d.H = 2; d.H_kv = 1; d.head_dim = 64;
        d.mode = RT_FFI_WGMMA_ATTN_SOFTMAX_FULL;
        d.eff_scale = 0.125f; d.out_scale = 1.0f;
        CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &d) == RT_FFI_OK);

        uint16_t out_got[3 * 2 * 64];
        float lse_got[6];
        dl_buf(st, hout, out_got, sizeof(out_got));
        dl_buf(st, hlse, lse_got, sizeof(lse_got));
        for (size_t i = 0; i < 3 * 2 * 64; ++i) CHECK(bf16_to_f32(out_got[i]) == 0.0f);
        for (size_t i = 0; i < 6; ++i) CHECK(isinf(lse_got[i]) && lse_got[i] < 0.0f);

        CHECK(alien_ml_ffi_free(st, hq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hv) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hcuq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hcuk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hout) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hlse) == RT_FFI_OK);
    }

    printf("[PASS] CPU P1 Jagged Attention (D=64/128/192/256, BF16/E4M3, Softmax/HSTU, GQA, Cross-Attn, LSE)\n");
}

/* 2. Verify P1.5 Persistent Grouped GEMM CPU parity across all 5 dtype pairs,
 *    all 4 epilogues (none/relu/silu/gelu), BF16/F32/NULL bias, per-group alpha, K=0, empty groups. */
static void test_cpu_grouped_gemm(RtFfiState *st) {
    struct GemmCase {
        int32_t in_dt;
        int32_t out_dt;
        int G;
        int gms[5];
        int64_t K;
        int64_t N;
        int bias_kind; /* 0=none, 1=bf16, 2=f32 */
        bool use_alpha;
        uint32_t epilogue;
    } cases[] = {
        { RT_FFI_BF16, RT_FFI_BF16, 5, {0, 3, 5, 0, 2}, 17, 13, 1, true,  RT_FFI_WGMMA_EP_SILU },
        { RT_FFI_BF16, RT_FFI_F32,  3, {4, 2, 3},       11, 19, 2, false, RT_FFI_WGMMA_EP_GELU },
        { RT_FFI_U8,   RT_FFI_BF16, 4, {2, 0, 4, 1},    16, 12, 1, true,  RT_FFI_WGMMA_EP_RELU },
        { RT_FFI_U8,   RT_FFI_F32,  3, {3, 2, 2},       9,  15, 0, false, RT_FFI_WGMMA_EP_NONE },
        { RT_FFI_U8,   RT_FFI_U8,   3, {2, 3, 1},       16, 16, 2, true,  RT_FFI_WGMMA_EP_NONE },
        { RT_FFI_BF16, RT_FFI_F32,  3, {2, 0, 3},       0,  8,  2, false, RT_FFI_WGMMA_EP_RELU }, /* K=0 bias-only */
    };

    for (size_t ci = 0; ci < sizeof(cases) / sizeof(cases[0]); ++ci) {
        const struct GemmCase *tc = &cases[ci];
        int32_t offs[6] = {0};
        int64_t tot_M = 0;
        for (int g = 0; g < tc->G; ++g) {
            tot_M += tc->gms[g];
            offs[g + 1] = (int32_t)tot_M;
        }
        int64_t xn = tot_M * tc->K;
        int64_t wn = (int64_t)tc->G * tc->N * tc->K;
        int64_t bn = (int64_t)tc->G * tc->N;
        int64_t on = tot_M * tc->N;
        bool in_fp8 = (tc->in_dt == RT_FFI_U8);
        size_t in_eb = in_fp8 ? 1u : 2u;
        size_t out_eb = (tc->out_dt == RT_FFI_F32) ? 4u : ((tc->out_dt == RT_FFI_U8) ? 1u : 2u);

        double *xf = (double *)malloc((size_t)(xn > 0 ? xn : 1) * sizeof(double));
        double *wf = (double *)malloc((size_t)(wn > 0 ? wn : 1) * sizeof(double));
        double *bf = (double *)malloc((size_t)(bn > 0 ? bn : 1) * sizeof(double));
        void *x_raw = malloc((size_t)(xn > 0 ? xn : 1) * in_eb);
        void *w_raw = malloc((size_t)(wn > 0 ? wn : 1) * in_eb);
        void *b_raw = tc->bias_kind ? malloc((size_t)bn * (tc->bias_kind == 2 ? 4u : 2u)) : NULL;
        float alpha[5] = {0};
        CHECK(xf && wf && bf && x_raw && w_raw && (!tc->bias_kind || b_raw));

        for (int64_t i = 0; i < xn; ++i) {
            float v = det_val((int64_t)ci * 400000 + i, 0.5f);
            if (in_fp8) {
                uint8_t c = ref_f32_to_e4m3(v);
                ((uint8_t *)x_raw)[i] = c;
                xf[i] = (double)ref_e4m3_to_f32(c);
            } else {
                uint16_t b = f32_to_bf16(v);
                ((uint16_t *)x_raw)[i] = b;
                xf[i] = (double)bf16_to_f32(b);
            }
        }
        for (int64_t i = 0; i < wn; ++i) {
            float v = det_val((int64_t)ci * 500000 + i, 0.5f);
            if (in_fp8) {
                uint8_t c = ref_f32_to_e4m3(v);
                ((uint8_t *)w_raw)[i] = c;
                wf[i] = (double)ref_e4m3_to_f32(c);
            } else {
                uint16_t b = f32_to_bf16(v);
                ((uint16_t *)w_raw)[i] = b;
                wf[i] = (double)bf16_to_f32(b);
            }
        }
        if (tc->bias_kind) {
            for (int64_t i = 0; i < bn; ++i) {
                float v = det_val((int64_t)ci * 600000 + i, 0.4f);
                if (tc->bias_kind == 2) {
                    ((float *)b_raw)[i] = v;
                    bf[i] = (double)v;
                } else {
                    uint16_t b = f32_to_bf16(v);
                    ((uint16_t *)b_raw)[i] = b;
                    bf[i] = (double)bf16_to_f32(b);
                }
            }
        }
        for (int g = 0; g < tc->G; ++g) alpha[g] = 0.5f + 0.17f * (float)g;

        uint64_t hx = up_buf(st, tc->in_dt, xn > 0 ? x_raw : NULL, xn);
        uint64_t hw = up_buf(st, tc->in_dt, wn > 0 ? w_raw : NULL, wn);
        uint64_t hoff = up_buf(st, RT_FFI_I32, offs, tc->G + 1);
        uint64_t hbias = tc->bias_kind
                             ? up_buf(st, tc->bias_kind == 2 ? RT_FFI_F32 : RT_FFI_BF16, b_raw, bn)
                             : 0;
        uint64_t halpha = tc->use_alpha ? up_buf(st, RT_FFI_F32, alpha, tc->G) : 0;
        uint64_t hout = up_zeros(st, tc->out_dt, on, out_eb);

        float ab_scale = 0.75f;
        float out_inv = (tc->out_dt == RT_FFI_U8) ? 0.5f : 1.1f;

        RtFfiWgmmaGroupedGemmDesc d;
        memset(&d, 0, sizeof(d));
        d.x_h = hx;
        d.w_h = hw;
        d.offsets_h = hoff;
        d.bias_h = hbias;
        d.alpha_h = halpha;
        d.out_h = hout;
        d.G = tc->G;
        d.total_M = tot_M;
        d.K = tc->K;
        d.N = tc->N;
        d.ab_scale = ab_scale;
        d.out_inv_scale = out_inv;
        d.epilogue = tc->epilogue;

        CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &d) == RT_FFI_OK);

        void *out_got = malloc((size_t)on * out_eb);
        CHECK(out_got != NULL);
        dl_buf(st, hout, out_got, (size_t)on * out_eb);

        for (int g = 0; g < tc->G; ++g) {
            double ag = tc->use_alpha ? (double)alpha[g] : (double)ab_scale;
            for (int64_t m = offs[g]; m < offs[g + 1]; ++m) {
                for (int64_t n = 0; n < tc->N; ++n) {
                    double acc = 0.0;
                    for (int64_t k = 0; k < tc->K; ++k) {
                        acc += xf[m * tc->K + k] * wf[((int64_t)g * tc->N + n) * tc->K + k];
                    }
                    double y = acc * ag;
                    if (tc->bias_kind) y += bf[(int64_t)g * tc->N + n];
                    if (tc->epilogue == RT_FFI_WGMMA_EP_RELU) y = (y > 0.0 || isnan(y)) ? y : 0.0;
                    else if (tc->epilogue == RT_FFI_WGMMA_EP_SILU) y = ref_silu(y);
                    else if (tc->epilogue == RT_FFI_WGMMA_EP_GELU) y = ref_gelu_tanh(y);
                    y *= (double)out_inv;

                    int64_t idx = m * tc->N + n;
                    if (tc->out_dt == RT_FFI_F32) {
                        CHECK(fabsf(((const float *)out_got)[idx] - (float)y) < 1e-5f);
                    } else if (tc->out_dt == RT_FFI_U8) {
                        CHECK(((const uint8_t *)out_got)[idx] == ref_f32_to_e4m3((float)y));
                    } else {
                        float gv = bf16_to_f32(((const uint16_t *)out_got)[idx]);
                        float ev = bf16_to_f32(f32_to_bf16((float)y));
                        CHECK(fabsf(gv - ev) <= 1e-4f);
                    }
                }
            }
        }

        CHECK(alien_ml_ffi_free(st, hx) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hw) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hoff) == RT_FFI_OK);
        if (hbias) CHECK(alien_ml_ffi_free(st, hbias) == RT_FFI_OK);
        if (halpha) CHECK(alien_ml_ffi_free(st, halpha) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, hout) == RT_FFI_OK);
        free(xf); free(wf); free(bf);
        free(x_raw); free(w_raw); free(b_raw); free(out_got);
    }

    printf("[PASS] CPU P1.5 Persistent Grouped GEMM (5 dtype pairs, 4 epilogues, bias/alpha, K=0)\n");
}

/* 3. Validation, aliasing, overflow, dtype, and zero-leak checks. */
/* Regression: the CPU grouped GEMM ReLU epilogue keeps NaN, matching the GPU epilogue (max.NaN.f32), while 0/silu/gelu
 * already propagate it; a NaN accumulator must not become 0 on CPU sessions only. */
static void test_cpu_grouped_gemm_relu_nan(RtFfiState *st) {
    uint16_t xb[1] = { f32_to_bf16(NAN) }, wb[2] = { f32_to_bf16(1.0f), f32_to_bf16(-2.0f) };
    int32_t offs[2] = { 0, 1 };
    for (uint32_t ep = 0; ep <= 3; ++ep) {
        RtFfiWgmmaGroupedGemmDesc d;
        memset(&d, 0, sizeof(d));
        d.x_h = up_buf(st, RT_FFI_BF16, xb, 1);
        d.w_h = up_buf(st, RT_FFI_BF16, wb, 2);
        d.offsets_h = up_buf(st, RT_FFI_I32, offs, 2);
        d.out_h = up_zeros(st, RT_FFI_F32, 2, 4);
        d.G = 1; d.total_M = 1; d.K = 1; d.N = 2; d.ab_scale = 1.0f; d.out_inv_scale = 1.0f; d.epilogue = ep;
        CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &d) == RT_FFI_OK);
        float out[2] = { 0.0f, 0.0f };
        dl_buf(st, d.out_h, out, sizeof(out));
        CHECK(isnan(out[0]) && isnan(out[1]));
        CHECK(alien_ml_ffi_free(st, d.out_h) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, d.offsets_h) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, d.w_h) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, d.x_h) == RT_FFI_OK);
    }
    printf("[PASS] CPU P1.5 Grouped GEMM epilogues propagate NaN (none/relu/silu/gelu, ReLU matches GPU max.NaN.f32)\n");
}

static void test_validation_errors(RtFfiState *st) {
    CHECK(alien_ml_ffi_wgmma_prepare(NULL) == RT_FFI_E_CLOSED);
    CHECK(alien_ml_ffi_wgmma_prepare(st) == RT_FFI_OK);
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, NULL) == RT_FFI_E_INVAL);
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, NULL) == RT_FFI_E_INVAL);

    int32_t offs[3] = { 0, 1, 2 };
    uint64_t hq = up_zeros(st, RT_FFI_BF16, 2 * 2 * 64, 2);
    uint64_t hout = up_zeros(st, RT_FFI_BF16, 2 * 2 * 64, 2);
    uint64_t hu8 = up_zeros(st, RT_FFI_U8, 2 * 2 * 64, 1);
    uint64_t hcu = up_buf(st, RT_FFI_I32, offs, 3);
    uint64_t hlse = up_zeros(st, RT_FFI_F32, 4, 4);

    RtFfiWgmmaJaggedAttnDesc ad;
    memset(&ad, 0, sizeof(ad));
    ad.q_h = hq; ad.k_h = hq; ad.v_h = hq; /* read-only inputs MAY alias! */
    ad.cu_q_h = hcu; ad.cu_k_h = hcu;      /* cu_q == cu_k MAY alias! */
    ad.out_h = hout; ad.lse_h = hlse;
    ad.B = 2; ad.total_q = 2; ad.total_k = 2; ad.max_q = 1;
    ad.H = 2; ad.H_kv = 2; ad.head_dim = 64;
    ad.mode = RT_FFI_WGMMA_ATTN_SOFTMAX_FULL;
    ad.eff_scale = 0.125f; ad.out_scale = 1.0f;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_OK);

    /* reserved non-zero */
    ad.reserved0 = 1;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.reserved0 = 0;
    ad.reserved1 = 1;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.reserved1 = 0;

    /* invalid head_dim, mode, GQA, scales */
    ad.head_dim = 96;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.head_dim = 64;
    ad.mode = 4;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.mode = 0;
    ad.H = 3; ad.H_kv = 2;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.H = 2; ad.H_kv = 2;
    ad.eff_scale = NAN;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.eff_scale = 0.125f;
    ad.out_scale = INFINITY;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.out_scale = 1.0f;

    /* overflow & grid limit */
    ad.B = INT64_MAX;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.B = 2;
    ad.max_q = 65536LL * 64LL;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.max_q = 1;

    /* BF16 -> U8 rejected */
    ad.out_h = hu8;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_DTYPE);
    ad.out_h = hout;

    /* writable output aliasing rejected */
    ad.out_h = hq;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_INVAL);
    ad.out_h = hout;

    /* stale handle */
    ad.q_h = 99999999ULL;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_STALE);
    ad.q_h = hq;

    /* Grouped GEMM validation */
    uint64_t gx = up_zeros(st, RT_FFI_BF16, 2 * 4, 2);
    uint64_t gw = up_zeros(st, RT_FFI_BF16, 2 * 4 * 4, 2);
    uint64_t go = up_zeros(st, RT_FFI_BF16, 2 * 4, 2);
    uint64_t go_u8 = up_zeros(st, RT_FFI_U8, 2 * 4, 1);

    RtFfiWgmmaGroupedGemmDesc gd;
    memset(&gd, 0, sizeof(gd));
    gd.x_h = gx; gd.w_h = gw; gd.offsets_h = hcu; gd.out_h = go;
    gd.G = 2; gd.total_M = 2; gd.K = 4; gd.N = 4;
    gd.ab_scale = 1.0f; gd.out_inv_scale = 1.0f; gd.epilogue = RT_FFI_WGMMA_EP_NONE;
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &gd) == RT_FFI_OK);

    gd.reserved = 1;
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &gd) == RT_FFI_E_INVAL);
    gd.reserved = 0;
    gd.epilogue = 4;
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &gd) == RT_FFI_E_INVAL);
    gd.epilogue = 0;
    gd.out_h = go_u8; /* BF16 -> U8 rejected */
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &gd) == RT_FFI_E_DTYPE);
    gd.out_h = gx; /* out aliases x rejected */
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &gd) == RT_FFI_E_INVAL);
    gd.out_h = go;
    gd.G = INT64_MAX;
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &gd) == RT_FFI_E_INVAL);
    gd.G = 2;

    /* B == 0 / G == 0 validated no-ops */
    uint64_t h0_bf16 = up_zeros(st, RT_FFI_BF16, 0, 2);
    int32_t off0[1] = { 0 };
    uint64_t hcu0 = up_buf(st, RT_FFI_I32, off0, 1);
    ad.q_h = h0_bf16; ad.k_h = h0_bf16; ad.v_h = h0_bf16; ad.out_h = h0_bf16; ad.lse_h = 0;
    ad.cu_q_h = hcu0; ad.cu_k_h = hcu0;
    ad.B = 0; ad.total_q = 0; ad.total_k = 0; ad.max_q = 0;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_OK);
    gd.x_h = h0_bf16; gd.w_h = h0_bf16; gd.offsets_h = hcu0; gd.out_h = h0_bf16;
    gd.G = 0; gd.total_M = 0; gd.K = 0; gd.N = 0;
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &gd) == RT_FFI_OK);

    uint64_t all_h[] = { hq, hout, hu8, hcu, hlse, gx, gw, go, go_u8, h0_bf16, hcu0 };
    for (size_t i = 0; i < sizeof(all_h) / sizeof(all_h[0]); ++i) {
        CHECK(alien_ml_ffi_free(st, all_h[i]) == RT_FFI_OK);
    }
    int64_t active = -1;
    CHECK(alien_ml_ffi_stats(st, &active, NULL, NULL) == RT_FFI_OK && active == 0);
    printf("[PASS] Validation, aliasing, overflow, dtype, empty-shape, and zero-leak checks\n");
}

static int file_count_substr(const char *path, const char *needle) {
    FILE *f = fopen(path, "r");
    if (!f) return 0;
    char line[512];
    int n = 0;
    while (fgets(line, sizeof(line), f)) {
        if (strstr(line, needle) != NULL) n++;
    }
    fclose(f);
    return n;
}

/* 4. Mock CUDA: verify all 51 PTX symbols across sm_80, sm_89/sm_100, and sm_90a gating,
 *    plus strict CUDA Graph capture safety (0 syncs, 0 module loads, 0 allocs during capture). */
static void run_mock_arch_scenario(const char *mock_cuda_path, const char *cc_maj, const char *cc_min,
                                   const char *enable_90a, bool expect_90a, const char *label) {
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda_path, 1);
    setenv("ALIEN_ML_MOCK_CC_MAJOR", cc_maj, 1);
    setenv("ALIEN_ML_MOCK_CC_MINOR", cc_min, 1);
    if (enable_90a) setenv("ALIEN_ML_ENABLE_SM90A_WGMMA", enable_90a, 1);
    else unsetenv("ALIEN_ML_ENABLE_SM90A_WGMMA");

    char cu_log[256];
    snprintf(cu_log, sizeof(cu_log), "/tmp/test_wgmma_cu_%ld.log", (long)getpid());
    unlink(cu_log);

    RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 2);
    CHECK(st != NULL && alien_ml_ffi_gpu_is_cuda(st) == 1);

    int32_t offs[3] = { 0, 32, 64 };
    uint64_t hq = up_zeros(st, RT_FFI_BF16, 64 * 2 * 128, 2);
    uint64_t hk = up_zeros(st, RT_FFI_BF16, 64 * 2 * 128, 2);
    uint64_t hv = up_zeros(st, RT_FFI_BF16, 64 * 2 * 128, 2);
    uint64_t ho = up_zeros(st, RT_FFI_BF16, 64 * 2 * 128, 2);
    uint64_t hlse = up_zeros(st, RT_FFI_F32, 2 * 64, 4);
    uint64_t hcu = up_buf(st, RT_FFI_I32, offs, 3);
    uint64_t hx = up_zeros(st, RT_FFI_U8, 64 * 64, 1);
    uint64_t hw = up_zeros(st, RT_FFI_U8, 2 * 128 * 64, 1);
    uint64_t hgo = up_zeros(st, RT_FFI_BF16, 64 * 128, 2);
    uint64_t hbias = up_zeros(st, RT_FFI_F32, 2 * 128, 4);
    uint64_t halpha = up_zeros(st, RT_FFI_F32, 2, 4);

    RtFfiWgmmaJaggedAttnDesc ad;
    memset(&ad, 0, sizeof(ad));
    ad.q_h = hq; ad.k_h = hk; ad.v_h = hv;
    ad.cu_q_h = hcu; ad.cu_k_h = hcu;
    ad.out_h = ho; ad.lse_h = hlse;
    ad.B = 2; ad.total_q = 64; ad.total_k = 64; ad.max_q = 32;
    ad.H = 2; ad.H_kv = 2; ad.head_dim = 128;
    ad.mode = RT_FFI_WGMMA_ATTN_SOFTMAX_CAUSAL;
    ad.eff_scale = 0.088388f; ad.out_scale = 1.0f;

    RtFfiWgmmaGroupedGemmDesc gd;
    memset(&gd, 0, sizeof(gd));
    gd.x_h = hx; gd.w_h = hw; gd.offsets_h = hcu;
    gd.bias_h = hbias; gd.alpha_h = halpha; gd.out_h = hgo;
    gd.G = 2; gd.total_M = 64; gd.K = 64; gd.N = 128;
    gd.ab_scale = 1.0f; gd.out_inv_scale = 1.0f; gd.epilogue = RT_FFI_WGMMA_EP_SILU;

    /* 1a. Unprepared prepare during capture MUST fail closed with 0 module loads & 0 syncs. */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_wgmma_prepare(st) == RT_FFI_E_UNSUPPORTED);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(cu_log, "cuStreamSynchronize") == 0);

    /* 1b. Unprepared jagged_attn_fwd during capture MUST fail closed with 0 module loads & 0 syncs. */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_E_UNSUPPORTED);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(cu_log, "cuStreamSynchronize") == 0);

    /* 1c. Unprepared grouped_gemm during capture MUST fail closed with 0 module loads & 0 syncs. */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &gd) == RT_FFI_E_UNSUPPORTED);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(cu_log, "cuStreamSynchronize") == 0);

    /* 2. Prepare before capture: verifies exact module count (1 fallback, +1 sm_90a iff expect_90a). */
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_wgmma_prepare(st) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == (expect_90a ? 3 : 1));
    CHECK(file_count_substr(cu_log, "cuModuleGetFunction") == (expect_90a ? 38 : 17));

    /* 3. Idempotent prepare MUST NOT unload or reload modules (protects captured graphs from UAF). */
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_wgmma_prepare(st) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(cu_log, "cuModuleUnload") == 0);

    /* 4. Capture both P1 Jagged Attn and P1.5 Grouped GEMM in one CUDA Graph: 0 syncs, 0 allocs, 0 loads! */
    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    unlink(cu_log);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_OK);
    CHECK(alien_ml_ffi_wgmma_grouped_gemm(st, &gd) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
    CHECK(file_count_substr(cu_log, "cuModuleLoadDataEx") == 0);
    CHECK(file_count_substr(cu_log, "cuMemAlloc_v2") == 0);
    CHECK(file_count_substr(cu_log, "cuMemFree_v2") == 0);
    CHECK(file_count_substr(cu_log, "cuStreamSynchronize") == 0);
    CHECK(file_count_substr(cu_log, "cuCtxSynchronize") == 0);
    CHECK(file_count_substr(cu_log, "cuLaunchKernel") == 2);
    /* Expect 3 TMA encodes (Q,K,V) + 3 TMA encodes (X,W,O) = 6 iff sm_90a is active, else 0! */
    CHECK(file_count_substr(cu_log, "cuTensorMapEncodeTiled") == (expect_90a ? 6 : 0));

    int32_t gid = -1;
    CHECK(alien_ml_ffi_cgraph_end(st, &gid) == RT_FFI_OK && gid >= 0);
    CHECK(alien_ml_ffi_cgraph_launch_ex(st, gid, 1, 2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_cgraph_free(st, gid) == RT_FFI_OK);

    /* 5. Eager dispatch across D=64, 192, 256 (including dynamic smem > 48 KiB on D=256) and K=0 / total_k=0. */
    const int dims[3] = { 64, 192, 256 };
    for (int di = 0; di < 3; ++di) {
        int hd = dims[di];
        uint64_t dq = up_zeros(st, RT_FFI_U8, 4 * 2 * hd, 1);
        uint64_t dk = up_zeros(st, RT_FFI_U8, 4 * 2 * hd, 1);
        uint64_t dv = up_zeros(st, RT_FFI_U8, 4 * 2 * hd, 1);
        uint64_t d_out = up_zeros(st, RT_FFI_U8, 4 * 2 * hd, 1);
        int32_t o2[3] = { 0, 2, 4 };
        uint64_t dcu = up_buf(st, RT_FFI_I32, o2, 3);
        RtFfiWgmmaJaggedAttnDesc dd;
        memset(&dd, 0, sizeof(dd));
        dd.q_h = dq; dd.k_h = dk; dd.v_h = dv;
        dd.cu_q_h = dcu; dd.cu_k_h = dcu; dd.out_h = d_out;
        dd.B = 2; dd.total_q = 4; dd.total_k = 4; dd.max_q = 2;
        dd.H = 2; dd.H_kv = 2; dd.head_dim = hd;
        dd.mode = RT_FFI_WGMMA_ATTN_HSTU_CAUSAL;
        dd.eff_scale = 0.1f; dd.out_scale = 0.5f;
        CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &dd) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, dq) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, dk) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, dv) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, d_out) == RT_FFI_OK);
        CHECK(alien_ml_ffi_free(st, dcu) == RT_FFI_OK);
    }

    uint64_t all_h[] = { hq, hk, hv, ho, hlse, hcu, hx, hw, hgo, hbias, halpha };
    for (size_t i = 0; i < sizeof(all_h) / sizeof(all_h[0]); ++i) {
        CHECK(alien_ml_ffi_free(st, all_h[i]) == RT_FFI_OK);
    }
    /* Tear down the healthy session first so loaded mock WGMMA modules unload cleanly (0 LSan leaks). */
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);

    /* 6. Capture-query fault poisons session (never misreported as ERR_CAPTURE). */
    RtFfiState *st_p = alien_ml_ffi_gpu_create("cuda", 0, 2);
    CHECK(st_p != NULL && alien_ml_ffi_gpu_is_cuda(st_p) == 1);
    setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st_p, &ad) == RT_FFI_E_POISONED);
    CHECK(strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL);
    unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");
    CHECK(alien_ml_ffi_destroy(st_p) == RT_FFI_OK);
    unlink(cu_log);
    unsetenv("ALIEN_ML_MOCK_CC_MAJOR");
    unsetenv("ALIEN_ML_MOCK_CC_MINOR");
    unsetenv("ALIEN_ML_ENABLE_SM90A_WGMMA");
    unsetenv("ALIEN_ML_CUDA_LIB");
    unsetenv("ALIEN_ML_ALLOW_MOCK");
    printf("[PASS] Mock CUDA %s (expect_90a=%d, capture-safe, 0 syncs/allocs/loads)\n",
           label, expect_90a ? 1 : 0);
}

/* Regression: Softmax NaN scores must propagate NaN to LSE (never mask as -INFINITY). */
static void test_cpu_jagged_attn_nan_lse(RtFfiState *st) {
    uint16_t q[64], k[64], v[64], o[64];
    for (int i = 0; i < 64; ++i) {
        q[i] = 0x3f80u;
        k[i] = 0x3f80u;
        v[i] = 0x3f80u;
        o[i] = 0u;
    }
    q[0] = 0x7fc0u; /* BF16 qNaN */
    int32_t cu[2] = { 0, 1 };
    float lse[1] = { 0.0f };
    uint64_t hq = up_buf(st, RT_FFI_BF16, q, 64);
    uint64_t hk = up_buf(st, RT_FFI_BF16, k, 64);
    uint64_t hv = up_buf(st, RT_FFI_BF16, v, 64);
    uint64_t hcu = up_buf(st, RT_FFI_I32, cu, 2);
    uint64_t ho = up_buf(st, RT_FFI_BF16, o, 64);
    uint64_t hlse = up_buf(st, RT_FFI_F32, lse, 1);

    RtFfiWgmmaJaggedAttnDesc d;
    memset(&d, 0, sizeof(d));
    d.q_h = hq; d.k_h = hk; d.v_h = hv;
    d.cu_q_h = hcu; d.cu_k_h = hcu; d.out_h = ho; d.lse_h = hlse;
    d.B = 1; d.total_q = 1; d.total_k = 1; d.max_q = 1;
    d.H = 1; d.H_kv = 1; d.head_dim = 64;
    d.mode = RT_FFI_WGMMA_ATTN_SOFTMAX_FULL;
    d.eff_scale = 0.125f; d.out_scale = 1.0f;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &d) == RT_FFI_OK);
    dl_buf(st, hlse, lse, sizeof(lse));
    CHECK(isnan(lse[0]));

    /* Regression: all -Inf visible scores (e.g. bf16 -Inf query) must match GPU mask sentinel (out=0, lse=-Inf). */
    for (int i = 0; i < 64; ++i) {
        q[i] = 0u;
        k[i] = 0u;
        v[i] = 0x3f80u;
        o[i] = 0x4110u; /* non-zero sentinel */
    }
    q[0] = 0xff80u; /* BF16 -Inf */
    k[0] = 0x3f80u; /* BF16 +1.0 */
    lse[0] = 1.0f;
    uint64_t hq2 = up_buf(st, RT_FFI_BF16, q, 64);
    uint64_t hk2 = up_buf(st, RT_FFI_BF16, k, 64);
    uint64_t hv2 = up_buf(st, RT_FFI_BF16, v, 64);
    uint64_t ho2 = up_buf(st, RT_FFI_BF16, o, 64);
    uint64_t hlse2 = up_buf(st, RT_FFI_F32, lse, 1);
    d.q_h = hq2; d.k_h = hk2; d.v_h = hv2; d.out_h = ho2; d.lse_h = hlse2;
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &d) == RT_FFI_OK);
    dl_buf(st, ho2, o, sizeof(o));
    dl_buf(st, hlse2, lse, sizeof(lse));
    CHECK(isinf(lse[0]) && lse[0] < 0.0f);
    for (int i = 0; i < 64; ++i) CHECK(bf16_to_f32(o[i]) == 0.0f);

    CHECK(alien_ml_ffi_free(st, hq2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hk2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hv2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, ho2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hlse2) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hq) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hk) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hv) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hcu) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, ho) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, hlse) == RT_FFI_OK);
}

/* Regression: destroying a session with live captured WGMMA CUDA Graphs must destroy
 * graphs (cuGraphExecDestroy) BEFORE unloading PTX modules (cuModuleUnload). */
static void test_mock_live_graph_teardown_order(const char *mock_cuda_path) {
    char cu_log[256];
    snprintf(cu_log, sizeof(cu_log), "/tmp/test_wgmma_teardown_%ld.log", (long)getpid());
    unlink(cu_log);
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda_path, 1);
    setenv("ALIEN_ML_MOCK_CC_MAJOR", "8", 1);
    setenv("ALIEN_ML_MOCK_CC_MINOR", "0", 1);
    unsetenv("ALIEN_ML_ENABLE_SM90A_WGMMA");

    RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
    CHECK(st != NULL);
    CHECK(alien_ml_ffi_wgmma_prepare(st) == RT_FFI_OK);
    uint64_t hq = up_zeros(st, RT_FFI_BF16, 64, 2);
    uint64_t hk = up_zeros(st, RT_FFI_BF16, 64, 2);
    uint64_t hv = up_zeros(st, RT_FFI_BF16, 64, 2);
    uint64_t ho = up_zeros(st, RT_FFI_BF16, 64, 2);
    int32_t cu[2] = { 0, 1 };
    uint64_t hcu = up_buf(st, RT_FFI_I32, cu, 2);

    RtFfiWgmmaJaggedAttnDesc ad;
    memset(&ad, 0, sizeof(ad));
    ad.q_h = hq; ad.k_h = hk; ad.v_h = hv;
    ad.cu_q_h = hcu; ad.cu_k_h = hcu; ad.out_h = ho;
    ad.B = 1; ad.total_q = 1; ad.total_k = 1; ad.max_q = 1;
    ad.H = 1; ad.H_kv = 1; ad.head_dim = 64;
    ad.mode = RT_FFI_WGMMA_ATTN_SOFTMAX_FULL;
    ad.eff_scale = 0.125f; ad.out_scale = 1.0f;

    CHECK(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK);
    CHECK(alien_ml_ffi_wgmma_jagged_attn_fwd(st, &ad) == RT_FFI_OK);
    int32_t gid = -1;
    CHECK(alien_ml_ffi_cgraph_end(st, &gid) == RT_FFI_OK && gid >= 0);

    /* Intentionally destroy session without calling alien_ml_ffi_cgraph_free first. */
    setenv("ALIEN_ML_MOCK_CUDA_LOG", cu_log, 1);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CUDA_LOG");

    FILE *f = fopen(cu_log, "r");
    CHECK(f != NULL);
    int first_unload = -1, last_gdest = -1, idx = 0;
    char line[256];
    while (fgets(line, sizeof(line), f)) {
        idx++;
        if (strstr(line, "cuModuleUnload") && first_unload < 0) first_unload = idx;
        if (strstr(line, "cuGraphExecDestroy")) last_gdest = idx;
    }
    fclose(f);
    unlink(cu_log);
    CHECK(last_gdest > 0 && first_unload > 0 && last_gdest < first_unload);

    unsetenv("ALIEN_ML_MOCK_CC_MAJOR");
    unsetenv("ALIEN_ML_MOCK_CC_MINOR");
    unsetenv("ALIEN_ML_CUDA_LIB");
    unsetenv("ALIEN_ML_ALLOW_MOCK");
    printf("[PASS] Mock CUDA live-graph teardown destroys graphs before unloading WGMMA modules\n");
}

/* Regression: rt_cuda_sm90a_dense_bshd_attn_fwd must reject int64 overflow, r_nwork >= 2^31,
 * non-finite scale, and misaligned out/lse/norm pointers BEFORE calling TMA encoding. */
static int g_dense_tmap_calls = 0;
static CUresult fake_tmap_encode(
    void *m, int dt, uint32_t rank, void *addr,
    const uint64_t *gdim, const uint64_t *gstr, const uint32_t *box, const uint32_t *estr,
    int il, int swz, int l2, int oob) {
    (void)m; (void)dt; (void)rank; (void)addr; (void)gdim; (void)gstr;
    (void)box; (void)estr; (void)il; (void)swz; (void)l2; (void)oob;
    g_dense_tmap_calls++;
    return RT_SM90_CUDA_EINVAL; /* stop right after proving host guards passed */
}

static void test_dense_bshd_attn_host_guards(void) {
    RtState st;
    RtSm90WgmmaState ws;
    memset(&st, 0, sizeof(st));
    memset(&ws, 0, sizeof(ws));
    ws.initialized = true;
    ws.has_sm90a = true;
    ws.num_sms = 132;
    ws.fn_tmap_encode = fake_tmap_encode;

    CUdeviceptr q = 0x10000ULL, k = 0x20000ULL, v = 0x30000ULL;
    CUdeviceptr out = 0x40000ULL, lse = 0x50000ULL, norm = 0x60000ULL;

    /* 1. nwork = B * H * qt128 = 1024 * 256 * 16384 = 2^32 (wraps r_nwork to 0 on base!) */
    g_dense_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            1024, 2097152, 128, 256, 1, 0.08838835f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(g_dense_tmap_calls == 0);

    /* 1b. Reachable r_nwork wrap: H = H_kv = 256, Sq = 2^31-1 -> nwork = 256 * 2^24 = 2^32 (HEAD^ accepted it; case 1 is
     * already rejected by the B*Sq bound on both sides), and the nwork = 2^31 - 128 boundary must still reach TMA. */
    g_dense_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            1, 2147483647LL, 128, 256, 256, 0.08838835f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            2, 1073741823LL, 128, 128, 128, 0.08838835f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(g_dense_tmap_calls == 0);
    (void)rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            1, 2147483520LL, 128, 128, 128, 0.08838835f, 0);
    CHECK(g_dense_tmap_calls == 1);

    /* 1c. Each int32 product bound on its own: B*Sq = 2^31 and B*Sk = 2^31 with everything else valid. */
    g_dense_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            1, 2147483648LL, 128, 1, 1, 0.08838835f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            1, 128, 2147483648LL, 1, 1, 0.08838835f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(g_dense_tmap_calls == 0);

    /* 2. B * Sq signed int64 overflow UB on base */
    g_dense_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            10000000000LL, 10000000000LL, 128, 1, 1, 0.08838835f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(g_dense_tmap_calls == 0);

    /* 3. Non-finite eff_scale (NaN / +Inf) */
    g_dense_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            1, 128, 128, 8, 1, NAN, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            1, 128, 128, 8, 1, INFINITY, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(g_dense_tmap_calls == 0);

    /* 4. Misaligned out (odd), lse (2B), norm (4B, needs 8B for st.global.cs.v2.f32) */
    g_dense_tmap_calls = 0;
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out + 1, lse, norm,
                                            1, 128, 128, 8, 1, 0.08838835f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse + 2, norm,
                                            1, 128, 128, 8, 1, 0.08838835f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm + 4,
                                            1, 128, 128, 8, 1, 0.08838835f, 0) == RT_SM90_CUDA_INELIGIBLE);
    CHECK(g_dense_tmap_calls == 0);

    /* 5. Valid control reaches TMA encoding */
    g_dense_tmap_calls = 0;
    (void)rt_cuda_sm90a_dense_bshd_attn_fwd(&st, &ws, q, k, v, out, lse, norm,
                                            1, 128, 128, 8, 1, 0.08838835f, 0);
    CHECK(g_dense_tmap_calls == 1);
    printf("[PASS] rt_cuda_sm90a_dense_bshd_attn_fwd host guards (nwork wrap, int64 ovf, scale, align)\n");
}

/* Regression: FP8_LT_GEMM & FP8_QUANT_BF16 daemon RPCs must reject scale aliasing and distinct-handle
 * byte-range overlap (e.g. external DLPack slots aliasing the same device address). */
/* Sends one daemon FP8 RPC line; true when it is rejected with ERR_INVALID_ARG (reject) or passes validation (!reject). */
static bool fp8_rpc_expect(RtFfiState *st, const char *cmd, int id, bool reject) {
    char resp[512], want[64];
    uint64_t out_n = 0;
    if (alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) != RT_FFI_OK) return false;
    resp[out_n] = '\0';
    snprintf(want, sizeof(want), "ERR %d 0 ERR_INVALID_ARG", id);
    return reject ? strstr(resp, want) != NULL : strstr(resp, "ERR_INVALID_ARG") == NULL;
}

/* Wraps numel elements at dev_ptr as a distinct external DLPack handle (a view that may alias another slot's bytes). */
static uint64_t fp8_view(RtFfiState *st, int32_t dt, uint64_t dev_ptr, int64_t numel) {
    uint64_t h = 0;
    CHECK(alien_ml_dlpack_wrap_cuda(st, dt, dev_ptr, numel, &h) == RT_FFI_OK);
    return h;
}

static void test_mock_fp8_rpc_aliasing(const char *mock_cuda_path) {
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda_path, 1);
    setenv("ALIEN_ML_MOCK_CC_MAJOR", "9", 1);
    setenv("ALIEN_ML_MOCK_CC_MINOR", "0", 1);

    RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
    CHECK(st != NULL);

    uint64_t h_a = up_zeros(st, RT_FFI_U8, 512, 1);
    uint64_t h_b = up_zeros(st, RT_FFI_U8, 256, 1);
    uint64_t h_d_f32 = up_zeros(st, RT_FFI_F32, 256, 4);
    uint64_t h_sc = up_zeros(st, RT_FFI_F32, 1, 4);
    uint64_t h_bf = up_zeros(st, RT_FFI_BF16, 64, 2);

    RtFfiTensorView va, vb, vbf, vsc;
    CHECK(alien_ml_ffi_tensor_view(st, h_a, &va) == RT_FFI_OK);
    CHECK(alien_ml_ffi_tensor_view(st, h_b, &vb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_tensor_view(st, h_bf, &vbf) == RT_FFI_OK);
    CHECK(alien_ml_ffi_tensor_view(st, h_sc, &vsc) == RT_FFI_OK);

    /* Distinct DLPack handles aliasing h_a, h_bf, and h_sc by device byte range. */
    uint64_t h_d_alias_a = 0, h_u8_alias_bf = 0, h_u8_alias_sc = 0;
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_U8, va.dev_ptr, 256, &h_d_alias_a) == RT_FFI_OK);
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_U8, vbf.dev_ptr, 64, &h_u8_alias_bf) == RT_FFI_OK);
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_U8, vsc.dev_ptr, 64, &h_u8_alias_sc) == RT_FFI_OK);

    char cmd[256], resp[512];
    uint64_t out_n = 0;

    /* 1. FP8_LT_GEMM: d handle == scale_a handle (must reject ERR_INVALID_ARG) */
    snprintf(cmd, sizeof(cmd), "V1 1 FP8_LT_GEMM %llu %llu %llu %llu %llu 16 16 16 0",
             (unsigned long long)h_a, (unsigned long long)h_b, (unsigned long long)h_d_f32,
             (unsigned long long)h_d_f32, (unsigned long long)h_sc);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 1 0 ERR_INVALID_ARG") != NULL);

    /* 2. FP8_LT_GEMM: distinct DLPack handle d overlapping a (must reject ERR_INVALID_ARG) */
    snprintf(cmd, sizeof(cmd), "V1 2 FP8_LT_GEMM %llu %llu %llu %llu %llu 16 16 16 0",
             (unsigned long long)h_a, (unsigned long long)h_b, (unsigned long long)h_d_alias_a,
             (unsigned long long)h_sc, (unsigned long long)h_sc);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 2 0 ERR_INVALID_ARG") != NULL);

    /* 3. FP8_QUANT_BF16: distinct DLPack handle dst overlapping src (must reject ERR_INVALID_ARG) */
    snprintf(cmd, sizeof(cmd), "V1 3 FP8_QUANT_BF16 %llu %llu 0 8 8",
             (unsigned long long)h_bf, (unsigned long long)h_u8_alias_bf);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 3 0 ERR_INVALID_ARG") != NULL);

    /* 4. FP8_QUANT_BF16: distinct DLPack handle dst overlapping scale_inv (must reject ERR_INVALID_ARG) */
    snprintf(cmd, sizeof(cmd), "V1 4 FP8_QUANT_BF16 %llu %llu %llu 8 8",
             (unsigned long long)h_bf, (unsigned long long)h_u8_alias_sc, (unsigned long long)h_sc);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 4 0 ERR_INVALID_ARG") != NULL);

    /* 5-8. FP8_LT_GEMM: every output range check on its own (d vs b; a 1x1 d that is exactly scale_a's / scale_b's 4 bytes through
     * a distinct handle), and an
     * output that only touches the end of a (exactly adjacent, no overlap) must stay accepted. a holds 512 bytes and the GEMM
     * reads only its first M*K = 256, so that adjacent window is memory the test owns: it can never be another live operand
     * (with a 256-byte a, the mock's malloc-backed cuMemAlloc can place b right after a, and case 8 then overlaps b). */
    RtFfiTensorView vb2;
    CHECK(alien_ml_ffi_tensor_view(st, h_b, &vb2) == RT_FFI_OK);
    uint64_t h_d_alias_b = 0, h_d_f32_alias_sc = 0, h_d_adj_a = 0;
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_U8, vb2.dev_ptr, 256, &h_d_alias_b) == RT_FFI_OK);
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_F32, vsc.dev_ptr, 1, &h_d_f32_alias_sc) == RT_FFI_OK);
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_U8, va.dev_ptr + 256u, 256, &h_d_adj_a) == RT_FFI_OK);
    snprintf(cmd, sizeof(cmd), "V1 5 FP8_LT_GEMM %llu %llu %llu 0 0 16 16 16 0",
             (unsigned long long)h_a, (unsigned long long)h_b, (unsigned long long)h_d_alias_b);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 5 0 ERR_INVALID_ARG") != NULL);
    snprintf(cmd, sizeof(cmd), "V1 6 FP8_LT_GEMM %llu %llu %llu %llu 0 1 1 16 0",
             (unsigned long long)h_a, (unsigned long long)h_b, (unsigned long long)h_d_f32_alias_sc, (unsigned long long)h_sc);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 6 0 ERR_INVALID_ARG") != NULL);
    snprintf(cmd, sizeof(cmd), "V1 7 FP8_LT_GEMM %llu %llu %llu 0 %llu 1 1 16 0",
             (unsigned long long)h_a, (unsigned long long)h_b, (unsigned long long)h_d_f32_alias_sc, (unsigned long long)h_sc);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 7 0 ERR_INVALID_ARG") != NULL);
    snprintf(cmd, sizeof(cmd), "V1 8 FP8_LT_GEMM %llu %llu %llu 0 0 16 16 16 0",
             (unsigned long long)h_a, (unsigned long long)h_b, (unsigned long long)h_d_adj_a);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR_INVALID_ARG") == NULL);
    CHECK(alien_ml_ffi_free(st, h_d_adj_a) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_d_f32_alias_sc) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_d_alias_b) == RT_FFI_OK);

    /* 9-12. The afb6ade40 RPCs FP8_SWIGLU_BF16 / FP8_RESIDUAL_RMSNORM_BF16 must reject the same distinct-handle output aliasing,
     * while an exact distinct-handle alias of xsum onto x (the in-place residual the same-slot check allows) stays accepted. */
    uint64_t h_bf2 = up_zeros(st, RT_FFI_BF16, 64, 2), h_w = up_zeros(st, RT_FFI_BF16, 8, 2), h_y8 = up_zeros(st, RT_FFI_U8, 64, 1);
    RtFfiTensorView vw;
    CHECK(alien_ml_ffi_tensor_view(st, h_w, &vw) == RT_FFI_OK);
    uint64_t h_bf_alias_w = 0, h_bf_alias_x = 0;
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_BF16, vw.dev_ptr, 8, &h_bf_alias_w) == RT_FFI_OK);
    CHECK(alien_ml_dlpack_wrap_cuda(st, RT_FFI_BF16, vbf.dev_ptr, 64, &h_bf_alias_x) == RT_FFI_OK);
    snprintf(cmd, sizeof(cmd), "V1 9 FP8_SWIGLU_BF16 %llu %llu %llu 1 8 8",
             (unsigned long long)h_bf, (unsigned long long)h_bf2, (unsigned long long)h_u8_alias_bf);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 9 0 ERR_INVALID_ARG") != NULL);
    snprintf(cmd, sizeof(cmd), "V1 10 FP8_RESIDUAL_RMSNORM_BF16 %llu 0 %llu 0 %llu 1 8 1e-6",
             (unsigned long long)h_bf, (unsigned long long)h_w, (unsigned long long)h_u8_alias_bf);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 10 0 ERR_INVALID_ARG") != NULL);
    snprintf(cmd, sizeof(cmd), "V1 11 FP8_RESIDUAL_RMSNORM_BF16 %llu %llu %llu %llu %llu 1 8 1e-6",
             (unsigned long long)h_bf, (unsigned long long)h_bf2, (unsigned long long)h_w,
             (unsigned long long)h_bf_alias_w, (unsigned long long)h_y8);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 11 0 ERR_INVALID_ARG") != NULL);
    snprintf(cmd, sizeof(cmd), "V1 12 FP8_RESIDUAL_RMSNORM_BF16 %llu %llu %llu %llu %llu 1 8 1e-6",
             (unsigned long long)h_bf, (unsigned long long)h_bf2, (unsigned long long)h_w,
             (unsigned long long)h_bf_alias_x, (unsigned long long)h_y8);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR_INVALID_ARG") == NULL);
    CHECK(alien_ml_ffi_free(st, h_bf_alias_x) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_bf_alias_w) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_y8) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_w) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_bf2) == RT_FFI_OK);

    /* 13-30. Each FP8_RESIDUAL_RMSNORM_BF16 / FP8_SWIGLU_BF16 byte-range check on its own (rows 1, cols 8: 16-byte bf16 rows, an
     * 8-byte u8 y): y vs w / r / xsum, xsum partially over x / r, the byte extents of x / w / gate and the element offsets of
     * x / r / w / xsum / gate / up / y; exactly adjacent outputs and an exact distinct-handle xsum == r alias must stay accepted. */
    uint64_t h_xb = up_zeros(st, RT_FFI_BF16, 64, 2), h_rb = up_zeros(st, RT_FFI_BF16, 64, 2);
    uint64_t h_wb = up_zeros(st, RT_FFI_BF16, 64, 2), h_sb = up_zeros(st, RT_FFI_BF16, 64, 2);
    uint64_t h_yb = up_zeros(st, RT_FFI_U8, 64, 1);
    RtFfiTensorView vxb, vrb, vwb, vsb;
    CHECK(alien_ml_ffi_tensor_view(st, h_xb, &vxb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_tensor_view(st, h_rb, &vrb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_tensor_view(st, h_wb, &vwb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_tensor_view(st, h_sb, &vsb) == RT_FFI_OK);
    uint64_t hv[14] = {
        fp8_view(st, RT_FFI_U8, vwb.dev_ptr, 8),         fp8_view(st, RT_FFI_U8, vrb.dev_ptr, 8),
        fp8_view(st, RT_FFI_U8, vsb.dev_ptr, 8),         fp8_view(st, RT_FFI_BF16, vxb.dev_ptr + 2u, 8),
        fp8_view(st, RT_FFI_BF16, vrb.dev_ptr + 2u, 8),  fp8_view(st, RT_FFI_BF16, vrb.dev_ptr, 8),
        fp8_view(st, RT_FFI_U8, vxb.dev_ptr + 8u, 8),    fp8_view(st, RT_FFI_BF16, vwb.dev_ptr + 8u, 8),
        fp8_view(st, RT_FFI_U8, vxb.dev_ptr, 8),         fp8_view(st, RT_FFI_U8, vxb.dev_ptr, 64),
        fp8_view(st, RT_FFI_U8, vrb.dev_ptr + 20u, 8),   fp8_view(st, RT_FFI_U8, vwb.dev_ptr + 20u, 8),
        fp8_view(st, RT_FFI_U8, vsb.dev_ptr + 20u, 8),   fp8_view(st, RT_FFI_U8, vxb.dev_ptr + 20u, 8) };
    /* {id, x, x_off, r, r_off, w, w_off, xsum, xsum_off, y, y_off, reject}: hv[0..2] = y over w / r / xsum; hv[3..5] = xsum at
     * x + 1, r + 1 and exactly r; hv[6] = y over the second half of x; hv[7] = xsum over the second half of w; hv[8] = y just
     * before x + 4; hv[9] = y base for y_off 16 (right after x); hv[10..12] = bytes 20..27 of r / w / xsum (inside them at +4
     * elements only when offsets scale by 2). */
    const struct {
        int id; uint64_t x; int xo; uint64_t r; int ro; uint64_t w; int wo; uint64_t s; int so; uint64_t y; int yo; bool rej;
    } rm[] = {
        {13, h_xb, 0, h_rb, 0, h_wb, 0, h_sb, 0, hv[0], 0, true},  {14, h_xb, 0, h_rb, 0, h_wb, 0, h_sb, 0, hv[1], 0, true},
        {15, h_xb, 0, h_rb, 0, h_wb, 0, h_sb, 0, hv[2], 0, true},  {16, h_xb, 0, h_rb, 0, h_wb, 0, hv[3], 0, h_yb, 0, true},
        {17, h_xb, 0, h_rb, 0, h_wb, 0, hv[4], 0, h_yb, 0, true},  {18, h_xb, 0, h_rb, 0, h_wb, 0, hv[5], 0, h_yb, 0, false},
        {19, h_xb, 0, h_rb, 0, h_wb, 0, h_sb, 0, hv[6], 0, true},  {20, h_xb, 0, h_rb, 0, h_wb, 0, hv[7], 0, h_yb, 0, true},
        {21, h_xb, 4, h_rb, 0, h_wb, 0, h_sb, 0, hv[8], 0, false}, {22, h_xb, 0, h_rb, 0, h_wb, 0, h_sb, 0, hv[9], 16, false},
        {23, h_xb, 0, h_rb, 4, h_wb, 0, h_sb, 0, hv[10], 0, true}, {24, h_xb, 0, h_rb, 0, h_wb, 4, h_sb, 0, hv[11], 0, true},
        {25, h_xb, 0, h_rb, 0, h_wb, 0, h_sb, 4, hv[12], 0, true} };
    for (size_t i = 0; i < sizeof(rm) / sizeof(rm[0]); ++i) {
        snprintf(cmd, sizeof(cmd), "V1 %d FP8_RESIDUAL_RMSNORM_BF16 %llu+%d %llu+%d %llu+%d %llu+%d %llu+%d 1 8 1e-6", rm[i].id,
                 (unsigned long long)rm[i].x, rm[i].xo, (unsigned long long)rm[i].r, rm[i].ro, (unsigned long long)rm[i].w,
                 rm[i].wo, (unsigned long long)rm[i].s, rm[i].so, (unsigned long long)rm[i].y, rm[i].yo);
        if (!fp8_rpc_expect(st, cmd, rm[i].id, rm[i].rej)) {
            fprintf(stderr, "FAIL FP8_RESIDUAL_RMSNORM_BF16 case %d (want %s): %s\n", rm[i].id,
                    rm[i].rej ? "reject" : "accept", cmd);
            exit(1);
        }
    }
    /* {id, gate, gate_off, up, up_off, y, y_off, reject}: y over up; y over the second half of gate; gate / up at +4 elements;
     * y right after gate (y_off 16, exactly adjacent: accepted). */
    const struct { int id; uint64_t g; int go; uint64_t u; int uo; uint64_t y; int yo; bool rej; } sw[] = {
        {26, h_xb, 0, h_rb, 0, hv[1], 0, true},  {27, h_xb, 0, h_rb, 0, hv[6], 0, true},  {28, h_xb, 4, h_rb, 0, hv[13], 0, true},
        {29, h_xb, 0, h_rb, 4, hv[10], 0, true}, {30, h_xb, 0, h_rb, 0, hv[9], 16, false} };
    for (size_t i = 0; i < sizeof(sw) / sizeof(sw[0]); ++i) {
        snprintf(cmd, sizeof(cmd), "V1 %d FP8_SWIGLU_BF16 %llu+%d %llu+%d %llu+%d 1 8 8", sw[i].id, (unsigned long long)sw[i].g,
                 sw[i].go, (unsigned long long)sw[i].u, sw[i].uo, (unsigned long long)sw[i].y, sw[i].yo);
        if (!fp8_rpc_expect(st, cmd, sw[i].id, sw[i].rej)) {
            fprintf(stderr, "FAIL FP8_SWIGLU_BF16 case %d (want %s): %s\n", sw[i].id, sw[i].rej ? "reject" : "accept", cmd);
            exit(1);
        }
    }
    for (size_t i = 0; i < sizeof(hv) / sizeof(hv[0]); ++i) CHECK(alien_ml_ffi_free(st, hv[i]) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_yb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_sb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_wb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_rb) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_xb) == RT_FFI_OK);

    CHECK(alien_ml_ffi_free(st, h_u8_alias_sc) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_u8_alias_bf) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_d_alias_a) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_bf) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_sc) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_d_f32) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_b) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(st, h_a) == RT_FFI_OK);
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);

    unsetenv("ALIEN_ML_MOCK_CC_MAJOR");
    unsetenv("ALIEN_ML_MOCK_CC_MINOR");
    unsetenv("ALIEN_ML_CUDA_LIB");
    unsetenv("ALIEN_ML_ALLOW_MOCK");
    printf("[PASS] Mock CUDA FP8_LT_GEMM, FP8_QUANT_BF16, FP8_SWIGLU_BF16 & FP8_RESIDUAL_RMSNORM_BF16 byte-range & scale aliasing checks\n");
}

/* Regression: FLASH_ATTN_FP8_FWD(bshd) must report ERR_NO_CUDA on CPU sessions and poison on capture-query fault. */
static void test_flash_fp8_bshd_guards(const char *mock_cuda_path) {
    char cmd[256], resp[512];
    uint64_t out_n = 0;

    /* 1. CPU session: must report ERR_NO_CUDA (never ERR_INVALID_ARG). */
    RtFfiState *sc = alien_ml_ffi_gpu_create("cpu", 0, 1);
    CHECK(sc != NULL);
    uint64_t cq = up_zeros(sc, RT_FFI_U8, 128 * 128, 1);
    uint64_t ck = up_zeros(sc, RT_FFI_U8, 128 * 128, 1);
    uint64_t cv = up_zeros(sc, RT_FFI_U8, 128 * 128, 1);
    uint64_t co = up_zeros(sc, RT_FFI_BF16, 128 * 128, 2);
    snprintf(cmd, sizeof(cmd), "V1 1 FLASH_ATTN_FP8_FWD %llu %llu %llu %llu 0 1 1 1 128 128 128 0.088388 1.0 0 bshd",
             (unsigned long long)cq, (unsigned long long)ck, (unsigned long long)cv, (unsigned long long)co);
    CHECK(alien_ml_ffi_rpc(sc, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 1 0 ERR_NO_CUDA") != NULL);
    CHECK(alien_ml_ffi_destroy(sc) == RT_FFI_OK);

    /* 2. Mock CUDA sm_90: aliasing o/q rejected as ERR_INVALID_ARG; Sk<128 or causal Sq!=Sk rejected as ERR_UNSUPPORTED. */
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cuda_path, 1);
    setenv("ALIEN_ML_MOCK_CC_MAJOR", "9", 1);
    setenv("ALIEN_ML_MOCK_CC_MINOR", "0", 1);
    RtFfiState *sg = alien_ml_ffi_gpu_create("cuda", 0, 1);
    CHECK(sg != NULL);
    uint64_t gq = up_zeros(sg, RT_FFI_U8, 256 * 128, 1);
    uint64_t gk = up_zeros(sg, RT_FFI_U8, 256 * 128, 1);
    uint64_t gv = up_zeros(sg, RT_FFI_U8, 256 * 128, 1);
    uint64_t go = up_zeros(sg, RT_FFI_BF16, 256 * 128, 2);
    RtFfiTensorView vq;
    CHECK(alien_ml_ffi_tensor_view(sg, gq, &vq) == RT_FFI_OK);
    uint64_t go_alias_q = 0;
    CHECK(alien_ml_dlpack_wrap_cuda(sg, RT_FFI_BF16, vq.dev_ptr, 128 * 128, &go_alias_q) == RT_FFI_OK);
    snprintf(cmd, sizeof(cmd), "V1 2 FLASH_ATTN_FP8_FWD %llu %llu %llu %llu 0 1 1 1 128 128 128 0.088388 1.0 0 bshd",
             (unsigned long long)gq, (unsigned long long)gk, (unsigned long long)gv, (unsigned long long)go_alias_q);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(sg, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 2 0 ERR_INVALID_ARG") != NULL);
    snprintf(cmd, sizeof(cmd), "V1 3 FLASH_ATTN_FP8_FWD %llu %llu %llu %llu 0 1 1 1 128 64 128 0.088388 1.0 0 bshd",
             (unsigned long long)gq, (unsigned long long)gk, (unsigned long long)gv, (unsigned long long)go);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(sg, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 3 0 ERR_UNSUPPORTED") != NULL);
    snprintf(cmd, sizeof(cmd), "V1 4 FLASH_ATTN_FP8_FWD %llu %llu %llu %llu 0 1 1 1 256 128 128 0.088388 1.0 1 bshd",
             (unsigned long long)gq, (unsigned long long)gk, (unsigned long long)gv, (unsigned long long)go);
    out_n = 0;
    CHECK(alien_ml_ffi_rpc(sg, cmd, strlen(cmd), resp, sizeof(resp) - 1, &out_n) == RT_FFI_OK);
    resp[out_n] = '\0';
    CHECK(strstr(resp, "ERR 4 0 ERR_UNSUPPORTED") != NULL);
    CHECK(alien_ml_ffi_free(sg, go_alias_q) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(sg, gq) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(sg, gk) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(sg, gv) == RT_FFI_OK);
    CHECK(alien_ml_ffi_free(sg, go) == RT_FFI_OK);
    CHECK(alien_ml_ffi_destroy(sg) == RT_FFI_OK);
    unsetenv("ALIEN_ML_MOCK_CC_MAJOR");
    unsetenv("ALIEN_ML_MOCK_CC_MINOR");
    unsetenv("ALIEN_ML_CUDA_LIB");
    unsetenv("ALIEN_ML_ALLOW_MOCK");
    printf("[PASS] FLASH_ATTN_FP8_FWD(bshd) CPU ERR_NO_CUDA & mock-CUDA guards\n");
}

int main(int argc, char **argv) {
    RtFfiState *st = alien_ml_ffi_create("cpu", 2);
    CHECK(st != NULL);
    test_cpu_jagged_attn(st);
    test_cpu_jagged_attn_nan_lse(st);
    test_cpu_grouped_gemm(st);
    test_cpu_grouped_gemm_relu_nan(st);
    test_validation_errors(st);
    test_dense_bshd_attn_host_guards();
    CHECK(alien_ml_ffi_destroy(st) == RT_FFI_OK);

    if (argc >= 2 && argv[1][0] != '\0') {
        run_mock_arch_scenario(argv[1], "8", "0", NULL, false, "sm_80 Ampere fallback");
        run_mock_arch_scenario(argv[1], "8", "9", "1",  false, "sm_89 Ada fallback (ignores ENABLE_SM90A)");
        run_mock_arch_scenario(argv[1], "10", "0", "1", false, "cc=10.0 Blackwell -> sm_89 fallback (never sm_90a)");
        run_mock_arch_scenario(argv[1], "9", "0", NULL, true,  "cc=9.0 Hopper default -> sm_90a WGMMA+TMA");
        run_mock_arch_scenario(argv[1], "9", "0", "0",  false, "cc=9.0 Hopper + ENABLE_SM90A=0 -> sm_89 fallback");
        run_mock_arch_scenario(argv[1], "9", "0", "1",  true,  "cc=9.0 Hopper + ENABLE_SM90A=1 -> sm_90a WGMMA+TMA");
        test_mock_live_graph_teardown_order(argv[1]);
        test_mock_fp8_rpc_aliasing(argv[1]);
        test_flash_fp8_bshd_guards(argv[1]);
    } else {
        printf("[SKIP] Mock CUDA WGMMA checks: no mock_libcuda.so argument provided\n");
    }
    printf("[PASS] test_rt_sm90a_wgmma ALL PASSED\n");
    return 0;
}
