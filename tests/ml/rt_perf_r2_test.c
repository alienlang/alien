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

    /* Inactive AVX-512 tail lanes must not evaluate Infinity * 0. */
    float av = INFINITY, bv = 1.0f, cv;
    feclearexcept(FE_ALL_EXCEPT);
    rt_gemv_f32_nrange(&av, &bv, &cv, 1, 1, false, 0, 1);
    assert(isinf(cv) && !fetestexcept(FE_INVALID));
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
#if defined(__AVX512F__)
    check_gemv();
#endif
    rt_pool_destroy(&state.pool);
    rt_host_pool_drain(&state);
    return 0;
}
