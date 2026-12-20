/* GPU-free CPU whitebox & mock-CUDA host test suite for ext/ml/hopper (Hopper sm_90a Batch 1).
 * Compiles verbatim ext/ml/hopper/h100_batch1_api.cu under clang++ ASan+UBSan+float-cast-overflow+LSan
 * and executes verbatim production kernels end-to-end via CPU CTA/Warp emulation. */
#include "h100_batch1_api.cu"

#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>

extern "C" {
void h100_emul_flash_decode_f16_dense(dim3, dim3, void **, size_t);
void h100_emul_flash_decode_bf16_dense(dim3, dim3, void **, size_t);
void h100_emul_flash_decode_bf16_paged(dim3, dim3, void **, size_t);
void h100_emul_flash_decode_reduce_bf16(dim3, dim3, void **, size_t);
void h100_emul_flash_decode_reduce_fp16(dim3, dim3, void **, size_t);
void h100_emul_kvq_write_i8(dim3, dim3, void **, size_t);
void h100_emul_kvq_write_fp8(dim3, dim3, void **, size_t);
void h100_emul_kvq_decode_i8(dim3, dim3, void **, size_t);
void h100_emul_kvq_decode_fp8(dim3, dim3, void **, size_t);
void h100_emul_fp8_amax(dim3, dim3, void **, size_t);
void h100_emul_fp8_quant_tensor(dim3, dim3, void **, size_t);
void h100_emul_fp8_dequant(dim3, dim3, void **, size_t);
void h100_emul_fp8_transpose_dual(dim3, dim3, void **, size_t);
void h100_emul_fp8_transpose_only(dim3, dim3, void **, size_t);
void h100_emul_qkv_rope_fwd_128_qkn_save(dim3, dim3, void **, size_t);
void h100_emul_qkv_rope_bwd_128_qkn(dim3, dim3, void **, size_t);
void h100_emul_qkv_rope_fwd_256_qkn_save(dim3, dim3, void **, size_t);
void h100_emul_qkv_rope_bwd_256_qkn(dim3, dim3, void **, size_t);
void h100_emul_qkv_rope_dw_tree(dim3, dim3, void **, size_t);
void h100_emul_swiglu_fwd_0_bias(dim3, dim3, void **, size_t);
void h100_emul_swiglu_bwd_0_nobias(dim3, dim3, void **, size_t);
void h100_emul_swiglu_bwd_0_bias_s1(dim3, dim3, void **, size_t);
void h100_emul_swiglu_dbias_s2(dim3, dim3, void **, size_t);
void h100_emul_act_fwd_bwd(int act, float g, float u, float dy, float *dg_out, float *du_out);
float h100_emul_act_fwd_prod(int act, float g, float u);
void h100_emul_swizzle_tile(int64_t linear, int num_m, int num_n, int *bm, int *bn);
int h100_emul_wgmma_producer_needs_wait(int *issued, int stages);
}

static int g_failures = 0;

#define CHECK(cond, fmt, ...) do { \
    if (!(cond)) { \
        fprintf(stderr, "[FAIL] %s:%d: " fmt "\n", __FILE__, __LINE__, ##__VA_ARGS__); \
        ++g_failures; \
    } \
} while (0)

template <typename T>
struct AlignedBuf {
    T *ptr = nullptr;
    size_t n = 0;
    explicit AlignedBuf(size_t count, size_t align = 64) : n(count) {
        size_t bytes = ((count * sizeof(T) + align - 1) / align) * align;
        if (bytes == 0) bytes = align;
        ptr = reinterpret_cast<T *>(aligned_alloc(align, bytes));
        if (!ptr) abort();
        memset(ptr, 0, bytes);
    }
    ~AlignedBuf() { free(ptr); }
    AlignedBuf(const AlignedBuf &) = delete;
    AlignedBuf &operator=(const AlignedBuf &) = delete;
};

static inline uint16_t bf16_bits(float f) { return __bfloat16_as_ushort(__float2bfloat16_rn(f)); }
static inline float bf16_to_f(uint16_t u) { __nv_bfloat16 b{u}; return __bfloat162float(b); }

static void register_all_emulators() {
    h100_mock_register_kernel((const void *)k_h100_flash_decode_tc2w_splitk<true, false>, h100_emul_flash_decode_f16_dense);
    h100_mock_register_kernel((const void *)k_h100_flash_decode_tc2w_splitk<false, false>, h100_emul_flash_decode_bf16_dense);
    h100_mock_register_kernel((const void *)k_h100_flash_decode_tc2w_splitk<false, true>, h100_emul_flash_decode_bf16_paged);
    h100_mock_register_kernel((const void *)k_h100_flash_decode_reduce<false>, h100_emul_flash_decode_reduce_bf16);
    h100_mock_register_kernel((const void *)k_h100_flash_decode_reduce<true>, h100_emul_flash_decode_reduce_fp16);
    h100_mock_register_kernel((const void *)k_h100_kvq_write_paged<false>, h100_emul_kvq_write_i8);
    h100_mock_register_kernel((const void *)k_h100_kvq_write_paged<true>, h100_emul_kvq_write_fp8);
    h100_mock_register_kernel((const void *)k_h100_kvq_decode_tc2w_splitk<false>, h100_emul_kvq_decode_i8);
    h100_mock_register_kernel((const void *)k_h100_kvq_decode_tc2w_splitk<true>, h100_emul_kvq_decode_fp8);
    h100_mock_register_kernel((const void *)k_h100_fp8_amax_bf16, h100_emul_fp8_amax);
    h100_mock_register_kernel((const void *)k_h100_fp8_quant_tensor_bf16, h100_emul_fp8_quant_tensor);
    h100_mock_register_kernel((const void *)k_h100_fp8_dequant_bf16, h100_emul_fp8_dequant);
    h100_mock_register_kernel((const void *)k_h100_fp8_quant_transpose_bf16<true>, h100_emul_fp8_transpose_dual);
    h100_mock_register_kernel((const void *)k_h100_fp8_quant_transpose_bf16<false>, h100_emul_fp8_transpose_only);
    h100_mock_register_kernel((const void *)k_h100_fused_qkv_rope_fwd_bf16<128, true, true>, h100_emul_qkv_rope_fwd_128_qkn_save);
    h100_mock_register_kernel((const void *)k_h100_fused_qkv_rope_bwd_bf16<128, true>, h100_emul_qkv_rope_bwd_128_qkn);
    h100_mock_register_kernel((const void *)k_h100_fused_qkv_rope_fwd_bf16<256, true, true>, h100_emul_qkv_rope_fwd_256_qkn_save);
    h100_mock_register_kernel((const void *)k_h100_fused_qkv_rope_bwd_bf16<256, true>, h100_emul_qkv_rope_bwd_256_qkn);
    h100_mock_register_kernel((const void *)k_h100_qkv_rope_dw_tree_step, h100_emul_qkv_rope_dw_tree);
    h100_mock_register_kernel((const void *)k_h100_fused_swiglu_fwd_bf16<0, true>, h100_emul_swiglu_fwd_0_bias);
    h100_mock_register_kernel((const void *)k_h100_fused_swiglu_bwd_nobias_bf16<0>, h100_emul_swiglu_bwd_0_nobias);
    h100_mock_register_kernel((const void *)k_h100_fused_swiglu_bwd_bias_s1_bf16<0>, h100_emul_swiglu_bwd_0_bias_s1);
    h100_mock_register_kernel((const void *)k_h100_fused_swiglu_dbias_s2_bf16, h100_emul_swiglu_dbias_s2);
}

/* KV-Quant Decode numerical edge cases: subnormal, large, negative, and +Inf V_scales, plus large ks*scale. */
static void test_kvq_decode_numerical_edges() {
    h100_mock_reset();
    const int B = 1, Hq = 1, Hkv = 1, D = 128, max_blocks = 1, num_pages = 1, S = 1;
    AlignedBuf<uint16_t> Q(D), O(D);
    AlignedBuf<uint8_t> Kc(16 * D), Vc(16 * D);
    AlignedBuf<float> Ks(16), Vs(16), po(S * D), pl(S * 2);
    AlignedBuf<int32_t> bt(1), cl(1);
    bt.ptr[0] = 0;

    /* 1a: Subnormal positive V_scales (1e-40f) with partial page (Tkv=7 -> padding slots 7..15 have 0.0f) */
    cl.ptr[0] = 7;
    for (int d = 0; d < D; ++d) Q.ptr[d] = bf16_bits(0.0f);
    memset(Kc.ptr, 0, 16 * D);
    memset(Vc.ptr, 0, 16 * D);
    for (int t = 0; t < 7; ++t) {
        Ks.ptr[t] = 1.0f;
        Vs.ptr[t] = 1.0e-40f; /* subnormal FP32: (0.5*inv_l)/vs_max overflows to +Inf! */
        for (int d = 0; d < D; ++d) Vc.ptr[t * D + d] = (uint8_t)(int8_t)100;
    }
    for (int d = 0; d < D; ++d) O.ptr[d] = bf16_bits(NAN);
    int rc = alien_h100_kvq_decode(Q.ptr, Kc.ptr, Vc.ptr, Ks.ptr, Vs.ptr, bt.ptr, cl.ptr,
                                   O.ptr, po.ptr, pl.ptr, B, Hq, Hkv, max_blocks, num_pages, S, 1.0f, 0, nullptr);
    CHECK(rc == cudaSuccess, "kvq_1a subnormal V_scales rc=%d", rc);
    float o1a = bf16_to_f(O.ptr[0]);
    CHECK(std::isfinite(o1a) && fabsf(o1a - 1.0e-38f) <= 2.0e-40f,
          "kvq subnormal V_scales=1e-40f produced %g (expected ~1e-38, not NaN/Inf)", o1a);

    /* 1b: Large finite V_scales (2.5e38f > FLT_MAX/2) with v_cache[0]=1, v_cache[1]=0 */
    cl.ptr[0] = 1;
    memset(Vc.ptr, 0, 16 * D);
    Vc.ptr[0] = 1; /* dim 0 -> true V = 2.5e38f; dim 1 -> true V = 0.0f */
    Vs.ptr[0] = 2.5e38f;
    for (int d = 0; d < D; ++d) O.ptr[d] = bf16_bits(NAN);
    rc = alien_h100_kvq_decode(Q.ptr, Kc.ptr, Vc.ptr, Ks.ptr, Vs.ptr, bt.ptr, cl.ptr,
                               O.ptr, po.ptr, pl.ptr, B, Hq, Hkv, max_blocks, num_pages, S, 1.0f, 0, nullptr);
    CHECK(rc == cudaSuccess, "kvq_1b huge V_scales rc=%d", rc);
    float o1b_0 = bf16_to_f(O.ptr[0]);
    float o1b_1 = bf16_to_f(O.ptr[1]);
    CHECK(std::isfinite(o1b_0) && fabsf(o1b_0 - 2.5e38f) / 2.5e38f < 0.02f,
          "kvq huge V_scales dim0=%g (expected ~2.5e38, not +Inf)", o1b_0);
    CHECK(std::isfinite(o1b_1) && o1b_1 == 0.0f,
          "kvq huge V_scales dim1=%g (expected 0.0, not NaN from 0*Inf)", o1b_1);

    /* 1c: Negative V_scales (-1.0f) with v_cache=10 -> true V = -10.0f (must not be zeroed!) */
    cl.ptr[0] = 1;
    memset(Vc.ptr, 0, 16 * D);
    for (int d = 0; d < D; ++d) Vc.ptr[d] = 10;
    Vs.ptr[0] = -1.0f;
    for (int d = 0; d < D; ++d) O.ptr[d] = bf16_bits(NAN);
    rc = alien_h100_kvq_decode(Q.ptr, Kc.ptr, Vc.ptr, Ks.ptr, Vs.ptr, bt.ptr, cl.ptr,
                               O.ptr, po.ptr, pl.ptr, B, Hq, Hkv, max_blocks, num_pages, S, 1.0f, 0, nullptr);
    CHECK(rc == cudaSuccess, "kvq_1c negative V_scales rc=%d", rc);
    float o1c = bf16_to_f(O.ptr[0]);
    CHECK(std::isfinite(o1c) && fabsf(o1c - (-10.0f)) < 0.1f,
          "kvq negative V_scales produced %g (expected -10.0, not 0.0)", o1c);

    /* 1d: Combined |ks * scale| > 1e20 while |ks| <= 1e20 && |scale| <= 1e20 (ks=2^64, scale=2^64).
     * Q = [2^64, 2^-126, 2^64], K0 = [1, 1, -1], K1 = [0..0], V0 = 1, V1 = 0 -> true logit0 = 4.0! */
    cl.ptr[0] = 2;
    for (int d = 0; d < D; ++d) Q.ptr[d] = bf16_bits(0.0f);
    Q.ptr[0] = bf16_bits(ldexpf(1.0f, 64));
    Q.ptr[1] = bf16_bits(ldexpf(1.0f, -126));
    Q.ptr[2] = bf16_bits(ldexpf(1.0f, 64));
    memset(Kc.ptr, 0, 16 * D);
    Kc.ptr[0] = (uint8_t)(int8_t)1;
    Kc.ptr[1] = (uint8_t)(int8_t)1;
    Kc.ptr[2] = (uint8_t)(int8_t)-1;
    memset(Vc.ptr, 0, 16 * D);
    for (int d = 0; d < D; ++d) Vc.ptr[d] = 1;
    Ks.ptr[0] = ldexpf(1.0f, 64); /* 1.84e19 <= 1e20 */
    Ks.ptr[1] = 1.0f;
    Vs.ptr[0] = 1.0f;
    Vs.ptr[1] = 1.0f;
    for (int d = 0; d < D; ++d) O.ptr[d] = bf16_bits(NAN);
    pl.ptr[0] = NAN;
    rc = alien_h100_kvq_decode(Q.ptr, Kc.ptr, Vc.ptr, Ks.ptr, Vs.ptr, bt.ptr, cl.ptr,
                               O.ptr, po.ptr, pl.ptr, B, Hq, Hkv, max_blocks, num_pages, S,
                               ldexpf(1.0f, 64), 0, nullptr);
    CHECK(rc == cudaSuccess, "kvq_1d combined ks*scale rc=%d", rc);
    float o1d = bf16_to_f(O.ptr[0]);
    float exp_o1d = 1.0f / (1.0f + expf(-4.0f));
    CHECK(fabsf(pl.ptr[0] - 4.0f) < 0.01f && fabsf(o1d - exp_o1d) < 0.02f,
          "kvq combined ks*scale=2^128 produced m=%g o=%g (expected m=4.0, o=%.4f)",
          pl.ptr[0], o1d, exp_o1d);

    /* 1e: Mixed-sign V_scales (+1.0f, -2.0f) with equal attention weight -> mean(10, -20) = -5.0f */
    cl.ptr[0] = 2;
    for (int d = 0; d < D; ++d) Q.ptr[d] = bf16_bits(0.0f);
    memset(Kc.ptr, 0, 16 * D);
    memset(Vc.ptr, 0, 16 * D);
    for (int d = 0; d < D; ++d) { Vc.ptr[d] = 10; Vc.ptr[D + d] = 10; }
    Ks.ptr[0] = 1.0f; Ks.ptr[1] = 1.0f;
    Vs.ptr[0] = 1.0f; Vs.ptr[1] = -2.0f;
    for (int d = 0; d < D; ++d) O.ptr[d] = bf16_bits(NAN);
    rc = alien_h100_kvq_decode(Q.ptr, Kc.ptr, Vc.ptr, Ks.ptr, Vs.ptr, bt.ptr, cl.ptr,
                               O.ptr, po.ptr, pl.ptr, B, Hq, Hkv, max_blocks, num_pages, S, 1.0f, 0, nullptr);
    CHECK(rc == cudaSuccess, "kvq_1e mixed-sign V_scales rc=%d", rc);
    float o1e = bf16_to_f(O.ptr[0]);
    CHECK(std::isfinite(o1e) && fabsf(o1e - (-5.0f)) < 0.1f,
          "kvq mixed-sign V_scales produced %g (expected -5.0)", o1e);

    /* +Inf V_scales must fail-loud with NaN in part_lse and O */
    cl.ptr[0] = 1;
    Vs.ptr[0] = INFINITY;
    for (int d = 0; d < D; ++d) O.ptr[d] = bf16_bits(1.25f);
    rc = alien_h100_kvq_decode(Q.ptr, Kc.ptr, Vc.ptr, Ks.ptr, Vs.ptr, bt.ptr, cl.ptr,
                               O.ptr, po.ptr, pl.ptr, B, Hq, Hkv, max_blocks, num_pages, S, 1.0f, 0, nullptr);
    CHECK(rc == cudaSuccess && std::isnan(pl.ptr[0]) && std::isnan(bf16_to_f(O.ptr[0])),
          "kvq +Inf V_scales must propagate NaN (pl=%g, o=%g)", pl.ptr[0], bf16_to_f(O.ptr[0]));

    /* 1f: All-zero (+/-0.0f) V_scales page must yield exact 0.0f (not NaN from 0/0) */
    cl.ptr[0] = 2;
    for (int d = 0; d < D; ++d) Q.ptr[d] = bf16_bits(0.0f);
    memset(Kc.ptr, 0, 16 * D);
    memset(Vc.ptr, 0, 16 * D);
    for (int d = 0; d < D; ++d) { Vc.ptr[d] = 10; Vc.ptr[D + d] = 10; }
    Ks.ptr[0] = 1.0f; Ks.ptr[1] = 1.0f;
    Vs.ptr[0] = 0.0f; Vs.ptr[1] = -0.0f;
    for (int d = 0; d < D; ++d) O.ptr[d] = bf16_bits(NAN);
    pl.ptr[0] = NAN;
    rc = alien_h100_kvq_decode(Q.ptr, Kc.ptr, Vc.ptr, Ks.ptr, Vs.ptr, bt.ptr, cl.ptr,
                               O.ptr, po.ptr, pl.ptr, B, Hq, Hkv, max_blocks, num_pages, S, 1.0f, 0, nullptr);
    CHECK(rc == cudaSuccess && std::isfinite(pl.ptr[0]),
          "kvq_1f all-zero V_scales rc=%d pl=%g", rc, pl.ptr[0]);
    for (int d = 0; d < D; ++d) {
        float ov = bf16_to_f(O.ptr[d]);
        CHECK(std::isfinite(ov) && ov == 0.0f,
              "kvq all-zero V_scales dim %d produced %g (expected exact 0.0)", d, ov);
    }

    /* 1g: Two-token FP32 cancellation straddling the 1e20 combined and per-factor scale gates.
     * Q = [2^20, 2^-5, 2^20], K0 = [1, 1, -1], K1 = [1, 0, -1], V0 = +10, V1 = -10.
     * FP32 MMA cancels K0 to 0.0 (giving O = 0.0), while exact FP64 gives dot0 = 2^-5 -> O = +10.0. */
    cl.ptr[0] = 2;
    for (int d = 0; d < D; ++d) Q.ptr[d] = bf16_bits(0.0f);
    Q.ptr[0] = bf16_bits(ldexpf(1.0f, 20));
    Q.ptr[1] = bf16_bits(ldexpf(1.0f, -5));
    Q.ptr[2] = bf16_bits(ldexpf(1.0f, 20));
    memset(Kc.ptr, 0, 16 * D);
    Kc.ptr[0] = (uint8_t)(int8_t)1; Kc.ptr[1] = (uint8_t)(int8_t)1; Kc.ptr[2] = (uint8_t)(int8_t)-1;
    Kc.ptr[D + 0] = (uint8_t)(int8_t)1; Kc.ptr[D + 1] = 0; Kc.ptr[D + 2] = (uint8_t)(int8_t)-1;
    memset(Vc.ptr, 0, 16 * D);
    for (int d = 0; d < D; ++d) {
        Vc.ptr[d] = (uint8_t)(int8_t)10;
        Vc.ptr[D + d] = (uint8_t)(int8_t)-10;
    }
    Vs.ptr[0] = 1.0f; Vs.ptr[1] = 1.0f;
    const float gate_cases[3][2] = {
        { 1.0e12f, 1.0e13f },  /* |ks*scale| = 1e25 > 1e20 while each factor <= 1e20 */
        { 1.0e25f, 1.0e-10f }, /* |ks| = 1e25 > 1e20 while |ks*scale| = 1e15 <= 1e20 */
        { 1.0e-10f, 1.0e25f }  /* |scale| = 1e25 > 1e20 while |ks*scale| = 1e15 <= 1e20 */
    };
    for (int gc = 0; gc < 3; ++gc) {
        Ks.ptr[0] = gate_cases[gc][0];
        Ks.ptr[1] = gate_cases[gc][0];
        for (int d = 0; d < D; ++d) O.ptr[d] = bf16_bits(NAN);
        rc = alien_h100_kvq_decode(Q.ptr, Kc.ptr, Vc.ptr, Ks.ptr, Vs.ptr, bt.ptr, cl.ptr,
                                   O.ptr, po.ptr, pl.ptr, B, Hq, Hkv, max_blocks, num_pages, S,
                                   gate_cases[gc][1], 0, nullptr);
        float og = bf16_to_f(O.ptr[0]);
        CHECK(rc == cudaSuccess && std::isfinite(og) && fabsf(og - 10.0f) < 0.2f,
              "kvq 1e20 gate case %d (ks=%g, scale=%g) got O=%g (expected 10.0)",
              gc, gate_cases[gc][0], gate_cases[gc][1], og);
    }
}

static void rope_qkn_bwd_ref_f64(
    const uint16_t *qkv, const float *cs, const float *sn,
    const uint16_t *wq, const uint16_t *wk, const float *qr, const float *kr,
    const uint16_t *dq, const uint16_t *dk,
    int T, int hq, int hkv, int D,
    std::vector<double> &ref_dqkv, std::vector<double> &ref_dwq, std::vector<double> &ref_dwk) {
    const int htot = hq + 2 * hkv;
    const int D2 = D / 2;
    ref_dqkv.assign((size_t)(T * htot * D), 0.0);
    ref_dwq.assign((size_t)D, 0.0);
    ref_dwk.assign((size_t)D, 0.0);
    for (int t = 0; t < T; ++t) {
        for (int h = 0; h < hq + hkv; ++h) {
            bool is_q = (h < hq);
            int hl = is_q ? h : (h - hq);
            const uint16_t *wp = is_q ? wq : wk;
            const uint16_t *dg = is_q ? dq : dk;
            double rstd = is_q ? (double)qr[hl * T + t] : (double)kr[hl * T + t];
            std::vector<double> &dw_ref = is_q ? ref_dwq : ref_dwk;
            int g_off = (hl * T + t) * D;
            int o_off = (t * htot + h) * D;
            std::vector<double> u0((size_t)D2), u1((size_t)D2), n0((size_t)D2), n1((size_t)D2);
            double dot = 0.0;
            for (int j = 0; j < D2; ++j) {
                double c = (double)cs[t * D2 + j];
                double s = (double)sn[t * D2 + j];
                double a = (double)bf16_to_f(dg[g_off + j]);
                double b = (double)bf16_to_f(dg[g_off + D2 + j]);
                double d0 =  a * c + b * s;
                double d1 = -a * s + b * c;
                double x0 = (double)bf16_to_f(qkv[o_off + j]);
                double x1 = (double)bf16_to_f(qkv[o_off + D2 + j]);
                n0[(size_t)j] = x0 * rstd;
                n1[(size_t)j] = x1 * rstd;
                dw_ref[(size_t)j] += d0 * n0[(size_t)j];
                dw_ref[(size_t)(D2 + j)] += d1 * n1[(size_t)j];
                u0[(size_t)j] = d0 * (double)bf16_to_f(wp[j]);
                u1[(size_t)j] = d1 * (double)bf16_to_f(wp[D2 + j]);
                dot += u0[(size_t)j] * n0[(size_t)j] + u1[(size_t)j] * n1[(size_t)j];
            }
            double coeff = dot / (double)D;
            for (int j = 0; j < D2; ++j) {
                ref_dqkv[(size_t)(o_off + j)] = (u0[(size_t)j] - n0[(size_t)j] * coeff) * rstd;
                ref_dqkv[(size_t)(o_off + D2 + j)] = (u1[(size_t)j] - n1[(size_t)j] * coeff) * rstd;
            }
        }
    }
}

/* QKV+RoPE backward FP64 RoPE-rotation fallback prevents FP32 overflow into NaN dqkv & dw_q. */
static void test_qkv_rope_bwd_rope_overflow() {
    h100_mock_reset();
    const int T = 1, hq = 1, hkv = 1, D = 128, htot = hq + 2 * hkv;
    int64_t ws = alien_h100_qkv_rope_bwd_workspace_floats(hq, hkv, D);
    AlignedBuf<uint16_t> qkv(T * htot * D), wq(D), wk(D), qo(hq * T * D), ko(hkv * T * D), vo(hkv * T * D);
    AlignedBuf<uint16_t> dq(hq * T * D), dk(hkv * T * D), dv(hkv * T * D);
    AlignedBuf<uint16_t> dqkv(T * htot * D), dwq(D), dwk(D);
    AlignedBuf<float> cs(T * (D / 2)), sn(T * (D / 2)), qr(hq * T), kr(hkv * T), dwp((size_t)ws);

    /* Case 2a: uniform x = 2^64, w = 1, cos = 0.8, sin = 0.6, dq = 3.0e38f (valid BF16!).
     * dy0 = 3e38*(0.8+0.6) = 4.2e38 > FLT_MAX, dy1 = 3e38*(-0.6+0.8) = 0.6e38;
     * mean = 2.4e38; true dx0 = +1.8e38 * 2^-64 = +9.758e18, true dx1 = -9.758e18 (FINITE!). */
    const float xval = ldexpf(1.0f, 64);
    const float dqval = bf16_to_f(bf16_bits(3.0e38f));
    for (int i = 0; i < T * htot * D; ++i) qkv.ptr[i] = bf16_bits(xval);
    for (int d = 0; d < D; ++d) { wq.ptr[d] = bf16_bits(1.0f); wk.ptr[d] = bf16_bits(1.0f); }
    for (int d = 0; d < D / 2; ++d) { cs.ptr[d] = 0.8f; sn.ptr[d] = 0.6f; }
    for (int i = 0; i < D; ++i) {
        dq.ptr[i] = bf16_bits(dqval);
        dk.ptr[i] = bf16_bits(dqval);
        dv.ptr[i] = bf16_bits(1.0f);
    }
    int rc = alien_h100_qkv_rope_fwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr,
                                     qo.ptr, ko.ptr, vo.ptr, qr.ptr, kr.ptr,
                                     T, hq, hkv, D, 1, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2a fwd rc=%d", rc);
    rc = alien_h100_qkv_rope_bwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr, qr.ptr, kr.ptr,
                                 dq.ptr, dk.ptr, dv.ptr, dqkv.ptr, dwq.ptr, dwk.ptr,
                                 dwp.ptr, ws, T, hq, hkv, D, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2a bwd rc=%d", rc);
    double true_dy0 = (double)dqval * 0.8 + (double)dqval * 0.6;
    double true_dy1 = -(double)dqval * 0.6 + (double)dqval * 0.8;
    double mean = 0.5 * (true_dy0 + true_dy1);
    double rstd_d = (double)qr.ptr[0];
    float exp_dx0 = (float)((true_dy0 - mean) * rstd_d);
    float exp_dx1 = (float)((true_dy1 - mean) * rstd_d);
    float got_dx0 = bf16_to_f(dqkv.ptr[0]);
    float got_dx1 = bf16_to_f(dqkv.ptr[64]);
    CHECK(std::isfinite(got_dx0) && fabsf(got_dx0 - exp_dx0) / fabsf(exp_dx0) < 0.03f,
          "qkv bwd RoPE overflow dx0=%g (expected ~%g, not NaN)", got_dx0, exp_dx0);
    CHECK(std::isfinite(got_dx1) && fabsf(got_dx1 - exp_dx1) / fabsf(exp_dx1) < 0.03f,
          "qkv bwd RoPE overflow dx1=%g (expected ~%g, not NaN)", got_dx1, exp_dx1);

    /* Case 2b: sparse x = [2^64, 0, ..., 0] -> zero channels MUST have exact dw_q[1..127] == 0.0f (NOT NaN from +Inf*0)! */
    for (int i = 0; i < T * htot * D; ++i) qkv.ptr[i] = bf16_bits(0.0f);
    qkv.ptr[0] = bf16_bits(xval);     /* Q head 0 dim 0 */
    qkv.ptr[D] = bf16_bits(xval);     /* K head 0 dim 0 */
    rc = alien_h100_qkv_rope_fwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr,
                                 qo.ptr, ko.ptr, vo.ptr, qr.ptr, kr.ptr,
                                 T, hq, hkv, D, 1, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2b fwd rc=%d", rc);
    rc = alien_h100_qkv_rope_bwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr, qr.ptr, kr.ptr,
                                 dq.ptr, dk.ptr, dv.ptr, dqkv.ptr, dwq.ptr, dwk.ptr,
                                 dwp.ptr, ws, T, hq, hkv, D, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2b bwd rc=%d", rc);
    float got_dw1 = bf16_to_f(dwq.ptr[1]);
    float got_dx_z = bf16_to_f(dqkv.ptr[1]);
    float exp_dx_z = (float)(true_dy0 * (double)qr.ptr[0]);
    CHECK(std::isfinite(got_dw1) && got_dw1 == 0.0f,
          "qkv bwd zero-channel dw_q[1]=%g (expected 0.0, not NaN from +Inf*0)", got_dw1);
    for (int d = 1; d < D; ++d) {
        float dq_w = bf16_to_f(dwq.ptr[d]);
        float dk_w = bf16_to_f(dwk.ptr[d]);
        CHECK(std::isfinite(dq_w) && dq_w == 0.0f,
              "qkv bwd sparse same-sign zero-channel dw_q[%d]=%g (expected 0.0)", d, dq_w);
        CHECK(std::isfinite(dk_w) && dk_w == 0.0f,
              "qkv bwd sparse same-sign zero-channel dw_k[%d]=%g (expected 0.0)", d, dk_w);
    }
    CHECK(std::isfinite(got_dx_z) && fabsf(got_dx_z - exp_dx_z) / fabsf(exp_dx_z) < 0.03f,
          "qkv bwd zero-channel dx[1]=%g (expected ~%g, not NaN)", got_dx_z, exp_dx_z);

    /* Case 2d: Opposite-sign halves (dq[0..63]=-3e38, dq[64..127]=+3e38) so dy1 overflows FP32 (> FLT_MAX)
     * with sparse x and non-unit weights: verifies FP64 dy1, all 4 dw lines (k0/k1 x lo/hi), and weights. */
    for (int i = 0; i < T * htot * D; ++i) qkv.ptr[i] = bf16_bits(0.0f);
    qkv.ptr[0] = bf16_bits(xval);
    qkv.ptr[D] = bf16_bits(xval);
    for (int d = 0; d < D; ++d) {
        wq.ptr[d] = bf16_bits(0.6f + 0.02f * (float)d);
        wk.ptr[d] = bf16_bits(1.8f - 0.01f * (float)d);
        float g = (d < D / 2) ? -dqval : dqval;
        dq.ptr[d] = bf16_bits(g);
        dk.ptr[d] = bf16_bits(g);
        dv.ptr[d] = bf16_bits(1.0f);
    }
    rc = alien_h100_qkv_rope_fwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr,
                                 qo.ptr, ko.ptr, vo.ptr, qr.ptr, kr.ptr,
                                 T, hq, hkv, D, 1, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2d fwd rc=%d", rc);
    rc = alien_h100_qkv_rope_bwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr, qr.ptr, kr.ptr,
                                 dq.ptr, dk.ptr, dv.ptr, dqkv.ptr, dwq.ptr, dwk.ptr,
                                 dwp.ptr, ws, T, hq, hkv, D, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2d bwd rc=%d", rc);
    {
        std::vector<double> ref_dqkv, ref_dwq, ref_dwk;
        rope_qkn_bwd_ref_f64(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr, qr.ptr, kr.ptr,
                             dq.ptr, dk.ptr, T, hq, hkv, D, ref_dqkv, ref_dwq, ref_dwk);
        for (int h = 0; h < hq + hkv; ++h) {
            for (int d = 0; d < D; ++d) {
                float got = bf16_to_f(dqkv.ptr[h * D + d]);
                double exp_v = ref_dqkv[(size_t)(h * D + d)];
                double tol = 0.03 * fabs(exp_v) + 1.0;
                CHECK(std::isfinite(got) && fabs((double)got - exp_v) <= tol,
                      "qkv_2d opposite-sign dy1 overflow h=%d d=%d got=%g exp=%g", h, d, got, exp_v);
            }
        }
        for (int d = 1; d < D; ++d) {
            float dq_w = bf16_to_f(dwq.ptr[d]);
            float dk_w = bf16_to_f(dwk.ptr[d]);
            CHECK(std::isfinite(dq_w) && dq_w == 0.0f,
                  "qkv_2d opposite-sign zero-channel dw_q[%d]=%g (expected 0.0)", d, dq_w);
            CHECK(std::isfinite(dk_w) && dk_w == 0.0f,
                  "qkv_2d opposite-sign zero-channel dw_k[%d]=%g (expected 0.0)", d, dk_w);
        }
    }

    /* Case 2e: Moderate FP64-path (|dq| ~ 1e17) with distinct non-uniform x, non-unit weights, and varied cos/sin
     * so every dqkv, dw_q, and dw_k channel stays finite and pins channel indexing and weights in the FP64 path. */
    for (int d = 0; d < D; ++d) {
        float xq = (d < D / 2) ? (0.5f + 0.03f * (float)d) : (-1.2f - 0.02f * (float)(d - D / 2));
        float xk = (d < D / 2) ? (-0.7f - 0.025f * (float)d) : (0.9f + 0.018f * (float)(d - D / 2));
        qkv.ptr[d] = bf16_bits(xq);
        qkv.ptr[D + d] = bf16_bits(xk);
        qkv.ptr[2 * D + d] = bf16_bits(0.25f);
        wq.ptr[d] = bf16_bits(0.55f + 0.023f * (float)d);
        wk.ptr[d] = bf16_bits(2.10f - 0.011f * (float)d);
        float sgn = ((d & 1) == 0 ? 1.0f : -1.0f) * (d < D / 2 ? 1.0f : -1.0f);
        dq.ptr[d] = bf16_bits(sgn * (1.2e17f + 0.04e17f * (float)(d % 17)));
        dk.ptr[d] = bf16_bits(-sgn * (1.5e17f + 0.03e17f * (float)(d % 19)));
        dv.ptr[d] = bf16_bits(1.0f);
    }
    for (int j = 0; j < D / 2; ++j) {
        float ang = 0.13f * (float)j + 0.25f;
        cs.ptr[j] = cosf(ang);
        sn.ptr[j] = sinf(ang);
    }
    rc = alien_h100_qkv_rope_fwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr,
                                 qo.ptr, ko.ptr, vo.ptr, qr.ptr, kr.ptr,
                                 T, hq, hkv, D, 1, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2e fwd rc=%d", rc);
    rc = alien_h100_qkv_rope_bwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr, qr.ptr, kr.ptr,
                                 dq.ptr, dk.ptr, dv.ptr, dqkv.ptr, dwq.ptr, dwk.ptr,
                                 dwp.ptr, ws, T, hq, hkv, D, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2e bwd rc=%d", rc);
    {
        std::vector<double> ref_dqkv, ref_dwq, ref_dwk;
        rope_qkn_bwd_ref_f64(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr, qr.ptr, kr.ptr,
                             dq.ptr, dk.ptr, T, hq, hkv, D, ref_dqkv, ref_dwq, ref_dwk);
        for (int h = 0; h < hq + hkv; ++h) {
            for (int d = 0; d < D; ++d) {
                float got = bf16_to_f(dqkv.ptr[h * D + d]);
                double exp_v = ref_dqkv[(size_t)(h * D + d)];
                double tol = 0.03 * fabs(exp_v) + 1.0e14;
                CHECK(std::isfinite(got) && fabs((double)got - exp_v) <= tol,
                      "qkv_2e moderate FP64 dqkv h=%d d=%d got=%g exp=%g", h, d, got, exp_v);
            }
        }
        for (int d = 0; d < D; ++d) {
            float gq = bf16_to_f(dwq.ptr[d]), gk = bf16_to_f(dwk.ptr[d]);
            double eq = ref_dwq[(size_t)d], ek = ref_dwk[(size_t)d];
            CHECK(std::isfinite(gq) && fabs((double)gq - eq) <= 0.03 * fabs(eq) + 1.0e14,
                  "qkv_2e moderate FP64 dw_q[%d]=%g exp=%g", d, gq, eq);
            CHECK(std::isfinite(gk) && fabs((double)gk - ek) <= 0.03 * fabs(ek) + 1.0e14,
                  "qkv_2e moderate FP64 dw_k[%d]=%g exp=%g", d, gk, ek);
        }
    }

    /* Case 2f: Normal-range FP32-path (|dy| << 1e16) with distinct x0 != x1 and non-unit weights:
     * pins FP32-path dqkv, dw_q, and dw_k accumulation across all channels. */
    for (int d = 0; d < D; ++d) {
        float xq = (d < D / 2) ? (0.45f + 0.02f * (float)d) : (-1.65f + 0.015f * (float)(d - D / 2));
        float xk = (d < D / 2) ? (-0.85f + 0.012f * (float)d) : (1.35f - 0.017f * (float)(d - D / 2));
        qkv.ptr[d] = bf16_bits(xq);
        qkv.ptr[D + d] = bf16_bits(xk);
        qkv.ptr[2 * D + d] = bf16_bits(0.5f);
        wq.ptr[d] = bf16_bits(0.7f + 0.015f * (float)d);
        wk.ptr[d] = bf16_bits(1.9f - 0.009f * (float)d);
        float sgn = ((d & 1) == 0 ? 1.0f : -1.0f);
        dq.ptr[d] = bf16_bits(sgn * (0.6f + 0.02f * (float)(d % 23)));
        dk.ptr[d] = bf16_bits(-sgn * (0.8f + 0.018f * (float)(d % 29)));
        dv.ptr[d] = bf16_bits(1.0f);
    }
    rc = alien_h100_qkv_rope_fwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr,
                                 qo.ptr, ko.ptr, vo.ptr, qr.ptr, kr.ptr,
                                 T, hq, hkv, D, 1, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2f fwd rc=%d", rc);
    rc = alien_h100_qkv_rope_bwd(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr, qr.ptr, kr.ptr,
                                 dq.ptr, dk.ptr, dv.ptr, dqkv.ptr, dwq.ptr, dwk.ptr,
                                 dwp.ptr, ws, T, hq, hkv, D, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2f bwd rc=%d", rc);
    {
        std::vector<double> ref_dqkv, ref_dwq, ref_dwk;
        rope_qkn_bwd_ref_f64(qkv.ptr, cs.ptr, sn.ptr, wq.ptr, wk.ptr, qr.ptr, kr.ptr,
                             dq.ptr, dk.ptr, T, hq, hkv, D, ref_dqkv, ref_dwq, ref_dwk);
        for (int h = 0; h < hq + hkv; ++h) {
            for (int d = 0; d < D; ++d) {
                float got = bf16_to_f(dqkv.ptr[h * D + d]);
                double exp_v = ref_dqkv[(size_t)(h * D + d)];
                CHECK(std::isfinite(got) && fabs((double)got - exp_v) <= 0.03 * fabs(exp_v) + 0.05,
                      "qkv_2f normal FP32 dqkv h=%d d=%d got=%g exp=%g", h, d, got, exp_v);
            }
        }
        for (int d = 0; d < D; ++d) {
            float gq = bf16_to_f(dwq.ptr[d]), gk = bf16_to_f(dwk.ptr[d]);
            double eq = ref_dwq[(size_t)d], ek = ref_dwk[(size_t)d];
            CHECK(std::isfinite(gq) && fabs((double)gq - eq) <= 0.03 * fabs(eq) + 0.05,
                  "qkv_2f normal FP32 dw_q[%d]=%g exp=%g", d, gq, eq);
            CHECK(std::isfinite(gk) && fabs((double)gk - ek) <= 0.03 * fabs(ek) + 0.05,
                  "qkv_2f normal FP32 dw_k[%d]=%g exp=%g", d, gk, ek);
        }
    }

    /* Case 2c: D=256 QKV+RoPE backward RoPE overflow too (both Q and K heads) */
    const int D256 = 256;
    int64_t ws256 = alien_h100_qkv_rope_bwd_workspace_floats(hq, hkv, D256);
    AlignedBuf<uint16_t> qkv2(T * htot * D256), wq2(D256), wk2(D256), qo2(D256), ko2(D256), vo2(D256);
    AlignedBuf<uint16_t> dq2(D256), dk2(D256), dv2(D256), dqkv2(T * htot * D256), dwq2(D256), dwk2(D256);
    AlignedBuf<float> cs2(D256 / 2), sn2(D256 / 2), dwp2((size_t)ws256);
    for (int i = 0; i < T * htot * D256; ++i) qkv2.ptr[i] = bf16_bits(xval);
    for (int d = 0; d < D256; ++d) {
        wq2.ptr[d] = bf16_bits(1.0f); wk2.ptr[d] = bf16_bits(1.0f);
        dq2.ptr[d] = bf16_bits(dqval); dk2.ptr[d] = bf16_bits(dqval); dv2.ptr[d] = bf16_bits(1.0f);
    }
    for (int d = 0; d < D256 / 2; ++d) { cs2.ptr[d] = 0.8f; sn2.ptr[d] = 0.6f; }
    rc = alien_h100_qkv_rope_fwd(qkv2.ptr, cs2.ptr, sn2.ptr, wq2.ptr, wk2.ptr,
                                 qo2.ptr, ko2.ptr, vo2.ptr, qr.ptr, kr.ptr, T, hq, hkv, D256, 1, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2c D=256 fwd rc=%d", rc);
    rc = alien_h100_qkv_rope_bwd(qkv2.ptr, cs2.ptr, sn2.ptr, wq2.ptr, wk2.ptr, qr.ptr, kr.ptr,
                                 dq2.ptr, dk2.ptr, dv2.ptr, dqkv2.ptr, dwq2.ptr, dwk2.ptr,
                                 dwp2.ptr, ws256, T, hq, hkv, D256, 1, nullptr);
    CHECK(rc == cudaSuccess, "qkv_2c D=256 bwd rc=%d", rc);
    float got_k_dx0 = bf16_to_f(dqkv2.ptr[D256]);
    CHECK(std::isfinite(got_k_dx0) && fabsf(got_k_dx0 - exp_dx0) / fabsf(exp_dx0) < 0.03f,
          "qkv D=256 K-head dx0=%g (expected ~%g)", got_k_dx0, exp_dx0);
}

/* SwiGLU backward g = +Inf (including finite BF16 gf + bgf overflow) must yield dg = dy * u, not NaN. */
static void test_swiglu_pos_inf_gate() {
    h100_mock_reset();
    /* Direct device helper check on both FP32 (u=1) and FP64 (u=1e20) paths, plus du verification */
    float dg32 = NAN, du32 = NAN, dg64 = NAN, du64 = NAN;
    h100_emul_act_fwd_bwd(0, INFINITY, 1.0f, 1.0f, &dg32, &du32);
    CHECK(std::isfinite(dg32) && dg32 == 1.0f,
          "SwiGLU bwd FP32 path g=+Inf dg=%g (expected 1.0, not NaN)", dg32);
    CHECK(std::isinf(du32) && du32 > 0.0f,
          "SwiGLU bwd FP32 path g=+Inf du=%g (expected +Inf)", du32);
    h100_emul_act_fwd_bwd(0, INFINITY, 1.0e20f, 1.0f, &dg64, &du64);
    CHECK(std::isfinite(dg64) && fabsf(dg64 - 1.0e20f) / 1.0e20f < 1e-6f,
          "SwiGLU bwd FP64 path g=+Inf dg=%g (expected 1e20, not NaN)", dg64);
    CHECK(std::isinf(du64) && du64 > 0.0f,
          "SwiGLU bwd FP64 path g=+Inf du=%g (expected +Inf)", du64);

    /* Finite g = 100.0f (> 90.0f threshold) with distinct g, u, dy pins du = dy * g and dg = dy * u */
    float dg100 = NAN, du100 = NAN;
    h100_emul_act_fwd_bwd(0, 100.0f, 2.5f, 1.5f, &dg100, &du100);
    CHECK(std::isfinite(dg100) && fabsf(dg100 - 3.75f) < 1e-5f,
          "SwiGLU bwd g=100 dg=%g (expected 3.75)", dg100);
    CHECK(std::isfinite(du100) && fabsf(du100 - 150.0f) < 1e-4f,
          "SwiGLU bwd g=100 du=%g (expected 150.0)", du100);

    /* Pin the g > 90.0f threshold from below on both forward and backward at g in {5.5, 10.0, 16.0} */
    const float probe_gs[3] = { 5.5f, 10.0f, 16.0f };
    for (int pi = 0; pi < 3; ++pi) {
        float g = probe_gs[pi], u = 1.75f, dy_v = 1.25f;
        double gd = (double)g, ex = exp(-gd);
        double s = 1.0 / (1.0 + ex), om = ex / (1.0 + ex);
        double ref_y  = (gd * s) * (double)u;
        double ref_du = (double)dy_v * (gd * s);
        double ref_dg = ((double)dy_v * (double)u) * (s * (1.0 + gd * om));
        float got_y = h100_emul_act_fwd_prod(0, g, u);
        float got_dg = NAN, got_du = NAN;
        h100_emul_act_fwd_bwd(0, g, u, dy_v, &got_dg, &got_du);
        CHECK(std::isfinite(got_y) && fabs((double)got_y - ref_y) <= 1.0e-6 * fabs(ref_y) && got_y < g * u,
              "SwiGLU fwd threshold pin g=%g got=%0.8g ref=%0.8g linear=%0.8g", g, got_y, ref_y, g * u);
        CHECK(std::isfinite(got_du) && fabs((double)got_du - ref_du) <= 1.0e-6 * fabs(ref_du) && got_du < dy_v * g,
              "SwiGLU bwd du threshold pin g=%g got=%0.8g ref=%0.8g linear=%0.8g", g, got_du, ref_du, dy_v * g);
        CHECK(std::isfinite(got_dg) && fabs((double)got_dg - ref_dg) <= 1.0e-6 * fabs(ref_dg) && got_dg > dy_v * u,
              "SwiGLU bwd dg threshold pin g=%g got=%0.8g ref=%0.8g linear=%0.8g", g, got_dg, ref_dg, dy_v * u);
    }

    /* End-to-end C-ABI with 100% VALID FINITE BF16 inputs: gf = 2e38f, bgf = 2e38f -> gf+bgf = +Inf! */
    const int M = 1, H = 8;
    int64_t ws = alien_h100_swiglu_bwd_workspace_floats(M, H);
    AlignedBuf<uint16_t> gu(M * 2 * H), bias(2 * H), dy(M * H), dgu(M * 2 * H), dbias(2 * H);
    AlignedBuf<float> dbp((size_t)ws);
    for (int i = 0; i < H; ++i) {
        gu.ptr[i] = bf16_bits(2.0e38f);      /* g (finite BF16!) */
        gu.ptr[H + i] = bf16_bits(2.5f);     /* u */
        bias.ptr[i] = bf16_bits(2.0e38f);    /* bias_g (finite BF16! g+bg=+Inf) */
        bias.ptr[H + i] = bf16_bits(0.5f);   /* bias_u -> u+bu=3.0 */
        dy.ptr[i] = bf16_bits(1.5f);         /* dy -> true dg = dy*(u+bu) = 4.5 */
    }
    int rc = alien_h100_swiglu_bwd(gu.ptr, bias.ptr, dy.ptr, dgu.ptr, dbias.ptr, dbp.ptr, ws,
                                   M, H, 0, 1, nullptr);
    CHECK(rc == cudaSuccess, "swiglu_3c rc=%d", rc);
    float got_dg = bf16_to_f(dgu.ptr[0]);
    float got_du = bf16_to_f(dgu.ptr[H]);
    float got_db = bf16_to_f(dbias.ptr[0]);
    float got_dbu = bf16_to_f(dbias.ptr[H]);
    CHECK(std::isfinite(got_dg) && fabsf(got_dg - 4.5f) < 0.1f,
          "SwiGLU end-to-end finite gf+bgf overflow dg=%g (expected 4.5, not NaN)", got_dg);
    CHECK(std::isinf(got_du) && got_du > 0.0f,
          "SwiGLU end-to-end finite gf+bgf overflow du=%g (expected +Inf)", got_du);
    CHECK(std::isfinite(got_db) && fabsf(got_db - 4.5f) < 0.1f,
          "SwiGLU end-to-end finite gf+bgf overflow dbias_g=%g (expected 4.5, not NaN)", got_db);
    CHECK(std::isinf(got_dbu) && got_dbu > 0.0f,
          "SwiGLU end-to-end finite gf+bgf overflow dbias_u=%g (expected +Inf)", got_dbu);

    /* SwiGLU fwd g=+Inf must yield +Inf*u without NaN, and g=NaN must propagate NaN */
    float yf_inf = h100_emul_act_fwd_prod(0, INFINITY, 2.0f);
    float yf_nan = h100_emul_act_fwd_prod(0, NAN, 2.0f);
    CHECK(std::isinf(yf_inf) && yf_inf > 0.0f, "SwiGLU fwd g=+Inf got %g", yf_inf);
    CHECK(std::isnan(yf_nan), "SwiGLU fwd g=NaN must stay NaN (got %g)", yf_nan);
    float dg_nan = 0.0f, du_nan = 0.0f;
    h100_emul_act_fwd_bwd(0, NAN, 1.0f, 1.0f, &dg_nan, &du_nan);
    CHECK(std::isnan(dg_nan) && std::isnan(du_nan), "SwiGLU bwd g=NaN must stay NaN");
}

/* WGMMA producer warm-up wait helper must saturate at STAGES (zero signed int overflow). */
static void test_wgmma_producer_wait_saturation() {
    int issued = 0;
    for (int i = 0; i < 4; ++i) {
        int wait = h100_emul_wgmma_producer_needs_wait(&issued, 4);
        CHECK(wait == 0, "wgmma warm-up iter %d must not wait (got %d)", i, wait);
    }
    CHECK(issued == 4, "wgmma issued after warm-up=%d (want 4)", issued);
    for (int i = 0; i < 100; ++i) {
        int wait = h100_emul_wgmma_producer_needs_wait(&issued, 4);
        CHECK(wait == 1 && issued == 4, "wgmma steady iter %d wait=%d issued=%d", i, wait, issued);
    }
    /* Near INT_MAX: must never increment past INT_MAX or wrap negative under UBSan. */
    int huge = 2147483647;
    int wait_huge = h100_emul_wgmma_producer_needs_wait(&huge, 4);
    CHECK(wait_huge == 1 && huge == 2147483647, "wgmma INT_MAX wrapped or skipped wait (wait=%d, issued=%d)", wait_huge, huge);
}

/* Host API contract checks: negative S, pick_splits bounds, WGMMA reset recovery, stale errors, zero-n arch check. */
static void test_host_api_contracts() {
    AlignedBuf<uint16_t> buf16(4096), out16(4096);
    AlignedBuf<uint8_t> buf8(65536), out8(65536);
    AlignedBuf<float> fbuf(4096), po(4096), pl(4096);
    AlignedBuf<int32_t> ibuf(4096);
    AlignedBuf<uint32_t> dab(4);

    /* 5a: alien_h100_kvq_decode MUST reject negative S < 0 fail-closed! */
    h100_mock_reset();
    int rc = alien_h100_kvq_decode(buf16.ptr, buf8.ptr, out8.ptr, fbuf.ptr, fbuf.ptr,
                                   ibuf.ptr, ibuf.ptr, out16.ptr, po.ptr, pl.ptr,
                                   1, 8, 2, 4, 4, -1, 0.1f, 0, nullptr);
    CHECK(rc == cudaErrorInvalidValue && h100_mock_launch_count() == 0,
          "kvq_decode accepted S=-1 (rc=%d, launches=%d)", rc, h100_mock_launch_count());
    rc = alien_h100_kvq_decode(buf16.ptr, buf8.ptr, out8.ptr, fbuf.ptr, fbuf.ptr,
                               ibuf.ptr, ibuf.ptr, out16.ptr, po.ptr, pl.ptr,
                               1, 8, 2, 4, 4, -2147483648, 0.1f, 0, nullptr);
    CHECK(rc == cudaErrorInvalidValue && h100_mock_launch_count() == 0,
          "kvq_decode accepted S=INT_MIN (rc=%d, launches=%d)", rc, h100_mock_launch_count());

    /* alien_h100_kvq_decode_pick_splits must accept 65535 and return 0 when B > 65535 or Hkv > 65535 */
    CHECK(alien_h100_kvq_decode_pick_splits(65535, 1, 16) > 0,
          "kvq_decode_pick_splits(65535, 1, 16) returned %d (expected > 0)",
          alien_h100_kvq_decode_pick_splits(65535, 1, 16));
    CHECK(alien_h100_kvq_decode_pick_splits(1, 65535, 16) > 0,
          "kvq_decode_pick_splits(1, 65535, 16) returned %d (expected > 0)",
          alien_h100_kvq_decode_pick_splits(1, 65535, 16));
    CHECK(alien_h100_kvq_decode_pick_splits(65536, 1, 16) == 0,
          "kvq_decode_pick_splits(65536, 1, 16) returned %d (expected 0)",
          alien_h100_kvq_decode_pick_splits(65536, 1, 16));
    CHECK(alien_h100_kvq_decode_pick_splits(1, 65536, 16) == 0,
          "kvq_decode_pick_splits(1, 65536, 16) returned %d (expected 0)",
          alien_h100_kvq_decode_pick_splits(1, 65536, 16));

    /* WGMMA dynamic SMEM cache must survive cudaDeviceReset() / context reset */
    h100_mock_reset();
    rc = alien_h100_fp8_wgmma_gemm(buf8.ptr, out8.ptr, out16.ptr, fbuf.ptr, fbuf.ptr + 1,
                                   128, 256, 128, nullptr);
    CHECK(rc == cudaSuccess, "wgmma initial call failed rc=%d", rc);
    h100_mock_simulate_device_reset(0); /* resets per-device cudaFuncAttributeMaxDynamicSharedMemorySize to 48KB */
    rc = alien_h100_fp8_wgmma_gemm(buf8.ptr, out8.ptr, out16.ptr, fbuf.ptr, fbuf.ptr + 1,
                                   128, 256, 128, nullptr);
    CHECK(rc == cudaSuccess,
          "wgmma failed after cudaDeviceReset() due to stale g_wgmma_smem_configured_mask (rc=%d)", rc);

    /* WGMMA retry after cudaDeviceReset() must surface relaunch error with no pending CUDA error */
    h100_mock_reset();
    rc = alien_h100_fp8_wgmma_gemm(buf8.ptr, out8.ptr, out16.ptr, fbuf.ptr, fbuf.ptr + 1,
                                   128, 256, 128, nullptr);
    CHECK(rc == cudaSuccess, "wgmma warm-up before retry relaunch error failed rc=%d", rc);
    h100_mock_simulate_device_reset(0);
    {
        int lc = h100_mock_launch_count();
        h100_mock_inject_launch_error(lc + 1, cudaErrorInvalidValue);
        rc = alien_h100_fp8_wgmma_gemm(buf8.ptr, out8.ptr, out16.ptr, fbuf.ptr, fbuf.ptr + 1,
                                       128, 256, 128, nullptr);
        CHECK(rc == cudaErrorInvalidValue && cudaPeekAtLastError() == cudaSuccess &&
              h100_mock_launch_count() == lc + 2,
              "wgmma retry swallowed relaunch error (rc=%d, peek=%d, launches=%d want %d)",
              rc, (int)cudaPeekAtLastError(), h100_mock_launch_count(), lc + 2);
    }

    /* WGMMA retry after cudaDeviceReset() must propagate cudaFuncSetAttribute failure without relaunching */
    h100_mock_reset();
    rc = alien_h100_fp8_wgmma_gemm(buf8.ptr, out8.ptr, out16.ptr, fbuf.ptr, fbuf.ptr + 1,
                                   128, 256, 128, nullptr);
    CHECK(rc == cudaSuccess, "wgmma warm-up before retry set-attr failure failed rc=%d", rc);
    h100_mock_simulate_device_reset(0);
    {
        int lc = h100_mock_launch_count();
        int sa = h100_mock_func_set_attr_count();
        h100_mock_inject_set_attr_error(sa, cudaErrorNotSupported);
        rc = alien_h100_fp8_wgmma_gemm(buf8.ptr, out8.ptr, out16.ptr, fbuf.ptr, fbuf.ptr + 1,
                                       128, 256, 128, nullptr);
        CHECK(rc == cudaErrorNotSupported && h100_mock_launch_count() == lc + 1,
              "wgmma retry ignored cudaFuncSetAttribute failure (rc=%d, launches=%d want %d)",
              rc, h100_mock_launch_count(), lc + 1);
        (void)cudaGetLastError();
    }

    /* Stale non-sticky CUDA error must not abort multi-stage pipelines mid-flight */
    h100_mock_reset();
    h100_mock_inject_stale_error(cudaErrorInvalidValue);
    for (int i = 0; i < 64; ++i) buf16.ptr[i] = bf16_bits(2.0f);
    fbuf.ptr[0] = NAN; fbuf.ptr[1] = NAN; fbuf.ptr[2] = NAN;
    rc = alien_h100_fp8_quant_tensor(buf16.ptr, buf8.ptr, dab.ptr,
                                     fbuf.ptr, fbuf.ptr + 1, fbuf.ptr + 2, 64, nullptr);
    CHECK(rc == cudaSuccess && h100_mock_launch_count() == 2 && std::isfinite(fbuf.ptr[0]),
          "stale CUDA error aborted fp8_quant_tensor mid-pipeline (rc=%d, launches=%d, amax=%g)",
          rc, h100_mock_launch_count(), fbuf.ptr[0]);

    h100_mock_reset();
    h100_mock_inject_stale_error(cudaErrorInvalidValue);
    rc = alien_h100_flash_decode(buf16.ptr, buf16.ptr, buf16.ptr, nullptr, out16.ptr, po.ptr, pl.ptr,
                                 1, 1, 1, 16, 1, 0, 0, 0, 0.1f, 0, 0, nullptr);
    CHECK(rc == cudaSuccess && h100_mock_launch_count() == 2,
          "stale CUDA error aborted flash_decode mid-pipeline (rc=%d, launches=%d)",
          rc, h100_mock_launch_count());

    /* Stale CUDA error resilience on remaining multi-stage entrypoints: transpose, swiglu_bwd, kvq_decode */
    h100_mock_reset();
    h100_mock_inject_stale_error(cudaErrorInvalidValue);
    rc = alien_h100_fp8_quant_transpose(buf16.ptr, buf8.ptr, out8.ptr, dab.ptr,
                                        fbuf.ptr, fbuf.ptr + 1, fbuf.ptr + 2, 16, 16, 1, nullptr);
    CHECK(rc == cudaSuccess && h100_mock_launch_count() == 2,
          "stale CUDA error aborted fp8_quant_transpose (rc=%d, launches=%d)", rc, h100_mock_launch_count());

    h100_mock_reset();
    h100_mock_inject_stale_error(cudaErrorInvalidValue);
    {
        int64_t ws_s = alien_h100_swiglu_bwd_workspace_floats(1, 8);
        rc = alien_h100_swiglu_bwd(buf16.ptr, buf16.ptr + 16, buf16.ptr + 32, out16.ptr, out16.ptr + 16,
                                   fbuf.ptr, ws_s, 1, 8, 0, 1, nullptr);
        CHECK(rc == cudaSuccess && h100_mock_launch_count() == 2,
              "stale CUDA error aborted swiglu_bwd (rc=%d, launches=%d)", rc, h100_mock_launch_count());
    }

    h100_mock_reset();
    h100_mock_inject_stale_error(cudaErrorInvalidValue);
    ibuf.ptr[0] = 0; ibuf.ptr[1] = 1;
    rc = alien_h100_kvq_decode(buf16.ptr, buf8.ptr, out8.ptr, fbuf.ptr, fbuf.ptr,
                               ibuf.ptr, ibuf.ptr + 1, out16.ptr, po.ptr, pl.ptr,
                               1, 1, 1, 1, 1, 1, 0.1f, 0, nullptr);
    CHECK(rc == cudaSuccess && h100_mock_launch_count() == 2,
          "stale CUDA error aborted kvq_decode (rc=%d, launches=%d)", rc, h100_mock_launch_count());

    /* WGMMA multi-device SMEM cache isolation (dev 0 vs dev 1 + reset) */
    h100_mock_reset();
    h100_mock_set_device(1, 9, 0);
    rc = alien_h100_fp8_wgmma_gemm(buf8.ptr, out8.ptr, out16.ptr, fbuf.ptr, fbuf.ptr + 1, 128, 256, 128, nullptr);
    CHECK(rc == cudaSuccess, "wgmma dev1 initial failed rc=%d", rc);
    h100_mock_simulate_device_reset(1);
    rc = alien_h100_fp8_wgmma_gemm(buf8.ptr, out8.ptr, out16.ptr, fbuf.ptr, fbuf.ptr + 1, 128, 256, 128, nullptr);
    CHECK(rc == cudaSuccess, "wgmma dev1 post-reset failed rc=%d", rc);
    h100_mock_set_device(0, 9, 0);

    /* Non-Hopper sm_100 must also be rejected fail-closed */
    h100_mock_reset();
    h100_mock_set_device(0, 10, 0);
    CHECK(alien_h100_fp8_wgmma_gemm(buf8.ptr, out8.ptr, out16.ptr, fbuf.ptr, fbuf.ptr + 1, 128, 256, 128, nullptr) == cudaErrorNotSupported,
          "sm_100 must be rejected fail-closed by sm_90a check");

    /* Zero-element entrypoints must still enforce sm_90a architecture check fail-closed */
    h100_mock_reset();
    h100_mock_set_device(0, 8, 0); /* Ampere sm_80, not Hopper sm_90a */
    CHECK(alien_h100_fp8_quant_tensor(buf16.ptr, buf8.ptr, dab.ptr, fbuf.ptr, fbuf.ptr+1, fbuf.ptr+2, 0, nullptr) == cudaErrorNotSupported,
          "fp8_quant_tensor(n=0) bypassed sm_90a check on sm_80");
    CHECK(alien_h100_fp8_quant_rowwise(buf16.ptr, buf8.ptr, fbuf.ptr, 0, 64, nullptr) == cudaErrorNotSupported,
          "fp8_quant_rowwise(M=0) bypassed sm_90a check on sm_80");
    CHECK(alien_h100_fp8_quant_transpose(buf16.ptr, buf8.ptr, out8.ptr, dab.ptr, fbuf.ptr, fbuf.ptr+1, fbuf.ptr+2, 0, 64, 0, nullptr) == cudaErrorNotSupported,
          "fp8_quant_transpose(M=0) bypassed sm_90a check on sm_80");
    CHECK(alien_h100_fp8_dequant(buf8.ptr, fbuf.ptr, out16.ptr, 0, nullptr) == cudaErrorNotSupported,
          "fp8_dequant(n=0) bypassed sm_90a check on sm_80");
    CHECK(alien_h100_qkv_rope_fwd(buf16.ptr, fbuf.ptr, fbuf.ptr, nullptr, nullptr, out16.ptr, out16.ptr, out16.ptr, nullptr, nullptr, 0, 1, 1, 128, 0, 0, nullptr) == cudaErrorNotSupported,
          "qkv_rope_fwd(n_tok=0) bypassed sm_90a check on sm_80");
    CHECK(alien_h100_swiglu_fwd(buf16.ptr, nullptr, out16.ptr, 0, 8, 0, 0, nullptr) == cudaErrorNotSupported,
          "swiglu_fwd(M=0) bypassed sm_90a check on sm_80");
    CHECK(alien_h100_kvq_write(buf16.ptr, buf16.ptr, buf8.ptr, out8.ptr, fbuf.ptr, fbuf.ptr, ibuf.ptr, 0, 1, 16, 1, 0, nullptr) == cudaErrorNotSupported,
          "kvq_write(n_tok=0) bypassed sm_90a check on sm_80");

    /* Zero-element entrypoints on sm_90a must accept null pointers with 0 launches and 0 memsets */
    h100_mock_reset();
    CHECK(alien_h100_fp8_quant_tensor(nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 0, nullptr) == cudaSuccess &&
          h100_mock_launch_count() == 0 && h100_mock_memset_count() == 0,
          "fp8_quant_tensor(n=0, nullptr) failed on sm_90a (launches=%d, memsets=%d)",
          h100_mock_launch_count(), h100_mock_memset_count());
    CHECK(alien_h100_fp8_quant_rowwise(nullptr, nullptr, nullptr, 0, 64, nullptr) == cudaSuccess &&
          h100_mock_launch_count() == 0 && h100_mock_memset_count() == 0,
          "fp8_quant_rowwise(M=0, nullptr) failed on sm_90a");
    CHECK(alien_h100_fp8_quant_transpose(nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 0, 64, 1, nullptr) == cudaSuccess &&
          alien_h100_fp8_quant_transpose(nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, 64, 0, 1, nullptr) == cudaSuccess &&
          h100_mock_launch_count() == 0 && h100_mock_memset_count() == 0,
          "fp8_quant_transpose(M=0|K=0, nullptr) failed on sm_90a");
    CHECK(alien_h100_fp8_dequant(nullptr, nullptr, nullptr, 0, nullptr) == cudaSuccess &&
          h100_mock_launch_count() == 0 && h100_mock_memset_count() == 0,
          "fp8_dequant(n=0, nullptr) failed on sm_90a");
    CHECK(alien_h100_qkv_rope_fwd(nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr,
                                  0, 1, 1, 128, 1, 1, nullptr) == cudaSuccess &&
          h100_mock_launch_count() == 0 && h100_mock_memset_count() == 0,
          "qkv_rope_fwd(n_tok=0, nullptr) failed on sm_90a");
    CHECK(alien_h100_swiglu_fwd(nullptr, nullptr, nullptr, 0, 8, 0, 1, nullptr) == cudaSuccess &&
          h100_mock_launch_count() == 0 && h100_mock_memset_count() == 0,
          "swiglu_fwd(M=0, nullptr) failed on sm_90a");
    CHECK(alien_h100_kvq_write(nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr,
                               0, 1, 16, 1, 0, nullptr) == cudaSuccess &&
          h100_mock_launch_count() == 0 && h100_mock_memset_count() == 0,
          "kvq_write(n_tok=0, nullptr) failed on sm_90a");
}

/* End-to-end positive & negative sanity coverage across all 5 suites on CPU CTA emulator. */
static void test_end_to_end_all_suites() {
    h100_mock_reset();

    /* Suite 1: Flash-Decode dense BF16 + paged BF16 invalid page masking */
    {
        const int B = 1, Hq = 2, Hkv = 1, Tkv = 32, S = 2, D = 128;
        AlignedBuf<uint16_t> Q(B * Hq * D), K(1 * Hkv * 16 * D), V(1 * Hkv * 16 * D), O(B * Hq * D);
        AlignedBuf<float> po(B * Hq * S * D), pl((size_t)alien_h100_flash_decode_lse_floats(B, Hq, S));
        AlignedBuf<int32_t> bt(2);
        bt.ptr[0] = 0; bt.ptr[1] = -1; /* page 0 valid (V=1.5), page 1 invalid (-1 -> masked -Inf) */
        for (int i = 0; i < 16 * D; ++i) { K.ptr[i] = bf16_bits(0.0f); V.ptr[i] = bf16_bits(1.5f); }
        int rc = alien_h100_flash_decode(Q.ptr, K.ptr, V.ptr, bt.ptr, O.ptr, po.ptr, pl.ptr,
                                         B, Hq, Hkv, Tkv, S, 16, 2, 1, 1.0f, 0, 1, nullptr);
        CHECK(rc == cudaSuccess, "e2e flash_decode paged rc=%d", rc);
        for (int h = 0; h < Hq; ++h) {
            float got = bf16_to_f(O.ptr[h * D]);
            CHECK(fabsf(got - 1.5f) < 0.02f, "e2e flash_decode paged h=%d got=%g want 1.5", h, got);
        }
    }

    /* Suite 2: FP8 quant tensor + dequant odd tail + transpose dual + swizzle bijection */
    {
        const int M = 17, K = 65;
        AlignedBuf<uint16_t> x(M * K), dq(M * K);
        AlignedBuf<uint8_t> q(M * K), qt(M * K);
        AlignedBuf<uint32_t> dab(1);
        AlignedBuf<float> oa(1), os(1), ois(1);
        for (int i = 0; i < M * K; ++i) x.ptr[i] = bf16_bits(0.5f + 0.01f * (float)(i % 31));
        int rc = alien_h100_fp8_quant_tensor(x.ptr, q.ptr, dab.ptr, oa.ptr, os.ptr, ois.ptr, M * K, nullptr);
        CHECK(rc == cudaSuccess, "e2e fp8 tensor rc=%d", rc);
        rc = alien_h100_fp8_dequant(q.ptr, ois.ptr, dq.ptr, M * K, nullptr);
        CHECK(rc == cudaSuccess, "e2e fp8 dequant rc=%d", rc);
        CHECK(fabsf(bf16_to_f(dq.ptr[M * K - 1]) - bf16_to_f(x.ptr[M * K - 1])) < 0.08f,
              "e2e fp8 tail roundtrip mismatch");
        rc = alien_h100_fp8_quant_transpose(x.ptr, q.ptr, qt.ptr, dab.ptr, oa.ptr, os.ptr, ois.ptr, M, K, 1, nullptr);
        CHECK(rc == cudaSuccess, "e2e fp8 transpose odd rc=%d", rc);
        for (int r = 0; r < M; ++r)
            for (int c = 0; c < K; ++c)
                CHECK(qt.ptr[c * M + r] == q.ptr[r * K + c], "e2e fp8 transpose mismatch at (%d,%d)", r, c);

        /* Verify h100_swizzle_tile bijection for non-multiple-of-8 num_m */
        const int nm = 13, nn = 7;
        std::vector<int> seen((size_t)(nm * nn), 0);
        for (int64_t lin = 0; lin < nm * nn; ++lin) {
            int bm = -1, bn = -1;
            h100_emul_swizzle_tile(lin, nm, nn, &bm, &bn);
            CHECK(bm >= 0 && bm < nm && bn >= 0 && bn < nn, "swizzle oob");
            if (bm >= 0 && bm < nm && bn >= 0 && bn < nn) seen[(size_t)(bm * nn + bn)]++;
        }
        for (int v : seen) CHECK(v == 1, "swizzle not bijection");
    }

    /* Suite 5: KVQ write + decode roundtrip (INT8 & FP8) */
    {
        const int n_tok = 16, Hkv = 1, D = 128;
        AlignedBuf<uint16_t> kn(n_tok * D), vn(n_tok * D), Q(D), O(D);
        AlignedBuf<uint8_t> kc(16 * D), vc(16 * D);
        AlignedBuf<float> ks(16), vs(16), po(D), pl(2);
        AlignedBuf<int32_t> sm(16), bt(1), cl(1);
        bt.ptr[0] = 0; cl.ptr[0] = 16;
        for (int t = 0; t < 16; ++t) {
            sm.ptr[t] = t;
            for (int d = 0; d < D; ++d) {
                kn.ptr[t * D + d] = bf16_bits(0.1f);
                vn.ptr[t * D + d] = bf16_bits(2.0f);
            }
        }
        for (int d = 0; d < D; ++d) Q.ptr[d] = bf16_bits(0.1f);
        for (int is_fp8 = 0; is_fp8 <= 1; ++is_fp8) {
            int rc = alien_h100_kvq_write(kn.ptr, vn.ptr, kc.ptr, vc.ptr, ks.ptr, vs.ptr, sm.ptr,
                                          n_tok, Hkv, 16, 1, is_fp8, nullptr);
            CHECK(rc == cudaSuccess, "e2e kvq write fp8=%d rc=%d", is_fp8, rc);
            rc = alien_h100_kvq_decode(Q.ptr, kc.ptr, vc.ptr, ks.ptr, vs.ptr, bt.ptr, cl.ptr,
                                       O.ptr, po.ptr, pl.ptr, 1, 1, 1, 1, 1, 1, 1.0f / sqrtf(128.0f), is_fp8, nullptr);
            CHECK(rc == cudaSuccess, "e2e kvq decode fp8=%d rc=%d", is_fp8, rc);
            float got = bf16_to_f(O.ptr[0]);
            CHECK(fabsf(got - 2.0f) < 0.08f, "e2e kvq decode fp8=%d got=%g want 2.0", is_fp8, got);
        }
    }
}

int main() {
    register_all_emulators();
    test_kvq_decode_numerical_edges();
    test_qkv_rope_bwd_rope_overflow();
    test_swiglu_pos_inf_gate();
    test_wgmma_producer_wait_saturation();
    test_host_api_contracts();
    test_end_to_end_all_suites();
    if (g_failures != 0) {
        fprintf(stderr, "TOTAL FAILURES: %d\n", g_failures);
        return 1;
    }
    printf("ALL ext/ml/hopper CPU whitebox & mock-CUDA tests PASSED (0 failures)!\n");
    return 0;
}
