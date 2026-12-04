/* White-box C11 regressions for SIMD paths and the floating-point environment. */
#pragma STDC FENV_ACCESS ON

#define main rt_cli_main
#include "../../ext/ml/alien_ml_rt.c"
#undef main
#include <assert.h>
#include <fenv.h>
#include <float.h>

static RtState state;
static char errcode[64], errbuf[256];
static uint64_t output;

/* Return the result data without transferring ownership of its slot. */
static float *output_data(void) {
    return state.slots[rt_handle_slot(output)].host_ptr;
}

/* Q4 prefill must not overflow while scaling individual weights. */
static void check_q4(void) {
    const char *modes[] = {"q4_g32", "q4_g64", "q4_g128"};
    for (int mode = 0; mode < 3; ++mode) {
        const int k = 32 << mode;
        float activations[4 * 128];
        uint8_t weights[5 * 64];
        float scales[5] = {1e38f, 1e38f, 1e38f, 1e38f, 1e38f};
        for (int i = 0; i < 4 * k; ++i) activations[i] = 0.125f;
        memset(weights, 0x88, sizeof(weights));
        for (int j = 0; j < 5; ++j) weights[j * k / 2] = 0x80;
        RtSlot a = {.dtype = DT_F32, .numel = 4 * k, .host_ptr = activations};
        RtSlot w = {.dtype = DT_U8, .numel = 5 * k / 2, .host_ptr = weights};
        RtSlot s = {.dtype = DT_F32, .numel = 5, .host_ptr = scales};
        assert(rt_op_qgemm(&state, modes[mode], &a, &w, &s, 4, 5, k,
                           &output, errcode, errbuf, sizeof(errbuf)));
        for (int i = 0; i < 20; ++i) assert(output_data()[i] == -1e38f);
        rt_free_slot_idx(&state, rt_handle_slot(output));
    }
}

/* Exercise subnormal weights and thread-dependent dispatch to four-head tiles. */
static void check_paged(void) {
    const int32_t block[] = {1};
    const int32_t q_len[] = {1};
    for (int test = 0; test < 5; ++test) {
        const int d = test == 1 ? 128 : 64;
        int32_t seq_len[] = {test == 1 ? 2 : test == 2 ? 4 : 16};
        float q[4 * 128] = {0}, k[2 * 16 * 128] = {0}, v[2 * 16 * 128] = {0};
        float *keys = k + 16 * d, *vals = v + 16 * d;
        for (int h = 0; h < 4; ++h) q[h * d] = 1.0f;
        if (test == 0) {
            keys[0] = -90.0f;
            vals[0] = FLT_MAX / 2.0f;
        } else if (test == 1) {
            for (int i = 0; i < 4 * d; ++i) q[i] = 1.0f;
            keys[0] = 1e10f; keys[64] = -1e10f; keys[96] = 1.0f;
            vals[0] = 1.0f;
        } else if (test == 2) {
            vals[0] = 1.0f; vals[d] = 1e10f; vals[2 * d] = -1e10f; vals[3 * d] = 2.0f;
        } else {
            for (int i = 0; i < 16; ++i) { keys[i * d] = -INFINITY; vals[i * d] = 6.0f; }
            if (test == 4) keys[2 * d] = NAN;
        }
        RtSlot qs = {.dtype = DT_F32, .numel = 4 * d, .host_ptr = q};
        RtSlot ks = {.dtype = DT_F32, .numel = 32 * d, .host_ptr = k,
                     .is_kv_pool = true, .kv_meta = {2, 1, 16, d}};
        RtSlot vs = ks; vs.host_ptr = v;
        RtSlot bt = {.dtype = DT_I32, .numel = 1, .host_ptr = (void *)block};
        RtSlot ql = {.dtype = DT_I32, .numel = 1, .host_ptr = (void *)q_len};
        RtSlot sl = {.dtype = DT_I32, .numel = 1, .host_ptr = seq_len};
        float first[4 * 128];
        for (int threads = 1; threads <= 4; threads += 3) {
            state.pool.nthreads = threads;
            assert(rt_op_paged_attn(&state, &qs, &ks, &vs, &bt, &ql, &sl, 1, 4, 1, 1, 0, 1.0f,
                                    &output, errcode, errbuf, sizeof(errbuf)));
            float *o = output_data();
            for (int h = 0; h < 4; ++h) {
                if (test == 0) assert(fabsf(o[h*d] - expf(-90.0f) * vals[0] / 15.0f) < 1e-8f);
                if (test == 1) assert(fabsf(o[h*d] - 0.7310586f) < 1e-6f);
                if (test == 3) assert(o[h*d] == 6.0f);
                if (test == 4) assert(isnan(o[h*d]));
            }
            if (threads == 1) memcpy(first, o, (size_t)4 * d * sizeof(float));
            else for (int i = 0; i < 4 * d; ++i) assert(isnan(first[i]) ? isnan(o[i]) : first[i] == o[i]);
            rt_free_slot_idx(&state, rt_handle_slot(output));
        }
    }
}

static uint64_t rng_state = 0x243F6A8885A308D3ull;

/* Deterministic xorshift64 stream shared by the randomized checks. */
static uint64_t rng_next(void) {
    rng_state ^= rng_state << 13; rng_state ^= rng_state >> 7; rng_state ^= rng_state << 17;
    return rng_state;
}

/* Signed values spanning 2^-8..2^8, with occasional 2^24 magnitudes that expose summation order. */
static float rng_wide(void) {
    uint64_t r = rng_next();
    float v = (float)((r >> 11) & 0xFFFFFF) / 8388608.0f - 1.0f;
    int e = (int)((r >> 40) % 17) - 8;
    return ldexpf(v, ((r >> 59) == 0) ? 24 : e);
}

/* Runs one QGEMM with the given worker count and returns a heap copy of the result. */
static float *qgemm_copy(const char *mode, float *a, uint8_t *w, int64_t wn, float *s, int64_t sn,
                         int64_t m, int64_t n, int64_t k, int threads) {
    RtSlot as = {.dtype = DT_F32, .numel = m * k, .host_ptr = a};
    RtSlot ws = {.dtype = DT_U8, .numel = wn, .host_ptr = w};
    RtSlot ss = {.dtype = DT_F32, .numel = sn, .host_ptr = s};
    state.pool.nthreads = threads;
    assert(rt_op_qgemm(&state, mode, &as, &ws, &ss, m, n, k, &output, errcode, errbuf, sizeof(errbuf)));
    float *copy = malloc((size_t)(m * n) * sizeof(float));
    assert(copy);
    memcpy(copy, output_data(), (size_t)(m * n) * sizeof(float));
    rt_free_slot_idx(&state, rt_handle_slot(output));
    return copy;
}

/* Columns are split per thread, so the 4-column tile and leftover columns must sum in one order.
 * In rev-3 R26's case 2^24 + 1 - 2^24 gave 1 or 0 depending on ALIEN_ML_THREADS. */
static void check_qgemm_threads(void) {
    enum { M = 4, N = 5, K = 2048 };
    static float a[M * K];
    static uint8_t w[N * K / 2];
    static float s[N * K / 64];
    for (int r = 0; r < M; ++r) {
        a[r * K] = 0x1p24f; a[r * K + 1] = 1.0f; a[r * K + 32] = -0x1p24f;
    }
    memset(w, 0x99, sizeof(w));
    for (int i = 0; i < N * K / 64; ++i) s[i] = 1.0f;
    float *first = qgemm_copy("q4_g64", a, w, N * K / 2, s, N * K / 64, M, N, K, 1);
    for (int r = 0; r < M; ++r)
        for (int j = 1; j < N; ++j) assert(first[r * N + j] == first[r * N]);
    for (int threads = 2; threads <= 4; ++threads) {
        float *o = qgemm_copy("q4_g64", a, w, N * K / 2, s, N * K / 64, M, N, K, threads);
        assert(memcmp(o, first, sizeof(float) * M * N) == 0);
        free(o);
    }
    free(first);

    const char *modes[] = {"q8_0", "q4_g32", "q4_g64", "q4_g128"};
    const int64_t groups[] = {0, 32, 64, 128};
    for (int mode = 0; mode < 4; ++mode) {
        for (int trial = 0; trial < 6; ++trial) {
            int64_t gsz = groups[mode];
            int64_t m = 1 + trial + (trial > 3 ? 3 : 0), n = 5 + 7 * trial;
            int64_t k = gsz ? gsz * (2 + 3 * trial) : 37 + 61 * trial;
            while (m * n * k < 32768) k += gsz ? gsz : 37;
            int64_t wn = gsz ? n * (k / 2) : n * k, sn = gsz ? n * (k / gsz) : n;
            float *av = malloc((size_t)(m * k) * sizeof(float)), *sv = malloc((size_t)sn * sizeof(float));
            uint8_t *wv = malloc((size_t)wn);
            assert(av && sv && wv);
            for (int64_t i = 0; i < m * k; ++i) av[i] = rng_wide();
            for (int64_t i = 0; i < wn; ++i) wv[i] = (uint8_t)(rng_next() >> 56);
            for (int64_t i = 0; i < sn; ++i) sv[i] = fabsf(rng_wide()) + 0x1p-8f;
            float *ref = qgemm_copy(modes[mode], av, wv, wn, sv, sn, m, n, k, 1);
            for (int threads = 2; threads <= 4; ++threads) {
                float *o = qgemm_copy(modes[mode], av, wv, wn, sv, sn, m, n, k, threads);
                assert(memcmp(o, ref, (size_t)(m * n) * sizeof(float)) == 0);
                free(o);
            }
            free(ref); free(av); free(sv); free(wv);
        }
    }
    state.pool.nthreads = 4;
}

/* Every GEMV column must match the unsplit call however the columns are partitioned,
 * whether or not the compiler contracts a * b + c (this file is built without -ffp-contract=off). */
static void check_gemv_split(void) {
    enum { MAXN = 300, MAXK = 300 };
    static float A[MAXK], B[MAXN * MAXK], whole[MAXN], parts[MAXN];
    for (int trial = 0; trial < 60; ++trial) {
        bool trans = (trial & 1) != 0;
        int64_t N = 1 + (int64_t)((trial * 37) % MAXN), K = 1 + (int64_t)((trial * 53 + 11) % MAXK);
        for (int64_t i = 0; i < K; ++i) A[i] = rng_wide();
        for (int64_t i = 0; i < N * K; ++i) B[i] = rng_wide();
        rt_gemv_f32_nrange(A, B, whole, N, K, trans, 0, N);
        for (int64_t c0 = 0, step = 1 + trial % 23; c0 < N; c0 += step) {
            int64_t c1 = c0 + step < N ? c0 + step : N;
            rt_gemv_f32_nrange(A, B, parts, N, K, trans, c0, c1);
        }
        assert(memcmp(whole, parts, (size_t)N * sizeof(float)) == 0);
    }

    /* Inactive SIMD tail lanes must not evaluate Infinity * 0. */
    float av = INFINITY, bv[3] = {1.0f, 2.0f, 3.0f}, cv[3];
    feclearexcept(FE_ALL_EXCEPT);
    rt_gemv_f32_nrange(&av, bv, cv, 3, 1, false, 0, 3);
    assert(isinf(cv[0]) && isinf(cv[1]) && isinf(cv[2]) && !fetestexcept(FE_INVALID));
}

#if defined(__AVX512F__)
/* Transposed GEMV must agree across scalar-column tails and four-column tiles. */
static void check_gemv(void) {
    enum { N = 65, K = 2049 };
    static float a[K], b[N * K];
    for (int i = 0; i < K; ++i) a[i] = 1.0f;
    for (int j = 0; j < N; ++j) {
        b[j * K] = 0x1p24f; b[j * K + 16] = 1.0f; b[j * K + 32] = -0x1p24f;
    }
    RtSlot as = {.dtype = DT_F32, .numel = K, .host_ptr = a};
    RtSlot bs = {.dtype = DT_F32, .numel = N * K, .host_ptr = b};
    assert(rt_op_gemm(&state, &as, &bs, 1, N, K, false, true,
                      &output, errcode, errbuf, sizeof(errbuf)));
    for (int j = 0; j < N; ++j) assert(output_data()[j] == 1.0f);
    rt_free_slot_idx(&state, rt_handle_slot(output));
}
#endif

/* Keep normal ISA dispatch enabled and require real worker threads. */
int main(void) {
    assert(setenv("ALIEN_ML_THREADS", "4", 1) == 0);
    assert(setenv("ALIEN_ML_QGEMM_IMPL", "auto", 1) == 0);
    rt_pool_init(&state.pool);
    assert(state.pool.nthreads == 4);
    check_q4();
    check_paged();
    check_qgemm_threads();
    check_gemv_split();
#if defined(__AVX512F__)
    check_gemv();
#endif
    rt_pool_destroy(&state.pool);
    rt_host_pool_drain(&state);
    return 0;
}
