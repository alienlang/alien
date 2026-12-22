/* AlienMoE Gate 5 Real-H100 Long-K Hopper FP8 Production Oracle (public alien_moe_cuda.h C11 ABI only).
 * Runs the production FP8-B128 2-consumer-WG Hopper TMA+WGMMA path (flags must show the native sm_90a GU + DOWN + 2WG
 * kernels) at hidden dims K = D in {4096, 7168, 14336} (I = 2048) against an independent host oracle that reproduces the
 * contractual K = 128 IEEE FP32 promotion schedule (op rel L2 <= 5e-3 on Gaussian fixtures), PLUS a targeted within-group
 * mixed-magnitude cancellation fixture (+200704, +7168, -200704 inside ONE K = 128 group of the gate row) asserting the
 * observed output error stays within the bound implied by Hopper's 14-bit inner WGMMA accumulation
 * (|gate err| <= 2^-10 * sum |p_i|), propagated through SwiGLU, E4M3 requantization, and Down. The exact reference output
 * is 3211264 = 49 * 2^16 on every element and the bound is < 0.25 * that magnitude, so an all-zero, sign-flipped, or
 * non-finite output can never pass. Any NaN/Inf element fails immediately, before any max reduction.
 */
#include "alien_moe_cuda.h"
#include <cuda_runtime.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vector>

#define CHECK_CUDA(x) do { cudaError_t _e = (x); if (_e != cudaSuccess) { \
    fprintf(stderr, "CUDA ERR %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); exit(1); } } while(0)

static inline uint32_t amoe_f32_to_bits(float x) { uint32_t u; memcpy(&u, &x, 4); return u; }
static inline float amoe_bits_to_f32(uint32_t u) { float x; memcpy(&x, &u, 4); return x; }
static inline float amoe_amax_reduce(float a, float b) {
    return ((amoe_f32_to_bits(a) & 0x7fffffffu) > 0x7f800000u || (amoe_f32_to_bits(b) & 0x7fffffffu) > 0x7f800000u)
        ? amoe_bits_to_f32(0x7fc00000u) : ((a > b) ? a : b);
}
static inline float amoe_swiglu(float g, float u) { return (g / (1.0f + expf(-g))) * u; }
static inline uint8_t amoe_f32_to_e4m3_sw(float x) {
    uint32_t u = amoe_f32_to_bits(x), sign = (u >> 24) & 0x80u, mag = u & 0x7fffffffu;
    if (mag > 0x7f800000u) return 0x7Fu;
    if (mag >= 0x43E00000u) return (uint8_t)(sign | 0x7Eu);
    if (mag == 0u) return (uint8_t)sign;
    int32_t exp = (int32_t)(mag >> 23) - 127; uint32_t frac = mag & 0x7fffffu;
    if (exp < -6) {
        int32_t sh = (-6) - exp; if (sh > 24) return (uint8_t)sign;
        uint32_t mt = 0x800000u | frac, ts = (uint32_t)(sh + 20);
        uint32_t q = (ts >= 32u) ? 0u : (mt >> ts), rm = (ts >= 32u) ? 0xffffffffu : ((1u << ts) - 1u);
        uint32_t rem = mt & rm, hf = (ts == 0u || ts > 32u) ? 0u : (1u << (ts - 1u));
        if (ts <= 32u && (rem > hf || (rem == hf && (q & 1u)))) q += 1u;
        return (uint8_t)(sign | q);
    }
    uint32_t qe = (uint32_t)(exp + 7), qm = frac >> 20, rem = frac & 0xfffffu;
    if (rem > 0x80000u || (rem == 0x80000u && (qm & 1u))) { if (++qm == 8u) { qm = 0u; ++qe; } }
    uint32_t cd = (qe << 3) | qm; if (cd >= 0x7Fu) cd = 0x7Eu;
    return (uint8_t)(sign | cd);
}
static inline float amoe_e4m3_to_f32(uint8_t b) {
    uint32_t s = ((uint32_t)b & 0x80u) << 24, m = (uint32_t)b & 0x7Fu;
    if (m == 0x7Fu) return amoe_bits_to_f32(0x7fc00000u);
    if (m == 0u) return amoe_bits_to_f32(s);
    uint32_t e = m >> 3, f = m & 7u;
    return (e == 0u) ? ((s ? -1.0f : 1.0f) * ldexpf((float)f, -9)) : amoe_bits_to_f32(s | ((e + 120u) << 23) | (f << 20));
}
static float rng_u01(uint64_t *s) {
    *s = (*s * 6364136223846793005ull) + 1442695040888963407ull;
    return ((float)((*s >> 40) & 0xFFFFFFu) + 0.5f) / (float)(1u << 24);
}
static float rng_gauss(uint64_t *s) {
    float u1 = rng_u01(s), u2 = rng_u01(s);
    return sqrtf(-2.0f * logf(u1)) * cosf(6.283185307179586f * u2);
}
static uint16_t h_f32_bf16(float f) {
    uint32_t u; memcpy(&u, &f, 4);
    if ((u & 0x7FFFFFFFu) > 0x7F800000u) return (uint16_t)((u >> 16) | 0x0040u);
    u += 0x7FFFu + ((u >> 16) & 1u);
    return (uint16_t)(u >> 16);
}
static float h_bf16_f32(uint16_t h) { uint32_t u = (uint32_t)h << 16; float f; memcpy(&f, &u, 4); return f; }

typedef struct { int32_t E, K, D, I, B, nchk; int cancel; } LongKCfg;
template <class T> static void *to_dev(const std::vector<T> &v) {
    void *d; CHECK_CUDA(cudaMalloc(&d, v.size() * sizeof(T)));
    CHECK_CUDA(cudaMemcpy(d, v.data(), v.size() * sizeof(T), cudaMemcpyHostToDevice)); return d;
}
/* Cancellation fixture magnitudes. Gate row 0 products inside ONE K=128 group: x[0]*g[0] = +448*448 = 200704,
 * x[32]*g[32] = 16*448 = +7168 (survivor), x[64]*g[64] = 448*(-448) = -200704; the exact FP32 sum is 7168. Up row 0 = 448*1 = 448,
 * so inter = silu(7168) * 448 = 3211264 (silu(7168) == 7168 in FP32), which the E4M3 B128 requant (scale 7168, code 448) and
 * BF16 both represent exactly, and Down (weight 1.0) copies to EVERY output element: reference magnitude kCancelRef = 49 * 2^16. */
static const double kCancelRef = 3211264.0;
static const double kCancelSurvivor = 7168.0;
/* Output error bound: gate err <= 2^-10 * sum|p_i| (14-bit inner accumulation), relative to the survivor (silu' ~= 1, up exact),
 * plus one E4M3 ulp of requant (2^-3 relative, reference vs kernel may round to adjacent codes) and 2 * 2^-8 BF16 output rounding.
 * = (0.0557 + 0.125 + 0.0078) * ref ~= 0.1885 * ref, always strictly below 0.25 * ref. */
static double cancel_bound() {
    const double sum_abs = 2.0 * 200704.0 + kCancelSurvivor;
    return (ldexp(sum_abs, -10) / kCancelSurvivor + 0.125 + ldexp(1.0, -7)) * kCancelRef;
}
/* Gaussian fixtures, or the within-group cancellation fixture (see kCancelRef above). */
static void fill_fixture(const LongKCfg &c, std::vector<uint16_t> &hx, std::vector<uint8_t> &wgu, std::vector<uint8_t> &wd,
                         std::vector<float> &sgu, std::vector<float> &sd, uint64_t *seed) {
    if (!c.cancel) {
        for (auto &v : hx) v = h_f32_bf16(rng_gauss(seed) * 0.25f);
        for (auto &v : wgu) v = amoe_f32_to_e4m3_sw(rng_gauss(seed) * 0.5f);
        for (auto &v : wd) v = amoe_f32_to_e4m3_sw(rng_gauss(seed) * 0.5f);
        for (auto &v : sgu) v = 0.01f * (0.5f + rng_u01(seed));
        for (auto &v : sd) v = 0.01f * (0.5f + rng_u01(seed));
        return;
    }
    for (int32_t t = 0; t < c.B; ++t) { hx[(size_t)t * c.D] = h_f32_bf16(448.0f); hx[(size_t)t * c.D + 32] = h_f32_bf16(16.0f); hx[(size_t)t * c.D + 64] = h_f32_bf16(448.0f); }
    for (auto &v : sgu) v = 1.0f;
    for (auto &v : sd) v = 1.0f;
    for (int32_t e = 0; e < c.E; ++e) {
        uint8_t *g = &wgu[(size_t)e * 2 * c.I * c.D], *u = g + (size_t)c.I * c.D;
        g[0] = amoe_f32_to_e4m3_sw(448.0f); g[32] = amoe_f32_to_e4m3_sw(448.0f); g[64] = amoe_f32_to_e4m3_sw(-448.0f); u[0] = amoe_f32_to_e4m3_sw(1.0f);
        for (int32_t d = 0; d < c.D; ++d) wd[((size_t)e * c.D + d) * c.I] = amoe_f32_to_e4m3_sw(1.0f);
    }
}
/* Block-128 scale + E4M3 quantization of n values (groups of 128) exactly as the engine does. */
static void quant_b128(const float *v, int32_t n, std::vector<uint8_t> &q, std::vector<float> &sc) {
    for (int g = 0; g < n / 128; ++g) {
        float am = 0.0f; for (int k = 0; k < 128; ++k) am = amoe_amax_reduce(am, fabsf(v[g * 128 + k]));
        float s = (am == 0.0f) ? 1.0f : fmaxf(am / 448.0f, 0x1p-126f); sc[g] = s;
        for (int k = 0; k < 128; ++k) q[g * 128 + k] = amoe_f32_to_e4m3_sw(v[g * 128 + k] / s);
    }
}
static void run_longk_e2e(const LongKCfg &c, const char *label) {
    const int32_t E = c.E, K = c.K, D = c.D, I = c.I, B = c.B;
    AlienMoeConfig cfg{}; cfg.struct_size = sizeof(cfg); cfg.abi_version = ALIEN_MOE_ABI_VERSION;
    cfg.device_id = 0; cfg.max_tokens = B; cfg.num_experts = E; cfg.top_k = K; cfg.hidden_dim = D; cfg.moe_inter_dim = I;
    cfg.dtype = AMOE_DTYPE_FP8_E4M3; cfg.router_mode = AMOE_ROUTER_SOFTMAX; cfg.fp8_scale_mode = AMOE_FP8_SCALE_BLOCK_128;
    cfg.renorm = 1; cfg.routed_scaling_factor = 1.0f; cfg.norm_eps = 1e-6f;
    AlienMoeEngine *eng = nullptr;
    if (alien_moe_create(&cfg, nullptr, 0, &eng) != AMOE_OK) { fprintf(stderr, "%s: create fail\n", label); exit(1); }
    uint64_t seed = 424242ull + (uint64_t)D;
    std::vector<uint16_t> hx((size_t)B * D, 0); std::vector<int32_t> hidx((size_t)B * K); std::vector<float> hw((size_t)B * K);
    for (int t = 0; t < B; ++t) for (int k = 0; k < K; ++k) { hidx[t * K + k] = (t + k) % E; hw[t * K + k] = K == 1 ? 1.0f : (k == 0 ? 0.6f : 0.4f); }
    std::vector<uint8_t> wgu((size_t)E * 2 * I * D, 0), wd((size_t)E * D * I, 0);
    std::vector<float> sgu((size_t)E * (2 * I / 128) * (D / 128)), sd((size_t)E * (D / 128) * (I / 128));
    fill_fixture(c, hx, wgu, wd, sgu, sd, &seed);
    std::vector<float> hxf(hx.size()); for (size_t i = 0; i < hx.size(); ++i) hxf[i] = h_bf16_f32(hx[i]);
    void *dwgu = to_dev(wgu), *dsgu = to_dev(sgu), *dwd = to_dev(wd), *dsd = to_dev(sd), *dx = to_dev(hx), *didx = to_dev(hidx), *dw = to_dev(hw), *dy;
    CHECK_CUDA(cudaMalloc(&dy, (size_t)B * D * 2));
    AlienMoeWeights w{}; w.struct_size = sizeof(w); w.abi_version = ALIEN_MOE_ABI_VERSION;
    w.w_gate_up = dwgu; w.w_gate_up_bytes = wgu.size(); w.s_gate_up = dsgu; w.s_gate_up_bytes = sgu.size() * 4;
    w.w_down = dwd; w.w_down_bytes = wd.size(); w.s_down = dsd; w.s_down_bytes = sd.size() * 4;
    if (alien_moe_set_weights(eng, &w) != AMOE_OK) { fprintf(stderr, "%s: set_weights fail\n", label); exit(1); }
    if (alien_moe_forward_routed(eng, dx, hx.size() * 2, (int32_t *)didx, hidx.size() * 4, (float *)dw, hw.size() * 4, dy, (size_t)B * D * 2, B, nullptr) != AMOE_OK) {
        fprintf(stderr, "%s: forward_routed fail\n", label); exit(1);
    }
    CHECK_CUDA(cudaDeviceSynchronize());
    uint32_t fl = 0, want = AMOE_DISPATCH_SM90_GU | AMOE_DISPATCH_SM90_DOWN | AMOE_DISPATCH_SM90_DOWN_2WG; alien_moe_last_dispatch_flags(eng, &fl);
    if ((fl & want) != want) { fprintf(stderr, "FAIL %s did not execute native sm_90a 2-WG kernels (flags=0x%x)\n", label, fl); exit(1); }
    std::vector<uint16_t> got((size_t)B * D); CHECK_CUDA(cudaMemcpy(got.data(), dy, got.size() * 2, cudaMemcpyDeviceToHost));
    double err2 = 0.0, ref2 = 0.0, max_abs = 0.0, max_ref = 0.0;
    const int32_t nb_gu = 2 * I / 128, kb_d = D / 128, nb_dn = D / 128, kb_i = I / 128;
    for (int t = 0; t < c.nchk; ++t) {
        std::vector<uint8_t> xu8(D); std::vector<float> xs(kb_d); quant_b128(&hxf[(size_t)t * D], D, xu8, xs);
        std::vector<float> yref(D, 0.0f);
        for (int kk = 0; kk < K; ++kk) {
            int e = hidx[t * K + kk]; std::vector<float> inter(I);
            for (int i = 0; i < I; ++i) {
                float gv = 0.0f, uv = 0.0f; size_t bg = ((size_t)e * 2 * I + i) * D, bu = ((size_t)e * 2 * I + I + i) * D;
                for (int g = 0; g < kb_d; ++g) {
                    float dg = 0.0f, du = 0.0f;
                    for (int k = 0; k < 128; ++k) { float ax = amoe_e4m3_to_f32(xu8[g * 128 + k]); dg += ax * amoe_e4m3_to_f32(wgu[bg + g * 128 + k]); du += ax * amoe_e4m3_to_f32(wgu[bu + g * 128 + k]); }
                    gv += dg * (xs[g] * sgu[((size_t)e * nb_gu + i / 128) * kb_d + g]); uv += du * (xs[g] * sgu[((size_t)e * nb_gu + (I + i) / 128) * kb_d + g]);
                }
                inter[i] = amoe_swiglu(gv, uv);
            }
            std::vector<uint8_t> iu8(I); std::vector<float> isc(kb_i); quant_b128(inter.data(), I, iu8, isc);
            for (int d = 0; d < D; ++d) {
                float acc = 0.0f; size_t bd = ((size_t)e * D + d) * I;
                for (int g = 0; g < kb_i; ++g) {
                    float dd = 0.0f; for (int k = 0; k < 128; ++k) dd += amoe_e4m3_to_f32(iu8[g * 128 + k]) * amoe_e4m3_to_f32(wd[bd + g * 128 + k]);
                    acc += dd * (isc[g] * sd[((size_t)e * nb_dn + d / 128) * kb_i + g]);
                }
                yref[d] += hw[t * K + kk] * h_bf16_f32(h_f32_bf16(acc));
            }
        }
        for (int d = 0; d < D; ++d) {
            double gv = h_bf16_f32(got[(size_t)t * D + d]), rv = h_bf16_f32(h_f32_bf16(yref[d]));
            if (!isfinite(gv) || !isfinite(rv)) {
                fprintf(stderr, "FAIL %s non-finite element t=%d d=%d got=%g ref=%g\n", label, t, d, gv, rv); exit(1);
            }
            if (c.cancel && (rv != kCancelRef || fabs(gv - rv) > cancel_bound())) {
                fprintf(stderr, "FAIL %s cancel t=%d d=%d: got=%.6g ref=%.6g (want ref == %.0f, |err| <= %.1f)\n",
                        label, t, d, gv, rv, kCancelRef, cancel_bound()); exit(1);
            }
            err2 += (gv - rv) * (gv - rv); ref2 += rv * rv; max_abs = fmax(max_abs, fabs(gv - rv)); max_ref = fmax(max_ref, fabs(rv));
        }
    }
    if (!c.cancel) {
        double rel = sqrt(err2) / (sqrt(ref2) + 1e-12);
        if (!isfinite(rel) || rel > 5e-3) { fprintf(stderr, "FAIL %s rel_L2=%g (tol=5e-3)\n", label, rel); exit(1); }
        printf("PASS %s (flags=0x%x): op_rel_L2=%.6f (tol=0.0050)\n", label, fl, rel);
    } else {
        const double bound = cancel_bound();
        if (!(bound < 0.25 * kCancelRef) || !(max_ref == kCancelRef) || !isfinite(max_abs) || max_abs > bound || !(max_abs < max_ref)) {
            fprintf(stderr, "FAIL %s cancel: max|y-y_ref|=%.6f bound=%.4f ref=%.1f (need bound < 0.25*ref)\n", label, max_abs, bound, max_ref);
            exit(1);
        }
        printf("PASS %s (flags=0x%x): max|y-y_ref|=%.6f <= bound=%.4f < 0.25 * ref (ref=%.1f)\n", label, fl, max_abs, bound, max_ref);
    }
    alien_moe_destroy(eng);
    for (void *p : {dwgu, dsgu, dwd, dsd, dx, dy, didx, dw}) cudaFree(p);
}
int main() {
    cudaDeviceProp p{}; CHECK_CUDA(cudaGetDeviceProperties(&p, 0));
    printf("H100 Long-K FP8 Oracle on %s (sm_%d%d)\n", p.name, p.major, p.minor);
    if (p.major != 9) { fprintf(stderr, "FAIL: logical device 0 is not Hopper (sm_%d%d)\n", p.major, p.minor); return 1; }
    run_longk_e2e({4, 2, 4096, 2048, 128, 4, 0}, "H100 Long-K FP8-B128 K=4096 (D=4096, I=2048)");
    run_longk_e2e({4, 2, 7168, 2048, 128, 4, 0}, "H100 Long-K FP8-B128 K=7168 (D=7168, I=2048, DeepSeek-V3)");
    run_longk_e2e({4, 2, 14336, 2048, 128, 4, 0}, "H100 Long-K FP8-B128 K=14336 (D=14336, I=2048)");
    run_longk_e2e({2, 1, 256, 256, 64, 4, 1}, "H100 within-group cancel (+200704,+7168,-200704) FP8-B128 (D=256, I=256)");
    printf("ALL H100 LONG-K FP8 PRODUCTION ORACLES PASSED!\n");
    return 0;
}
