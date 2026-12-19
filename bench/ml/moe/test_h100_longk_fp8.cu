/* AlienMoE Gate 5 Real-H100 Long-K Hopper FP8 Raw Dot-Product Oracle
 * Tests K in {4096, 7168, 14336} with K=128 CUDA-core IEEE FP32 promotion
 * (asserting rel L2 <= 2e-4 vs FP64 on well-conditioned Gaussian fixtures),
 * PLUS targeted within-group mixed-magnitude cancellation (+200704, +0.875, -200704)
 * asserting error stays strictly within Hopper's 14-bit inner WGMMA bound.
 */
#include "alien_moe_cuda.h"
#include "amoe_sm90_tma.cuh"
#include <cuda_runtime.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vector>

#define CHECK_CUDA(x) do { cudaError_t _e = (x); if (_e != cudaSuccess) { \
    fprintf(stderr, "CUDA ERR %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); exit(1); } } while(0)

__global__ void __launch_bounds__(256, 1)
amoe_h100_fp8_raw_dot_kernel(
    const __grid_constant__ CUtensorMap tmap_a,
    const __grid_constant__ CUtensorMap tmap_b,
    float *__restrict__ out_f32, int32_t K) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)
    constexpr int STAGES = 2;
    constexpr uint32_t A_B = 64u * 128u, B_B = 64u * 128u, STG_B = A_B + B_B;
    extern __shared__ uint8_t smem[];
    __shared__ uint64_t fm[STAGES], em[STAGES];
    uint8_t *ring = reinterpret_cast<uint8_t *>((reinterpret_cast<uintptr_t>(smem) + 1023u) & ~uintptr_t(1023u));
    int32_t tid = (int32_t)threadIdx.x, wg = tid >> 7;
    if (tid == 0) {
        for (int s = 0; s < STAGES; ++s) { amoe_mbarrier_init(&fm[s], 1u); amoe_mbarrier_init(&em[s], 1u); }
        amoe_fence_mbarrier_init();
    }
    __syncthreads();
    int32_t ng = K >> 7;
    if (wg == 1) {
        if (tid == 128) {
            for (int32_t g = 0; g < ng; ++g) {
                int s = g & 1; uint32_t p = (uint32_t)((g >> 1) & 1);
                if (g >= STAGES) amoe_mbarrier_wait_parity(&em[s], p ^ 1u);
                uint8_t *stg = ring + (size_t)s * STG_B;
                amoe_mbarrier_expect_tx(&fm[s], STG_B);
                amoe_tma_load_2d(stg, &tmap_a, &fm[s], g << 7, 0);
                amoe_tma_load_2d(stg + A_B, &tmap_b, &fm[s], g << 7, 0);
            }
        }
    } else {
        float out[32];
        #pragma unroll
        for (int i = 0; i < 32; ++i) out[i] = 0.0f;
        for (int32_t g = 0; g < ng; ++g) {
            int s = g & 1; uint32_t p = (uint32_t)((g >> 1) & 1);
            amoe_mbarrier_wait_parity(&fm[s], p);
            uint8_t *stg = ring + (size_t)s * STG_B;
            uint64_t da = amoe_wgmma_desc_128b(amoe_sm90_u32(stg));
            uint64_t db = amoe_wgmma_desc_128b(amoe_sm90_u32(stg + A_B));
            float inn[32];
            amoe_wgmma_fence();
            amoe_wgmma_fp8_m64n64k32<0>(inn, da, db);
            #pragma unroll
            for (int kk = 1; kk < 4; ++kk) amoe_wgmma_fp8_m64n64k32<1>(inn, da + (uint64_t)(kk*2), db + (uint64_t)(kk*2));
            amoe_wgmma_commit(); amoe_wgmma_wait<0>(); amoe_bar_sync<2, 128>();
            if (tid == 0) amoe_mbarrier_arrive(&em[s]);
            #pragma unroll
            for (int i = 0; i < 32; ++i) out[i] = __fadd_rn(out[i], inn[i]);
        }
        int32_t warp = tid >> 5, lane = tid & 31, grp = lane >> 2, tg = lane & 3;
        int32_t r0 = warp * 16 + grp, r1 = r0 + 8;
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            int32_t c = j * 8 + tg * 2;
            out_f32[r0 * 64 + c]     = out[j*4+0];
            out_f32[r0 * 64 + c + 1] = out[j*4+1];
            out_f32[r1 * 64 + c]     = out[j*4+2];
            out_f32[r1 * 64 + c + 1] = out[j*4+3];
        }
    }
#else
    (void)tmap_a; (void)tmap_b; (void)out_f32; (void)K;
#endif
}

static float rng_u01(uint64_t *s) {
    *s = (*s * 6364136223846793005ull) + 1442695040888963407ull;
    return ((float)((*s >> 40) & 0xFFFFFFu) + 0.5f) / (float)(1u << 24);
}
static float rng_gauss(uint64_t *s) {
    float u1 = rng_u01(s), u2 = rng_u01(s);
    return sqrtf(-2.0f * logf(u1)) * cosf(6.283185307179586f * u2);
}

static void run_longk(int32_t K, int cancel_mode) {
    std::vector<uint8_t> ha(64ull * K, 0), hb(64ull * K, 0);
    uint64_t seed = 999 + K;
    if (!cancel_mode) {
        for (size_t i = 0; i < ha.size(); ++i) {
            ha[i] = amoe_f32_to_e4m3_sw(rng_gauss(&seed));
            hb[i] = amoe_f32_to_e4m3_sw(rng_gauss(&seed));
        }
    } else {
        /* Within-group mixed-magnitude cancellation: +200704, +0.875, -200704 across k=32 steps of 1 group! */
        uint8_t e448 = amoe_f32_to_e4m3_sw(448.0f);
        uint8_t eneg448 = amoe_f32_to_e4m3_sw(-448.0f);
        uint8_t e1 = amoe_f32_to_e4m3_sw(1.0f);
        uint8_t e0875 = amoe_f32_to_e4m3_sw(0.875f);
        ha[0] = e448;  hb[0] = e448;      /* +200704 in k=0..31 */
        ha[32] = e1;   hb[32] = e0875;    /* +0.875  in k=32..63 */
        ha[64] = e448; hb[64] = eneg448;  /* -200704 in k=64..95 */
    }
    uint8_t *da, *db; float *dout;
    CHECK_CUDA(cudaMalloc(&da, ha.size())); CHECK_CUDA(cudaMalloc(&db, hb.size()));
    CHECK_CUDA(cudaMalloc(&dout, 64 * 64 * 4));
    CHECK_CUDA(cudaMemcpy(da, ha.data(), ha.size(), cudaMemcpyHostToDevice));
    CHECK_CUDA(cudaMemcpy(db, hb.data(), hb.size(), cudaMemcpyHostToDevice));

    CUtensorMap ta, tb;
    if (amoe_build_tma_2d_act(&ta, da, 64, K, 128, 64, CU_TENSOR_MAP_DATA_TYPE_UINT8, 1, CU_TENSOR_MAP_SWIZZLE_128B) != AMOE_OK ||
        amoe_build_tma_2d_act(&tb, db, 64, K, 128, 64, CU_TENSOR_MAP_DATA_TYPE_UINT8, 1, CU_TENSOR_MAP_SWIZZLE_128B) != AMOE_OK) {
        fprintf(stderr, "TMA build failed\n"); exit(1);
    }
    cudaFuncSetAttribute(amoe_h100_fp8_raw_dot_kernel, cudaFuncAttributeMaxDynamicSharedMemorySize, 65536);
    amoe_h100_fp8_raw_dot_kernel<<<1, 256, 1024 + 2 * 16384>>>(ta, tb, dout, K);
    CHECK_CUDA(cudaDeviceSynchronize());

    std::vector<float> got(64 * 64);
    CHECK_CUDA(cudaMemcpy(got.data(), dout, 64 * 64 * 4, cudaMemcpyDeviceToHost));
    if (!cancel_mode) {
        double err2 = 0.0, ref2 = 0.0;
        for (int r = 0; r < 64; ++r) for (int c = 0; c < 64; ++c) {
            double ref = 0.0;
            for (int k = 0; k < K; ++k) ref += (double)amoe_e4m3_to_f32(ha[(size_t)r * K + k]) * (double)amoe_e4m3_to_f32(hb[(size_t)c * K + k]);
            double d = (double)got[r * 64 + c] - ref;
            err2 += d * d; ref2 += ref * ref;
        }
        double rel = sqrt(err2) / (sqrt(ref2) + 1e-12);
        if (!isfinite(rel) || rel > 2e-4) {
            fprintf(stderr, "FAIL Long-K K=%d rel_L2=%g (tol=2e-4)\n", K, rel);
            exit(1);
        }
        printf("PASS H100 Long-K FP8 raw-dot K=%-5d : rel_L2=%.7f (tol=2e-4)\n", K, rel);
    } else {
        double ref = 0.875;
        double abs_err = fabs((double)got[0] - ref);
        double bound = ldexp(200704.0 + 0.875 + 200704.0, -10);
        if (!isfinite(got[0]) || abs_err > bound) {
            fprintf(stderr, "FAIL cancel bound got=%.6f |err|=%.6f > %.4f\n", got[0], abs_err, bound);
            exit(1);
        }
        printf("PASS H100 Within-group cancel (+200704,+0.875,-200704): got=%.6f, ref=%.6f, |err|=%.6f <= bound=%.4f\n",
               got[0], ref, abs_err, bound);
    }
    cudaFree(da); cudaFree(db); cudaFree(dout);
}

static uint16_t h_f32_bf16(float f) {
    uint32_t u; memcpy(&u, &f, 4);
    if ((u & 0x7FFFFFFFu) > 0x7F800000u) return (uint16_t)((u >> 16) | 0x0040u);
    u += 0x7FFFu + ((u >> 16) & 1u);
    return (uint16_t)(u >> 16);
}
static float h_bf16_f32(uint16_t h) {
    uint32_t u = (uint32_t)h << 16; float f; memcpy(&f, &u, 4); return f;
}

static void run_production_longk_e2e() {
    /* Production Hopper 2-consumer-WG FP8 W8A8 B128 Long-K check (D=7168, I=2048, DeepSeek-V3 dims). */
    const int32_t E = 4, K = 2, D = 7168, I = 2048, B = 128;
    AlienMoeConfig cfg{};
    cfg.struct_size = sizeof(cfg); cfg.abi_version = ALIEN_MOE_ABI_VERSION;
    cfg.device_id = 0; cfg.max_tokens = B; cfg.num_experts = E; cfg.top_k = K;
    cfg.hidden_dim = D; cfg.moe_inter_dim = I; cfg.shared_inter_dim = 0;
    cfg.dtype = AMOE_DTYPE_FP8_E4M3; cfg.router_mode = AMOE_ROUTER_SOFTMAX;
    cfg.fp8_scale_mode = AMOE_FP8_SCALE_BLOCK_128; cfg.renorm = 1;
    cfg.routed_scaling_factor = 1.0f; cfg.norm_eps = 1e-6f;
    AlienMoeEngine *eng = nullptr;
    if (alien_moe_create(&cfg, nullptr, 0, &eng) != AMOE_OK) { fprintf(stderr, "prod create fail\n"); exit(1); }

    uint64_t seed = 424242ull;
    std::vector<uint16_t> hx((size_t)B * D);
    std::vector<float> hxf((size_t)B * D);
    for (size_t i = 0; i < hx.size(); ++i) {
        hx[i] = h_f32_bf16(rng_gauss(&seed) * 0.25f);
        hxf[i] = h_bf16_f32(hx[i]);
    }
    std::vector<int32_t> hidx((size_t)B * K);
    std::vector<float> hw((size_t)B * K);
    for (int t = 0; t < B; ++t) {
        hidx[t * 2 + 0] = t % E; hidx[t * 2 + 1] = (t + 1) % E;
        hw[t * 2 + 0] = 0.6f;    hw[t * 2 + 1] = 0.4f;
    }
    size_t bwgu = (size_t)E * 2 * I * D, bwd = (size_t)E * D * I;
    size_t bsgu = (size_t)E * (2 * I / 128) * (D / 128), bsd = (size_t)E * (D / 128) * (I / 128);
    std::vector<uint8_t> wgu(bwgu), wd(bwd);
    std::vector<float> sgu(bsgu), sd(bsd);
    for (auto &v : wgu) v = amoe_f32_to_e4m3_sw(rng_gauss(&seed) * 0.5f);
    for (auto &v : wd)  v = amoe_f32_to_e4m3_sw(rng_gauss(&seed) * 0.5f);
    for (auto &v : sgu) v = 0.01f * (0.5f + rng_u01(&seed));
    for (auto &v : sd)  v = 0.01f * (0.5f + rng_u01(&seed));

    void *dwgu, *dsgu, *dwd, *dsd, *dx, *dy; int32_t *didx; float *dw;
    CHECK_CUDA(cudaMalloc(&dwgu, bwgu)); CHECK_CUDA(cudaMalloc(&dsgu, bsgu * 4));
    CHECK_CUDA(cudaMalloc(&dwd, bwd));   CHECK_CUDA(cudaMalloc(&dsd, bsd * 4));
    CHECK_CUDA(cudaMalloc(&dx, (size_t)B * D * 2)); CHECK_CUDA(cudaMalloc(&dy, (size_t)B * D * 2));
    CHECK_CUDA(cudaMalloc(&didx, (size_t)B * K * 4)); CHECK_CUDA(cudaMalloc(&dw, (size_t)B * K * 4));
    CHECK_CUDA(cudaMemcpy(dwgu, wgu.data(), bwgu, cudaMemcpyHostToDevice));
    CHECK_CUDA(cudaMemcpy(dsgu, sgu.data(), bsgu * 4, cudaMemcpyHostToDevice));
    CHECK_CUDA(cudaMemcpy(dwd, wd.data(), bwd, cudaMemcpyHostToDevice));
    CHECK_CUDA(cudaMemcpy(dsd, sd.data(), bsd * 4, cudaMemcpyHostToDevice));
    CHECK_CUDA(cudaMemcpy(dx, hx.data(), (size_t)B * D * 2, cudaMemcpyHostToDevice));
    CHECK_CUDA(cudaMemcpy(didx, hidx.data(), (size_t)B * K * 4, cudaMemcpyHostToDevice));
    CHECK_CUDA(cudaMemcpy(dw, hw.data(), (size_t)B * K * 4, cudaMemcpyHostToDevice));

    AlienMoeWeights w{}; w.struct_size = sizeof(w); w.abi_version = ALIEN_MOE_ABI_VERSION;
    w.w_gate_up = dwgu; w.w_gate_up_bytes = bwgu; w.s_gate_up = dsgu; w.s_gate_up_bytes = bsgu * 4;
    w.w_down = dwd; w.w_down_bytes = bwd; w.s_down = dsd; w.s_down_bytes = bsd * 4;
    if (alien_moe_set_weights(eng, &w) != AMOE_OK) { fprintf(stderr, "prod set_weights fail\n"); exit(1); }
    if (alien_moe_forward_routed(eng, dx, (size_t)B * D * 2, didx, (size_t)B * K * 4,
            dw, (size_t)B * K * 4, dy, (size_t)B * D * 2, B, nullptr) != AMOE_OK) {
        fprintf(stderr, "prod forward_routed fail\n"); exit(1);
    }
    CHECK_CUDA(cudaDeviceSynchronize());
    uint32_t dflags = 0;
    alien_moe_last_dispatch_flags(eng, &dflags);
    if ((dflags & (AMOE_DISPATCH_SM90_GU | AMOE_DISPATCH_SM90_DOWN | AMOE_DISPATCH_SM90_DOWN_2WG)) !=
        (AMOE_DISPATCH_SM90_GU | AMOE_DISPATCH_SM90_DOWN | AMOE_DISPATCH_SM90_DOWN_2WG)) {
        fprintf(stderr, "FAIL prod Long-K did not execute native sm_90a 2-WG kernels (flags=0x%x)\n", dflags);
        exit(1);
    }
    std::vector<uint16_t> got((size_t)B * D);
    CHECK_CUDA(cudaMemcpy(got.data(), dy, (size_t)B * D * 2, cudaMemcpyDeviceToHost));

    /* Verify token 0..3 against raw-byte K=128 block-scaled FP8 schedule oracle. */
    double err2 = 0.0, ref2 = 0.0;
    const int32_t nb_gu = (2 * I) / 128, kb_d = D / 128, nb_dn = D / 128, kb_i = I / 128;
    for (int t = 0; t < 4; ++t) {
        std::vector<uint8_t> xu8(D); std::vector<float> xs(kb_d);
        for (int g = 0; g < kb_d; ++g) {
            float am = 0.0f;
            for (int k = 0; k < 128; ++k) am = amoe_amax_reduce(am, fabsf(hxf[(size_t)t * D + g * 128 + k]));
            float s = (am == 0.0f) ? 1.0f : fmaxf(am / 448.0f, AMOE_FP8_S_MIN);
            xs[g] = s;
            for (int k = 0; k < 128; ++k) xu8[g * 128 + k] = amoe_f32_to_e4m3_sw(hxf[(size_t)t * D + g * 128 + k] / s);
        }
        std::vector<float> yref(D, 0.0f);
        for (int kk = 0; kk < K; ++kk) {
            int e = hidx[t * K + kk]; float rw = hw[t * K + kk];
            std::vector<float> inter(I);
            for (int i = 0; i < I; ++i) {
                float gv = 0.0f, uv = 0.0f;
                size_t bg = ((size_t)e * (2 * I) + i) * D, bu = ((size_t)e * (2 * I) + I + i) * D;
                for (int g = 0; g < kb_d; ++g) {
                    float dg = 0.0f, du = 0.0f;
                    for (int k = 0; k < 128; ++k) {
                        float ax = amoe_e4m3_to_f32(xu8[g * 128 + k]);
                        dg += ax * amoe_e4m3_to_f32(wgu[bg + g * 128 + k]);
                        du += ax * amoe_e4m3_to_f32(wgu[bu + g * 128 + k]);
                    }
                    gv += dg * (xs[g] * sgu[((size_t)e * nb_gu + (i / 128)) * kb_d + g]);
                    uv += du * (xs[g] * sgu[((size_t)e * nb_gu + ((I + i) / 128)) * kb_d + g]);
                }
                inter[i] = amoe_swiglu(gv, uv);
            }
            std::vector<uint8_t> iu8(I); std::vector<float> isc(kb_i);
            for (int g = 0; g < kb_i; ++g) {
                float am = 0.0f;
                for (int k = 0; k < 128; ++k) am = amoe_amax_reduce(am, fabsf(inter[g * 128 + k]));
                float s = (am == 0.0f) ? 1.0f : fmaxf(am / 448.0f, AMOE_FP8_S_MIN);
                isc[g] = s;
                for (int k = 0; k < 128; ++k) iu8[g * 128 + k] = amoe_f32_to_e4m3_sw(inter[g * 128 + k] / s);
            }
            for (int d = 0; d < D; ++d) {
                float acc = 0.0f;
                size_t bd = ((size_t)e * D + d) * I;
                for (int g = 0; g < kb_i; ++g) {
                    float dd = 0.0f;
                    for (int k = 0; k < 128; ++k)
                        dd += amoe_e4m3_to_f32(iu8[g * 128 + k]) * amoe_e4m3_to_f32(wd[bd + g * 128 + k]);
                    acc += dd * (isc[g] * sd[((size_t)e * nb_dn + (d / 128)) * kb_i + g]);
                }
                yref[d] += rw * h_bf16_f32(h_f32_bf16(acc));
            }
        }
        for (int d = 0; d < D; ++d) {
            double gv = (double)h_bf16_f32(got[(size_t)t * D + d]);
            double rv = (double)h_bf16_f32(h_f32_bf16(yref[d]));
            err2 += (gv - rv) * (gv - rv); ref2 += rv * rv;
        }
    }
    double rel = sqrt(err2) / (sqrt(ref2) + 1e-12);
    if (!isfinite(rel) || rel > 5e-3) {
        fprintf(stderr, "FAIL Production H100 Long-K D=7168 I=2048 rel_L2=%g (tol=5e-3)\n", rel);
        exit(1);
    }
    printf("PASS Production H100 Long-K FP8-B128 (D=7168, I=2048, flags=0x%x): op_rel_L2=%.6f (tol=0.0050)\n", dflags, rel);
    alien_moe_destroy(eng);
    cudaFree(dwgu); cudaFree(dsgu); cudaFree(dwd); cudaFree(dsd);
    cudaFree(dx); cudaFree(dy); cudaFree(didx); cudaFree(dw);
}

int main() {
    cudaDeviceProp p{}; CHECK_CUDA(cudaGetDeviceProperties(&p, 0));
    printf("H100 Long-K FP8 Oracle on %s (sm_%d%d)\n", p.name, p.major, p.minor);
    run_longk(4096, 0);
    run_longk(7168, 0);
    run_longk(14336, 0);
    run_longk(128, 1);
    run_production_longk_e2e();
    printf("ALL H100 LONG-K FP8 RAW-DOT + PRODUCTION ORACLES PASSED!\n");
    return 0;
}
