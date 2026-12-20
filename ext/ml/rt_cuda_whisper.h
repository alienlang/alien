#ifndef ALIEN_ML_RT_CUDA_WHISPER_H
#define ALIEN_ML_RT_CUDA_WHISPER_H

/* -------------------------------------------------------------------------
 * Whisper-Large-v3 Native FP16 Speech-to-Text CUDA kernels (Wave 5 Stream 10)
 *
 * Kernels (all stream-ordered and CUDA-Graph capturable once WHISPER_PREPARE
 * or any kernel has loaded RT_WHISPER_PTX):
 *   WHISPER_PREPARE
 *   WHISPER_MEL_TABLES dft_out fb_out
 *   WHISPER_WAV_LOAD_F32 path dst clip_idx n_samples
 *   WHISPER_AUDIO_FRAME wav frames B n_samples n_frames
 *   WHISPER_DFT_POWER dft power n_rows
 *   WHISPER_LOG_MEL_NORM mel_lin mel_out B n_mels n_frames [dst_clip]
 *   WHISPER_CONV1D_WPREP w_in w_out C_out C_in K
 *   WHISPER_IM2COL_CONV1 mel col B C_in T
 *   WHISPER_GELU_IM2COL_S2 x_in col B T_in C_in
 *   WHISPER_GELU_EXACT x y n
 *   WHISPER_GELU_ADD_POS x pos out B S D
 *   WHISPER_LAYERNORM_F16 x r rbias w b xsum y M D eps
 *   WHISPER_SPLIT_QKV_BHSD qkv q k v B S H D
 *   WHISPER_SPLIT_KV_BHSD kv k v B S H D
 *   WHISPER_BHSD_TO_BSD in out B H S D
 *   WHISPER_ENC_ATTN_F16 q k v o B H S D scale
 *   WHISPER_DEC_EMBED_LN tok pos_ptr tok_emb pos_emb ln_w ln_b h_out xn_out B D V max_pos eps
 *   WHISPER_SELF_ATTN_DECODE qkv self_k self_v out pos_ptr B H max_T D scale
 *   WHISPER_CROSS_ATTN_DECODE q cross_k cross_v out scratch B H S_enc D splits scale
 *   WHISPER_F16_GEMM_SMALLM x w bias out M N K gelu
 *   WHISPER_ARGMAX_STEP logits tok_out hist_out pos_ptr B V ld_v max_T write_hist
 *   WHISPER_CAST_F16_TO_F32 src dst n
 *   WHISPER_RANDN_F16 out seed mean std
 *
 * RT_WHISPER_PTX is generated from whisper_kernels.cu below via
 * tools/scripts/verify-ptx-repro.aln --write rt_cuda_whisper
 * (nvcc 12.8 -ptx -arch=sm_80 -std=c++17 -O3; verified 0 spills sm_80 & sm_90).
 * ------------------------------------------------------------------------- */

#include <math.h>
#include <stdarg.h>
#include "rt_common.h"
#include "rt_path_guard.h"

#if 0
---- whisper_kernels.cu (CUDA C reference source of RT_WHISPER_PTX) ----
// Alien-ML Whisper-Large-v3 Native FP16 CUDA kernels (CUDA C reference source for RT_WHISPER_PTX).
// Device-only build: nvcc -ptx -arch=sm_80 -std=c++17 -O3 whisper_kernels.cu

typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned long long u64;
typedef int i32;
struct __align__(16) u32x4 { u32 x, y, z, w; };

extern "C" {
__device__ float __nv_erff(float);
__device__ float __nv_expf(float);
__device__ float __nv_logf(float);
__device__ float __nv_log10f(float);
__device__ float __nv_rsqrtf(float);
__device__ float __nv_sqrtf(float);
__device__ float __nv_cosf(float);
}

static __device__ __forceinline__ u32 tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ntid_x() { u32 r; asm("mov.u32 %0, %%ntid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_y() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 nctaid_x() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ void bar_sync() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ u32 smem_addr(const void *p) {
    u32 r; asm("{ .reg .u64 t; cvta.to.shared.u64 t, %1; cvt.u32.u64 %0, t; }" : "=r"(r) : "l"(p)); return r;
}
static __device__ __forceinline__ float h2f(u16 h) { float r; asm("cvt.f32.f16 %0, %1;" : "=f"(r) : "h"(h)); return r; }
static __device__ __forceinline__ u16 f2h(float x) { u16 r; asm("cvt.rn.f16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ u32 pack_h2(float lo, float hi) {
    u32 r; asm("cvt.rn.f16x2.f32 %0, %1, %2;" : "=r"(r) : "f"(hi), "f"(lo)); return r;
}
static __device__ __forceinline__ void unpack_h2(u32 w, float &lo, float &hi) {
    u16 h0 = (u16)(w & 0xffffu);
    u16 h1 = (u16)(w >> 16);
    lo = h2f(h0);
    hi = h2f(h1);
}
static __device__ __forceinline__ u32x4 ld_cs_v4(const u32x4 *p) {
    u32x4 v;
    asm volatile("ld.global.cs.v4.u32 {%0, %1, %2, %3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w) : "l"(p));
    return v;
}
static __device__ __forceinline__ u32 ld_cs_u32(const u32 *p) {
    u32 v; asm volatile("ld.global.cs.u32 %0, [%1];" : "=r"(v) : "l"(p)); return v;
}
static __device__ __forceinline__ float ex2_approx(float x) {
    float r; asm("ex2.approx.ftz.f32 %0, %1;" : "=f"(r) : "f"(x)); return r;
}
static __device__ __forceinline__ float fmax_f(float a, float b) {
    float r; asm("max.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r;
}
static __device__ __forceinline__ float shfl_xor_f(float v, int m) {
    float r; asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=f"(r) : "f"(v), "r"(m)); return r;
}
static __device__ __forceinline__ u32 shfl_xor_u(u32 v, int m) {
    u32 r; asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(r) : "r"(v), "r"(m)); return r;
}
static __device__ __forceinline__ float warp_sum(float v) {
    v += shfl_xor_f(v, 16);
    v += shfl_xor_f(v, 8);
    v += shfl_xor_f(v, 4);
    v += shfl_xor_f(v, 2);
    v += shfl_xor_f(v, 1);
    return v;
}
static __device__ __forceinline__ float shfl_xor_m(float v, int m, u32 mask) {
    float r; asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, %3;" : "=f"(r) : "f"(v), "r"(m), "r"(mask)); return r;
}
static __device__ __forceinline__ float sum8(float v, u32 mask) {
    v += shfl_xor_m(v, 4, mask);
    v += shfl_xor_m(v, 2, mask);
    v += shfl_xor_m(v, 1, mask);
    return v;
}
static __device__ __forceinline__ float max4(float v) {
    v = fmax_f(v, shfl_xor_f(v, 2));
    return fmax_f(v, shfl_xor_f(v, 1));
}
static __device__ __forceinline__ float sum4(float v) {
    v += shfl_xor_f(v, 2);
    return v + shfl_xor_f(v, 1);
}
static __device__ __forceinline__ float warp_max(float v) {
    v = fmax_f(v, shfl_xor_f(v, 16));
    v = fmax_f(v, shfl_xor_f(v, 8));
    v = fmax_f(v, shfl_xor_f(v, 4));
    v = fmax_f(v, shfl_xor_f(v, 2));
    return fmax_f(v, shfl_xor_f(v, 1));
}
static __device__ __forceinline__ float gelu_exact(float x) {
    return 0.5f * x * (1.0f + __nv_erff(x * 0.7071067811865475244f));
}
static __device__ __forceinline__ void mma_f16(float *d, u32 a0, u32 a1, u32 a2, u32 a3, u32 b0, u32 b1) {
    asm volatile("mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 "
                 "{%0, %1, %2, %3}, {%4, %5, %6, %7}, {%8, %9}, {%0, %1, %2, %3};"
                 : "+f"(d[0]), "+f"(d[1]), "+f"(d[2]), "+f"(d[3])
                 : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
}
static __device__ __forceinline__ void ldsm_x4(u32 addr, u32 &r0, u32 &r1, u32 &r2, u32 &r3) {
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0, %1, %2, %3}, [%4];"
                 : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(addr));
}
static __device__ __forceinline__ void ldsm_x2(u32 addr, u32 &r0, u32 &r1) {
    asm volatile("ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%0, %1}, [%2];"
                 : "=r"(r0), "=r"(r1) : "r"(addr));
}
static __device__ __forceinline__ void ldsm_x2_trans(u32 addr, u32 &r0, u32 &r1) {
    asm volatile("ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%0, %1}, [%2];"
                 : "=r"(r0), "=r"(r1) : "r"(addr));
}
static __device__ __forceinline__ void cp_async16(u32 dst, const void *src) {
    asm volatile("cp.async.cg.shared.global [%0], [%1], 16;" :: "r"(dst), "l"(src) : "memory");
}
static __device__ __forceinline__ void cp_commit() { asm volatile("cp.async.commit_group;" ::: "memory"); }
static __device__ __forceinline__ void cp_wait1() { asm volatile("cp.async.wait_group 1;" ::: "memory"); }
static __device__ __forceinline__ void cp_wait0() { asm volatile("cp.async.wait_group 0;" ::: "memory"); }

// 1. Reflect-pad(200) + extract [B * n_frames, 400] F32 frames (hop=160, n_fft=400).
extern "C" __global__ void __launch_bounds__(256) whisper_audio_frame(
    const float *wav, float *frames, u32 B, u32 n_samples, u32 n_frames) {
    u64 row = (u64)ctaid_x();
    u32 b = (u32)(row / n_frames);
    u32 f = (u32)(row % n_frames);
    if (b >= B) return;
    const float *w = wav + (u64)b * n_samples;
    float *out = frames + row * 400ULL;
    i32 start = (i32)f * 160 - 200;
    i32 n = (i32)n_samples;
    for (u32 i = tid_x(); i < 400u; i += 256u) {
        i32 idx = start + (i32)i;
        if (idx < 0) idx = -idx;
        if (idx >= n) idx = 2 * n - 2 - idx;
        if (idx < 0) idx = 0;
        if (idx >= n) idx = n - 1;
        out[i] = w[(u64)idx];
    }
}

// 2. Power spectrum: power[r, k] = re[r, k]^2 + im[r, k]^2 from dft[r, 402].
extern "C" __global__ void __launch_bounds__(256) whisper_dft_power(
    const float *dft, float *power, u64 n_rows) {
    u64 idx = (u64)ctaid_x() * 256ULL + tid_x();
    u64 total = n_rows * 201ULL;
    if (idx >= total) return;
    u64 r = idx / 201ULL;
    u32 k = (u32)(idx % 201ULL);
    float re = dft[r * 402ULL + k];
    float im = dft[r * 402ULL + 201ULL + k];
    power[idx] = re * re + im * im;
}

// 3. Whisper log10 + per-clip max-8 clamp + (x+4)/4 + transpose [B, T, M] -> [B, M, T] (FP16 or F32).
extern "C" __global__ void __launch_bounds__(256) whisper_log_mel_norm(
    const float *mel_lin, void *mel_out, u32 B, u32 n_mels, u32 n_frames, u32 out_f16) {
    __shared__ float smax[8];
    u32 b = ctaid_x();
    if (b >= B) return;
    u32 tid = tid_x(), lane = tid & 31u, warp = tid >> 5;
    u64 n = (u64)n_frames * n_mels;
    const float *src = mel_lin + (u64)b * n;
    float mx = -1e30f;
    for (u64 i = tid; i < n; i += 256u) {
        float v = src[i];
        if (v < 1e-10f) v = 1e-10f;
        float lv = __nv_log10f(v);
        mx = fmax_f(mx, lv);
    }
    mx = warp_max(mx);
    if (lane == 0) smax[warp] = mx;
    bar_sync();
    if (warp == 0) {
        float wv = lane < 8u ? smax[lane] : -1e30f;
        wv = warp_max(wv);
        if (lane == 0) smax[0] = wv;
    }
    bar_sync();
    float floor_v = smax[0] - 8.0f;
    u64 base_out = (u64)b * n;
    for (u64 i = tid; i < n; i += 256u) {
        u32 t = (u32)(i / n_mels);
        u32 m = (u32)(i % n_mels);
        float v = src[i];
        if (v < 1e-10f) v = 1e-10f;
        float lv = __nv_log10f(v);
        if (lv < floor_v) lv = floor_v;
        float res = (lv + 4.0f) * 0.25f;
        u64 dst_i = base_out + (u64)m * n_frames + t;
        if (out_f16) ((u16 *)mel_out)[dst_i] = f2h(res);
        else ((float *)mel_out)[dst_i] = res;
    }
}

// 4. Conv1D weight transpose: [C_out, C_in, K] -> [C_out, K * C_in] (k-major, FP16).
extern "C" __global__ void __launch_bounds__(256) whisper_conv1d_wprep(
    const u16 *w_in, u16 *w_out, u32 C_out, u32 C_in, u32 K) {
    u64 idx = (u64)ctaid_x() * 256ULL + tid_x();
    u64 total = (u64)C_out * C_in * K;
    if (idx >= total) return;
    u32 k = (u32)(idx % K);
    u64 rem = idx / K;
    u32 cin = (u32)(rem % C_in);
    u32 cout = (u32)(rem / C_in);
    u64 out_i = ((u64)cout * K + k) * C_in + cin;
    w_out[out_i] = w_in[idx];
}

// 5. Conv1 im2col: mel[B, C_in, T] -> col[B * T, 3 * C_in] (stride=1, pad=1, FP16).
extern "C" __global__ void __launch_bounds__(256) whisper_im2col_conv1(
    const u16 *mel, u16 *col, u32 B, u32 C_in, u32 T) {
    u64 idx = (u64)ctaid_x() * 256ULL + tid_x();
    u32 K_tot = 3u * C_in;
    u64 total = (u64)B * T * K_tot;
    if (idx >= total) return;
    u32 kc = (u32)(idx % K_tot);
    u64 bt = idx / K_tot;
    u32 b = (u32)(bt / T);
    u32 t = (u32)(bt % T);
    u32 k = kc / C_in;
    u32 c = kc % C_in;
    i32 ti = (i32)t + (i32)k - 1;
    u16 v = 0;
    if (ti >= 0 && ti < (i32)T) {
        v = mel[((u64)b * C_in + c) * T + (u64)ti];
    }
    col[idx] = v;
}

// 6. Fused exact erf GELU + Conv2 strided im2col (k=3, stride=2, pad=1, FP16).
extern "C" __global__ void __launch_bounds__(256) whisper_gelu_im2col_s2(
    const u16 *x_in, u16 *col, u32 B, u32 T_in, u32 C_in) {
    u32 T_out = T_in >> 1;
    u32 C8 = C_in >> 3;
    u32 K8 = 3u * C8;
    u64 idx = (u64)ctaid_x() * 256ULL + tid_x();
    u64 total = (u64)B * T_out * K8;
    if (idx >= total) return;
    u32 kc8 = (u32)(idx % K8);
    u64 bt = idx / K8;
    u32 b = (u32)(bt / T_out);
    u32 t_out = (u32)(bt % T_out);
    u32 k = kc8 / C8;
    u32 c8 = kc8 % C8;
    i32 ti = (i32)(t_out * 2u) + (i32)k - 1;
    u32x4 out_v = {0u, 0u, 0u, 0u};
    if (ti >= 0 && ti < (i32)T_in) {
        const u32x4 *src = (const u32x4 *)(x_in + ((u64)b * T_in + (u64)ti) * C_in);
        u32x4 v = src[c8];
        float a0, a1;
        unpack_h2(v.x, a0, a1); out_v.x = pack_h2(gelu_exact(a0), gelu_exact(a1));
        unpack_h2(v.y, a0, a1); out_v.y = pack_h2(gelu_exact(a0), gelu_exact(a1));
        unpack_h2(v.z, a0, a1); out_v.z = pack_h2(gelu_exact(a0), gelu_exact(a1));
        unpack_h2(v.w, a0, a1); out_v.w = pack_h2(gelu_exact(a0), gelu_exact(a1));
    }
    ((u32x4 *)col)[idx] = out_v;
}

// 7. Vectorized exact erf GELU (FP16, n % 8 == 0).
extern "C" __global__ void __launch_bounds__(256) whisper_gelu_exact_v4(
    const u32x4 *x, u32x4 *y, u64 n8) {
    u64 stride = (u64)ntid_x() * nctaid_x();
    for (u64 i = (u64)ctaid_x() * 256ULL + tid_x(); i < n8; i += stride) {
        u32x4 v = x[i];
        u32x4 o;
        float a0, a1;
        unpack_h2(v.x, a0, a1); o.x = pack_h2(gelu_exact(a0), gelu_exact(a1));
        unpack_h2(v.y, a0, a1); o.y = pack_h2(gelu_exact(a0), gelu_exact(a1));
        unpack_h2(v.z, a0, a1); o.z = pack_h2(gelu_exact(a0), gelu_exact(a1));
        unpack_h2(v.w, a0, a1); o.w = pack_h2(gelu_exact(a0), gelu_exact(a1));
        y[i] = o;
    }
}

// 8. Fused exact erf GELU + encoder sinusoidal positional embedding add (FP16, D % 8 == 0).
extern "C" __global__ void __launch_bounds__(256) whisper_gelu_add_pos(
    const u32x4 *x, const u32x4 *pos, u32x4 *out, u32 B, u32 S, u32 D8) {
    u64 total = (u64)B * S * D8;
    u64 sd8 = (u64)S * D8;
    u64 stride = (u64)ntid_x() * nctaid_x();
    for (u64 i = (u64)ctaid_x() * 256ULL + tid_x(); i < total; i += stride) {
        u64 pi = i % sd8;
        u32x4 vx = x[i];
        u32x4 vp = pos[pi];
        u32x4 o;
        float x0, x1, p0, p1;
        unpack_h2(vx.x, x0, x1); unpack_h2(vp.x, p0, p1);
        o.x = pack_h2(h2f(f2h(gelu_exact(x0))) + p0, h2f(f2h(gelu_exact(x1))) + p1);
        unpack_h2(vx.y, x0, x1); unpack_h2(vp.y, p0, p1);
        o.y = pack_h2(h2f(f2h(gelu_exact(x0))) + p0, h2f(f2h(gelu_exact(x1))) + p1);
        unpack_h2(vx.z, x0, x1); unpack_h2(vp.z, p0, p1);
        o.z = pack_h2(h2f(f2h(gelu_exact(x0))) + p0, h2f(f2h(gelu_exact(x1))) + p1);
        unpack_h2(vx.w, x0, x1); unpack_h2(vp.w, p0, p1);
        o.w = pack_h2(h2f(f2h(gelu_exact(x0))) + p0, h2f(f2h(gelu_exact(x1))) + p1);
        out[i] = o;
    }
}

// 9. Fused Residual + Optional Bias + Exact Two-Pass LayerNorm (FP16, 256 threads, 0 stack, 0 spills).
// Fast register-cached path for D == 1280 (5 explicit scalars per thread: zero stack, zero 2nd/3rd global read).
extern "C" __global__ void __launch_bounds__(256) whisper_layernorm_f16(
    const u16 *x, const u16 *r, const u16 *rbias, const u16 *w, const u16 *b,
    u16 *xsum, u16 *y, u32 M, u32 D, float eps) {
    __shared__ float s_buf[8];
    u32 row = ctaid_x();
    if (row >= M) return;
    u32 tid = tid_x(), lane = tid & 31u, warp = tid >> 5;
    u64 base = (u64)row * D;
    const u16 *xr = x + base;
    const u16 *rr = r ? (r + base) : 0;
    u16 *xsr = xsum ? (xsum + base) : 0;
    u16 *yr = y + base;

    if (D == 1280u) {
        auto load1 = [&](u32 d) -> float {
            float vx = h2f(xr[d]);
            if (rr) {
                float vr = h2f(rr[d]);
                if (rbias) vr = h2f(f2h(vr + h2f(rbias[d])));
                vx = h2f(f2h(vx + vr));
            }
            if (xsr) xsr[d] = f2h(vx);
            return vx;
        };
        float v0 = load1(tid);
        float v1 = load1(tid + 256u);
        float v2 = load1(tid + 512u);
        float v3 = load1(tid + 768u);
        float v4 = load1(tid + 1024u);
        float sum = warp_sum(v0 + v1 + v2 + v3 + v4);
        if (lane == 0) s_buf[warp] = sum;
        bar_sync();
        if (warp == 0) {
            float ws = warp_sum(lane < 8u ? s_buf[lane] : 0.0f);
            if (lane == 0) s_buf[0] = ws * (1.0f / 1280.0f);
        }
        bar_sync();
        float mean = s_buf[0];
        float d0 = v0 - mean, d1 = v1 - mean, d2 = v2 - mean, d3 = v3 - mean, d4 = v4 - mean;
        float vs = warp_sum(d0 * d0 + d1 * d1 + d2 * d2 + d3 * d3 + d4 * d4);
        if (lane == 0) s_buf[warp] = vs;
        bar_sync();
        if (warp == 0) {
            float wv = warp_sum(lane < 8u ? s_buf[lane] : 0.0f);
            if (lane == 0) s_buf[0] = __nv_rsqrtf(wv * (1.0f / 1280.0f) + eps);
        }
        bar_sync();
        float rstd = s_buf[0];
        yr[tid]         = f2h(d0 * rstd * h2f(w[tid])         + h2f(b[tid]));
        yr[tid + 256u]  = f2h(d1 * rstd * h2f(w[tid + 256u])  + h2f(b[tid + 256u]));
        yr[tid + 512u]  = f2h(d2 * rstd * h2f(w[tid + 512u])  + h2f(b[tid + 512u]));
        yr[tid + 768u]  = f2h(d3 * rstd * h2f(w[tid + 768u])  + h2f(b[tid + 768u]));
        yr[tid + 1024u] = f2h(d4 * rstd * h2f(w[tid + 1024u]) + h2f(b[tid + 1024u]));
        return;
    }

    float sum = 0.0f;
    for (u32 d = tid; d < D; d += 256u) {
        float vx = h2f(xr[d]);
        if (rr) {
            float vr = h2f(rr[d]);
            if (rbias) vr = h2f(f2h(vr + h2f(rbias[d])));
            vx = h2f(f2h(vx + vr));
        }
        if (xsr) xsr[d] = f2h(vx);
        sum += vx;
    }
    sum = warp_sum(sum);
    if (lane == 0) s_buf[warp] = sum;
    bar_sync();
    if (warp == 0) {
        float ws = lane < 8u ? s_buf[lane] : 0.0f;
        ws = warp_sum(ws);
        if (lane == 0) s_buf[0] = ws / (float)D;
    }
    bar_sync();
    float mean = s_buf[0];

    const u16 *src = xsr ? xsr : xr;
    float var_sum = 0.0f;
    for (u32 d = tid; d < D; d += 256u) {
        float df = h2f(src[d]) - mean;
        var_sum += df * df;
    }
    var_sum = warp_sum(var_sum);
    if (lane == 0) s_buf[warp] = var_sum;
    bar_sync();
    if (warp == 0) {
        float wv = lane < 8u ? s_buf[lane] : 0.0f;
        wv = warp_sum(wv);
        if (lane == 0) s_buf[0] = __nv_rsqrtf(wv / (float)D + eps);
    }
    bar_sync();
    float rstd = s_buf[0];

    for (u32 d = tid; d < D; d += 256u) {
        yr[d] = f2h((h2f(src[d]) - mean) * rstd * h2f(w[d]) + h2f(b[d]));
    }
}

// 10. Split fused QKV [B, S, 3, H, D] -> Q, K, V each [B, H, S, D] (FP16, D % 8 == 0).
extern "C" __global__ void __launch_bounds__(256) whisper_split_qkv_bhsd(
    const u32x4 *qkv, u32x4 *q, u32x4 *k, u32x4 *v, u32 B, u32 S, u32 H, u32 D8) {
    u64 total = (u64)B * S * H * D8;
    u64 hd8 = (u64)H * D8;
    u64 stride = (u64)ntid_x() * nctaid_x();
    for (u64 i = (u64)ctaid_x() * 256ULL + tid_x(); i < total; i += stride) {
        u32 d8 = (u32)(i % D8);
        u64 rem = i / D8;
        u32 h = (u32)(rem % H);
        rem /= H;
        u32 s = (u32)(rem % S);
        u32 b = (u32)(rem / S);
        u64 row = ((u64)b * S + s) * 3ULL * hd8 + (u64)h * D8 + d8;
        u64 dst = (((u64)b * H + h) * S + s) * D8 + d8;
        q[dst] = qkv[row];
        k[dst] = qkv[row + hd8];
        v[dst] = qkv[row + 2ULL * hd8];
    }
}

// 11. Split fused Cross-KV [B, S, 2, H, D] -> K, V each [B, H, S, D] (FP16, D % 8 == 0).
extern "C" __global__ void __launch_bounds__(256) whisper_split_kv_bhsd(
    const u32x4 *kv, u32x4 *k, u32x4 *v, u32 B, u32 S, u32 H, u32 D8) {
    u64 total = (u64)B * S * H * D8;
    u64 hd8 = (u64)H * D8;
    u64 stride = (u64)ntid_x() * nctaid_x();
    for (u64 i = (u64)ctaid_x() * 256ULL + tid_x(); i < total; i += stride) {
        u32 d8 = (u32)(i % D8);
        u64 rem = i / D8;
        u32 h = (u32)(rem % H);
        rem /= H;
        u32 s = (u32)(rem % S);
        u32 b = (u32)(rem / S);
        u64 row = ((u64)b * S + s) * 2ULL * hd8 + (u64)h * D8 + d8;
        u64 dst = (((u64)b * H + h) * S + s) * D8 + d8;
        k[dst] = kv[row];
        v[dst] = kv[row + hd8];
    }
}

// 12. Unpermute [B, H, S, D] -> [B, S, H * D] (FP16, D % 8 == 0).
extern "C" __global__ void __launch_bounds__(256) whisper_bhsd_to_bsd(
    const u32x4 *in, u32x4 *out, u32 B, u32 H, u32 S, u32 D8) {
    u64 total = (u64)B * S * H * D8;
    u64 stride = (u64)ntid_x() * nctaid_x();
    for (u64 i = (u64)ctaid_x() * 256ULL + tid_x(); i < total; i += stride) {
        u32 d8 = (u32)(i % D8);
        u64 rem = i / D8;
        u32 h = (u32)(rem % H);
        rem /= H;
        u32 s = (u32)(rem % S);
        u32 b = (u32)(rem / S);
        u64 src = (((u64)b * H + h) * S + s) * D8 + d8;
        out[i] = in[src];
    }
}

// 13. Native FP16 Tensor Core Bidirectional FlashAttention-2 (D=64, Br=128, Bc=32, 8 warps = 256 threads).
// 2x K/V reuse via Br=128 with 2-stage cp.async pipelining; 18KB SMEM, 0 spills sm_80/sm_90.
#define FA_LD 72
extern "C" __global__ void __launch_bounds__(256) whisper_enc_attn_f16_d64(
    const u16 *Q, const u16 *K, const u16 *V, u16 *O, u32 BH, u32 S, float scale) {
    __shared__ __align__(16) u16 sK[2][32 * FA_LD];
    __shared__ __align__(16) u16 sV[2][32 * FA_LD];
    u32 q_tile = ctaid_x();
    u32 bh = ctaid_y();
    if (bh >= BH) return;
    u32 q0 = q_tile * 128u;
    if (q0 >= S) return;

    u32 tid = tid_x(), lane = tid & 31u, warp = tid >> 5;
    u32 g = lane >> 2, t = lane & 3u;
    u64 head_base = (u64)bh * S * 64ULL;
    const u16 *Qh = Q + head_base;
    const u16 *Kh = K + head_base;
    const u16 *Vh = V + head_base;
    u16 *Oh = O + head_base;

    // Stage all 128 query rows across sK[0..1] (rows 0..63) and sV[0..1] (rows 64..127), then ldmatrix into q_reg.
    for (u32 idx = tid; idx < 128u * 8u; idx += 256u) {
        u32 r = idx >> 3, c8 = idx & 7u;
        u32 qr = q0 + r;
        u32x4 val = {0u, 0u, 0u, 0u};
        if (qr < S) val = ((const u32x4 *)(Qh + (u64)qr * 64ULL))[c8];
        u32 lr = r & 31u;
        u16 *dst = (r < 64u) ? (sK[r >> 5] + lr * FA_LD + c8 * 8u)
                             : (sV[(r - 64u) >> 5] + lr * FA_LD + c8 * 8u);
        *(u32x4 *)dst = val;
    }
    bar_sync();

    u32 q_reg[4][4];
    u32 wr0 = warp * 16u;
    u16 *qbase = (wr0 < 64u) ? sK[wr0 >> 5] : sV[(wr0 - 64u) >> 5];
    u32 qlr0 = wr0 & 31u;
#pragma unroll
    for (u32 ks = 0; ks < 4u; ++ks) {
        u32 sr = qlr0 + (lane & 15u);
        u32 sc = ks * 16u + ((lane >> 4) & 1u) * 8u;
        ldsm_x4(smem_addr(qbase + sr * FA_LD + sc), q_reg[ks][0], q_reg[ks][1], q_reg[ks][2], q_reg[ks][3]);
    }
    bar_sync();

    float o_acc[8][4];
#pragma unroll
    for (int j = 0; j < 8; ++j) {
        o_acc[j][0] = 0.0f; o_acc[j][1] = 0.0f; o_acc[j][2] = 0.0f; o_acc[j][3] = 0.0f;
    }
    float m0 = -1e30f, m1 = -1e30f, l0 = 0.0f, l1 = 0.0f;
    const float scale2 = scale * 1.4426950408889634f;
    u32 n_tiles = (S + 31u) >> 5;

    auto stage_kv = [&](u32 tile_idx, u32 stage) {
        u32 k0 = tile_idx << 5;
        u32 r = tid >> 3, c8 = tid & 7u;
        u32 kr = k0 + r;
        u16 *dk = sK[stage] + r * FA_LD + c8 * 8u;
        u16 *dv = sV[stage] + r * FA_LD + c8 * 8u;
        if (kr < S) {
            cp_async16(smem_addr(dk), Kh + (u64)kr * 64ULL + c8 * 8u);
            cp_async16(smem_addr(dv), Vh + (u64)kr * 64ULL + c8 * 8u);
        } else {
            u32x4 z = {0u, 0u, 0u, 0u};
            *(u32x4 *)dk = z;
            *(u32x4 *)dv = z;
        }
        cp_commit();
    };

    if (n_tiles > 0u) stage_kv(0u, 0u);
    for (u32 ti = 0u; ti < n_tiles; ++ti) {
        u32 st = ti & 1u;
        if (ti + 1u < n_tiles) {
            stage_kv(ti + 1u, st ^ 1u);
            cp_wait1();
        } else {
            cp_wait0();
        }
        bar_sync();

        u32 k0 = ti << 5;
        float s_acc[4][4];
#pragma unroll
        for (int j = 0; j < 4; ++j) {
            s_acc[j][0] = 0.0f; s_acc[j][1] = 0.0f; s_acc[j][2] = 0.0f; s_acc[j][3] = 0.0f;
        }
#pragma unroll
        for (u32 ks = 0; ks < 4u; ++ks) {
#pragma unroll
            for (u32 j = 0; j < 4u; ++j) {
                u32 kr = j * 8u + (lane & 7u);
                u32 kc = ks * 16u + ((lane >> 3) & 1u) * 8u;
                u32 b0, b1;
                ldsm_x2(smem_addr(sK[st] + kr * FA_LD + kc), b0, b1);
                mma_f16(s_acc[j], q_reg[ks][0], q_reg[ks][1], q_reg[ks][2], q_reg[ks][3], b0, b1);
            }
        }

        float rm0 = -1e30f, rm1 = -1e30f;
#pragma unroll
        for (u32 j = 0; j < 4u; ++j) {
            u32 c0 = k0 + j * 8u + 2u * t;
            u32 c1 = c0 + 1u;
            if (c0 >= S) { s_acc[j][0] = -1e30f; s_acc[j][2] = -1e30f; }
            if (c1 >= S) { s_acc[j][1] = -1e30f; s_acc[j][3] = -1e30f; }
            rm0 = fmax_f(rm0, fmax_f(s_acc[j][0], s_acc[j][1]));
            rm1 = fmax_f(rm1, fmax_f(s_acc[j][2], s_acc[j][3]));
        }
        rm0 = max4(rm0);
        rm1 = max4(rm1);
        float nm0 = fmax_f(m0, rm0);
        float nm1 = fmax_f(m1, rm1);
        float a0 = ex2_approx((m0 - nm0) * scale2);
        float a1 = ex2_approx((m1 - nm1) * scale2);
        l0 *= a0;
        l1 *= a1;
#pragma unroll
        for (int j = 0; j < 8; ++j) {
            o_acc[j][0] *= a0; o_acc[j][1] *= a0;
            o_acc[j][2] *= a1; o_acc[j][3] *= a1;
        }
        m0 = nm0;
        m1 = nm1;

        float ps0 = 0.0f, ps1 = 0.0f;
        u32 p_reg[2][4];
#pragma unroll
        for (u32 ks = 0; ks < 2u; ++ks) {
            u32 j0 = ks * 2u, j1 = ks * 2u + 1u;
            float p00 = ex2_approx((s_acc[j0][0] - m0) * scale2);
            float p01 = ex2_approx((s_acc[j0][1] - m0) * scale2);
            float p02 = ex2_approx((s_acc[j0][2] - m1) * scale2);
            float p03 = ex2_approx((s_acc[j0][3] - m1) * scale2);
            float p10 = ex2_approx((s_acc[j1][0] - m0) * scale2);
            float p11 = ex2_approx((s_acc[j1][1] - m0) * scale2);
            float p12 = ex2_approx((s_acc[j1][2] - m1) * scale2);
            float p13 = ex2_approx((s_acc[j1][3] - m1) * scale2);
            ps0 += p00 + p01 + p10 + p11;
            ps1 += p02 + p03 + p12 + p13;
            p_reg[ks][0] = pack_h2(p00, p01);
            p_reg[ks][1] = pack_h2(p02, p03);
            p_reg[ks][2] = pack_h2(p10, p11);
            p_reg[ks][3] = pack_h2(p12, p13);
        }
        l0 += sum4(ps0);
        l1 += sum4(ps1);

#pragma unroll
        for (u32 ks = 0; ks < 2u; ++ks) {
#pragma unroll
            for (u32 j = 0; j < 8u; ++j) {
                u32 vr = ks * 16u + (lane & 15u);
                u32 vc = j * 8u;
                u32 b0, b1;
                ldsm_x2_trans(smem_addr(sV[st] + vr * FA_LD + vc), b0, b1);
                mma_f16(o_acc[j], p_reg[ks][0], p_reg[ks][1], p_reg[ks][2], p_reg[ks][3], b0, b1);
            }
        }
        bar_sync();
    }

    float inv0 = l0 > 0.0f ? (1.0f / l0) : 0.0f;
    float inv1 = l1 > 0.0f ? (1.0f / l1) : 0.0f;
    u32 r0 = q0 + wr0 + g;
    u32 r1 = r0 + 8u;
#pragma unroll
    for (u32 j = 0; j < 8u; ++j) {
        u32 col = j * 8u + 2u * t;
        if (r0 < S) *(u32 *)(Oh + (u64)r0 * 64ULL + col) = pack_h2(o_acc[j][0] * inv0, o_acc[j][1] * inv0);
        if (r1 < S) *(u32 *)(Oh + (u64)r1 * 64ULL + col) = pack_h2(o_acc[j][2] * inv1, o_acc[j][3] * inv1);
    }
}

// 14. Fused Decoder Token + Learned Pos Embed + Layer 0 LayerNorm (FP16, GPU *pos_ptr).
extern "C" __global__ void __launch_bounds__(256) whisper_dec_embed_ln(
    const i32 *tok_ids, const i32 *pos_ptr, const u16 *tok_emb, const u16 *pos_emb,
    const u16 *ln_w, const u16 *ln_b, u16 *h_out, u16 *xn_out,
    u32 B, u32 D, u32 V, u32 max_pos, float eps) {
    __shared__ float s_sum[8];
    __shared__ float s_sq[8];
    u32 b = ctaid_x();
    if (b >= B) return;
    u32 tid = tid_x(), lane = tid & 31u, warp = tid >> 5;
    i32 t_id = tok_ids[b];
    i32 p_id = *pos_ptr;
    if (t_id < 0) t_id = 0;
    if ((u32)t_id >= V) t_id = (i32)(V - 1u);
    if (p_id < 0) p_id = 0;
    if ((u32)p_id >= max_pos) p_id = (i32)(max_pos - 1u);

    const u16 *te = tok_emb + (u64)(u32)t_id * D;
    const u16 *pe = pos_emb + (u64)(u32)p_id * D;
    u16 *ho = h_out + (u64)b * D;
    u16 *xno = xn_out + (u64)b * D;

    float sum = 0.0f;
    for (u32 d = tid; d < D; d += 256u) {
        u16 hv = f2h(h2f(te[d]) + h2f(pe[d]));
        ho[d] = hv;
        sum += h2f(hv);
    }
    sum = warp_sum(sum);
    if (lane == 0) s_sum[warp] = sum;
    bar_sync();
    if (warp == 0) {
        float ws = lane < 8u ? s_sum[lane] : 0.0f;
        ws = warp_sum(ws);
        if (lane == 0) s_sum[0] = ws / (float)D;
    }
    bar_sync();
    float mean = s_sum[0];
    float sq = 0.0f;
    for (u32 d = tid; d < D; d += 256u) {
        float df = h2f(ho[d]) - mean;
        sq += df * df;
    }
    sq = warp_sum(sq);
    if (lane == 0) s_sq[warp] = sq;
    bar_sync();
    if (warp == 0) {
        float wq = lane < 8u ? s_sq[lane] : 0.0f;
        wq = warp_sum(wq);
        if (lane == 0) s_sq[0] = __nv_rsqrtf(wq / (float)D + eps);
    }
    bar_sync();
    float rstd = s_sq[0];
    for (u32 d = tid; d < D; d += 256u) {
        xno[d] = f2h((h2f(ho[d]) - mean) * rstd * h2f(ln_w[d]) + h2f(ln_b[d]));
    }
}

// 15. Fused Self-KV Write + Self-Attention Decode (FP16, D=64, 8 lanes/key, 16 keys/iter, ex2.approx).
extern "C" __global__ void __launch_bounds__(128) whisper_self_attn_decode_d64(
    const u16 *qkv, u16 *self_k, u16 *self_v, u16 *out, const i32 *pos_ptr,
    u32 B, u32 H, u32 max_T, float scale) {
    __shared__ float sm[16];
    __shared__ float sl[16];
    __shared__ float so[16][64];
    u32 bh = ctaid_x();
    u32 b = bh / H, h = bh % H;
    if (b >= B) return;
    u32 tid = tid_x(), grp = tid >> 3, sub = tid & 7u;
    i32 pos_i = *pos_ptr;
    u32 pos = pos_i < 0 ? 0u : ((u32)pos_i >= max_T ? max_T - 1u : (u32)pos_i);

    u64 hd_tot = (u64)H * 64ULL;
    const u32x4 *q_row = (const u32x4 *)(qkv + ((u64)b * 3ULL * hd_tot + (u64)h * 64ULL));
    const u32x4 *k_row = (const u32x4 *)(qkv + ((u64)b * 3ULL * hd_tot + hd_tot + (u64)h * 64ULL));
    const u32x4 *v_row = (const u32x4 *)(qkv + ((u64)b * 3ULL * hd_tot + 2ULL * hd_tot + (u64)h * 64ULL));
    u64 kv_base = ((u64)b * H + h) * max_T * 64ULL;
    u32x4 *kc = (u32x4 *)(self_k + kv_base);
    u32x4 *vc = (u32x4 *)(self_v + kv_base);

    if (grp == 0) kc[(u64)pos * 8ULL + sub] = k_row[sub];
    if (grp == 1) vc[(u64)pos * 8ULL + sub] = v_row[sub];
    bar_sync();

    const float scale2 = scale * 1.4426950408889634f;
    u32x4 qv = q_row[sub];
    float q[8];
    unpack_h2(qv.x, q[0], q[1]); unpack_h2(qv.y, q[2], q[3]);
    unpack_h2(qv.z, q[4], q[5]); unpack_h2(qv.w, q[6], q[7]);
#pragma unroll
    for (int i = 0; i < 8; ++i) q[i] *= scale2;

    float m = -1e30f, l = 0.0f;
    float o[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    u32 mask8 = 0xffu << (tid & 24u);
    u32 n_steps = pos + 1u;
    for (u32 t = grp; t < n_steps; t += 16u) {
        u32x4 kw = kc[(u64)t * 8ULL + sub];
        u32x4 vw = vc[(u64)t * 8ULL + sub];
        float k0, k1, dot = 0.0f;
        float vv[8];
        unpack_h2(kw.x, k0, k1); dot += q[0] * k0 + q[1] * k1;
        unpack_h2(kw.y, k0, k1); dot += q[2] * k0 + q[3] * k1;
        unpack_h2(kw.z, k0, k1); dot += q[4] * k0 + q[5] * k1;
        unpack_h2(kw.w, k0, k1); dot += q[6] * k0 + q[7] * k1;
        unpack_h2(vw.x, vv[0], vv[1]); unpack_h2(vw.y, vv[2], vv[3]);
        unpack_h2(vw.z, vv[4], vv[5]); unpack_h2(vw.w, vv[6], vv[7]);
        float sc = sum8(dot, mask8);
        float nm = fmax_f(m, sc);
        float alpha = ex2_approx(m - nm);
        float p = ex2_approx(sc - nm);
        l = l * alpha + p;
#pragma unroll
        for (int i = 0; i < 8; ++i) o[i] = o[i] * alpha + p * vv[i];
        m = nm;
    }
    if (sub == 0) { sm[grp] = m; sl[grp] = l; }
#pragma unroll
    for (int i = 0; i < 8; ++i) so[grp][sub * 8u + i] = o[i];
    bar_sync();

    if (tid < 64u) {
        float gm = -1e30f;
#pragma unroll
        for (int g = 0; g < 16; ++g) gm = fmax_f(gm, sm[g]);
        float gl = 0.0f, acc = 0.0f;
#pragma unroll
        for (int g = 0; g < 16; ++g) {
            if (sl[g] > 0.0f) {
                float wg = ex2_approx(sm[g] - gm);
                gl += sl[g] * wg;
                acc += so[g][tid] * wg;
            }
        }
        float inv_l = gl > 0.0f ? (1.0f / gl) : 0.0f;
        out[((u64)b * H + h) * 64ULL + tid] = f2h(acc * inv_l);
    }
}

// 16. High-Throughput 16B-Vectorized Split-KV Cross-Attention Decode Stage 1 (FP16, D=64, 8 lanes/key).
extern "C" __global__ void __launch_bounds__(128) whisper_cross_attn_splitk_d64(
    const u16 *q_ptr, const u16 *cross_k, const u16 *cross_v, u16 *out, float *scratch,
    u32 B, u32 H, u32 S_enc, u32 splits, float scale) {
    __shared__ float sm[16];
    __shared__ float sl[16];
    __shared__ float so[16][64];
    u32 bh = ctaid_x();
    u32 sp = ctaid_y();
    u32 b = bh / H, h = bh % H;
    if (b >= B || sp >= splits) return;
    u32 tid = tid_x(), grp = tid >> 3, sub = tid & 7u;

    const float scale2 = scale * 1.4426950408889634f;
    const u32x4 *q_row = (const u32x4 *)(q_ptr + ((u64)b * H + h) * 64ULL);
    u32x4 qv = q_row[sub];
    float q[8];
    unpack_h2(qv.x, q[0], q[1]); unpack_h2(qv.y, q[2], q[3]);
    unpack_h2(qv.z, q[4], q[5]); unpack_h2(qv.w, q[6], q[7]);
#pragma unroll
    for (int i = 0; i < 8; ++i) q[i] *= scale2;

    u64 kv_base = ((u64)b * H + h) * S_enc * 64ULL;
    const u32x4 *kc = (const u32x4 *)(cross_k + kv_base);
    const u32x4 *vc = (const u32x4 *)(cross_v + kv_base);

    u32 t0 = (u32)((u64)S_enc * sp / splits);
    u32 t1 = (u32)((u64)S_enc * (sp + 1u) / splits);

    float m = -1e30f, l = 0.0f;
    float o[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    u32 mask8 = 0xffu << (tid & 24u);
    for (u32 t = t0 + grp; t < t1; t += 16u) {
        u32x4 kw = ld_cs_v4(kc + (u64)t * 8ULL + sub);
        u32x4 vw = ld_cs_v4(vc + (u64)t * 8ULL + sub);
        float k0, k1, dot = 0.0f;
        float vv[8];
        unpack_h2(kw.x, k0, k1); dot += q[0] * k0 + q[1] * k1;
        unpack_h2(kw.y, k0, k1); dot += q[2] * k0 + q[3] * k1;
        unpack_h2(kw.z, k0, k1); dot += q[4] * k0 + q[5] * k1;
        unpack_h2(kw.w, k0, k1); dot += q[6] * k0 + q[7] * k1;
        unpack_h2(vw.x, vv[0], vv[1]); unpack_h2(vw.y, vv[2], vv[3]);
        unpack_h2(vw.z, vv[4], vv[5]); unpack_h2(vw.w, vv[6], vv[7]);
        float sc = sum8(dot, mask8);
        float nm = fmax_f(m, sc);
        float alpha = ex2_approx(m - nm);
        float p = ex2_approx(sc - nm);
        l = l * alpha + p;
#pragma unroll
        for (int i = 0; i < 8; ++i) o[i] = o[i] * alpha + p * vv[i];
        m = nm;
    }
    if (sub == 0) { sm[grp] = m; sl[grp] = l; }
#pragma unroll
    for (int i = 0; i < 8; ++i) so[grp][sub * 8u + i] = o[i];
    bar_sync();

    if (tid < 64u) {
        float gm = -1e30f;
#pragma unroll
        for (int g = 0; g < 16; ++g) gm = fmax_f(gm, sm[g]);
        float gl = 0.0f, acc = 0.0f;
#pragma unroll
        for (int g = 0; g < 16; ++g) {
            if (sl[g] > 0.0f) {
                float wg = ex2_approx(sm[g] - gm);
                gl += sl[g] * wg;
                acc += so[g][tid] * wg;
            }
        }
        if (splits == 1u) {
            float inv_l = gl > 0.0f ? (1.0f / gl) : 0.0f;
            out[((u64)b * H + h) * 64ULL + tid] = f2h(acc * inv_l);
        } else {
            float *dst = scratch + ((u64)bh * splits + sp) * 66ULL;
            if (tid == 0u) { dst[0] = gm; dst[1] = gl; }
            dst[2u + tid] = acc;
        }
    }
}

// 17. Split-KV Cross-Attention Reduce Stage 2 (FP16, D=64, 64 threads per (b, h)).
extern "C" __global__ void __launch_bounds__(64) whisper_cross_attn_reduce_d64(
    const float *scratch, u16 *out, u32 BH, u32 splits) {
    u32 bh = ctaid_x();
    u32 d = tid_x();
    if (bh >= BH || d >= 64u) return;
    const float *base = scratch + (u64)bh * splits * 66ULL;
    float gm = -1e30f;
    for (u32 s = 0; s < splits; ++s) gm = fmax_f(gm, base[(u64)s * 66ULL]);
    float gl = 0.0f, acc = 0.0f;
    for (u32 s = 0; s < splits; ++s) {
        const float *p = base + (u64)s * 66ULL;
        float ls = p[1];
        if (ls > 0.0f) {
            float w = ex2_approx(p[0] - gm);
            gl += ls * w;
            acc += p[2u + d] * w;
        }
    }
    float inv_l = gl > 0.0f ? (1.0f / gl) : 0.0f;
    out[(u64)bh * 64ULL + d] = f2h(acc * inv_l);
}

// 18a. Bandwidth-saturated FP16 GEMV for M=1 (4 warps = 128 threads, 1 row/warp, 2x unrolled u32x4 prefetch).
extern "C" __global__ void __launch_bounds__(128) whisper_f16_gemv_m1(
    const u32x4 *x, const u32x4 *w, const u16 *bias, u16 *out,
    u32 N, u32 K8, u32 gelu) {
    u32 tid = tid_x(), lane = tid & 31u, warp = tid >> 5;
    u32 n = ctaid_x() * 4u + warp;
    if (n >= N) return;
    const u32x4 *wrow = w + (u64)n * K8;
    float acc = 0.0f;
    u32 k = lane;
    for (; k + 32u < K8; k += 64u) {
        u32x4 xv0 = x[k];
        u32x4 wv0 = ld_cs_v4(wrow + k);
        u32x4 xv1 = x[k + 32u];
        u32x4 wv1 = ld_cs_v4(wrow + k + 32u);
        float a0, a1, b0, b1;
        unpack_h2(xv0.x, a0, a1); unpack_h2(wv0.x, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv0.y, a0, a1); unpack_h2(wv0.y, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv0.z, a0, a1); unpack_h2(wv0.z, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv0.w, a0, a1); unpack_h2(wv0.w, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv1.x, a0, a1); unpack_h2(wv1.x, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv1.y, a0, a1); unpack_h2(wv1.y, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv1.z, a0, a1); unpack_h2(wv1.z, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv1.w, a0, a1); unpack_h2(wv1.w, b0, b1); acc += a0 * b0 + a1 * b1;
    }
    if (k < K8) {
        u32x4 xv0 = x[k];
        u32x4 wv0 = ld_cs_v4(wrow + k);
        float a0, a1, b0, b1;
        unpack_h2(xv0.x, a0, a1); unpack_h2(wv0.x, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv0.y, a0, a1); unpack_h2(wv0.y, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv0.z, a0, a1); unpack_h2(wv0.z, b0, b1); acc += a0 * b0 + a1 * b1;
        unpack_h2(xv0.w, a0, a1); unpack_h2(wv0.w, b0, b1); acc += a0 * b0 + a1 * b1;
    }
    acc = warp_sum(acc);
    if (lane == 0) {
        if (bias) acc += h2f(bias[n]);
        if (gelu) acc = gelu_exact(acc);
        out[n] = f2h(acc);
    }
}

// 18b. Bandwidth-saturated 16B-vectorized FP16 Small-M GEMM (2 <= M <= 8, K % 8 == 0).
// 1 CTA = 4 warps (128 threads), 1 warp per output row n; loads each u32x4 weight ONCE from HBM
// and reuses it across all M activation rows (L1-resident) with fused bias + exact erf GELU.
extern "C" __global__ void __launch_bounds__(128) whisper_f16_mma_smallm(
    const u32x4 *x, const u32x4 *w, const u16 *bias, u16 *out,
    u32 M, u32 N, u32 K8, u32 gelu) {
    u32 tid = tid_x(), lane = tid & 31u, warp = tid >> 5;
    u32 n = ctaid_x() * 4u + warp;
    if (n >= N) return;
    const u32x4 *wrow = w + (u64)n * K8;
    float acc[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    for (u32 k = lane; k < K8; k += 32u) {
        u32x4 wv = ld_cs_v4(wrow + k);
        float w0, w1, w2, w3, w4, w5, w6, w7;
        unpack_h2(wv.x, w0, w1);
        unpack_h2(wv.y, w2, w3);
        unpack_h2(wv.z, w4, w5);
        unpack_h2(wv.w, w6, w7);
        for (u32 m = 0u; m < M; ++m) {
            u32x4 xv = x[(u64)m * K8 + k];
            float a0, a1;
            unpack_h2(xv.x, a0, a1); acc[m] += a0 * w0 + a1 * w1;
            unpack_h2(xv.y, a0, a1); acc[m] += a0 * w2 + a1 * w3;
            unpack_h2(xv.z, a0, a1); acc[m] += a0 * w4 + a1 * w5;
            unpack_h2(xv.w, a0, a1); acc[m] += a0 * w6 + a1 * w7;
        }
    }
    float bv = bias ? h2f(bias[n]) : 0.0f;
    for (u32 m = 0u; m < M; ++m) {
        float v = warp_sum(acc[m]);
        if (lane == 0) {
            v += bv;
            if (gelu) v = gelu_exact(v);
            out[(u64)m * N + n] = f2h(v);
        }
    }
}

// 19. Greedy argmax over logits[B, ld_v] (valid columns 0..V-1, FP16 or F32) -> tok_out[B] & hist_out.
extern "C" __global__ void __launch_bounds__(256) whisper_argmax_step(
    const void *logits, i32 *tok_out, i32 *hist_out, const i32 *pos_ptr,
    u32 B, u32 V, u32 ld_v, u32 max_T, u32 is_f32, u32 write_hist) {
    __shared__ float s_val[8];
    __shared__ u32 s_idx[8];
    u32 b = ctaid_x();
    if (b >= B) return;
    u32 tid = tid_x(), lane = tid & 31u, warp = tid >> 5;
    float best_v = -3.402823466e38f;
    u32 best_i = 0u;
    u64 row_off = (u64)b * ld_v;
    for (u32 i = tid; i < V; i += 256u) {
        float v = is_f32 ? ((const float *)logits)[row_off + i]
                         : h2f(((const u16 *)logits)[row_off + i]);
        if (v > best_v || (v == best_v && i < best_i)) {
            best_v = v;
            best_i = i;
        }
    }
    for (int m = 16; m >= 1; m >>= 1) {
        float ov = shfl_xor_f(best_v, m);
        u32 oi = shfl_xor_u(best_i, m);
        if (ov > best_v || (ov == best_v && oi < best_i)) {
            best_v = ov;
            best_i = oi;
        }
    }
    if (lane == 0) { s_val[warp] = best_v; s_idx[warp] = best_i; }
    bar_sync();
    if (warp == 0) {
        float v = lane < 8u ? s_val[lane] : -3.402823466e38f;
        u32 idx = lane < 8u ? s_idx[lane] : 0xffffffffu;
        for (int m = 4; m >= 1; m >>= 1) {
            float ov = shfl_xor_f(v, m);
            u32 oi = shfl_xor_u(idx, m);
            if (ov > v || (ov == v && oi < idx)) {
                v = ov;
                idx = oi;
            }
        }
        if (lane == 0) {
            tok_out[b] = (i32)idx;
            if (write_hist && hist_out && pos_ptr) {
                i32 p = *pos_ptr;
                if (p >= 0 && (u32)p < max_T) {
                    hist_out[(u64)b * max_T + (u64)(u32)p] = (i32)idx;
                }
            }
        }
    }
}

// 20. Cast FP16 -> F32 for exact parity downloads.
extern "C" __global__ void __launch_bounds__(256) whisper_cast_f16_to_f32(
    const u16 *src, float *dst, u64 n) {
    u64 stride = (u64)ntid_x() * nctaid_x();
    for (u64 i = (u64)ctaid_x() * 256ULL + tid_x(); i < n; i += stride) {
        dst[i] = h2f(src[i]);
    }
}

// 21. Deterministic Irwin-Hall zero-mean unit-variance FP16 fill (0 stack, 0 spills sm_80/sm_90).
extern "C" __global__ void __launch_bounds__(256) whisper_randn_f16(
    u16 *out, u64 n, u32 seed, float mean, float sd) {
    u64 stride = (u64)ntid_x() * nctaid_x();
    for (u64 i = (u64)ctaid_x() * 256ULL + tid_x(); i < n; i += stride) {
        u32 h = (u32)(i * 747796405ULL + 2891336453ULL) ^ seed;
        h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u;
        h ^= (h >> 22u);
        u32 h2 = (h * 1664525u + 1013904223u) ^ (seed * 2654435761u);
        h2 ^= (h2 >> 16u);
        float s = ((float)(h & 0xffffu) + (float)(h >> 16) +
                   (float)(h2 & 0xffffu) + (float)(h2 >> 16)) * (1.0f / 65536.0f) - 2.0f;
        out[i] = f2h(mean + sd * (s * 1.7320508f));
    }
}

// 22. Set GPU-resident decode position *pos_ptr = val (1 thread, CUDA-Graph capturable).
extern "C" __global__ void __launch_bounds__(32) whisper_pos_set(i32 *pos_ptr, i32 val) {
    if (tid_x() == 0u) *pos_ptr = val;
}

// 23. Advance GPU-resident decode position *pos_ptr += inc (1 thread, CUDA-Graph capturable).
extern "C" __global__ void __launch_bounds__(32) whisper_pos_advance(i32 *pos_ptr, i32 inc) {
    if (tid_x() == 0u) *pos_ptr += inc;
}
#endif

/* BEGIN GENERATED RT_WHISPER_PTX (from whisper_kernels.cu above) */
static const char RT_WHISPER_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry whisper_audio_frame(\n"
    "  .param .u64 whisper_audio_frame_param_0,\n"
    "  .param .u64 whisper_audio_frame_param_1,\n"
    "  .param .u32 whisper_audio_frame_param_2,\n"
    "  .param .u32 whisper_audio_frame_param_3,\n"
    "  .param .u32 whisper_audio_frame_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<6>;\n"
    "  .reg .f32   %f<2>;\n"
    "  .reg .b32   %r<23>;\n"
    "  .reg .b64   %rd<18>;\n"
    "  ld.param.u64   %rd6, [whisper_audio_frame_param_0];\n"
    "  ld.param.u64   %rd7, [whisper_audio_frame_param_1];\n"
    "  ld.param.u32   %r11, [whisper_audio_frame_param_2];\n"
    "  ld.param.u32   %r8, [whisper_audio_frame_param_3];\n"
    "  ld.param.u32   %r9, [whisper_audio_frame_param_4];\n"
    "  mov.u32 %r10, %ctaid.x;\n"
    "  div.u32   %r2, %r10, %r9;\n"
    "  setp.ge.u32   %p1, %r2, %r11;\n"
    "  @%p1 bra   $L__BB0_4;\n"
    "  mov.u32 %r22, %tid.x;\n"
    "  setp.gt.u32   %p2, %r22, 399;\n"
    "  @%p2 bra   $L__BB0_4;\n"
    "  shl.b32   %r13, %r8, 1;\n"
    "  add.s32   %r4, %r13, -2;\n"
    "  cvt.u64.u32   %rd8, %r22;\n"
    "  mul.wide.u32   %rd9, %r10, 400;\n"
    "  add.s64   %rd10, %rd9, %rd8;\n"
    "  cvta.to.global.u64   %rd11, %rd7;\n"
    "  shl.b64   %rd12, %rd10, 2;\n"
    "  add.s64   %rd17, %rd11, %rd12;\n"
    "  cvta.to.global.u64   %rd2, %rd6;\n"
    "  rem.u32   %r14, %r10, %r9;\n"
    "  mad.lo.s32   %r5, %r14, 160, -200;\n"
    "  mul.wide.u32   %rd3, %r2, %r8;\n"
    "$L__BB0_3:\n"
    "  add.s32   %r15, %r5, %r22;\n"
    "  abs.s32   %r16, %r15;\n"
    "  setp.lt.s32   %p3, %r16, %r8;\n"
    "  sub.s32   %r17, %r4, %r16;\n"
    "  selp.b32   %r18, %r16, %r17, %p3;\n"
    "  max.s32   %r19, %r18, 0;\n"
    "  setp.lt.s32   %p4, %r19, %r8;\n"
    "  add.s32   %r20, %r8, -1;\n"
    "  selp.b32   %r21, %r19, %r20, %p4;\n"
    "  cvt.s64.s32   %rd13, %r21;\n"
    "  add.s64   %rd14, %rd3, %rd13;\n"
    "  shl.b64   %rd15, %rd14, 2;\n"
    "  add.s64   %rd16, %rd2, %rd15;\n"
    "  ld.global.f32   %f1, [%rd16];\n"
    "  st.global.f32   [%rd17], %f1;\n"
    "  add.s64   %rd17, %rd17, 1024;\n"
    "  add.s32   %r22, %r22, 256;\n"
    "  setp.lt.u32   %p5, %r22, 400;\n"
    "  @%p5 bra   $L__BB0_3;\n"
    "$L__BB0_4:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_dft_power(\n"
    "  .param .u64 whisper_dft_power_param_0,\n"
    "  .param .u64 whisper_dft_power_param_1,\n"
    "  .param .u64 whisper_dft_power_param_2\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .f32   %f<5>;\n"
    "  .reg .b32   %r<3>;\n"
    "  .reg .b64   %rd<23>;\n"
    "  ld.param.u64   %rd2, [whisper_dft_power_param_0];\n"
    "  ld.param.u64   %rd3, [whisper_dft_power_param_1];\n"
    "  ld.param.u64   %rd4, [whisper_dft_power_param_2];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mul.wide.u32   %rd5, %r1, 256;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32   %rd6, %r2;\n"
    "  add.s64   %rd1, %rd5, %rd6;\n"
    "  mul.lo.s64   %rd7, %rd4, 201;\n"
    "  setp.ge.u64   %p1, %rd1, %rd7;\n"
    "  @%p1 bra   $L__BB1_2;\n"
    "  cvta.to.global.u64   %rd8, %rd3;\n"
    "  mul.hi.u64   %rd9, %rd1, 5047616537582215617;\n"
    "  sub.s64   %rd10, %rd1, %rd9;\n"
    "  shr.u64   %rd11, %rd10, 1;\n"
    "  add.s64   %rd12, %rd11, %rd9;\n"
    "  shr.u64   %rd13, %rd12, 7;\n"
    "  mul.lo.s64   %rd14, %rd13, 402;\n"
    "  mul.lo.s64   %rd15, %rd13, 201;\n"
    "  sub.s64   %rd16, %rd1, %rd15;\n"
    "  add.s64   %rd17, %rd14, %rd16;\n"
    "  cvta.to.global.u64   %rd18, %rd2;\n"
    "  shl.b64   %rd19, %rd17, 2;\n"
    "  add.s64   %rd20, %rd18, %rd19;\n"
    "  ld.global.f32   %f1, [%rd20];\n"
    "  ld.global.f32   %f2, [%rd20+804];\n"
    "  mul.f32   %f3, %f2, %f2;\n"
    "  fma.rn.f32   %f4, %f1, %f1, %f3;\n"
    "  shl.b64   %rd21, %rd1, 2;\n"
    "  add.s64   %rd22, %rd8, %rd21;\n"
    "  st.global.f32   [%rd22], %f4;\n"
    "$L__BB1_2:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_log_mel_norm(\n"
    "  .param .u64 whisper_log_mel_norm_param_0,\n"
    "  .param .u64 whisper_log_mel_norm_param_1,\n"
    "  .param .u32 whisper_log_mel_norm_param_2,\n"
    "  .param .u32 whisper_log_mel_norm_param_3,\n"
    "  .param .u32 whisper_log_mel_norm_param_4,\n"
    "  .param .u32 whisper_log_mel_norm_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<73>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<513>;\n"
    "  .reg .b32   %r<97>;\n"
    "  .reg .b64   %rd<183>;\n"
    "  .shared .align 4 .b8 _ZZ20whisper_log_mel_normE4smax[32];\n"
    "  ld.param.u64   %rd72, [whisper_log_mel_norm_param_0];\n"
    "  ld.param.u64   %rd73, [whisper_log_mel_norm_param_1];\n"
    "  ld.param.u32   %r7, [whisper_log_mel_norm_param_2];\n"
    "  ld.param.u32   %r3, [whisper_log_mel_norm_param_3];\n"
    "  ld.param.u32   %r4, [whisper_log_mel_norm_param_4];\n"
    "  ld.param.u32   %r5, [whisper_log_mel_norm_param_5];\n"
    "  mov.u32 %r6, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r6, %r7;\n"
    "  @%p1 bra   $L__BB2_61;\n"
    "  mov.u32 %r8, %tid.x;\n"
    "  mul.wide.u32   %rd1, %r4, %r3;\n"
    "  cvt.u64.u32   %rd74, %r6;\n"
    "  mul.lo.s64   %rd2, %rd1, %rd74;\n"
    "  cvt.u64.u32   %rd166, %r8;\n"
    "  setp.le.u64   %p2, %rd1, %rd166;\n"
    "  mov.f32   %f505, 0fF149F2CA;\n"
    "  @%p2 bra   $L__BB2_18;\n"
    "  not.b64   %rd75, %rd166;\n"
    "  add.s64   %rd4, %rd1, %rd75;\n"
    "  shr.u64   %rd76, %rd4, 8;\n"
    "  add.s64   %rd77, %rd76, 1;\n"
    "  and.b64    %rd78, %rd77, 3;\n"
    "  setp.eq.s64   %p3, %rd78, 0;\n"
    "  mov.f32   %f505, 0fF149F2CA;\n"
    "  @%p3 bra   $L__BB2_7;\n"
    "  cvt.u64.u32   %rd166, %r8;\n"
    "  add.s64   %rd79, %rd2, %rd166;\n"
    "  cvta.to.global.u64   %rd80, %rd72;\n"
    "  shl.b64   %rd81, %rd79, 2;\n"
    "  add.s64   %rd164, %rd80, %rd81;\n"
    "  neg.s64   %rd163, %rd78;\n"
    "  mov.f32   %f505, 0fF149F2CA;\n"
    "$L__BB2_4:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.f32   %f64, [%rd164];\n"
    "  setp.lt.f32   %p4, %f64, 0f2EDBE6FF;\n"
    "  selp.f32   %f65, 0f2EDBE6FF, %f64, %p4;\n"
    "  setp.lt.f32   %p5, %f65, 0f00800000;\n"
    "  mul.f32   %f66, %f65, 0f4B000000;\n"
    "  selp.f32   %f2, %f66, %f65, %p5;\n"
    "  selp.f32   %f67, 0fC1B80000, 0f00000000, %p5;\n"
    "  mov.b32   %r9, %f2;\n"
    "  add.s32   %r10, %r9, -1059760811;\n"
    "  and.b32    %r11, %r10, -8388608;\n"
    "  sub.s32   %r12, %r9, %r11;\n"
    "  mov.b32   %f68, %r12;\n"
    "  cvt.rn.f32.s32   %f69, %r11;\n"
    "  mov.f32   %f70, 0f34000000;\n"
    "  fma.rn.f32   %f71, %f69, %f70, %f67;\n"
    "  add.f32   %f72, %f68, 0fBF800000;\n"
    "  mov.f32   %f73, 0f3E1039F6;\n"
    "  mov.f32   %f74, 0fBE055027;\n"
    "  fma.rn.f32   %f75, %f74, %f72, %f73;\n"
    "  mov.f32   %f76, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f77, %f75, %f72, %f76;\n"
    "  mov.f32   %f78, 0f3E0F2955;\n"
    "  fma.rn.f32   %f79, %f77, %f72, %f78;\n"
    "  mov.f32   %f80, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f81, %f79, %f72, %f80;\n"
    "  mov.f32   %f82, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f83, %f81, %f72, %f82;\n"
    "  mov.f32   %f84, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f85, %f83, %f72, %f84;\n"
    "  mov.f32   %f86, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f87, %f85, %f72, %f86;\n"
    "  mov.f32   %f88, 0fBF000000;\n"
    "  fma.rn.f32   %f89, %f87, %f72, %f88;\n"
    "  mul.f32   %f90, %f89, %f72;\n"
    "  fma.rn.f32   %f91, %f90, %f72, %f72;\n"
    "  mov.f32   %f92, 0f3F317218;\n"
    "  fma.rn.f32   %f497, %f71, %f92, %f91;\n"
    "  setp.lt.u32   %p6, %r9, 2139095040;\n"
    "  @%p6 bra   $L__BB2_6;\n"
    "  mov.f32   %f93, 0f7F800000;\n"
    "  fma.rn.f32   %f497, %f2, %f93, %f93;\n"
    "$L__BB2_6:\n"
    "  mul.f32   %f97, %f497, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p7, %f2, 0f00000000;\n"
    "  selp.f32   %f96, 0fFF800000, %f97, %p7;\n"
    "  max.f32 %f505, %f505, %f96;\n"
    "  add.s64   %rd166, %rd166, 256;\n"
    "  add.s64   %rd164, %rd164, 1024;\n"
    "  add.s64   %rd163, %rd163, 1;\n"
    "  setp.ne.s64   %p8, %rd163, 0;\n"
    "  @%p8 bra   $L__BB2_4;\n"
    "$L__BB2_7:\n"
    "  setp.lt.u64   %p9, %rd4, 768;\n"
    "  @%p9 bra   $L__BB2_18;\n"
    "  cvta.to.global.u64   %rd89, %rd72;\n"
    "  add.s64   %rd90, %rd166, %rd2;\n"
    "  shl.b64   %rd91, %rd90, 2;\n"
    "  add.s64   %rd92, %rd89, %rd91;\n"
    "  add.s64   %rd167, %rd92, 2048;\n"
    "$L__BB2_9:\n"
    "  add.s64   %rd18, %rd167, -2048;\n"
    "  ld.global.f32   %f98, [%rd167+-2048];\n"
    "  setp.lt.f32   %p10, %f98, 0f2EDBE6FF;\n"
    "  selp.f32   %f99, 0f2EDBE6FF, %f98, %p10;\n"
    "  setp.lt.f32   %p11, %f99, 0f00800000;\n"
    "  mul.f32   %f100, %f99, 0f4B000000;\n"
    "  selp.f32   %f10, %f100, %f99, %p11;\n"
    "  selp.f32   %f101, 0fC1B80000, 0f00000000, %p11;\n"
    "  mov.b32   %r13, %f10;\n"
    "  add.s32   %r14, %r13, -1059760811;\n"
    "  and.b32    %r15, %r14, -8388608;\n"
    "  sub.s32   %r16, %r13, %r15;\n"
    "  mov.b32   %f102, %r16;\n"
    "  cvt.rn.f32.s32   %f103, %r15;\n"
    "  mov.f32   %f104, 0f34000000;\n"
    "  fma.rn.f32   %f105, %f103, %f104, %f101;\n"
    "  add.f32   %f106, %f102, 0fBF800000;\n"
    "  mov.f32   %f107, 0f3E1039F6;\n"
    "  mov.f32   %f108, 0fBE055027;\n"
    "  fma.rn.f32   %f109, %f108, %f106, %f107;\n"
    "  mov.f32   %f110, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f111, %f109, %f106, %f110;\n"
    "  mov.f32   %f112, 0f3E0F2955;\n"
    "  fma.rn.f32   %f113, %f111, %f106, %f112;\n"
    "  mov.f32   %f114, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f115, %f113, %f106, %f114;\n"
    "  mov.f32   %f116, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f117, %f115, %f106, %f116;\n"
    "  mov.f32   %f118, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f119, %f117, %f106, %f118;\n"
    "  mov.f32   %f120, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f121, %f119, %f106, %f120;\n"
    "  mov.f32   %f122, 0fBF000000;\n"
    "  fma.rn.f32   %f123, %f121, %f106, %f122;\n"
    "  mul.f32   %f124, %f123, %f106;\n"
    "  fma.rn.f32   %f125, %f124, %f106, %f106;\n"
    "  mov.f32   %f126, 0f3F317218;\n"
    "  fma.rn.f32   %f501, %f105, %f126, %f125;\n"
    "  setp.lt.u32   %p12, %r13, 2139095040;\n"
    "  @%p12 bra   $L__BB2_11;\n"
    "  mov.f32   %f127, 0f7F800000;\n"
    "  fma.rn.f32   %f501, %f10, %f127, %f127;\n"
    "$L__BB2_11:\n"
    "  mul.f32   %f131, %f501, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p13, %f10, 0f00000000;\n"
    "  selp.f32   %f130, 0fFF800000, %f131, %p13;\n"
    "  max.f32 %f128, %f505, %f130;\n"
    "  ld.global.f32   %f132, [%rd18+1024];\n"
    "  setp.lt.f32   %p14, %f132, 0f2EDBE6FF;\n"
    "  selp.f32   %f133, 0f2EDBE6FF, %f132, %p14;\n"
    "  setp.lt.f32   %p15, %f133, 0f00800000;\n"
    "  mul.f32   %f134, %f133, 0f4B000000;\n"
    "  selp.f32   %f15, %f134, %f133, %p15;\n"
    "  selp.f32   %f135, 0fC1B80000, 0f00000000, %p15;\n"
    "  mov.b32   %r17, %f15;\n"
    "  add.s32   %r18, %r17, -1059760811;\n"
    "  and.b32    %r19, %r18, -8388608;\n"
    "  sub.s32   %r20, %r17, %r19;\n"
    "  mov.b32   %f136, %r20;\n"
    "  cvt.rn.f32.s32   %f137, %r19;\n"
    "  fma.rn.f32   %f139, %f137, %f104, %f135;\n"
    "  add.f32   %f140, %f136, 0fBF800000;\n"
    "  fma.rn.f32   %f143, %f108, %f140, %f107;\n"
    "  fma.rn.f32   %f145, %f143, %f140, %f110;\n"
    "  fma.rn.f32   %f147, %f145, %f140, %f112;\n"
    "  fma.rn.f32   %f149, %f147, %f140, %f114;\n"
    "  fma.rn.f32   %f151, %f149, %f140, %f116;\n"
    "  fma.rn.f32   %f153, %f151, %f140, %f118;\n"
    "  fma.rn.f32   %f155, %f153, %f140, %f120;\n"
    "  fma.rn.f32   %f157, %f155, %f140, %f122;\n"
    "  mul.f32   %f158, %f157, %f140;\n"
    "  fma.rn.f32   %f159, %f158, %f140, %f140;\n"
    "  fma.rn.f32   %f502, %f139, %f126, %f159;\n"
    "  setp.lt.u32   %p16, %r17, 2139095040;\n"
    "  @%p16 bra   $L__BB2_13;\n"
    "  mov.f32   %f161, 0f7F800000;\n"
    "  fma.rn.f32   %f502, %f15, %f161, %f161;\n"
    "$L__BB2_13:\n"
    "  mul.f32   %f165, %f502, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p17, %f15, 0f00000000;\n"
    "  selp.f32   %f164, 0fFF800000, %f165, %p17;\n"
    "  max.f32 %f162, %f128, %f164;\n"
    "  ld.global.f32   %f166, [%rd18+2048];\n"
    "  setp.lt.f32   %p18, %f166, 0f2EDBE6FF;\n"
    "  selp.f32   %f167, 0f2EDBE6FF, %f166, %p18;\n"
    "  setp.lt.f32   %p19, %f167, 0f00800000;\n"
    "  mul.f32   %f168, %f167, 0f4B000000;\n"
    "  selp.f32   %f20, %f168, %f167, %p19;\n"
    "  selp.f32   %f169, 0fC1B80000, 0f00000000, %p19;\n"
    "  mov.b32   %r21, %f20;\n"
    "  add.s32   %r22, %r21, -1059760811;\n"
    "  and.b32    %r23, %r22, -8388608;\n"
    "  sub.s32   %r24, %r21, %r23;\n"
    "  mov.b32   %f170, %r24;\n"
    "  cvt.rn.f32.s32   %f171, %r23;\n"
    "  mov.f32   %f172, 0f34000000;\n"
    "  fma.rn.f32   %f173, %f171, %f172, %f169;\n"
    "  add.f32   %f174, %f170, 0fBF800000;\n"
    "  mov.f32   %f175, 0f3E1039F6;\n"
    "  mov.f32   %f176, 0fBE055027;\n"
    "  fma.rn.f32   %f177, %f176, %f174, %f175;\n"
    "  mov.f32   %f178, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f179, %f177, %f174, %f178;\n"
    "  mov.f32   %f180, 0f3E0F2955;\n"
    "  fma.rn.f32   %f181, %f179, %f174, %f180;\n"
    "  mov.f32   %f182, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f183, %f181, %f174, %f182;\n"
    "  mov.f32   %f184, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f185, %f183, %f174, %f184;\n"
    "  mov.f32   %f186, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f187, %f185, %f174, %f186;\n"
    "  mov.f32   %f188, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f189, %f187, %f174, %f188;\n"
    "  mov.f32   %f190, 0fBF000000;\n"
    "  fma.rn.f32   %f191, %f189, %f174, %f190;\n"
    "  mul.f32   %f192, %f191, %f174;\n"
    "  fma.rn.f32   %f193, %f192, %f174, %f174;\n"
    "  mov.f32   %f194, 0f3F317218;\n"
    "  fma.rn.f32   %f503, %f173, %f194, %f193;\n"
    "  setp.lt.u32   %p20, %r21, 2139095040;\n"
    "  @%p20 bra   $L__BB2_15;\n"
    "  mov.f32   %f195, 0f7F800000;\n"
    "  fma.rn.f32   %f503, %f20, %f195, %f195;\n"
    "$L__BB2_15:\n"
    "  mul.f32   %f199, %f503, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p21, %f20, 0f00000000;\n"
    "  selp.f32   %f198, 0fFF800000, %f199, %p21;\n"
    "  max.f32 %f196, %f162, %f198;\n"
    "  ld.global.f32   %f200, [%rd18+3072];\n"
    "  setp.lt.f32   %p22, %f200, 0f2EDBE6FF;\n"
    "  selp.f32   %f201, 0f2EDBE6FF, %f200, %p22;\n"
    "  setp.lt.f32   %p23, %f201, 0f00800000;\n"
    "  mul.f32   %f202, %f201, 0f4B000000;\n"
    "  selp.f32   %f25, %f202, %f201, %p23;\n"
    "  selp.f32   %f203, 0fC1B80000, 0f00000000, %p23;\n"
    "  mov.b32   %r25, %f25;\n"
    "  add.s32   %r26, %r25, -1059760811;\n"
    "  and.b32    %r27, %r26, -8388608;\n"
    "  sub.s32   %r28, %r25, %r27;\n"
    "  mov.b32   %f204, %r28;\n"
    "  cvt.rn.f32.s32   %f205, %r27;\n"
    "  fma.rn.f32   %f207, %f205, %f172, %f203;\n"
    "  add.f32   %f208, %f204, 0fBF800000;\n"
    "  fma.rn.f32   %f211, %f176, %f208, %f175;\n"
    "  fma.rn.f32   %f213, %f211, %f208, %f178;\n"
    "  fma.rn.f32   %f215, %f213, %f208, %f180;\n"
    "  fma.rn.f32   %f217, %f215, %f208, %f182;\n"
    "  fma.rn.f32   %f219, %f217, %f208, %f184;\n"
    "  fma.rn.f32   %f221, %f219, %f208, %f186;\n"
    "  fma.rn.f32   %f223, %f221, %f208, %f188;\n"
    "  fma.rn.f32   %f225, %f223, %f208, %f190;\n"
    "  mul.f32   %f226, %f225, %f208;\n"
    "  fma.rn.f32   %f227, %f226, %f208, %f208;\n"
    "  fma.rn.f32   %f504, %f207, %f194, %f227;\n"
    "  setp.lt.u32   %p24, %r25, 2139095040;\n"
    "  @%p24 bra   $L__BB2_17;\n"
    "  mov.f32   %f229, 0f7F800000;\n"
    "  fma.rn.f32   %f504, %f25, %f229, %f229;\n"
    "$L__BB2_17:\n"
    "  mul.f32   %f233, %f504, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p25, %f25, 0f00000000;\n"
    "  selp.f32   %f232, 0fFF800000, %f233, %p25;\n"
    "  max.f32 %f505, %f196, %f232;\n"
    "  add.s64   %rd167, %rd167, 4096;\n"
    "  add.s64   %rd166, %rd166, 1024;\n"
    "  setp.lt.u64   %p26, %rd166, %rd1;\n"
    "  @%p26 bra   $L__BB2_9;\n"
    "$L__BB2_18:\n"
    "  mov.u32   %r29, 16;\n"
    "  shfl.sync.bfly.b32 %f234, %f505, %r29, 31, -1;\n"
    "  max.f32 %f236, %f505, %f234;\n"
    "  mov.u32   %r30, 8;\n"
    "  shfl.sync.bfly.b32 %f239, %f236, %r30, 31, -1;\n"
    "  max.f32 %f241, %f236, %f239;\n"
    "  mov.u32   %r31, 4;\n"
    "  shfl.sync.bfly.b32 %f244, %f241, %r31, 31, -1;\n"
    "  max.f32 %f246, %f241, %f244;\n"
    "  mov.u32   %r32, 2;\n"
    "  shfl.sync.bfly.b32 %f249, %f246, %r32, 31, -1;\n"
    "  max.f32 %f251, %f246, %f249;\n"
    "  mov.u32   %r33, 1;\n"
    "  shfl.sync.bfly.b32 %f254, %f251, %r33, 31, -1;\n"
    "  max.f32 %f256, %f251, %f254;\n"
    "  and.b32    %r34, %r8, 31;\n"
    "  setp.ne.s32   %p27, %r34, 0;\n"
    "  @%p27 bra   $L__BB2_20;\n"
    "  shr.u32   %r35, %r8, 3;\n"
    "  and.b32    %r36, %r35, 536870908;\n"
    "  mov.u32   %r37, _ZZ20whisper_log_mel_normE4smax;\n"
    "  add.s32   %r38, %r37, %r36;\n"
    "  st.shared.f32   [%r38], %f256;\n"
    "$L__BB2_20:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r39, %r8, 5;\n"
    "  setp.ne.s32   %p28, %r39, 0;\n"
    "  @%p28 bra   $L__BB2_25;\n"
    "  setp.gt.u32   %p29, %r34, 7;\n"
    "  mov.f32   %f506, 0fF149F2CA;\n"
    "  @%p29 bra   $L__BB2_23;\n"
    "  shl.b32   %r41, %r8, 2;\n"
    "  and.b32    %r42, %r41, 124;\n"
    "  mov.u32   %r43, _ZZ20whisper_log_mel_normE4smax;\n"
    "  add.s32   %r44, %r43, %r42;\n"
    "  ld.shared.f32   %f506, [%r44];\n"
    "$L__BB2_23:\n"
    "  mov.u32   %r45, 16;\n"
    "  shfl.sync.bfly.b32 %f260, %f506, %r45, 31, -1;\n"
    "  max.f32 %f262, %f506, %f260;\n"
    "  mov.u32   %r46, 8;\n"
    "  shfl.sync.bfly.b32 %f265, %f262, %r46, 31, -1;\n"
    "  max.f32 %f267, %f262, %f265;\n"
    "  mov.u32   %r47, 4;\n"
    "  shfl.sync.bfly.b32 %f270, %f267, %r47, 31, -1;\n"
    "  max.f32 %f272, %f267, %f270;\n"
    "  mov.u32   %r48, 2;\n"
    "  shfl.sync.bfly.b32 %f275, %f272, %r48, 31, -1;\n"
    "  max.f32 %f277, %f272, %f275;\n"
    "  mov.u32   %r49, 1;\n"
    "  shfl.sync.bfly.b32 %f280, %f277, %r49, 31, -1;\n"
    "  max.f32 %f282, %f277, %f280;\n"
    "  @%p27 bra   $L__BB2_25;\n"
    "  st.shared.f32   [_ZZ20whisper_log_mel_normE4smax], %f282;\n"
    "$L__BB2_25:\n"
    "  cvt.u64.u32   %rd176, %r8;\n"
    "  setp.le.u64   %p31, %rd1, %rd176;\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f285, [_ZZ20whisper_log_mel_normE4smax];\n"
    "  add.f32   %f35, %f285, 0fC1000000;\n"
    "  @%p31 bra   $L__BB2_61;\n"
    "  setp.eq.s32   %p32, %r5, 0;\n"
    "  not.b64   %rd95, %rd176;\n"
    "  add.s64   %rd21, %rd1, %rd95;\n"
    "  and.b64    %rd22, %rd21, 256;\n"
    "  add.s64   %rd96, %rd2, %rd176;\n"
    "  cvta.to.global.u64   %rd97, %rd72;\n"
    "  shl.b64   %rd98, %rd96, 2;\n"
    "  add.s64   %rd23, %rd97, %rd98;\n"
    "  @%p32 bra   $L__BB2_44;\n"
    "  setp.ne.s64   %p33, %rd22, 0;\n"
    "  cvt.u64.u32   %rd171, %r8;\n"
    "  @%p33 bra   $L__BB2_31;\n"
    "  ld.global.f32   %f286, [%rd23];\n"
    "  setp.lt.f32   %p34, %f286, 0f2EDBE6FF;\n"
    "  selp.f32   %f287, 0f2EDBE6FF, %f286, %p34;\n"
    "  setp.lt.f32   %p35, %f287, 0f00800000;\n"
    "  mul.f32   %f288, %f287, 0f4B000000;\n"
    "  selp.f32   %f36, %f288, %f287, %p35;\n"
    "  selp.f32   %f289, 0fC1B80000, 0f00000000, %p35;\n"
    "  mov.b32   %r51, %f36;\n"
    "  add.s32   %r52, %r51, -1059760811;\n"
    "  and.b32    %r53, %r52, -8388608;\n"
    "  sub.s32   %r54, %r51, %r53;\n"
    "  mov.b32   %f290, %r54;\n"
    "  cvt.rn.f32.s32   %f291, %r53;\n"
    "  mov.f32   %f292, 0f34000000;\n"
    "  fma.rn.f32   %f293, %f291, %f292, %f289;\n"
    "  add.f32   %f294, %f290, 0fBF800000;\n"
    "  mov.f32   %f295, 0f3E1039F6;\n"
    "  mov.f32   %f296, 0fBE055027;\n"
    "  fma.rn.f32   %f297, %f296, %f294, %f295;\n"
    "  mov.f32   %f298, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f299, %f297, %f294, %f298;\n"
    "  mov.f32   %f300, 0f3E0F2955;\n"
    "  fma.rn.f32   %f301, %f299, %f294, %f300;\n"
    "  mov.f32   %f302, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f303, %f301, %f294, %f302;\n"
    "  mov.f32   %f304, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f305, %f303, %f294, %f304;\n"
    "  mov.f32   %f306, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f307, %f305, %f294, %f306;\n"
    "  mov.f32   %f308, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f309, %f307, %f294, %f308;\n"
    "  mov.f32   %f310, 0fBF000000;\n"
    "  fma.rn.f32   %f311, %f309, %f294, %f310;\n"
    "  mul.f32   %f312, %f311, %f294;\n"
    "  fma.rn.f32   %f313, %f312, %f294, %f294;\n"
    "  mov.f32   %f314, 0f3F317218;\n"
    "  fma.rn.f32   %f507, %f293, %f314, %f313;\n"
    "  setp.lt.u32   %p36, %r51, 2139095040;\n"
    "  @%p36 bra   $L__BB2_30;\n"
    "  mov.f32   %f315, 0f7F800000;\n"
    "  fma.rn.f32   %f507, %f36, %f315, %f315;\n"
    "$L__BB2_30:\n"
    "  cvt.u64.u32   %rd99, %r8;\n"
    "  cvta.to.global.u64   %rd100, %rd73;\n"
    "  mul.f32   %f317, %f507, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p37, %f36, 0f00000000;\n"
    "  selp.f32   %f318, 0fFF800000, %f317, %p37;\n"
    "  setp.lt.f32   %p38, %f318, %f35;\n"
    "  selp.f32   %f319, %f35, %f318, %p38;\n"
    "  div.u32   %r55, %r8, %r3;\n"
    "  mul.lo.s32   %r56, %r55, %r3;\n"
    "  sub.s32   %r57, %r8, %r56;\n"
    "  mul.wide.u32   %rd101, %r57, %r4;\n"
    "  cvt.u64.u32   %rd102, %r55;\n"
    "  add.s64   %rd103, %rd102, %rd2;\n"
    "  add.s64   %rd104, %rd103, %rd101;\n"
    "  add.f32   %f320, %f319, 0f40800000;\n"
    "  mul.f32   %f316, %f320, 0f3E800000;\n"
    "  cvt.rn.f16.f32 %rs1, %f316;\n"
    "  shl.b64   %rd105, %rd104, 1;\n"
    "  add.s64   %rd106, %rd100, %rd105;\n"
    "  st.global.u16   [%rd106], %rs1;\n"
    "  add.s64   %rd171, %rd99, 256;\n"
    "$L__BB2_31:\n"
    "  and.b64    %rd107, %rd21, -256;\n"
    "  setp.eq.s64   %p39, %rd107, 0;\n"
    "  @%p39 bra   $L__BB2_61;\n"
    "  add.s64   %rd109, %rd171, %rd2;\n"
    "  shl.b64   %rd110, %rd109, 2;\n"
    "  add.s64   %rd111, %rd97, %rd110;\n"
    "  add.s64   %rd170, %rd111, 1024;\n"
    "  cvta.to.global.u64   %rd28, %rd73;\n"
    "  cvt.u64.u32   %rd29, %r4;\n"
    "$L__BB2_33:\n"
    "  and.b64    %rd112, %rd171, -4294967296;\n"
    "  setp.eq.s64   %p40, %rd112, 0;\n"
    "  @%p40 bra   $L__BB2_35;\n"
    "  cvt.u64.u32   %rd113, %r3;\n"
    "  div.u64   %rd172, %rd171, %rd113;\n"
    "  mul.lo.s64   %rd114, %rd172, %rd113;\n"
    "  sub.s64   %rd173, %rd171, %rd114;\n"
    "  bra.uni   $L__BB2_36;\n"
    "$L__BB2_35:\n"
    "  cvt.u32.u64   %r58, %rd171;\n"
    "  div.u32   %r59, %r58, %r3;\n"
    "  mul.lo.s32   %r60, %r59, %r3;\n"
    "  sub.s32   %r61, %r58, %r60;\n"
    "  cvt.u64.u32   %rd172, %r59;\n"
    "  cvt.u64.u32   %rd173, %r61;\n"
    "$L__BB2_36:\n"
    "  add.s64   %rd38, %rd170, -1024;\n"
    "  ld.global.f32   %f321, [%rd170+-1024];\n"
    "  setp.lt.f32   %p41, %f321, 0f2EDBE6FF;\n"
    "  selp.f32   %f322, 0f2EDBE6FF, %f321, %p41;\n"
    "  setp.lt.f32   %p42, %f322, 0f00800000;\n"
    "  mul.f32   %f323, %f322, 0f4B000000;\n"
    "  selp.f32   %f40, %f323, %f322, %p42;\n"
    "  selp.f32   %f324, 0fC1B80000, 0f00000000, %p42;\n"
    "  mov.b32   %r62, %f40;\n"
    "  add.s32   %r63, %r62, -1059760811;\n"
    "  and.b32    %r64, %r63, -8388608;\n"
    "  sub.s32   %r65, %r62, %r64;\n"
    "  mov.b32   %f325, %r65;\n"
    "  cvt.rn.f32.s32   %f326, %r64;\n"
    "  mov.f32   %f327, 0f34000000;\n"
    "  fma.rn.f32   %f328, %f326, %f327, %f324;\n"
    "  add.f32   %f329, %f325, 0fBF800000;\n"
    "  mov.f32   %f330, 0f3E1039F6;\n"
    "  mov.f32   %f331, 0fBE055027;\n"
    "  fma.rn.f32   %f332, %f331, %f329, %f330;\n"
    "  mov.f32   %f333, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f334, %f332, %f329, %f333;\n"
    "  mov.f32   %f335, 0f3E0F2955;\n"
    "  fma.rn.f32   %f336, %f334, %f329, %f335;\n"
    "  mov.f32   %f337, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f338, %f336, %f329, %f337;\n"
    "  mov.f32   %f339, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f340, %f338, %f329, %f339;\n"
    "  mov.f32   %f341, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f342, %f340, %f329, %f341;\n"
    "  mov.f32   %f343, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f344, %f342, %f329, %f343;\n"
    "  mov.f32   %f345, 0fBF000000;\n"
    "  fma.rn.f32   %f346, %f344, %f329, %f345;\n"
    "  mul.f32   %f347, %f346, %f329;\n"
    "  fma.rn.f32   %f348, %f347, %f329, %f329;\n"
    "  mov.f32   %f349, 0f3F317218;\n"
    "  fma.rn.f32   %f508, %f328, %f349, %f348;\n"
    "  setp.lt.u32   %p43, %r62, 2139095040;\n"
    "  @%p43 bra   $L__BB2_38;\n"
    "  mov.f32   %f350, 0f7F800000;\n"
    "  fma.rn.f32   %f508, %f40, %f350, %f350;\n"
    "$L__BB2_38:\n"
    "  mul.f32   %f352, %f508, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p44, %f40, 0f00000000;\n"
    "  selp.f32   %f353, 0fFF800000, %f352, %p44;\n"
    "  setp.lt.f32   %p45, %f353, %f35;\n"
    "  selp.f32   %f354, %f35, %f353, %p45;\n"
    "  and.b64    %rd115, %rd172, 4294967295;\n"
    "  add.s64   %rd116, %rd115, %rd2;\n"
    "  mul.lo.s64   %rd117, %rd173, %rd29;\n"
    "  add.s64   %rd118, %rd116, %rd117;\n"
    "  add.f32   %f355, %f354, 0f40800000;\n"
    "  mul.f32   %f351, %f355, 0f3E800000;\n"
    "  cvt.rn.f16.f32 %rs2, %f351;\n"
    "  shl.b64   %rd119, %rd118, 1;\n"
    "  add.s64   %rd120, %rd28, %rd119;\n"
    "  st.global.u16   [%rd120], %rs2;\n"
    "  add.s64   %rd39, %rd171, 256;\n"
    "  and.b64    %rd121, %rd39, -4294967296;\n"
    "  setp.eq.s64   %p46, %rd121, 0;\n"
    "  @%p46 bra   $L__BB2_40;\n"
    "  cvt.u64.u32   %rd122, %r3;\n"
    "  div.u64   %rd174, %rd39, %rd122;\n"
    "  mul.lo.s64   %rd123, %rd174, %rd122;\n"
    "  sub.s64   %rd175, %rd39, %rd123;\n"
    "  bra.uni   $L__BB2_41;\n"
    "$L__BB2_40:\n"
    "  cvt.u32.u64   %r66, %rd39;\n"
    "  div.u32   %r67, %r66, %r3;\n"
    "  mul.lo.s32   %r68, %r67, %r3;\n"
    "  sub.s32   %r69, %r66, %r68;\n"
    "  cvt.u64.u32   %rd174, %r67;\n"
    "  cvt.u64.u32   %rd175, %r69;\n"
    "$L__BB2_41:\n"
    "  ld.global.f32   %f356, [%rd38+1024];\n"
    "  setp.lt.f32   %p47, %f356, 0f2EDBE6FF;\n"
    "  selp.f32   %f357, 0f2EDBE6FF, %f356, %p47;\n"
    "  setp.lt.f32   %p48, %f357, 0f00800000;\n"
    "  mul.f32   %f358, %f357, 0f4B000000;\n"
    "  selp.f32   %f44, %f358, %f357, %p48;\n"
    "  selp.f32   %f359, 0fC1B80000, 0f00000000, %p48;\n"
    "  mov.b32   %r70, %f44;\n"
    "  add.s32   %r71, %r70, -1059760811;\n"
    "  and.b32    %r72, %r71, -8388608;\n"
    "  sub.s32   %r73, %r70, %r72;\n"
    "  mov.b32   %f360, %r73;\n"
    "  cvt.rn.f32.s32   %f361, %r72;\n"
    "  mov.f32   %f362, 0f34000000;\n"
    "  fma.rn.f32   %f363, %f361, %f362, %f359;\n"
    "  add.f32   %f364, %f360, 0fBF800000;\n"
    "  mov.f32   %f365, 0f3E1039F6;\n"
    "  mov.f32   %f366, 0fBE055027;\n"
    "  fma.rn.f32   %f367, %f366, %f364, %f365;\n"
    "  mov.f32   %f368, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f369, %f367, %f364, %f368;\n"
    "  mov.f32   %f370, 0f3E0F2955;\n"
    "  fma.rn.f32   %f371, %f369, %f364, %f370;\n"
    "  mov.f32   %f372, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f373, %f371, %f364, %f372;\n"
    "  mov.f32   %f374, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f375, %f373, %f364, %f374;\n"
    "  mov.f32   %f376, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f377, %f375, %f364, %f376;\n"
    "  mov.f32   %f378, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f379, %f377, %f364, %f378;\n"
    "  mov.f32   %f380, 0fBF000000;\n"
    "  fma.rn.f32   %f381, %f379, %f364, %f380;\n"
    "  mul.f32   %f382, %f381, %f364;\n"
    "  fma.rn.f32   %f383, %f382, %f364, %f364;\n"
    "  mov.f32   %f384, 0f3F317218;\n"
    "  fma.rn.f32   %f509, %f363, %f384, %f383;\n"
    "  setp.lt.u32   %p49, %r70, 2139095040;\n"
    "  @%p49 bra   $L__BB2_43;\n"
    "  mov.f32   %f385, 0f7F800000;\n"
    "  fma.rn.f32   %f509, %f44, %f385, %f385;\n"
    "$L__BB2_43:\n"
    "  mul.f32   %f387, %f509, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p50, %f44, 0f00000000;\n"
    "  selp.f32   %f388, 0fFF800000, %f387, %p50;\n"
    "  setp.lt.f32   %p51, %f388, %f35;\n"
    "  selp.f32   %f389, %f35, %f388, %p51;\n"
    "  and.b64    %rd124, %rd174, 4294967295;\n"
    "  add.s64   %rd125, %rd124, %rd2;\n"
    "  mul.lo.s64   %rd126, %rd175, %rd29;\n"
    "  add.s64   %rd127, %rd125, %rd126;\n"
    "  add.f32   %f390, %f389, 0f40800000;\n"
    "  mul.f32   %f386, %f390, 0f3E800000;\n"
    "  cvt.rn.f16.f32 %rs3, %f386;\n"
    "  shl.b64   %rd128, %rd127, 1;\n"
    "  add.s64   %rd129, %rd28, %rd128;\n"
    "  st.global.u16   [%rd129], %rs3;\n"
    "  add.s64   %rd170, %rd170, 2048;\n"
    "  add.s64   %rd171, %rd171, 512;\n"
    "  setp.lt.u64   %p52, %rd171, %rd1;\n"
    "  @%p52 bra   $L__BB2_33;\n"
    "  bra.uni   $L__BB2_61;\n"
    "$L__BB2_44:\n"
    "  setp.ne.s64   %p53, %rd22, 0;\n"
    "  @%p53 bra   $L__BB2_48;\n"
    "  ld.global.f32   %f391, [%rd23];\n"
    "  setp.lt.f32   %p54, %f391, 0f2EDBE6FF;\n"
    "  selp.f32   %f392, 0f2EDBE6FF, %f391, %p54;\n"
    "  setp.lt.f32   %p55, %f392, 0f00800000;\n"
    "  mul.f32   %f393, %f392, 0f4B000000;\n"
    "  selp.f32   %f48, %f393, %f392, %p55;\n"
    "  selp.f32   %f394, 0fC1B80000, 0f00000000, %p55;\n"
    "  mov.b32   %r74, %f48;\n"
    "  add.s32   %r75, %r74, -1059760811;\n"
    "  and.b32    %r76, %r75, -8388608;\n"
    "  sub.s32   %r77, %r74, %r76;\n"
    "  mov.b32   %f395, %r77;\n"
    "  cvt.rn.f32.s32   %f396, %r76;\n"
    "  mov.f32   %f397, 0f34000000;\n"
    "  fma.rn.f32   %f398, %f396, %f397, %f394;\n"
    "  add.f32   %f399, %f395, 0fBF800000;\n"
    "  mov.f32   %f400, 0f3E1039F6;\n"
    "  mov.f32   %f401, 0fBE055027;\n"
    "  fma.rn.f32   %f402, %f401, %f399, %f400;\n"
    "  mov.f32   %f403, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f404, %f402, %f399, %f403;\n"
    "  mov.f32   %f405, 0f3E0F2955;\n"
    "  fma.rn.f32   %f406, %f404, %f399, %f405;\n"
    "  mov.f32   %f407, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f408, %f406, %f399, %f407;\n"
    "  mov.f32   %f409, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f410, %f408, %f399, %f409;\n"
    "  mov.f32   %f411, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f412, %f410, %f399, %f411;\n"
    "  mov.f32   %f413, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f414, %f412, %f399, %f413;\n"
    "  mov.f32   %f415, 0fBF000000;\n"
    "  fma.rn.f32   %f416, %f414, %f399, %f415;\n"
    "  mul.f32   %f417, %f416, %f399;\n"
    "  fma.rn.f32   %f418, %f417, %f399, %f399;\n"
    "  mov.f32   %f419, 0f3F317218;\n"
    "  fma.rn.f32   %f510, %f398, %f419, %f418;\n"
    "  setp.lt.u32   %p56, %r74, 2139095040;\n"
    "  @%p56 bra   $L__BB2_47;\n"
    "  mov.f32   %f420, 0f7F800000;\n"
    "  fma.rn.f32   %f510, %f48, %f420, %f420;\n"
    "$L__BB2_47:\n"
    "  cvt.u64.u32   %rd131, %r8;\n"
    "  cvta.to.global.u64   %rd132, %rd73;\n"
    "  mul.f32   %f421, %f510, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p57, %f48, 0f00000000;\n"
    "  selp.f32   %f422, 0fFF800000, %f421, %p57;\n"
    "  setp.lt.f32   %p58, %f422, %f35;\n"
    "  selp.f32   %f423, %f35, %f422, %p58;\n"
    "  div.u32   %r78, %r8, %r3;\n"
    "  mul.lo.s32   %r79, %r78, %r3;\n"
    "  sub.s32   %r80, %r8, %r79;\n"
    "  mul.wide.u32   %rd133, %r80, %r4;\n"
    "  cvt.u64.u32   %rd134, %r78;\n"
    "  add.s64   %rd135, %rd134, %rd2;\n"
    "  add.s64   %rd136, %rd135, %rd133;\n"
    "  add.f32   %f424, %f423, 0f40800000;\n"
    "  mul.f32   %f425, %f424, 0f3E800000;\n"
    "  shl.b64   %rd137, %rd136, 2;\n"
    "  add.s64   %rd138, %rd132, %rd137;\n"
    "  st.global.f32   [%rd138], %f425;\n"
    "  add.s64   %rd176, %rd131, 256;\n"
    "$L__BB2_48:\n"
    "  and.b64    %rd139, %rd21, -256;\n"
    "  setp.eq.s64   %p59, %rd139, 0;\n"
    "  @%p59 bra   $L__BB2_61;\n"
    "  add.s64   %rd141, %rd176, %rd2;\n"
    "  shl.b64   %rd142, %rd141, 2;\n"
    "  add.s64   %rd143, %rd97, %rd142;\n"
    "  add.s64   %rd177, %rd143, 1024;\n"
    "  cvta.to.global.u64   %rd52, %rd73;\n"
    "  cvt.u64.u32   %rd53, %r4;\n"
    "$L__BB2_50:\n"
    "  and.b64    %rd144, %rd176, -4294967296;\n"
    "  setp.eq.s64   %p60, %rd144, 0;\n"
    "  @%p60 bra   $L__BB2_52;\n"
    "  cvt.u64.u32   %rd145, %r3;\n"
    "  div.u64   %rd179, %rd176, %rd145;\n"
    "  mul.lo.s64   %rd146, %rd179, %rd145;\n"
    "  sub.s64   %rd180, %rd176, %rd146;\n"
    "  bra.uni   $L__BB2_53;\n"
    "$L__BB2_52:\n"
    "  cvt.u32.u64   %r81, %rd176;\n"
    "  div.u32   %r82, %r81, %r3;\n"
    "  mul.lo.s32   %r83, %r82, %r3;\n"
    "  sub.s32   %r84, %r81, %r83;\n"
    "  cvt.u64.u32   %rd179, %r82;\n"
    "  cvt.u64.u32   %rd180, %r84;\n"
    "$L__BB2_53:\n"
    "  add.s64   %rd62, %rd177, -1024;\n"
    "  ld.global.f32   %f426, [%rd177+-1024];\n"
    "  setp.lt.f32   %p61, %f426, 0f2EDBE6FF;\n"
    "  selp.f32   %f427, 0f2EDBE6FF, %f426, %p61;\n"
    "  setp.lt.f32   %p62, %f427, 0f00800000;\n"
    "  mul.f32   %f428, %f427, 0f4B000000;\n"
    "  selp.f32   %f52, %f428, %f427, %p62;\n"
    "  selp.f32   %f429, 0fC1B80000, 0f00000000, %p62;\n"
    "  mov.b32   %r85, %f52;\n"
    "  add.s32   %r86, %r85, -1059760811;\n"
    "  and.b32    %r87, %r86, -8388608;\n"
    "  sub.s32   %r88, %r85, %r87;\n"
    "  mov.b32   %f430, %r88;\n"
    "  cvt.rn.f32.s32   %f431, %r87;\n"
    "  mov.f32   %f432, 0f34000000;\n"
    "  fma.rn.f32   %f433, %f431, %f432, %f429;\n"
    "  add.f32   %f434, %f430, 0fBF800000;\n"
    "  mov.f32   %f435, 0f3E1039F6;\n"
    "  mov.f32   %f436, 0fBE055027;\n"
    "  fma.rn.f32   %f437, %f436, %f434, %f435;\n"
    "  mov.f32   %f438, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f439, %f437, %f434, %f438;\n"
    "  mov.f32   %f440, 0f3E0F2955;\n"
    "  fma.rn.f32   %f441, %f439, %f434, %f440;\n"
    "  mov.f32   %f442, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f443, %f441, %f434, %f442;\n"
    "  mov.f32   %f444, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f445, %f443, %f434, %f444;\n"
    "  mov.f32   %f446, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f447, %f445, %f434, %f446;\n"
    "  mov.f32   %f448, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f449, %f447, %f434, %f448;\n"
    "  mov.f32   %f450, 0fBF000000;\n"
    "  fma.rn.f32   %f451, %f449, %f434, %f450;\n"
    "  mul.f32   %f452, %f451, %f434;\n"
    "  fma.rn.f32   %f453, %f452, %f434, %f434;\n"
    "  mov.f32   %f454, 0f3F317218;\n"
    "  fma.rn.f32   %f511, %f433, %f454, %f453;\n"
    "  setp.lt.u32   %p63, %r85, 2139095040;\n"
    "  @%p63 bra   $L__BB2_55;\n"
    "  mov.f32   %f455, 0f7F800000;\n"
    "  fma.rn.f32   %f511, %f52, %f455, %f455;\n"
    "$L__BB2_55:\n"
    "  mul.f32   %f456, %f511, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p64, %f52, 0f00000000;\n"
    "  selp.f32   %f457, 0fFF800000, %f456, %p64;\n"
    "  setp.lt.f32   %p65, %f457, %f35;\n"
    "  selp.f32   %f458, %f35, %f457, %p65;\n"
    "  and.b64    %rd147, %rd179, 4294967295;\n"
    "  add.s64   %rd148, %rd147, %rd2;\n"
    "  mul.lo.s64   %rd149, %rd180, %rd53;\n"
    "  add.s64   %rd150, %rd148, %rd149;\n"
    "  add.f32   %f459, %f458, 0f40800000;\n"
    "  mul.f32   %f460, %f459, 0f3E800000;\n"
    "  shl.b64   %rd151, %rd150, 2;\n"
    "  add.s64   %rd152, %rd52, %rd151;\n"
    "  st.global.f32   [%rd152], %f460;\n"
    "  add.s64   %rd63, %rd176, 256;\n"
    "  and.b64    %rd153, %rd63, -4294967296;\n"
    "  setp.eq.s64   %p66, %rd153, 0;\n"
    "  @%p66 bra   $L__BB2_57;\n"
    "  cvt.u64.u32   %rd154, %r3;\n"
    "  div.u64   %rd181, %rd63, %rd154;\n"
    "  mul.lo.s64   %rd155, %rd181, %rd154;\n"
    "  sub.s64   %rd182, %rd63, %rd155;\n"
    "  bra.uni   $L__BB2_58;\n"
    "$L__BB2_57:\n"
    "  cvt.u32.u64   %r89, %rd63;\n"
    "  div.u32   %r90, %r89, %r3;\n"
    "  mul.lo.s32   %r91, %r90, %r3;\n"
    "  sub.s32   %r92, %r89, %r91;\n"
    "  cvt.u64.u32   %rd181, %r90;\n"
    "  cvt.u64.u32   %rd182, %r92;\n"
    "$L__BB2_58:\n"
    "  ld.global.f32   %f461, [%rd62+1024];\n"
    "  setp.lt.f32   %p67, %f461, 0f2EDBE6FF;\n"
    "  selp.f32   %f462, 0f2EDBE6FF, %f461, %p67;\n"
    "  setp.lt.f32   %p68, %f462, 0f00800000;\n"
    "  mul.f32   %f463, %f462, 0f4B000000;\n"
    "  selp.f32   %f56, %f463, %f462, %p68;\n"
    "  selp.f32   %f464, 0fC1B80000, 0f00000000, %p68;\n"
    "  mov.b32   %r93, %f56;\n"
    "  add.s32   %r94, %r93, -1059760811;\n"
    "  and.b32    %r95, %r94, -8388608;\n"
    "  sub.s32   %r96, %r93, %r95;\n"
    "  mov.b32   %f465, %r96;\n"
    "  cvt.rn.f32.s32   %f466, %r95;\n"
    "  mov.f32   %f467, 0f34000000;\n"
    "  fma.rn.f32   %f468, %f466, %f467, %f464;\n"
    "  add.f32   %f469, %f465, 0fBF800000;\n"
    "  mov.f32   %f470, 0f3E1039F6;\n"
    "  mov.f32   %f471, 0fBE055027;\n"
    "  fma.rn.f32   %f472, %f471, %f469, %f470;\n"
    "  mov.f32   %f473, 0fBDF8CDCC;\n"
    "  fma.rn.f32   %f474, %f472, %f469, %f473;\n"
    "  mov.f32   %f475, 0f3E0F2955;\n"
    "  fma.rn.f32   %f476, %f474, %f469, %f475;\n"
    "  mov.f32   %f477, 0fBE2AD8B9;\n"
    "  fma.rn.f32   %f478, %f476, %f469, %f477;\n"
    "  mov.f32   %f479, 0f3E4CED0B;\n"
    "  fma.rn.f32   %f480, %f478, %f469, %f479;\n"
    "  mov.f32   %f481, 0fBE7FFF22;\n"
    "  fma.rn.f32   %f482, %f480, %f469, %f481;\n"
    "  mov.f32   %f483, 0f3EAAAA78;\n"
    "  fma.rn.f32   %f484, %f482, %f469, %f483;\n"
    "  mov.f32   %f485, 0fBF000000;\n"
    "  fma.rn.f32   %f486, %f484, %f469, %f485;\n"
    "  mul.f32   %f487, %f486, %f469;\n"
    "  fma.rn.f32   %f488, %f487, %f469, %f469;\n"
    "  mov.f32   %f489, 0f3F317218;\n"
    "  fma.rn.f32   %f512, %f468, %f489, %f488;\n"
    "  setp.lt.u32   %p69, %r93, 2139095040;\n"
    "  @%p69 bra   $L__BB2_60;\n"
    "  mov.f32   %f490, 0f7F800000;\n"
    "  fma.rn.f32   %f512, %f56, %f490, %f490;\n"
    "$L__BB2_60:\n"
    "  mul.f32   %f491, %f512, 0f3EDE5BD9;\n"
    "  setp.eq.f32   %p70, %f56, 0f00000000;\n"
    "  selp.f32   %f492, 0fFF800000, %f491, %p70;\n"
    "  setp.lt.f32   %p71, %f492, %f35;\n"
    "  selp.f32   %f493, %f35, %f492, %p71;\n"
    "  and.b64    %rd156, %rd181, 4294967295;\n"
    "  add.s64   %rd157, %rd156, %rd2;\n"
    "  mul.lo.s64   %rd158, %rd182, %rd53;\n"
    "  add.s64   %rd159, %rd157, %rd158;\n"
    "  add.f32   %f494, %f493, 0f40800000;\n"
    "  mul.f32   %f495, %f494, 0f3E800000;\n"
    "  shl.b64   %rd160, %rd159, 2;\n"
    "  add.s64   %rd161, %rd52, %rd160;\n"
    "  st.global.f32   [%rd161], %f495;\n"
    "  add.s64   %rd177, %rd177, 2048;\n"
    "  add.s64   %rd176, %rd176, 512;\n"
    "  setp.lt.u64   %p72, %rd176, %rd1;\n"
    "  @%p72 bra   $L__BB2_50;\n"
    "$L__BB2_61:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_conv1d_wprep(\n"
    "  .param .u64 whisper_conv1d_wprep_param_0,\n"
    "  .param .u64 whisper_conv1d_wprep_param_1,\n"
    "  .param .u32 whisper_conv1d_wprep_param_2,\n"
    "  .param .u32 whisper_conv1d_wprep_param_3,\n"
    "  .param .u32 whisper_conv1d_wprep_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<4>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .b32   %r<15>;\n"
    "  .reg .b64   %rd<41>;\n"
    "  ld.param.u64   %rd16, [whisper_conv1d_wprep_param_0];\n"
    "  ld.param.u64   %rd17, [whisper_conv1d_wprep_param_1];\n"
    "  ld.param.u32   %r3, [whisper_conv1d_wprep_param_2];\n"
    "  ld.param.u32   %r4, [whisper_conv1d_wprep_param_3];\n"
    "  ld.param.u32   %rd3, [whisper_conv1d_wprep_param_4];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mul.wide.u32   %rd18, %r1, 256;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32   %rd19, %r2;\n"
    "  add.s64   %rd1, %rd18, %rd19;\n"
    "  cvt.u64.u32   %rd2, %r4;\n"
    "  mul.wide.u32   %rd20, %r4, %r3;\n"
    "  mul.lo.s64   %rd21, %rd20, %rd3;\n"
    "  setp.ge.u64   %p1, %rd1, %rd21;\n"
    "  @%p1 bra   $L__BB3_8;\n"
    "  and.b64    %rd22, %rd1, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd22, 0;\n"
    "  @%p2 bra   $L__BB3_3;\n"
    "  div.u64   %rd37, %rd1, %rd3;\n"
    "  mul.lo.s64   %rd23, %rd37, %rd3;\n"
    "  sub.s64   %rd38, %rd1, %rd23;\n"
    "  bra.uni   $L__BB3_4;\n"
    "$L__BB3_3:\n"
    "  cvt.u32.u64   %r5, %rd3;\n"
    "  cvt.u32.u64   %r6, %rd1;\n"
    "  div.u32   %r7, %r6, %r5;\n"
    "  mul.lo.s32   %r8, %r7, %r5;\n"
    "  sub.s32   %r9, %r6, %r8;\n"
    "  cvt.u64.u32   %rd37, %r7;\n"
    "  cvt.u64.u32   %rd38, %r9;\n"
    "$L__BB3_4:\n"
    "  and.b64    %rd24, %rd37, -4294967296;\n"
    "  setp.eq.s64   %p3, %rd24, 0;\n"
    "  @%p3 bra   $L__BB3_6;\n"
    "  div.u64   %rd39, %rd37, %rd2;\n"
    "  mul.lo.s64   %rd25, %rd39, %rd2;\n"
    "  sub.s64   %rd40, %rd37, %rd25;\n"
    "  bra.uni   $L__BB3_7;\n"
    "$L__BB3_6:\n"
    "  cvt.u32.u64   %r10, %rd2;\n"
    "  cvt.u32.u64   %r11, %rd37;\n"
    "  div.u32   %r12, %r11, %r10;\n"
    "  mul.lo.s32   %r13, %r12, %r10;\n"
    "  sub.s32   %r14, %r11, %r13;\n"
    "  cvt.u64.u32   %rd39, %r12;\n"
    "  cvt.u64.u32   %rd40, %r14;\n"
    "$L__BB3_7:\n"
    "  and.b64    %rd26, %rd39, 4294967295;\n"
    "  mul.lo.s64   %rd27, %rd26, %rd3;\n"
    "  add.s64   %rd28, %rd27, %rd38;\n"
    "  mul.lo.s64   %rd29, %rd28, %rd2;\n"
    "  add.s64   %rd30, %rd29, %rd40;\n"
    "  cvta.to.global.u64   %rd31, %rd16;\n"
    "  shl.b64   %rd32, %rd1, 1;\n"
    "  add.s64   %rd33, %rd31, %rd32;\n"
    "  ld.global.u16   %rs1, [%rd33];\n"
    "  cvta.to.global.u64   %rd34, %rd17;\n"
    "  shl.b64   %rd35, %rd30, 1;\n"
    "  add.s64   %rd36, %rd34, %rd35;\n"
    "  st.global.u16   [%rd36], %rs1;\n"
    "$L__BB3_8:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_im2col_conv1(\n"
    "  .param .u64 whisper_im2col_conv1_param_0,\n"
    "  .param .u64 whisper_im2col_conv1_param_1,\n"
    "  .param .u32 whisper_im2col_conv1_param_2,\n"
    "  .param .u32 whisper_im2col_conv1_param_3,\n"
    "  .param .u32 whisper_im2col_conv1_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<7>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .b32   %r<23>;\n"
    "  .reg .b64   %rd<45>;\n"
    "  ld.param.u64   %rd16, [whisper_im2col_conv1_param_0];\n"
    "  ld.param.u64   %rd17, [whisper_im2col_conv1_param_1];\n"
    "  ld.param.u32   %r7, [whisper_im2col_conv1_param_2];\n"
    "  ld.param.u32   %r3, [whisper_im2col_conv1_param_3];\n"
    "  ld.param.u32   %r4, [whisper_im2col_conv1_param_4];\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  mul.wide.u32   %rd18, %r5, 256;\n"
    "  mov.u32 %r6, %tid.x;\n"
    "  cvt.u64.u32   %rd19, %r6;\n"
    "  add.s64   %rd1, %rd18, %rd19;\n"
    "  cvt.u64.u32   %rd2, %r4;\n"
    "  mul.wide.u32   %rd20, %r4, %r7;\n"
    "  mul.lo.s32   %r8, %r3, 3;\n"
    "  cvt.u64.u32   %rd3, %r8;\n"
    "  mul.lo.s64   %rd21, %rd20, %rd3;\n"
    "  setp.ge.u64   %p1, %rd1, %rd21;\n"
    "  @%p1 bra   $L__BB4_10;\n"
    "  and.b64    %rd22, %rd1, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd22, 0;\n"
    "  @%p2 bra   $L__BB4_3;\n"
    "  div.u64   %rd41, %rd1, %rd3;\n"
    "  mul.lo.s64   %rd23, %rd41, %rd3;\n"
    "  sub.s64   %rd42, %rd1, %rd23;\n"
    "  bra.uni   $L__BB4_4;\n"
    "$L__BB4_3:\n"
    "  cvt.u32.u64   %r9, %rd3;\n"
    "  cvt.u32.u64   %r10, %rd1;\n"
    "  div.u32   %r11, %r10, %r9;\n"
    "  mul.lo.s32   %r12, %r11, %r9;\n"
    "  sub.s32   %r13, %r10, %r12;\n"
    "  cvt.u64.u32   %rd41, %r11;\n"
    "  cvt.u64.u32   %rd42, %r13;\n"
    "$L__BB4_4:\n"
    "  and.b64    %rd24, %rd41, -4294967296;\n"
    "  setp.eq.s64   %p3, %rd24, 0;\n"
    "  @%p3 bra   $L__BB4_6;\n"
    "  div.u64   %rd43, %rd41, %rd2;\n"
    "  mul.lo.s64   %rd25, %rd43, %rd2;\n"
    "  sub.s64   %rd44, %rd41, %rd25;\n"
    "  bra.uni   $L__BB4_7;\n"
    "$L__BB4_6:\n"
    "  cvt.u32.u64   %r14, %rd2;\n"
    "  cvt.u32.u64   %r15, %rd41;\n"
    "  div.u32   %r16, %r15, %r14;\n"
    "  mul.lo.s32   %r17, %r16, %r14;\n"
    "  sub.s32   %r18, %r15, %r17;\n"
    "  cvt.u64.u32   %rd43, %r16;\n"
    "  cvt.u64.u32   %rd44, %r18;\n"
    "$L__BB4_7:\n"
    "  cvt.u32.u64   %r1, %rd42;\n"
    "  div.u32   %r19, %r1, %r3;\n"
    "  cvt.u32.u64   %r20, %rd44;\n"
    "  add.s32   %r2, %r19, %r20;\n"
    "  setp.lt.s32   %p4, %r2, 1;\n"
    "  setp.gt.s32   %p5, %r2, %r4;\n"
    "  mov.u16   %rs4, 0;\n"
    "  or.pred    %p6, %p4, %p5;\n"
    "  @%p6 bra   $L__BB4_9;\n"
    "  add.s32   %r21, %r2, -1;\n"
    "  cvt.u64.u32   %rd26, %r3;\n"
    "  and.b64    %rd27, %rd43, 4294967295;\n"
    "  mul.lo.s64   %rd28, %rd27, %rd26;\n"
    "  rem.u32   %r22, %r1, %r3;\n"
    "  cvt.u64.u32   %rd29, %r22;\n"
    "  add.s64   %rd30, %rd28, %rd29;\n"
    "  mul.lo.s64   %rd32, %rd30, %rd2;\n"
    "  cvt.s64.s32   %rd33, %r21;\n"
    "  add.s64   %rd34, %rd32, %rd33;\n"
    "  cvta.to.global.u64   %rd35, %rd16;\n"
    "  shl.b64   %rd36, %rd34, 1;\n"
    "  add.s64   %rd37, %rd35, %rd36;\n"
    "  ld.global.u16   %rs4, [%rd37];\n"
    "$L__BB4_9:\n"
    "  cvta.to.global.u64   %rd38, %rd17;\n"
    "  shl.b64   %rd39, %rd1, 1;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  st.global.u16   [%rd40], %rs4;\n"
    "$L__BB4_10:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_gelu_im2col_s2(\n"
    "  .param .u64 whisper_gelu_im2col_s2_param_0,\n"
    "  .param .u64 whisper_gelu_im2col_s2_param_1,\n"
    "  .param .u32 whisper_gelu_im2col_s2_param_2,\n"
    "  .param .u32 whisper_gelu_im2col_s2_param_3,\n"
    "  .param .u32 whisper_gelu_im2col_s2_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<23>;\n"
    "  .reg .b16   %rs<9>;\n"
    "  .reg .f32   %f<251>;\n"
    "  .reg .b32   %r<92>;\n"
    "  .reg .b64   %rd<45>;\n"
    "  ld.param.u64   %rd16, [whisper_gelu_im2col_s2_param_0];\n"
    "  ld.param.u64   %rd17, [whisper_gelu_im2col_s2_param_1];\n"
    "  ld.param.u32   %r21, [whisper_gelu_im2col_s2_param_2];\n"
    "  ld.param.u32   %r17, [whisper_gelu_im2col_s2_param_3];\n"
    "  ld.param.u32   %r18, [whisper_gelu_im2col_s2_param_4];\n"
    "  shr.u32   %r1, %r18, 3;\n"
    "  mul.lo.s32   %r22, %r1, 3;\n"
    "  mov.u32 %r19, %ctaid.x;\n"
    "  mul.wide.u32   %rd18, %r19, 256;\n"
    "  mov.u32 %r20, %tid.x;\n"
    "  cvt.u64.u32   %rd19, %r20;\n"
    "  add.s64   %rd1, %rd18, %rd19;\n"
    "  shr.u32   %r23, %r17, 1;\n"
    "  cvt.u64.u32   %rd2, %r23;\n"
    "  mul.wide.u32   %rd20, %r23, %r21;\n"
    "  cvt.u64.u32   %rd3, %r22;\n"
    "  mul.lo.s64   %rd21, %rd20, %rd3;\n"
    "  setp.ge.u64   %p1, %rd1, %rd21;\n"
    "  @%p1 bra   $L__BB5_26;\n"
    "  and.b64    %rd22, %rd1, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd22, 0;\n"
    "  @%p2 bra   $L__BB5_3;\n"
    "  div.u64   %rd41, %rd1, %rd3;\n"
    "  mul.lo.s64   %rd23, %rd41, %rd3;\n"
    "  sub.s64   %rd42, %rd1, %rd23;\n"
    "  bra.uni   $L__BB5_4;\n"
    "$L__BB5_3:\n"
    "  cvt.u32.u64   %r24, %rd3;\n"
    "  cvt.u32.u64   %r25, %rd1;\n"
    "  div.u32   %r26, %r25, %r24;\n"
    "  mul.lo.s32   %r27, %r26, %r24;\n"
    "  sub.s32   %r28, %r25, %r27;\n"
    "  cvt.u64.u32   %rd41, %r26;\n"
    "  cvt.u64.u32   %rd42, %r28;\n"
    "$L__BB5_4:\n"
    "  and.b64    %rd24, %rd41, -4294967296;\n"
    "  setp.eq.s64   %p3, %rd24, 0;\n"
    "  @%p3 bra   $L__BB5_6;\n"
    "  div.u64   %rd43, %rd41, %rd2;\n"
    "  mul.lo.s64   %rd25, %rd43, %rd2;\n"
    "  sub.s64   %rd44, %rd41, %rd25;\n"
    "  bra.uni   $L__BB5_7;\n"
    "$L__BB5_6:\n"
    "  cvt.u32.u64   %r29, %rd2;\n"
    "  cvt.u32.u64   %r30, %rd41;\n"
    "  div.u32   %r31, %r30, %r29;\n"
    "  mul.lo.s32   %r32, %r31, %r29;\n"
    "  sub.s32   %r33, %r30, %r32;\n"
    "  cvt.u64.u32   %rd43, %r31;\n"
    "  cvt.u64.u32   %rd44, %r33;\n"
    "$L__BB5_7:\n"
    "  cvt.u32.u64   %r38, %rd42;\n"
    "  div.u32   %r39, %r38, %r1;\n"
    "  mul.lo.s32   %r40, %r39, %r1;\n"
    "  sub.s32   %r2, %r38, %r40;\n"
    "  cvt.u32.u64   %r41, %rd44;\n"
    "  shl.b32   %r42, %r41, 1;\n"
    "  add.s32   %r3, %r42, %r39;\n"
    "  setp.lt.s32   %p4, %r3, 1;\n"
    "  mov.u32   %r88, 0;\n"
    "  setp.gt.s32   %p5, %r3, %r17;\n"
    "  or.pred    %p6, %p4, %p5;\n"
    "  mov.u32   %r89, %r88;\n"
    "  mov.u32   %r90, %r88;\n"
    "  mov.u32   %r91, %r88;\n"
    "  @%p6 bra   $L__BB5_25;\n"
    "  add.s32   %r43, %r3, -1;\n"
    "  cvt.u64.u32   %rd26, %r17;\n"
    "  and.b64    %rd27, %rd43, 4294967295;\n"
    "  mul.lo.s64   %rd28, %rd27, %rd26;\n"
    "  cvt.s64.s32   %rd29, %r43;\n"
    "  add.s64   %rd30, %rd28, %rd29;\n"
    "  cvt.u64.u32   %rd31, %r18;\n"
    "  mul.lo.s64   %rd32, %rd30, %rd31;\n"
    "  cvta.to.global.u64   %rd33, %rd16;\n"
    "  shl.b64   %rd34, %rd32, 1;\n"
    "  add.s64   %rd35, %rd33, %rd34;\n"
    "  mul.wide.u32   %rd36, %r2, 16;\n"
    "  add.s64   %rd37, %rd35, %rd36;\n"
    "  ld.global.v4.u32   {%r44, %r45, %r46, %r47}, [%rd37];\n"
    "  cvt.u16.u32   %rs1, %r44;\n"
    "  shr.u32   %r48, %r44, 16;\n"
    "  cvt.u16.u32   %rs2, %r48;\n"
    "  cvt.f32.f16 %f43, %rs1;\n"
    "  cvt.f32.f16 %f44, %rs2;\n"
    "  mul.f32   %f3, %f43, 0f3F3504F3;\n"
    "  abs.f32   %f45, %f3;\n"
    "  setp.ltu.f32   %p7, %f45, 0f3F8060FE;\n"
    "  setp.ge.f32   %p8, %f45, 0f3F8060FE;\n"
    "  mul.f32   %f46, %f3, %f3;\n"
    "  selp.f32   %f47, %f45, %f46, %p8;\n"
    "  selp.f32   %f48, 0f38EB4C3A, 0f38B1E96A, %p8;\n"
    "  selp.f32   %f49, 0fBAAE005B, 0fBA574D20, %p8;\n"
    "  fma.rn.f32   %f50, %f48, %f47, %f49;\n"
    "  selp.f32   %f51, 0f3C09919F, 0f3BAAD5EA, %p8;\n"
    "  fma.rn.f32   %f52, %f50, %f47, %f51;\n"
    "  selp.f32   %f53, 0fBD24D99A, 0fBCDC1BE7, %p8;\n"
    "  fma.rn.f32   %f54, %f52, %f47, %f53;\n"
    "  selp.f32   %f55, 0f3E235519, 0f3DE718AF, %p8;\n"
    "  fma.rn.f32   %f56, %f54, %f47, %f55;\n"
    "  selp.f32   %f57, 0f3F69B4F9, 0fBEC093AC, %p8;\n"
    "  fma.rn.f32   %f58, %f56, %f47, %f57;\n"
    "  selp.f32   %f59, 0f3F210A14, 0f3E0375D3, %p8;\n"
    "  fma.rn.f32   %f60, %f58, %f47, %f59;\n"
    "  neg.f32   %f61, %f45;\n"
    "  selp.f32   %f62, %f61, %f3, %p8;\n"
    "  fma.rn.f32   %f243, %f60, %f62, %f62;\n"
    "  @%p7 bra   $L__BB5_10;\n"
    "  ex2.approx.ftz.f32   %f63, %f243;\n"
    "  mov.f32   %f64, 0f3F800000;\n"
    "  sub.f32   %f65, %f64, %f63;\n"
    "  mov.b32   %r49, %f65;\n"
    "  mov.b32   %r50, %f3;\n"
    "  and.b32    %r51, %r50, -2147483648;\n"
    "  or.b32    %r52, %r51, %r49;\n"
    "  mov.b32   %f243, %r52;\n"
    "$L__BB5_10:\n"
    "  mul.f32   %f7, %f44, 0f3F3504F3;\n"
    "  abs.f32   %f66, %f7;\n"
    "  setp.ltu.f32   %p9, %f66, 0f3F8060FE;\n"
    "  setp.ge.f32   %p10, %f66, 0f3F8060FE;\n"
    "  mul.f32   %f67, %f7, %f7;\n"
    "  selp.f32   %f68, %f66, %f67, %p10;\n"
    "  selp.f32   %f69, 0f38EB4C3A, 0f38B1E96A, %p10;\n"
    "  selp.f32   %f70, 0fBAAE005B, 0fBA574D20, %p10;\n"
    "  fma.rn.f32   %f71, %f69, %f68, %f70;\n"
    "  selp.f32   %f72, 0f3C09919F, 0f3BAAD5EA, %p10;\n"
    "  fma.rn.f32   %f73, %f71, %f68, %f72;\n"
    "  selp.f32   %f74, 0fBD24D99A, 0fBCDC1BE7, %p10;\n"
    "  fma.rn.f32   %f75, %f73, %f68, %f74;\n"
    "  selp.f32   %f76, 0f3E235519, 0f3DE718AF, %p10;\n"
    "  fma.rn.f32   %f77, %f75, %f68, %f76;\n"
    "  selp.f32   %f78, 0f3F69B4F9, 0fBEC093AC, %p10;\n"
    "  fma.rn.f32   %f79, %f77, %f68, %f78;\n"
    "  selp.f32   %f80, 0f3F210A14, 0f3E0375D3, %p10;\n"
    "  fma.rn.f32   %f81, %f79, %f68, %f80;\n"
    "  neg.f32   %f82, %f66;\n"
    "  selp.f32   %f83, %f82, %f7, %p10;\n"
    "  fma.rn.f32   %f244, %f81, %f83, %f83;\n"
    "  @%p9 bra   $L__BB5_12;\n"
    "  ex2.approx.ftz.f32   %f84, %f244;\n"
    "  mov.f32   %f85, 0f3F800000;\n"
    "  sub.f32   %f86, %f85, %f84;\n"
    "  mov.b32   %r53, %f86;\n"
    "  mov.b32   %r54, %f7;\n"
    "  and.b32    %r55, %r54, -2147483648;\n"
    "  or.b32    %r56, %r55, %r53;\n"
    "  mov.b32   %f244, %r56;\n"
    "$L__BB5_12:\n"
    "  add.f32   %f91, %f244, 0f3F800000;\n"
    "  mul.f32   %f92, %f44, 0f3F000000;\n"
    "  mul.f32   %f87, %f92, %f91;\n"
    "  mul.f32   %f93, %f43, 0f3F000000;\n"
    "  add.f32   %f94, %f243, 0f3F800000;\n"
    "  mul.f32   %f88, %f93, %f94;\n"
    "  cvt.rn.f16x2.f32 %r88, %f87, %f88;\n"
    "  shr.u32   %r58, %r45, 16;\n"
    "  cvt.u16.u32   %rs4, %r58;\n"
    "  cvt.u16.u32   %rs3, %r45;\n"
    "  cvt.f32.f16 %f89, %rs3;\n"
    "  cvt.f32.f16 %f90, %rs4;\n"
    "  mul.f32   %f13, %f89, 0f3F3504F3;\n"
    "  abs.f32   %f95, %f13;\n"
    "  setp.ltu.f32   %p11, %f95, 0f3F8060FE;\n"
    "  setp.ge.f32   %p12, %f95, 0f3F8060FE;\n"
    "  mul.f32   %f96, %f13, %f13;\n"
    "  selp.f32   %f97, %f95, %f96, %p12;\n"
    "  selp.f32   %f98, 0f38EB4C3A, 0f38B1E96A, %p12;\n"
    "  selp.f32   %f99, 0fBAAE005B, 0fBA574D20, %p12;\n"
    "  fma.rn.f32   %f100, %f98, %f97, %f99;\n"
    "  selp.f32   %f101, 0f3C09919F, 0f3BAAD5EA, %p12;\n"
    "  fma.rn.f32   %f102, %f100, %f97, %f101;\n"
    "  selp.f32   %f103, 0fBD24D99A, 0fBCDC1BE7, %p12;\n"
    "  fma.rn.f32   %f104, %f102, %f97, %f103;\n"
    "  selp.f32   %f105, 0f3E235519, 0f3DE718AF, %p12;\n"
    "  fma.rn.f32   %f106, %f104, %f97, %f105;\n"
    "  selp.f32   %f107, 0f3F69B4F9, 0fBEC093AC, %p12;\n"
    "  fma.rn.f32   %f108, %f106, %f97, %f107;\n"
    "  selp.f32   %f109, 0f3F210A14, 0f3E0375D3, %p12;\n"
    "  fma.rn.f32   %f110, %f108, %f97, %f109;\n"
    "  neg.f32   %f111, %f95;\n"
    "  selp.f32   %f112, %f111, %f13, %p12;\n"
    "  fma.rn.f32   %f245, %f110, %f112, %f112;\n"
    "  @%p11 bra   $L__BB5_14;\n"
    "  ex2.approx.ftz.f32   %f113, %f245;\n"
    "  mov.f32   %f114, 0f3F800000;\n"
    "  sub.f32   %f115, %f114, %f113;\n"
    "  mov.b32   %r59, %f115;\n"
    "  mov.b32   %r60, %f13;\n"
    "  and.b32    %r61, %r60, -2147483648;\n"
    "  or.b32    %r62, %r61, %r59;\n"
    "  mov.b32   %f245, %r62;\n"
    "$L__BB5_14:\n"
    "  mul.f32   %f17, %f90, 0f3F3504F3;\n"
    "  abs.f32   %f116, %f17;\n"
    "  setp.ltu.f32   %p13, %f116, 0f3F8060FE;\n"
    "  setp.ge.f32   %p14, %f116, 0f3F8060FE;\n"
    "  mul.f32   %f117, %f17, %f17;\n"
    "  selp.f32   %f118, %f116, %f117, %p14;\n"
    "  selp.f32   %f119, 0f38EB4C3A, 0f38B1E96A, %p14;\n"
    "  selp.f32   %f120, 0fBAAE005B, 0fBA574D20, %p14;\n"
    "  fma.rn.f32   %f121, %f119, %f118, %f120;\n"
    "  selp.f32   %f122, 0f3C09919F, 0f3BAAD5EA, %p14;\n"
    "  fma.rn.f32   %f123, %f121, %f118, %f122;\n"
    "  selp.f32   %f124, 0fBD24D99A, 0fBCDC1BE7, %p14;\n"
    "  fma.rn.f32   %f125, %f123, %f118, %f124;\n"
    "  selp.f32   %f126, 0f3E235519, 0f3DE718AF, %p14;\n"
    "  fma.rn.f32   %f127, %f125, %f118, %f126;\n"
    "  selp.f32   %f128, 0f3F69B4F9, 0fBEC093AC, %p14;\n"
    "  fma.rn.f32   %f129, %f127, %f118, %f128;\n"
    "  selp.f32   %f130, 0f3F210A14, 0f3E0375D3, %p14;\n"
    "  fma.rn.f32   %f131, %f129, %f118, %f130;\n"
    "  neg.f32   %f132, %f116;\n"
    "  selp.f32   %f133, %f132, %f17, %p14;\n"
    "  fma.rn.f32   %f246, %f131, %f133, %f133;\n"
    "  @%p13 bra   $L__BB5_16;\n"
    "  ex2.approx.ftz.f32   %f134, %f246;\n"
    "  mov.f32   %f135, 0f3F800000;\n"
    "  sub.f32   %f136, %f135, %f134;\n"
    "  mov.b32   %r63, %f136;\n"
    "  mov.b32   %r64, %f17;\n"
    "  and.b32    %r65, %r64, -2147483648;\n"
    "  or.b32    %r66, %r65, %r63;\n"
    "  mov.b32   %f246, %r66;\n"
    "$L__BB5_16:\n"
    "  add.f32   %f141, %f246, 0f3F800000;\n"
    "  mul.f32   %f142, %f90, 0f3F000000;\n"
    "  mul.f32   %f137, %f142, %f141;\n"
    "  mul.f32   %f143, %f89, 0f3F000000;\n"
    "  add.f32   %f144, %f245, 0f3F800000;\n"
    "  mul.f32   %f138, %f143, %f144;\n"
    "  cvt.rn.f16x2.f32 %r89, %f137, %f138;\n"
    "  shr.u32   %r68, %r46, 16;\n"
    "  cvt.u16.u32   %rs6, %r68;\n"
    "  cvt.u16.u32   %rs5, %r46;\n"
    "  cvt.f32.f16 %f139, %rs5;\n"
    "  cvt.f32.f16 %f140, %rs6;\n"
    "  mul.f32   %f23, %f139, 0f3F3504F3;\n"
    "  abs.f32   %f145, %f23;\n"
    "  setp.ltu.f32   %p15, %f145, 0f3F8060FE;\n"
    "  setp.ge.f32   %p16, %f145, 0f3F8060FE;\n"
    "  mul.f32   %f146, %f23, %f23;\n"
    "  selp.f32   %f147, %f145, %f146, %p16;\n"
    "  selp.f32   %f148, 0f38EB4C3A, 0f38B1E96A, %p16;\n"
    "  selp.f32   %f149, 0fBAAE005B, 0fBA574D20, %p16;\n"
    "  fma.rn.f32   %f150, %f148, %f147, %f149;\n"
    "  selp.f32   %f151, 0f3C09919F, 0f3BAAD5EA, %p16;\n"
    "  fma.rn.f32   %f152, %f150, %f147, %f151;\n"
    "  selp.f32   %f153, 0fBD24D99A, 0fBCDC1BE7, %p16;\n"
    "  fma.rn.f32   %f154, %f152, %f147, %f153;\n"
    "  selp.f32   %f155, 0f3E235519, 0f3DE718AF, %p16;\n"
    "  fma.rn.f32   %f156, %f154, %f147, %f155;\n"
    "  selp.f32   %f157, 0f3F69B4F9, 0fBEC093AC, %p16;\n"
    "  fma.rn.f32   %f158, %f156, %f147, %f157;\n"
    "  selp.f32   %f159, 0f3F210A14, 0f3E0375D3, %p16;\n"
    "  fma.rn.f32   %f160, %f158, %f147, %f159;\n"
    "  neg.f32   %f161, %f145;\n"
    "  selp.f32   %f162, %f161, %f23, %p16;\n"
    "  fma.rn.f32   %f247, %f160, %f162, %f162;\n"
    "  @%p15 bra   $L__BB5_18;\n"
    "  ex2.approx.ftz.f32   %f163, %f247;\n"
    "  mov.f32   %f164, 0f3F800000;\n"
    "  sub.f32   %f165, %f164, %f163;\n"
    "  mov.b32   %r69, %f165;\n"
    "  mov.b32   %r70, %f23;\n"
    "  and.b32    %r71, %r70, -2147483648;\n"
    "  or.b32    %r72, %r71, %r69;\n"
    "  mov.b32   %f247, %r72;\n"
    "$L__BB5_18:\n"
    "  add.f32   %f166, %f247, 0f3F800000;\n"
    "  mul.f32   %f167, %f139, 0f3F000000;\n"
    "  mul.f32   %f27, %f167, %f166;\n"
    "  mul.f32   %f28, %f140, 0f3F3504F3;\n"
    "  abs.f32   %f168, %f28;\n"
    "  setp.ltu.f32   %p17, %f168, 0f3F8060FE;\n"
    "  setp.ge.f32   %p18, %f168, 0f3F8060FE;\n"
    "  mul.f32   %f169, %f28, %f28;\n"
    "  selp.f32   %f170, %f168, %f169, %p18;\n"
    "  selp.f32   %f171, 0f38EB4C3A, 0f38B1E96A, %p18;\n"
    "  selp.f32   %f172, 0fBAAE005B, 0fBA574D20, %p18;\n"
    "  fma.rn.f32   %f173, %f171, %f170, %f172;\n"
    "  selp.f32   %f174, 0f3C09919F, 0f3BAAD5EA, %p18;\n"
    "  fma.rn.f32   %f175, %f173, %f170, %f174;\n"
    "  selp.f32   %f176, 0fBD24D99A, 0fBCDC1BE7, %p18;\n"
    "  fma.rn.f32   %f177, %f175, %f170, %f176;\n"
    "  selp.f32   %f178, 0f3E235519, 0f3DE718AF, %p18;\n"
    "  fma.rn.f32   %f179, %f177, %f170, %f178;\n"
    "  selp.f32   %f180, 0f3F69B4F9, 0fBEC093AC, %p18;\n"
    "  fma.rn.f32   %f181, %f179, %f170, %f180;\n"
    "  selp.f32   %f182, 0f3F210A14, 0f3E0375D3, %p18;\n"
    "  fma.rn.f32   %f183, %f181, %f170, %f182;\n"
    "  neg.f32   %f184, %f168;\n"
    "  selp.f32   %f185, %f184, %f28, %p18;\n"
    "  fma.rn.f32   %f248, %f183, %f185, %f185;\n"
    "  @%p17 bra   $L__BB5_20;\n"
    "  ex2.approx.ftz.f32   %f186, %f248;\n"
    "  mov.f32   %f187, 0f3F800000;\n"
    "  sub.f32   %f188, %f187, %f186;\n"
    "  mov.b32   %r73, %f188;\n"
    "  mov.b32   %r74, %f28;\n"
    "  and.b32    %r75, %r74, -2147483648;\n"
    "  or.b32    %r76, %r75, %r73;\n"
    "  mov.b32   %f248, %r76;\n"
    "$L__BB5_20:\n"
    "  add.f32   %f193, %f248, 0f3F800000;\n"
    "  mul.f32   %f194, %f140, 0f3F000000;\n"
    "  mul.f32   %f189, %f194, %f193;\n"
    "  cvt.rn.f16x2.f32 %r90, %f189, %f27;\n"
    "  shr.u32   %r78, %r47, 16;\n"
    "  cvt.u16.u32   %rs8, %r78;\n"
    "  cvt.u16.u32   %rs7, %r47;\n"
    "  cvt.f32.f16 %f191, %rs7;\n"
    "  cvt.f32.f16 %f192, %rs8;\n"
    "  mul.f32   %f34, %f191, 0f3F3504F3;\n"
    "  abs.f32   %f195, %f34;\n"
    "  setp.ltu.f32   %p19, %f195, 0f3F8060FE;\n"
    "  setp.ge.f32   %p20, %f195, 0f3F8060FE;\n"
    "  mul.f32   %f196, %f34, %f34;\n"
    "  selp.f32   %f197, %f195, %f196, %p20;\n"
    "  selp.f32   %f198, 0f38EB4C3A, 0f38B1E96A, %p20;\n"
    "  selp.f32   %f199, 0fBAAE005B, 0fBA574D20, %p20;\n"
    "  fma.rn.f32   %f200, %f198, %f197, %f199;\n"
    "  selp.f32   %f201, 0f3C09919F, 0f3BAAD5EA, %p20;\n"
    "  fma.rn.f32   %f202, %f200, %f197, %f201;\n"
    "  selp.f32   %f203, 0fBD24D99A, 0fBCDC1BE7, %p20;\n"
    "  fma.rn.f32   %f204, %f202, %f197, %f203;\n"
    "  selp.f32   %f205, 0f3E235519, 0f3DE718AF, %p20;\n"
    "  fma.rn.f32   %f206, %f204, %f197, %f205;\n"
    "  selp.f32   %f207, 0f3F69B4F9, 0fBEC093AC, %p20;\n"
    "  fma.rn.f32   %f208, %f206, %f197, %f207;\n"
    "  selp.f32   %f209, 0f3F210A14, 0f3E0375D3, %p20;\n"
    "  fma.rn.f32   %f210, %f208, %f197, %f209;\n"
    "  neg.f32   %f211, %f195;\n"
    "  selp.f32   %f212, %f211, %f34, %p20;\n"
    "  fma.rn.f32   %f249, %f210, %f212, %f212;\n"
    "  @%p19 bra   $L__BB5_22;\n"
    "  ex2.approx.ftz.f32   %f213, %f249;\n"
    "  mov.f32   %f214, 0f3F800000;\n"
    "  sub.f32   %f215, %f214, %f213;\n"
    "  mov.b32   %r79, %f215;\n"
    "  mov.b32   %r80, %f34;\n"
    "  and.b32    %r81, %r80, -2147483648;\n"
    "  or.b32    %r82, %r81, %r79;\n"
    "  mov.b32   %f249, %r82;\n"
    "$L__BB5_22:\n"
    "  add.f32   %f216, %f249, 0f3F800000;\n"
    "  mul.f32   %f217, %f191, 0f3F000000;\n"
    "  mul.f32   %f38, %f217, %f216;\n"
    "  mul.f32   %f39, %f192, 0f3F3504F3;\n"
    "  abs.f32   %f218, %f39;\n"
    "  setp.ltu.f32   %p21, %f218, 0f3F8060FE;\n"
    "  setp.ge.f32   %p22, %f218, 0f3F8060FE;\n"
    "  mul.f32   %f219, %f39, %f39;\n"
    "  selp.f32   %f220, %f218, %f219, %p22;\n"
    "  selp.f32   %f221, 0f38EB4C3A, 0f38B1E96A, %p22;\n"
    "  selp.f32   %f222, 0fBAAE005B, 0fBA574D20, %p22;\n"
    "  fma.rn.f32   %f223, %f221, %f220, %f222;\n"
    "  selp.f32   %f224, 0f3C09919F, 0f3BAAD5EA, %p22;\n"
    "  fma.rn.f32   %f225, %f223, %f220, %f224;\n"
    "  selp.f32   %f226, 0fBD24D99A, 0fBCDC1BE7, %p22;\n"
    "  fma.rn.f32   %f227, %f225, %f220, %f226;\n"
    "  selp.f32   %f228, 0f3E235519, 0f3DE718AF, %p22;\n"
    "  fma.rn.f32   %f229, %f227, %f220, %f228;\n"
    "  selp.f32   %f230, 0f3F69B4F9, 0fBEC093AC, %p22;\n"
    "  fma.rn.f32   %f231, %f229, %f220, %f230;\n"
    "  selp.f32   %f232, 0f3F210A14, 0f3E0375D3, %p22;\n"
    "  fma.rn.f32   %f233, %f231, %f220, %f232;\n"
    "  neg.f32   %f234, %f218;\n"
    "  selp.f32   %f235, %f234, %f39, %p22;\n"
    "  fma.rn.f32   %f250, %f233, %f235, %f235;\n"
    "  @%p21 bra   $L__BB5_24;\n"
    "  ex2.approx.ftz.f32   %f236, %f250;\n"
    "  mov.f32   %f237, 0f3F800000;\n"
    "  sub.f32   %f238, %f237, %f236;\n"
    "  mov.b32   %r83, %f238;\n"
    "  mov.b32   %r84, %f39;\n"
    "  and.b32    %r85, %r84, -2147483648;\n"
    "  or.b32    %r86, %r85, %r83;\n"
    "  mov.b32   %f250, %r86;\n"
    "$L__BB5_24:\n"
    "  add.f32   %f241, %f250, 0f3F800000;\n"
    "  mul.f32   %f242, %f192, 0f3F000000;\n"
    "  mul.f32   %f239, %f242, %f241;\n"
    "  cvt.rn.f16x2.f32 %r91, %f239, %f38;\n"
    "$L__BB5_25:\n"
    "  cvta.to.global.u64   %rd38, %rd17;\n"
    "  shl.b64   %rd39, %rd1, 4;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  st.global.v4.u32   [%rd40], {%r88, %r89, %r90, %r91};\n"
    "$L__BB5_26:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_gelu_exact_v4(\n"
    "  .param .u64 whisper_gelu_exact_v4_param_0,\n"
    "  .param .u64 whisper_gelu_exact_v4_param_1,\n"
    "  .param .u64 whisper_gelu_exact_v4_param_2\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<19>;\n"
    "  .reg .b16   %rs<9>;\n"
    "  .reg .f32   %f<251>;\n"
    "  .reg .b32   %r<59>;\n"
    "  .reg .b64   %rd<17>;\n"
    "  ld.param.u64   %rd7, [whisper_gelu_exact_v4_param_0];\n"
    "  ld.param.u64   %rd8, [whisper_gelu_exact_v4_param_1];\n"
    "  ld.param.u64   %rd9, [whisper_gelu_exact_v4_param_2];\n"
    "  mov.u32 %r11, %ntid.x;\n"
    "  mov.u32 %r12, %nctaid.x;\n"
    "  mov.u32 %r13, %ctaid.x;\n"
    "  mul.wide.u32   %rd10, %r13, 256;\n"
    "  mov.u32 %r14, %tid.x;\n"
    "  cvt.u64.u32   %rd11, %r14;\n"
    "  add.s64   %rd16, %rd10, %rd11;\n"
    "  setp.ge.u64   %p1, %rd16, %rd9;\n"
    "  @%p1 bra   $L__BB6_19;\n"
    "  mul.wide.u32   %rd2, %r12, %r11;\n"
    "  cvta.to.global.u64   %rd3, %rd7;\n"
    "  cvta.to.global.u64   %rd4, %rd8;\n"
    "$L__BB6_2:\n"
    "  shl.b64   %rd12, %rd16, 4;\n"
    "  add.s64   %rd13, %rd3, %rd12;\n"
    "  ld.global.v4.u32   {%r15, %r16, %r17, %r18}, [%rd13];\n"
    "  cvt.u16.u32   %rs1, %r15;\n"
    "  shr.u32   %r19, %r15, 16;\n"
    "  cvt.u16.u32   %rs2, %r19;\n"
    "  cvt.f32.f16 %f43, %rs1;\n"
    "  cvt.f32.f16 %f44, %rs2;\n"
    "  mul.f32   %f3, %f43, 0f3F3504F3;\n"
    "  abs.f32   %f45, %f3;\n"
    "  setp.ltu.f32   %p2, %f45, 0f3F8060FE;\n"
    "  setp.ge.f32   %p3, %f45, 0f3F8060FE;\n"
    "  mul.f32   %f46, %f3, %f3;\n"
    "  selp.f32   %f47, %f45, %f46, %p3;\n"
    "  selp.f32   %f48, 0f38EB4C3A, 0f38B1E96A, %p3;\n"
    "  selp.f32   %f49, 0fBAAE005B, 0fBA574D20, %p3;\n"
    "  fma.rn.f32   %f50, %f48, %f47, %f49;\n"
    "  selp.f32   %f51, 0f3C09919F, 0f3BAAD5EA, %p3;\n"
    "  fma.rn.f32   %f52, %f50, %f47, %f51;\n"
    "  selp.f32   %f53, 0fBD24D99A, 0fBCDC1BE7, %p3;\n"
    "  fma.rn.f32   %f54, %f52, %f47, %f53;\n"
    "  selp.f32   %f55, 0f3E235519, 0f3DE718AF, %p3;\n"
    "  fma.rn.f32   %f56, %f54, %f47, %f55;\n"
    "  selp.f32   %f57, 0f3F69B4F9, 0fBEC093AC, %p3;\n"
    "  fma.rn.f32   %f58, %f56, %f47, %f57;\n"
    "  selp.f32   %f59, 0f3F210A14, 0f3E0375D3, %p3;\n"
    "  fma.rn.f32   %f60, %f58, %f47, %f59;\n"
    "  neg.f32   %f61, %f45;\n"
    "  selp.f32   %f62, %f61, %f3, %p3;\n"
    "  fma.rn.f32   %f243, %f60, %f62, %f62;\n"
    "  @%p2 bra   $L__BB6_4;\n"
    "  ex2.approx.ftz.f32   %f63, %f243;\n"
    "  mov.f32   %f64, 0f3F800000;\n"
    "  sub.f32   %f65, %f64, %f63;\n"
    "  mov.b32   %r20, %f65;\n"
    "  mov.b32   %r21, %f3;\n"
    "  and.b32    %r22, %r21, -2147483648;\n"
    "  or.b32    %r23, %r22, %r20;\n"
    "  mov.b32   %f243, %r23;\n"
    "$L__BB6_4:\n"
    "  mul.f32   %f7, %f44, 0f3F3504F3;\n"
    "  abs.f32   %f66, %f7;\n"
    "  setp.ltu.f32   %p4, %f66, 0f3F8060FE;\n"
    "  setp.ge.f32   %p5, %f66, 0f3F8060FE;\n"
    "  mul.f32   %f67, %f7, %f7;\n"
    "  selp.f32   %f68, %f66, %f67, %p5;\n"
    "  selp.f32   %f69, 0f38EB4C3A, 0f38B1E96A, %p5;\n"
    "  selp.f32   %f70, 0fBAAE005B, 0fBA574D20, %p5;\n"
    "  fma.rn.f32   %f71, %f69, %f68, %f70;\n"
    "  selp.f32   %f72, 0f3C09919F, 0f3BAAD5EA, %p5;\n"
    "  fma.rn.f32   %f73, %f71, %f68, %f72;\n"
    "  selp.f32   %f74, 0fBD24D99A, 0fBCDC1BE7, %p5;\n"
    "  fma.rn.f32   %f75, %f73, %f68, %f74;\n"
    "  selp.f32   %f76, 0f3E235519, 0f3DE718AF, %p5;\n"
    "  fma.rn.f32   %f77, %f75, %f68, %f76;\n"
    "  selp.f32   %f78, 0f3F69B4F9, 0fBEC093AC, %p5;\n"
    "  fma.rn.f32   %f79, %f77, %f68, %f78;\n"
    "  selp.f32   %f80, 0f3F210A14, 0f3E0375D3, %p5;\n"
    "  fma.rn.f32   %f81, %f79, %f68, %f80;\n"
    "  neg.f32   %f82, %f66;\n"
    "  selp.f32   %f83, %f82, %f7, %p5;\n"
    "  fma.rn.f32   %f244, %f81, %f83, %f83;\n"
    "  @%p4 bra   $L__BB6_6;\n"
    "  ex2.approx.ftz.f32   %f84, %f244;\n"
    "  mov.f32   %f85, 0f3F800000;\n"
    "  sub.f32   %f86, %f85, %f84;\n"
    "  mov.b32   %r24, %f86;\n"
    "  mov.b32   %r25, %f7;\n"
    "  and.b32    %r26, %r25, -2147483648;\n"
    "  or.b32    %r27, %r26, %r24;\n"
    "  mov.b32   %f244, %r27;\n"
    "$L__BB6_6:\n"
    "  add.f32   %f91, %f244, 0f3F800000;\n"
    "  mul.f32   %f92, %f44, 0f3F000000;\n"
    "  mul.f32   %f87, %f92, %f91;\n"
    "  mul.f32   %f93, %f43, 0f3F000000;\n"
    "  add.f32   %f94, %f243, 0f3F800000;\n"
    "  mul.f32   %f88, %f93, %f94;\n"
    "  cvt.rn.f16x2.f32 %r28, %f87, %f88;\n"
    "  shr.u32   %r29, %r16, 16;\n"
    "  cvt.u16.u32   %rs4, %r29;\n"
    "  cvt.u16.u32   %rs3, %r16;\n"
    "  cvt.f32.f16 %f89, %rs3;\n"
    "  cvt.f32.f16 %f90, %rs4;\n"
    "  mul.f32   %f13, %f89, 0f3F3504F3;\n"
    "  abs.f32   %f95, %f13;\n"
    "  setp.ltu.f32   %p6, %f95, 0f3F8060FE;\n"
    "  setp.ge.f32   %p7, %f95, 0f3F8060FE;\n"
    "  mul.f32   %f96, %f13, %f13;\n"
    "  selp.f32   %f97, %f95, %f96, %p7;\n"
    "  selp.f32   %f98, 0f38EB4C3A, 0f38B1E96A, %p7;\n"
    "  selp.f32   %f99, 0fBAAE005B, 0fBA574D20, %p7;\n"
    "  fma.rn.f32   %f100, %f98, %f97, %f99;\n"
    "  selp.f32   %f101, 0f3C09919F, 0f3BAAD5EA, %p7;\n"
    "  fma.rn.f32   %f102, %f100, %f97, %f101;\n"
    "  selp.f32   %f103, 0fBD24D99A, 0fBCDC1BE7, %p7;\n"
    "  fma.rn.f32   %f104, %f102, %f97, %f103;\n"
    "  selp.f32   %f105, 0f3E235519, 0f3DE718AF, %p7;\n"
    "  fma.rn.f32   %f106, %f104, %f97, %f105;\n"
    "  selp.f32   %f107, 0f3F69B4F9, 0fBEC093AC, %p7;\n"
    "  fma.rn.f32   %f108, %f106, %f97, %f107;\n"
    "  selp.f32   %f109, 0f3F210A14, 0f3E0375D3, %p7;\n"
    "  fma.rn.f32   %f110, %f108, %f97, %f109;\n"
    "  neg.f32   %f111, %f95;\n"
    "  selp.f32   %f112, %f111, %f13, %p7;\n"
    "  fma.rn.f32   %f245, %f110, %f112, %f112;\n"
    "  @%p6 bra   $L__BB6_8;\n"
    "  ex2.approx.ftz.f32   %f113, %f245;\n"
    "  mov.f32   %f114, 0f3F800000;\n"
    "  sub.f32   %f115, %f114, %f113;\n"
    "  mov.b32   %r30, %f115;\n"
    "  mov.b32   %r31, %f13;\n"
    "  and.b32    %r32, %r31, -2147483648;\n"
    "  or.b32    %r33, %r32, %r30;\n"
    "  mov.b32   %f245, %r33;\n"
    "$L__BB6_8:\n"
    "  mul.f32   %f17, %f90, 0f3F3504F3;\n"
    "  abs.f32   %f116, %f17;\n"
    "  setp.ltu.f32   %p8, %f116, 0f3F8060FE;\n"
    "  setp.ge.f32   %p9, %f116, 0f3F8060FE;\n"
    "  mul.f32   %f117, %f17, %f17;\n"
    "  selp.f32   %f118, %f116, %f117, %p9;\n"
    "  selp.f32   %f119, 0f38EB4C3A, 0f38B1E96A, %p9;\n"
    "  selp.f32   %f120, 0fBAAE005B, 0fBA574D20, %p9;\n"
    "  fma.rn.f32   %f121, %f119, %f118, %f120;\n"
    "  selp.f32   %f122, 0f3C09919F, 0f3BAAD5EA, %p9;\n"
    "  fma.rn.f32   %f123, %f121, %f118, %f122;\n"
    "  selp.f32   %f124, 0fBD24D99A, 0fBCDC1BE7, %p9;\n"
    "  fma.rn.f32   %f125, %f123, %f118, %f124;\n"
    "  selp.f32   %f126, 0f3E235519, 0f3DE718AF, %p9;\n"
    "  fma.rn.f32   %f127, %f125, %f118, %f126;\n"
    "  selp.f32   %f128, 0f3F69B4F9, 0fBEC093AC, %p9;\n"
    "  fma.rn.f32   %f129, %f127, %f118, %f128;\n"
    "  selp.f32   %f130, 0f3F210A14, 0f3E0375D3, %p9;\n"
    "  fma.rn.f32   %f131, %f129, %f118, %f130;\n"
    "  neg.f32   %f132, %f116;\n"
    "  selp.f32   %f133, %f132, %f17, %p9;\n"
    "  fma.rn.f32   %f246, %f131, %f133, %f133;\n"
    "  @%p8 bra   $L__BB6_10;\n"
    "  ex2.approx.ftz.f32   %f134, %f246;\n"
    "  mov.f32   %f135, 0f3F800000;\n"
    "  sub.f32   %f136, %f135, %f134;\n"
    "  mov.b32   %r34, %f136;\n"
    "  mov.b32   %r35, %f17;\n"
    "  and.b32    %r36, %r35, -2147483648;\n"
    "  or.b32    %r37, %r36, %r34;\n"
    "  mov.b32   %f246, %r37;\n"
    "$L__BB6_10:\n"
    "  add.f32   %f141, %f246, 0f3F800000;\n"
    "  mul.f32   %f142, %f90, 0f3F000000;\n"
    "  mul.f32   %f137, %f142, %f141;\n"
    "  mul.f32   %f143, %f89, 0f3F000000;\n"
    "  add.f32   %f144, %f245, 0f3F800000;\n"
    "  mul.f32   %f138, %f143, %f144;\n"
    "  cvt.rn.f16x2.f32 %r38, %f137, %f138;\n"
    "  shr.u32   %r39, %r17, 16;\n"
    "  cvt.u16.u32   %rs6, %r39;\n"
    "  cvt.u16.u32   %rs5, %r17;\n"
    "  cvt.f32.f16 %f139, %rs5;\n"
    "  cvt.f32.f16 %f140, %rs6;\n"
    "  mul.f32   %f23, %f139, 0f3F3504F3;\n"
    "  abs.f32   %f145, %f23;\n"
    "  setp.ltu.f32   %p10, %f145, 0f3F8060FE;\n"
    "  setp.ge.f32   %p11, %f145, 0f3F8060FE;\n"
    "  mul.f32   %f146, %f23, %f23;\n"
    "  selp.f32   %f147, %f145, %f146, %p11;\n"
    "  selp.f32   %f148, 0f38EB4C3A, 0f38B1E96A, %p11;\n"
    "  selp.f32   %f149, 0fBAAE005B, 0fBA574D20, %p11;\n"
    "  fma.rn.f32   %f150, %f148, %f147, %f149;\n"
    "  selp.f32   %f151, 0f3C09919F, 0f3BAAD5EA, %p11;\n"
    "  fma.rn.f32   %f152, %f150, %f147, %f151;\n"
    "  selp.f32   %f153, 0fBD24D99A, 0fBCDC1BE7, %p11;\n"
    "  fma.rn.f32   %f154, %f152, %f147, %f153;\n"
    "  selp.f32   %f155, 0f3E235519, 0f3DE718AF, %p11;\n"
    "  fma.rn.f32   %f156, %f154, %f147, %f155;\n"
    "  selp.f32   %f157, 0f3F69B4F9, 0fBEC093AC, %p11;\n"
    "  fma.rn.f32   %f158, %f156, %f147, %f157;\n"
    "  selp.f32   %f159, 0f3F210A14, 0f3E0375D3, %p11;\n"
    "  fma.rn.f32   %f160, %f158, %f147, %f159;\n"
    "  neg.f32   %f161, %f145;\n"
    "  selp.f32   %f162, %f161, %f23, %p11;\n"
    "  fma.rn.f32   %f247, %f160, %f162, %f162;\n"
    "  @%p10 bra   $L__BB6_12;\n"
    "  ex2.approx.ftz.f32   %f163, %f247;\n"
    "  mov.f32   %f164, 0f3F800000;\n"
    "  sub.f32   %f165, %f164, %f163;\n"
    "  mov.b32   %r40, %f165;\n"
    "  mov.b32   %r41, %f23;\n"
    "  and.b32    %r42, %r41, -2147483648;\n"
    "  or.b32    %r43, %r42, %r40;\n"
    "  mov.b32   %f247, %r43;\n"
    "$L__BB6_12:\n"
    "  add.f32   %f166, %f247, 0f3F800000;\n"
    "  mul.f32   %f167, %f139, 0f3F000000;\n"
    "  mul.f32   %f27, %f167, %f166;\n"
    "  mul.f32   %f28, %f140, 0f3F3504F3;\n"
    "  abs.f32   %f168, %f28;\n"
    "  setp.ltu.f32   %p12, %f168, 0f3F8060FE;\n"
    "  setp.ge.f32   %p13, %f168, 0f3F8060FE;\n"
    "  mul.f32   %f169, %f28, %f28;\n"
    "  selp.f32   %f170, %f168, %f169, %p13;\n"
    "  selp.f32   %f171, 0f38EB4C3A, 0f38B1E96A, %p13;\n"
    "  selp.f32   %f172, 0fBAAE005B, 0fBA574D20, %p13;\n"
    "  fma.rn.f32   %f173, %f171, %f170, %f172;\n"
    "  selp.f32   %f174, 0f3C09919F, 0f3BAAD5EA, %p13;\n"
    "  fma.rn.f32   %f175, %f173, %f170, %f174;\n"
    "  selp.f32   %f176, 0fBD24D99A, 0fBCDC1BE7, %p13;\n"
    "  fma.rn.f32   %f177, %f175, %f170, %f176;\n"
    "  selp.f32   %f178, 0f3E235519, 0f3DE718AF, %p13;\n"
    "  fma.rn.f32   %f179, %f177, %f170, %f178;\n"
    "  selp.f32   %f180, 0f3F69B4F9, 0fBEC093AC, %p13;\n"
    "  fma.rn.f32   %f181, %f179, %f170, %f180;\n"
    "  selp.f32   %f182, 0f3F210A14, 0f3E0375D3, %p13;\n"
    "  fma.rn.f32   %f183, %f181, %f170, %f182;\n"
    "  neg.f32   %f184, %f168;\n"
    "  selp.f32   %f185, %f184, %f28, %p13;\n"
    "  fma.rn.f32   %f248, %f183, %f185, %f185;\n"
    "  @%p12 bra   $L__BB6_14;\n"
    "  ex2.approx.ftz.f32   %f186, %f248;\n"
    "  mov.f32   %f187, 0f3F800000;\n"
    "  sub.f32   %f188, %f187, %f186;\n"
    "  mov.b32   %r44, %f188;\n"
    "  mov.b32   %r45, %f28;\n"
    "  and.b32    %r46, %r45, -2147483648;\n"
    "  or.b32    %r47, %r46, %r44;\n"
    "  mov.b32   %f248, %r47;\n"
    "$L__BB6_14:\n"
    "  add.f32   %f193, %f248, 0f3F800000;\n"
    "  mul.f32   %f194, %f140, 0f3F000000;\n"
    "  mul.f32   %f189, %f194, %f193;\n"
    "  cvt.rn.f16x2.f32 %r48, %f189, %f27;\n"
    "  shr.u32   %r49, %r18, 16;\n"
    "  cvt.u16.u32   %rs8, %r49;\n"
    "  cvt.u16.u32   %rs7, %r18;\n"
    "  cvt.f32.f16 %f191, %rs7;\n"
    "  cvt.f32.f16 %f192, %rs8;\n"
    "  mul.f32   %f34, %f191, 0f3F3504F3;\n"
    "  abs.f32   %f195, %f34;\n"
    "  setp.ltu.f32   %p14, %f195, 0f3F8060FE;\n"
    "  setp.ge.f32   %p15, %f195, 0f3F8060FE;\n"
    "  mul.f32   %f196, %f34, %f34;\n"
    "  selp.f32   %f197, %f195, %f196, %p15;\n"
    "  selp.f32   %f198, 0f38EB4C3A, 0f38B1E96A, %p15;\n"
    "  selp.f32   %f199, 0fBAAE005B, 0fBA574D20, %p15;\n"
    "  fma.rn.f32   %f200, %f198, %f197, %f199;\n"
    "  selp.f32   %f201, 0f3C09919F, 0f3BAAD5EA, %p15;\n"
    "  fma.rn.f32   %f202, %f200, %f197, %f201;\n"
    "  selp.f32   %f203, 0fBD24D99A, 0fBCDC1BE7, %p15;\n"
    "  fma.rn.f32   %f204, %f202, %f197, %f203;\n"
    "  selp.f32   %f205, 0f3E235519, 0f3DE718AF, %p15;\n"
    "  fma.rn.f32   %f206, %f204, %f197, %f205;\n"
    "  selp.f32   %f207, 0f3F69B4F9, 0fBEC093AC, %p15;\n"
    "  fma.rn.f32   %f208, %f206, %f197, %f207;\n"
    "  selp.f32   %f209, 0f3F210A14, 0f3E0375D3, %p15;\n"
    "  fma.rn.f32   %f210, %f208, %f197, %f209;\n"
    "  neg.f32   %f211, %f195;\n"
    "  selp.f32   %f212, %f211, %f34, %p15;\n"
    "  fma.rn.f32   %f249, %f210, %f212, %f212;\n"
    "  @%p14 bra   $L__BB6_16;\n"
    "  ex2.approx.ftz.f32   %f213, %f249;\n"
    "  mov.f32   %f214, 0f3F800000;\n"
    "  sub.f32   %f215, %f214, %f213;\n"
    "  mov.b32   %r50, %f215;\n"
    "  mov.b32   %r51, %f34;\n"
    "  and.b32    %r52, %r51, -2147483648;\n"
    "  or.b32    %r53, %r52, %r50;\n"
    "  mov.b32   %f249, %r53;\n"
    "$L__BB6_16:\n"
    "  add.f32   %f216, %f249, 0f3F800000;\n"
    "  mul.f32   %f217, %f191, 0f3F000000;\n"
    "  mul.f32   %f38, %f217, %f216;\n"
    "  mul.f32   %f39, %f192, 0f3F3504F3;\n"
    "  abs.f32   %f218, %f39;\n"
    "  setp.ltu.f32   %p16, %f218, 0f3F8060FE;\n"
    "  setp.ge.f32   %p17, %f218, 0f3F8060FE;\n"
    "  mul.f32   %f219, %f39, %f39;\n"
    "  selp.f32   %f220, %f218, %f219, %p17;\n"
    "  selp.f32   %f221, 0f38EB4C3A, 0f38B1E96A, %p17;\n"
    "  selp.f32   %f222, 0fBAAE005B, 0fBA574D20, %p17;\n"
    "  fma.rn.f32   %f223, %f221, %f220, %f222;\n"
    "  selp.f32   %f224, 0f3C09919F, 0f3BAAD5EA, %p17;\n"
    "  fma.rn.f32   %f225, %f223, %f220, %f224;\n"
    "  selp.f32   %f226, 0fBD24D99A, 0fBCDC1BE7, %p17;\n"
    "  fma.rn.f32   %f227, %f225, %f220, %f226;\n"
    "  selp.f32   %f228, 0f3E235519, 0f3DE718AF, %p17;\n"
    "  fma.rn.f32   %f229, %f227, %f220, %f228;\n"
    "  selp.f32   %f230, 0f3F69B4F9, 0fBEC093AC, %p17;\n"
    "  fma.rn.f32   %f231, %f229, %f220, %f230;\n"
    "  selp.f32   %f232, 0f3F210A14, 0f3E0375D3, %p17;\n"
    "  fma.rn.f32   %f233, %f231, %f220, %f232;\n"
    "  neg.f32   %f234, %f218;\n"
    "  selp.f32   %f235, %f234, %f39, %p17;\n"
    "  fma.rn.f32   %f250, %f233, %f235, %f235;\n"
    "  @%p16 bra   $L__BB6_18;\n"
    "  ex2.approx.ftz.f32   %f236, %f250;\n"
    "  mov.f32   %f237, 0f3F800000;\n"
    "  sub.f32   %f238, %f237, %f236;\n"
    "  mov.b32   %r54, %f238;\n"
    "  mov.b32   %r55, %f39;\n"
    "  and.b32    %r56, %r55, -2147483648;\n"
    "  or.b32    %r57, %r56, %r54;\n"
    "  mov.b32   %f250, %r57;\n"
    "$L__BB6_18:\n"
    "  add.f32   %f241, %f250, 0f3F800000;\n"
    "  mul.f32   %f242, %f192, 0f3F000000;\n"
    "  mul.f32   %f239, %f242, %f241;\n"
    "  cvt.rn.f16x2.f32 %r58, %f239, %f38;\n"
    "  add.s64   %rd15, %rd4, %rd12;\n"
    "  st.global.v4.u32   [%rd15], {%r28, %r38, %r48, %r58};\n"
    "  add.s64   %rd16, %rd16, %rd2;\n"
    "  setp.lt.u64   %p18, %rd16, %rd9;\n"
    "  @%p18 bra   $L__BB6_2;\n"
    "$L__BB6_19:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_gelu_add_pos(\n"
    "  .param .u64 whisper_gelu_add_pos_param_0,\n"
    "  .param .u64 whisper_gelu_add_pos_param_1,\n"
    "  .param .u64 whisper_gelu_add_pos_param_2,\n"
    "  .param .u32 whisper_gelu_add_pos_param_3,\n"
    "  .param .u32 whisper_gelu_add_pos_param_4,\n"
    "  .param .u32 whisper_gelu_add_pos_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<20>;\n"
    "  .reg .b16   %rs<33>;\n"
    "  .reg .f32   %f<285>;\n"
    "  .reg .b32   %r<74>;\n"
    "  .reg .b64   %rd<37>;\n"
    "  ld.param.u64   %rd8, [whisper_gelu_add_pos_param_0];\n"
    "  ld.param.u64   %rd9, [whisper_gelu_add_pos_param_1];\n"
    "  ld.param.u64   %rd10, [whisper_gelu_add_pos_param_2];\n"
    "  ld.param.u32   %r12, [whisper_gelu_add_pos_param_3];\n"
    "  ld.param.u32   %r13, [whisper_gelu_add_pos_param_4];\n"
    "  ld.param.u32   %r14, [whisper_gelu_add_pos_param_5];\n"
    "  mul.wide.u32   %rd11, %r13, %r12;\n"
    "  cvt.u64.u32   %rd12, %r14;\n"
    "  mul.lo.s64   %rd13, %rd11, %rd12;\n"
    "  mov.u32 %r15, %ntid.x;\n"
    "  mov.u32 %r16, %nctaid.x;\n"
    "  mul.wide.u32   %rd1, %r16, %r15;\n"
    "  mov.u32 %r17, %ctaid.x;\n"
    "  mul.wide.u32   %rd14, %r17, 256;\n"
    "  mov.u32 %r18, %tid.x;\n"
    "  cvt.u64.u32   %rd15, %r18;\n"
    "  add.s64   %rd35, %rd14, %rd15;\n"
    "  setp.ge.u64   %p1, %rd35, %rd13;\n"
    "  @%p1 bra   $L__BB7_22;\n"
    "  cvta.to.global.u64   %rd23, %rd8;\n"
    "  cvta.to.global.u64   %rd26, %rd9;\n"
    "  cvta.to.global.u64   %rd29, %rd10;\n"
    "$L__BB7_2:\n"
    "  mul.wide.u32   %rd16, %r14, %r13;\n"
    "  or.b64    %rd17, %rd35, %rd16;\n"
    "  and.b64    %rd18, %rd17, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd18, 0;\n"
    "  @%p2 bra   $L__BB7_4;\n"
    "  rem.u64   %rd36, %rd35, %rd16;\n"
    "  bra.uni   $L__BB7_5;\n"
    "$L__BB7_4:\n"
    "  cvt.u64.u32   %rd21, %r13;\n"
    "  mul.lo.s64   %rd22, %rd12, %rd21;\n"
    "  cvt.u32.u64   %r19, %rd22;\n"
    "  cvt.u32.u64   %r20, %rd35;\n"
    "  rem.u32   %r21, %r20, %r19;\n"
    "  cvt.u64.u32   %rd36, %r21;\n"
    "$L__BB7_5:\n"
    "  shl.b64   %rd24, %rd35, 4;\n"
    "  add.s64   %rd25, %rd23, %rd24;\n"
    "  ld.global.v4.u32   {%r22, %r23, %r24, %r25}, [%rd25];\n"
    "  shl.b64   %rd27, %rd36, 4;\n"
    "  add.s64   %rd28, %rd26, %rd27;\n"
    "  ld.global.v4.u32   {%r26, %r27, %r28, %r29}, [%rd28];\n"
    "  cvt.u16.u32   %rs1, %r22;\n"
    "  shr.u32   %r30, %r22, 16;\n"
    "  cvt.u16.u32   %rs2, %r30;\n"
    "  cvt.f32.f16 %f53, %rs1;\n"
    "  cvt.f32.f16 %f54, %rs2;\n"
    "  cvt.u16.u32   %rs3, %r26;\n"
    "  shr.u32   %r31, %r26, 16;\n"
    "  cvt.u16.u32   %rs4, %r31;\n"
    "  cvt.f32.f16 %f55, %rs3;\n"
    "  cvt.f32.f16 %f56, %rs4;\n"
    "  mul.f32   %f5, %f53, 0f3F3504F3;\n"
    "  abs.f32   %f57, %f5;\n"
    "  setp.ltu.f32   %p3, %f57, 0f3F8060FE;\n"
    "  setp.ge.f32   %p4, %f57, 0f3F8060FE;\n"
    "  mul.f32   %f58, %f5, %f5;\n"
    "  selp.f32   %f59, %f57, %f58, %p4;\n"
    "  selp.f32   %f60, 0f38EB4C3A, 0f38B1E96A, %p4;\n"
    "  selp.f32   %f61, 0fBAAE005B, 0fBA574D20, %p4;\n"
    "  fma.rn.f32   %f62, %f60, %f59, %f61;\n"
    "  selp.f32   %f63, 0f3C09919F, 0f3BAAD5EA, %p4;\n"
    "  fma.rn.f32   %f64, %f62, %f59, %f63;\n"
    "  selp.f32   %f65, 0fBD24D99A, 0fBCDC1BE7, %p4;\n"
    "  fma.rn.f32   %f66, %f64, %f59, %f65;\n"
    "  selp.f32   %f67, 0f3E235519, 0f3DE718AF, %p4;\n"
    "  fma.rn.f32   %f68, %f66, %f59, %f67;\n"
    "  selp.f32   %f69, 0f3F69B4F9, 0fBEC093AC, %p4;\n"
    "  fma.rn.f32   %f70, %f68, %f59, %f69;\n"
    "  selp.f32   %f71, 0f3F210A14, 0f3E0375D3, %p4;\n"
    "  fma.rn.f32   %f72, %f70, %f59, %f71;\n"
    "  neg.f32   %f73, %f57;\n"
    "  selp.f32   %f74, %f73, %f5, %p4;\n"
    "  fma.rn.f32   %f277, %f72, %f74, %f74;\n"
    "  @%p3 bra   $L__BB7_7;\n"
    "  ex2.approx.ftz.f32   %f75, %f277;\n"
    "  mov.f32   %f76, 0f3F800000;\n"
    "  sub.f32   %f77, %f76, %f75;\n"
    "  mov.b32   %r32, %f77;\n"
    "  mov.b32   %r33, %f5;\n"
    "  and.b32    %r34, %r33, -2147483648;\n"
    "  or.b32    %r35, %r34, %r32;\n"
    "  mov.b32   %f277, %r35;\n"
    "$L__BB7_7:\n"
    "  add.f32   %f80, %f277, 0f3F800000;\n"
    "  mul.f32   %f81, %f53, 0f3F000000;\n"
    "  mul.f32   %f78, %f81, %f80;\n"
    "  cvt.rn.f16.f32 %rs5, %f78;\n"
    "  cvt.f32.f16 %f79, %rs5;\n"
    "  add.f32   %f9, %f55, %f79;\n"
    "  mul.f32   %f10, %f54, 0f3F3504F3;\n"
    "  abs.f32   %f82, %f10;\n"
    "  setp.ltu.f32   %p5, %f82, 0f3F8060FE;\n"
    "  setp.ge.f32   %p6, %f82, 0f3F8060FE;\n"
    "  mul.f32   %f83, %f10, %f10;\n"
    "  selp.f32   %f84, %f82, %f83, %p6;\n"
    "  selp.f32   %f85, 0f38EB4C3A, 0f38B1E96A, %p6;\n"
    "  selp.f32   %f86, 0fBAAE005B, 0fBA574D20, %p6;\n"
    "  fma.rn.f32   %f87, %f85, %f84, %f86;\n"
    "  selp.f32   %f88, 0f3C09919F, 0f3BAAD5EA, %p6;\n"
    "  fma.rn.f32   %f89, %f87, %f84, %f88;\n"
    "  selp.f32   %f90, 0fBD24D99A, 0fBCDC1BE7, %p6;\n"
    "  fma.rn.f32   %f91, %f89, %f84, %f90;\n"
    "  selp.f32   %f92, 0f3E235519, 0f3DE718AF, %p6;\n"
    "  fma.rn.f32   %f93, %f91, %f84, %f92;\n"
    "  selp.f32   %f94, 0f3F69B4F9, 0fBEC093AC, %p6;\n"
    "  fma.rn.f32   %f95, %f93, %f84, %f94;\n"
    "  selp.f32   %f96, 0f3F210A14, 0f3E0375D3, %p6;\n"
    "  fma.rn.f32   %f97, %f95, %f84, %f96;\n"
    "  neg.f32   %f98, %f82;\n"
    "  selp.f32   %f99, %f98, %f10, %p6;\n"
    "  fma.rn.f32   %f278, %f97, %f99, %f99;\n"
    "  @%p5 bra   $L__BB7_9;\n"
    "  ex2.approx.ftz.f32   %f100, %f278;\n"
    "  mov.f32   %f101, 0f3F800000;\n"
    "  sub.f32   %f102, %f101, %f100;\n"
    "  mov.b32   %r36, %f102;\n"
    "  mov.b32   %r37, %f10;\n"
    "  and.b32    %r38, %r37, -2147483648;\n"
    "  or.b32    %r39, %r38, %r36;\n"
    "  mov.b32   %f278, %r39;\n"
    "$L__BB7_9:\n"
    "  add.f32   %f111, %f278, 0f3F800000;\n"
    "  mul.f32   %f112, %f54, 0f3F000000;\n"
    "  mul.f32   %f103, %f112, %f111;\n"
    "  cvt.rn.f16.f32 %rs7, %f103;\n"
    "  cvt.f32.f16 %f104, %rs7;\n"
    "  add.f32   %f105, %f56, %f104;\n"
    "  cvt.rn.f16x2.f32 %r40, %f105, %f9;\n"
    "  cvt.u16.u32   %rs9, %r23;\n"
    "  shr.u32   %r41, %r23, 16;\n"
    "  cvt.u16.u32   %rs10, %r41;\n"
    "  cvt.f32.f16 %f107, %rs9;\n"
    "  cvt.f32.f16 %f108, %rs10;\n"
    "  cvt.u16.u32   %rs11, %r27;\n"
    "  shr.u32   %r42, %r27, 16;\n"
    "  cvt.u16.u32   %rs12, %r42;\n"
    "  cvt.f32.f16 %f109, %rs11;\n"
    "  cvt.f32.f16 %f110, %rs12;\n"
    "  mul.f32   %f18, %f107, 0f3F3504F3;\n"
    "  abs.f32   %f113, %f18;\n"
    "  setp.ltu.f32   %p7, %f113, 0f3F8060FE;\n"
    "  setp.ge.f32   %p8, %f113, 0f3F8060FE;\n"
    "  mul.f32   %f114, %f18, %f18;\n"
    "  selp.f32   %f115, %f113, %f114, %p8;\n"
    "  selp.f32   %f116, 0f38EB4C3A, 0f38B1E96A, %p8;\n"
    "  selp.f32   %f117, 0fBAAE005B, 0fBA574D20, %p8;\n"
    "  fma.rn.f32   %f118, %f116, %f115, %f117;\n"
    "  selp.f32   %f119, 0f3C09919F, 0f3BAAD5EA, %p8;\n"
    "  fma.rn.f32   %f120, %f118, %f115, %f119;\n"
    "  selp.f32   %f121, 0fBD24D99A, 0fBCDC1BE7, %p8;\n"
    "  fma.rn.f32   %f122, %f120, %f115, %f121;\n"
    "  selp.f32   %f123, 0f3E235519, 0f3DE718AF, %p8;\n"
    "  fma.rn.f32   %f124, %f122, %f115, %f123;\n"
    "  selp.f32   %f125, 0f3F69B4F9, 0fBEC093AC, %p8;\n"
    "  fma.rn.f32   %f126, %f124, %f115, %f125;\n"
    "  selp.f32   %f127, 0f3F210A14, 0f3E0375D3, %p8;\n"
    "  fma.rn.f32   %f128, %f126, %f115, %f127;\n"
    "  neg.f32   %f129, %f113;\n"
    "  selp.f32   %f130, %f129, %f18, %p8;\n"
    "  fma.rn.f32   %f279, %f128, %f130, %f130;\n"
    "  @%p7 bra   $L__BB7_11;\n"
    "  ex2.approx.ftz.f32   %f131, %f279;\n"
    "  mov.f32   %f132, 0f3F800000;\n"
    "  sub.f32   %f133, %f132, %f131;\n"
    "  mov.b32   %r43, %f133;\n"
    "  mov.b32   %r44, %f18;\n"
    "  and.b32    %r45, %r44, -2147483648;\n"
    "  or.b32    %r46, %r45, %r43;\n"
    "  mov.b32   %f279, %r46;\n"
    "$L__BB7_11:\n"
    "  add.f32   %f136, %f279, 0f3F800000;\n"
    "  mul.f32   %f137, %f107, 0f3F000000;\n"
    "  mul.f32   %f134, %f137, %f136;\n"
    "  cvt.rn.f16.f32 %rs13, %f134;\n"
    "  cvt.f32.f16 %f135, %rs13;\n"
    "  add.f32   %f22, %f109, %f135;\n"
    "  mul.f32   %f23, %f108, 0f3F3504F3;\n"
    "  abs.f32   %f138, %f23;\n"
    "  setp.ltu.f32   %p9, %f138, 0f3F8060FE;\n"
    "  setp.ge.f32   %p10, %f138, 0f3F8060FE;\n"
    "  mul.f32   %f139, %f23, %f23;\n"
    "  selp.f32   %f140, %f138, %f139, %p10;\n"
    "  selp.f32   %f141, 0f38EB4C3A, 0f38B1E96A, %p10;\n"
    "  selp.f32   %f142, 0fBAAE005B, 0fBA574D20, %p10;\n"
    "  fma.rn.f32   %f143, %f141, %f140, %f142;\n"
    "  selp.f32   %f144, 0f3C09919F, 0f3BAAD5EA, %p10;\n"
    "  fma.rn.f32   %f145, %f143, %f140, %f144;\n"
    "  selp.f32   %f146, 0fBD24D99A, 0fBCDC1BE7, %p10;\n"
    "  fma.rn.f32   %f147, %f145, %f140, %f146;\n"
    "  selp.f32   %f148, 0f3E235519, 0f3DE718AF, %p10;\n"
    "  fma.rn.f32   %f149, %f147, %f140, %f148;\n"
    "  selp.f32   %f150, 0f3F69B4F9, 0fBEC093AC, %p10;\n"
    "  fma.rn.f32   %f151, %f149, %f140, %f150;\n"
    "  selp.f32   %f152, 0f3F210A14, 0f3E0375D3, %p10;\n"
    "  fma.rn.f32   %f153, %f151, %f140, %f152;\n"
    "  neg.f32   %f154, %f138;\n"
    "  selp.f32   %f155, %f154, %f23, %p10;\n"
    "  fma.rn.f32   %f280, %f153, %f155, %f155;\n"
    "  @%p9 bra   $L__BB7_13;\n"
    "  ex2.approx.ftz.f32   %f156, %f280;\n"
    "  mov.f32   %f157, 0f3F800000;\n"
    "  sub.f32   %f158, %f157, %f156;\n"
    "  mov.b32   %r47, %f158;\n"
    "  mov.b32   %r48, %f23;\n"
    "  and.b32    %r49, %r48, -2147483648;\n"
    "  or.b32    %r50, %r49, %r47;\n"
    "  mov.b32   %f280, %r50;\n"
    "$L__BB7_13:\n"
    "  add.f32   %f167, %f280, 0f3F800000;\n"
    "  mul.f32   %f168, %f108, 0f3F000000;\n"
    "  mul.f32   %f159, %f168, %f167;\n"
    "  cvt.rn.f16.f32 %rs15, %f159;\n"
    "  cvt.f32.f16 %f160, %rs15;\n"
    "  add.f32   %f161, %f110, %f160;\n"
    "  cvt.rn.f16x2.f32 %r51, %f161, %f22;\n"
    "  cvt.u16.u32   %rs17, %r24;\n"
    "  shr.u32   %r52, %r24, 16;\n"
    "  cvt.u16.u32   %rs18, %r52;\n"
    "  cvt.f32.f16 %f163, %rs17;\n"
    "  cvt.f32.f16 %f164, %rs18;\n"
    "  cvt.u16.u32   %rs19, %r28;\n"
    "  shr.u32   %r53, %r28, 16;\n"
    "  cvt.u16.u32   %rs20, %r53;\n"
    "  cvt.f32.f16 %f165, %rs19;\n"
    "  cvt.f32.f16 %f166, %rs20;\n"
    "  mul.f32   %f31, %f163, 0f3F3504F3;\n"
    "  abs.f32   %f169, %f31;\n"
    "  setp.ltu.f32   %p11, %f169, 0f3F8060FE;\n"
    "  setp.ge.f32   %p12, %f169, 0f3F8060FE;\n"
    "  mul.f32   %f170, %f31, %f31;\n"
    "  selp.f32   %f171, %f169, %f170, %p12;\n"
    "  selp.f32   %f172, 0f38EB4C3A, 0f38B1E96A, %p12;\n"
    "  selp.f32   %f173, 0fBAAE005B, 0fBA574D20, %p12;\n"
    "  fma.rn.f32   %f174, %f172, %f171, %f173;\n"
    "  selp.f32   %f175, 0f3C09919F, 0f3BAAD5EA, %p12;\n"
    "  fma.rn.f32   %f176, %f174, %f171, %f175;\n"
    "  selp.f32   %f177, 0fBD24D99A, 0fBCDC1BE7, %p12;\n"
    "  fma.rn.f32   %f178, %f176, %f171, %f177;\n"
    "  selp.f32   %f179, 0f3E235519, 0f3DE718AF, %p12;\n"
    "  fma.rn.f32   %f180, %f178, %f171, %f179;\n"
    "  selp.f32   %f181, 0f3F69B4F9, 0fBEC093AC, %p12;\n"
    "  fma.rn.f32   %f182, %f180, %f171, %f181;\n"
    "  selp.f32   %f183, 0f3F210A14, 0f3E0375D3, %p12;\n"
    "  fma.rn.f32   %f184, %f182, %f171, %f183;\n"
    "  neg.f32   %f185, %f169;\n"
    "  selp.f32   %f186, %f185, %f31, %p12;\n"
    "  fma.rn.f32   %f281, %f184, %f186, %f186;\n"
    "  @%p11 bra   $L__BB7_15;\n"
    "  ex2.approx.ftz.f32   %f187, %f281;\n"
    "  mov.f32   %f188, 0f3F800000;\n"
    "  sub.f32   %f189, %f188, %f187;\n"
    "  mov.b32   %r54, %f189;\n"
    "  mov.b32   %r55, %f31;\n"
    "  and.b32    %r56, %r55, -2147483648;\n"
    "  or.b32    %r57, %r56, %r54;\n"
    "  mov.b32   %f281, %r57;\n"
    "$L__BB7_15:\n"
    "  add.f32   %f192, %f281, 0f3F800000;\n"
    "  mul.f32   %f193, %f163, 0f3F000000;\n"
    "  mul.f32   %f190, %f193, %f192;\n"
    "  cvt.rn.f16.f32 %rs21, %f190;\n"
    "  cvt.f32.f16 %f191, %rs21;\n"
    "  add.f32   %f35, %f165, %f191;\n"
    "  mul.f32   %f36, %f164, 0f3F3504F3;\n"
    "  abs.f32   %f194, %f36;\n"
    "  setp.ltu.f32   %p13, %f194, 0f3F8060FE;\n"
    "  setp.ge.f32   %p14, %f194, 0f3F8060FE;\n"
    "  mul.f32   %f195, %f36, %f36;\n"
    "  selp.f32   %f196, %f194, %f195, %p14;\n"
    "  selp.f32   %f197, 0f38EB4C3A, 0f38B1E96A, %p14;\n"
    "  selp.f32   %f198, 0fBAAE005B, 0fBA574D20, %p14;\n"
    "  fma.rn.f32   %f199, %f197, %f196, %f198;\n"
    "  selp.f32   %f200, 0f3C09919F, 0f3BAAD5EA, %p14;\n"
    "  fma.rn.f32   %f201, %f199, %f196, %f200;\n"
    "  selp.f32   %f202, 0fBD24D99A, 0fBCDC1BE7, %p14;\n"
    "  fma.rn.f32   %f203, %f201, %f196, %f202;\n"
    "  selp.f32   %f204, 0f3E235519, 0f3DE718AF, %p14;\n"
    "  fma.rn.f32   %f205, %f203, %f196, %f204;\n"
    "  selp.f32   %f206, 0f3F69B4F9, 0fBEC093AC, %p14;\n"
    "  fma.rn.f32   %f207, %f205, %f196, %f206;\n"
    "  selp.f32   %f208, 0f3F210A14, 0f3E0375D3, %p14;\n"
    "  fma.rn.f32   %f209, %f207, %f196, %f208;\n"
    "  neg.f32   %f210, %f194;\n"
    "  selp.f32   %f211, %f210, %f36, %p14;\n"
    "  fma.rn.f32   %f282, %f209, %f211, %f211;\n"
    "  @%p13 bra   $L__BB7_17;\n"
    "  ex2.approx.ftz.f32   %f212, %f282;\n"
    "  mov.f32   %f213, 0f3F800000;\n"
    "  sub.f32   %f214, %f213, %f212;\n"
    "  mov.b32   %r58, %f214;\n"
    "  mov.b32   %r59, %f36;\n"
    "  and.b32    %r60, %r59, -2147483648;\n"
    "  or.b32    %r61, %r60, %r58;\n"
    "  mov.b32   %f282, %r61;\n"
    "$L__BB7_17:\n"
    "  add.f32   %f223, %f282, 0f3F800000;\n"
    "  mul.f32   %f224, %f164, 0f3F000000;\n"
    "  mul.f32   %f215, %f224, %f223;\n"
    "  cvt.rn.f16.f32 %rs23, %f215;\n"
    "  cvt.f32.f16 %f216, %rs23;\n"
    "  add.f32   %f217, %f166, %f216;\n"
    "  cvt.rn.f16x2.f32 %r62, %f217, %f35;\n"
    "  cvt.u16.u32   %rs25, %r25;\n"
    "  shr.u32   %r63, %r25, 16;\n"
    "  cvt.u16.u32   %rs26, %r63;\n"
    "  cvt.f32.f16 %f219, %rs25;\n"
    "  cvt.f32.f16 %f220, %rs26;\n"
    "  cvt.u16.u32   %rs27, %r29;\n"
    "  shr.u32   %r64, %r29, 16;\n"
    "  cvt.u16.u32   %rs28, %r64;\n"
    "  cvt.f32.f16 %f221, %rs27;\n"
    "  cvt.f32.f16 %f222, %rs28;\n"
    "  mul.f32   %f44, %f219, 0f3F3504F3;\n"
    "  abs.f32   %f225, %f44;\n"
    "  setp.ltu.f32   %p15, %f225, 0f3F8060FE;\n"
    "  setp.ge.f32   %p16, %f225, 0f3F8060FE;\n"
    "  mul.f32   %f226, %f44, %f44;\n"
    "  selp.f32   %f227, %f225, %f226, %p16;\n"
    "  selp.f32   %f228, 0f38EB4C3A, 0f38B1E96A, %p16;\n"
    "  selp.f32   %f229, 0fBAAE005B, 0fBA574D20, %p16;\n"
    "  fma.rn.f32   %f230, %f228, %f227, %f229;\n"
    "  selp.f32   %f231, 0f3C09919F, 0f3BAAD5EA, %p16;\n"
    "  fma.rn.f32   %f232, %f230, %f227, %f231;\n"
    "  selp.f32   %f233, 0fBD24D99A, 0fBCDC1BE7, %p16;\n"
    "  fma.rn.f32   %f234, %f232, %f227, %f233;\n"
    "  selp.f32   %f235, 0f3E235519, 0f3DE718AF, %p16;\n"
    "  fma.rn.f32   %f236, %f234, %f227, %f235;\n"
    "  selp.f32   %f237, 0f3F69B4F9, 0fBEC093AC, %p16;\n"
    "  fma.rn.f32   %f238, %f236, %f227, %f237;\n"
    "  selp.f32   %f239, 0f3F210A14, 0f3E0375D3, %p16;\n"
    "  fma.rn.f32   %f240, %f238, %f227, %f239;\n"
    "  neg.f32   %f241, %f225;\n"
    "  selp.f32   %f242, %f241, %f44, %p16;\n"
    "  fma.rn.f32   %f283, %f240, %f242, %f242;\n"
    "  @%p15 bra   $L__BB7_19;\n"
    "  ex2.approx.ftz.f32   %f243, %f283;\n"
    "  mov.f32   %f244, 0f3F800000;\n"
    "  sub.f32   %f245, %f244, %f243;\n"
    "  mov.b32   %r65, %f245;\n"
    "  mov.b32   %r66, %f44;\n"
    "  and.b32    %r67, %r66, -2147483648;\n"
    "  or.b32    %r68, %r67, %r65;\n"
    "  mov.b32   %f283, %r68;\n"
    "$L__BB7_19:\n"
    "  add.f32   %f248, %f283, 0f3F800000;\n"
    "  mul.f32   %f249, %f219, 0f3F000000;\n"
    "  mul.f32   %f246, %f249, %f248;\n"
    "  cvt.rn.f16.f32 %rs29, %f246;\n"
    "  cvt.f32.f16 %f247, %rs29;\n"
    "  add.f32   %f48, %f221, %f247;\n"
    "  mul.f32   %f49, %f220, 0f3F3504F3;\n"
    "  abs.f32   %f250, %f49;\n"
    "  setp.ltu.f32   %p17, %f250, 0f3F8060FE;\n"
    "  setp.ge.f32   %p18, %f250, 0f3F8060FE;\n"
    "  mul.f32   %f251, %f49, %f49;\n"
    "  selp.f32   %f252, %f250, %f251, %p18;\n"
    "  selp.f32   %f253, 0f38EB4C3A, 0f38B1E96A, %p18;\n"
    "  selp.f32   %f254, 0fBAAE005B, 0fBA574D20, %p18;\n"
    "  fma.rn.f32   %f255, %f253, %f252, %f254;\n"
    "  selp.f32   %f256, 0f3C09919F, 0f3BAAD5EA, %p18;\n"
    "  fma.rn.f32   %f257, %f255, %f252, %f256;\n"
    "  selp.f32   %f258, 0fBD24D99A, 0fBCDC1BE7, %p18;\n"
    "  fma.rn.f32   %f259, %f257, %f252, %f258;\n"
    "  selp.f32   %f260, 0f3E235519, 0f3DE718AF, %p18;\n"
    "  fma.rn.f32   %f261, %f259, %f252, %f260;\n"
    "  selp.f32   %f262, 0f3F69B4F9, 0fBEC093AC, %p18;\n"
    "  fma.rn.f32   %f263, %f261, %f252, %f262;\n"
    "  selp.f32   %f264, 0f3F210A14, 0f3E0375D3, %p18;\n"
    "  fma.rn.f32   %f265, %f263, %f252, %f264;\n"
    "  neg.f32   %f266, %f250;\n"
    "  selp.f32   %f267, %f266, %f49, %p18;\n"
    "  fma.rn.f32   %f284, %f265, %f267, %f267;\n"
    "  @%p17 bra   $L__BB7_21;\n"
    "  ex2.approx.ftz.f32   %f268, %f284;\n"
    "  mov.f32   %f269, 0f3F800000;\n"
    "  sub.f32   %f270, %f269, %f268;\n"
    "  mov.b32   %r69, %f270;\n"
    "  mov.b32   %r70, %f49;\n"
    "  and.b32    %r71, %r70, -2147483648;\n"
    "  or.b32    %r72, %r71, %r69;\n"
    "  mov.b32   %f284, %r72;\n"
    "$L__BB7_21:\n"
    "  add.f32   %f275, %f284, 0f3F800000;\n"
    "  mul.f32   %f276, %f220, 0f3F000000;\n"
    "  mul.f32   %f271, %f276, %f275;\n"
    "  cvt.rn.f16.f32 %rs31, %f271;\n"
    "  cvt.f32.f16 %f272, %rs31;\n"
    "  add.f32   %f273, %f222, %f272;\n"
    "  add.s64   %rd31, %rd29, %rd24;\n"
    "  cvt.rn.f16x2.f32 %r73, %f273, %f48;\n"
    "  st.global.v4.u32   [%rd31], {%r40, %r51, %r62, %r73};\n"
    "  add.s64   %rd35, %rd35, %rd1;\n"
    "  setp.lt.u64   %p19, %rd35, %rd13;\n"
    "  @%p19 bra   $L__BB7_2;\n"
    "$L__BB7_22:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_layernorm_f16(\n"
    "  .param .u64 whisper_layernorm_f16_param_0,\n"
    "  .param .u64 whisper_layernorm_f16_param_1,\n"
    "  .param .u64 whisper_layernorm_f16_param_2,\n"
    "  .param .u64 whisper_layernorm_f16_param_3,\n"
    "  .param .u64 whisper_layernorm_f16_param_4,\n"
    "  .param .u64 whisper_layernorm_f16_param_5,\n"
    "  .param .u64 whisper_layernorm_f16_param_6,\n"
    "  .param .u32 whisper_layernorm_f16_param_7,\n"
    "  .param .u32 whisper_layernorm_f16_param_8,\n"
    "  .param .f32 whisper_layernorm_f16_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<52>;\n"
    "  .reg .b16   %rs<77>;\n"
    "  .reg .f32   %f<283>;\n"
    "  .reg .b32   %r<85>;\n"
    "  .reg .b64   %rd<140>;\n"
    "  .shared .align 4 .b8 _ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf[32];\n"
    "  ld.param.u64   %rd19, [whisper_layernorm_f16_param_0];\n"
    "  ld.param.u64   %rd20, [whisper_layernorm_f16_param_1];\n"
    "  ld.param.u64   %rd21, [whisper_layernorm_f16_param_2];\n"
    "  ld.param.u64   %rd22, [whisper_layernorm_f16_param_3];\n"
    "  ld.param.u64   %rd23, [whisper_layernorm_f16_param_4];\n"
    "  ld.param.u64   %rd24, [whisper_layernorm_f16_param_5];\n"
    "  ld.param.u64   %rd25, [whisper_layernorm_f16_param_6];\n"
    "  ld.param.u32   %r21, [whisper_layernorm_f16_param_7];\n"
    "  ld.param.u32   %r19, [whisper_layernorm_f16_param_8];\n"
    "  ld.param.f32   %f68, [whisper_layernorm_f16_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd21;\n"
    "  mov.u32 %r20, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r20, %r21;\n"
    "  @%p1 bra   $L__BB8_83;\n"
    "  cvta.to.global.u64   %rd26, %rd24;\n"
    "  mov.u32 %r84, %tid.x;\n"
    "  and.b32    %r3, %r84, 31;\n"
    "  shr.u32   %r4, %r84, 5;\n"
    "  mul.wide.u32   %rd2, %r20, %r19;\n"
    "  cvta.to.global.u64   %rd27, %rd19;\n"
    "  shl.b64   %rd28, %rd2, 1;\n"
    "  add.s64   %rd3, %rd27, %rd28;\n"
    "  cvta.to.global.u64   %rd29, %rd20;\n"
    "  add.s64   %rd30, %rd29, %rd28;\n"
    "  add.s64   %rd31, %rd20, %rd28;\n"
    "  setp.eq.s64   %p2, %rd20, 0;\n"
    "  selp.b64   %rd4, 0, %rd30, %p2;\n"
    "  selp.b64   %rd5, 0, %rd31, %p2;\n"
    "  add.s64   %rd32, %rd26, %rd28;\n"
    "  add.s64   %rd33, %rd24, %rd28;\n"
    "  setp.eq.s64   %p3, %rd24, 0;\n"
    "  selp.b64   %rd6, 0, %rd32, %p3;\n"
    "  selp.b64   %rd7, 0, %rd33, %p3;\n"
    "  shl.b32   %r23, %r4, 2;\n"
    "  mov.u32   %r24, _ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf;\n"
    "  add.s32   %r5, %r24, %r23;\n"
    "  shl.b32   %r25, %r84, 2;\n"
    "  and.b32    %r26, %r25, 124;\n"
    "  add.s32   %r6, %r24, %r26;\n"
    "  setp.eq.s32   %p4, %r19, 1280;\n"
    "  @%p4 bra   $L__BB8_38;\n"
    "  bra.uni   $L__BB8_2;\n"
    "$L__BB8_38:\n"
    "  cvt.u64.u32   %rd14, %r84;\n"
    "  mul.wide.u32   %rd60, %r84, 2;\n"
    "  add.s64   %rd61, %rd3, %rd60;\n"
    "  ld.global.u16   %rs22, [%rd61];\n"
    "  cvt.f32.f16 %f272, %rs22;\n"
    "  setp.eq.s64   %p28, %rd5, 0;\n"
    "  @%p28 bra   $L__BB8_42;\n"
    "  shl.b64   %rd62, %rd14, 1;\n"
    "  add.s64   %rd63, %rd4, %rd62;\n"
    "  ld.global.u16   %rs23, [%rd63];\n"
    "  cvt.f32.f16 %f271, %rs23;\n"
    "  setp.eq.s64   %p29, %rd21, 0;\n"
    "  @%p29 bra   $L__BB8_41;\n"
    "  add.s64   %rd65, %rd1, %rd62;\n"
    "  ld.global.u16   %rs24, [%rd65];\n"
    "  cvt.f32.f16 %f150, %rs24;\n"
    "  add.f32   %f151, %f271, %f150;\n"
    "  cvt.rn.f16.f32 %rs25, %f151;\n"
    "  cvt.f32.f16 %f271, %rs25;\n"
    "$L__BB8_41:\n"
    "  add.f32   %f153, %f272, %f271;\n"
    "  cvt.rn.f16.f32 %rs27, %f153;\n"
    "  cvt.f32.f16 %f272, %rs27;\n"
    "$L__BB8_42:\n"
    "  setp.eq.s64   %p30, %rd7, 0;\n"
    "  @%p30 bra   $L__BB8_44;\n"
    "  cvt.rn.f16.f32 %rs29, %f272;\n"
    "  shl.b64   %rd66, %rd14, 1;\n"
    "  add.s64   %rd67, %rd6, %rd66;\n"
    "  st.global.u16   [%rd67], %rs29;\n"
    "$L__BB8_44:\n"
    "  add.s32   %r49, %r84, 256;\n"
    "  cvt.u64.u32   %rd15, %r49;\n"
    "  mul.wide.u32   %rd68, %r49, 2;\n"
    "  add.s64   %rd69, %rd3, %rd68;\n"
    "  ld.global.u16   %rs30, [%rd69];\n"
    "  cvt.f32.f16 %f274, %rs30;\n"
    "  @%p28 bra   $L__BB8_48;\n"
    "  shl.b64   %rd70, %rd15, 1;\n"
    "  add.s64   %rd71, %rd4, %rd70;\n"
    "  ld.global.u16   %rs31, [%rd71];\n"
    "  cvt.f32.f16 %f273, %rs31;\n"
    "  setp.eq.s64   %p32, %rd21, 0;\n"
    "  @%p32 bra   $L__BB8_47;\n"
    "  add.s64   %rd73, %rd1, %rd70;\n"
    "  ld.global.u16   %rs32, [%rd73];\n"
    "  cvt.f32.f16 %f158, %rs32;\n"
    "  add.f32   %f159, %f273, %f158;\n"
    "  cvt.rn.f16.f32 %rs33, %f159;\n"
    "  cvt.f32.f16 %f273, %rs33;\n"
    "$L__BB8_47:\n"
    "  add.f32   %f161, %f274, %f273;\n"
    "  cvt.rn.f16.f32 %rs35, %f161;\n"
    "  cvt.f32.f16 %f274, %rs35;\n"
    "$L__BB8_48:\n"
    "  @%p30 bra   $L__BB8_50;\n"
    "  cvt.rn.f16.f32 %rs37, %f274;\n"
    "  shl.b64   %rd74, %rd15, 1;\n"
    "  add.s64   %rd75, %rd6, %rd74;\n"
    "  st.global.u16   [%rd75], %rs37;\n"
    "$L__BB8_50:\n"
    "  add.s32   %r50, %r84, 512;\n"
    "  cvt.u64.u32   %rd16, %r50;\n"
    "  mul.wide.u32   %rd76, %r50, 2;\n"
    "  add.s64   %rd77, %rd3, %rd76;\n"
    "  ld.global.u16   %rs38, [%rd77];\n"
    "  cvt.f32.f16 %f276, %rs38;\n"
    "  @%p28 bra   $L__BB8_54;\n"
    "  shl.b64   %rd78, %rd16, 1;\n"
    "  add.s64   %rd79, %rd4, %rd78;\n"
    "  ld.global.u16   %rs39, [%rd79];\n"
    "  cvt.f32.f16 %f275, %rs39;\n"
    "  setp.eq.s64   %p35, %rd21, 0;\n"
    "  @%p35 bra   $L__BB8_53;\n"
    "  add.s64   %rd81, %rd1, %rd78;\n"
    "  ld.global.u16   %rs40, [%rd81];\n"
    "  cvt.f32.f16 %f166, %rs40;\n"
    "  add.f32   %f167, %f275, %f166;\n"
    "  cvt.rn.f16.f32 %rs41, %f167;\n"
    "  cvt.f32.f16 %f275, %rs41;\n"
    "$L__BB8_53:\n"
    "  add.f32   %f169, %f276, %f275;\n"
    "  cvt.rn.f16.f32 %rs43, %f169;\n"
    "  cvt.f32.f16 %f276, %rs43;\n"
    "$L__BB8_54:\n"
    "  @%p30 bra   $L__BB8_56;\n"
    "  cvt.rn.f16.f32 %rs45, %f276;\n"
    "  shl.b64   %rd82, %rd16, 1;\n"
    "  add.s64   %rd83, %rd6, %rd82;\n"
    "  st.global.u16   [%rd83], %rs45;\n"
    "$L__BB8_56:\n"
    "  add.s32   %r51, %r84, 768;\n"
    "  cvt.u64.u32   %rd17, %r51;\n"
    "  mul.wide.u32   %rd84, %r51, 2;\n"
    "  add.s64   %rd85, %rd3, %rd84;\n"
    "  ld.global.u16   %rs46, [%rd85];\n"
    "  cvt.f32.f16 %f278, %rs46;\n"
    "  @%p28 bra   $L__BB8_60;\n"
    "  shl.b64   %rd86, %rd17, 1;\n"
    "  add.s64   %rd87, %rd4, %rd86;\n"
    "  ld.global.u16   %rs47, [%rd87];\n"
    "  cvt.f32.f16 %f277, %rs47;\n"
    "  setp.eq.s64   %p38, %rd21, 0;\n"
    "  @%p38 bra   $L__BB8_59;\n"
    "  add.s64   %rd90, %rd1, %rd86;\n"
    "  ld.global.u16   %rs48, [%rd90];\n"
    "  cvt.f32.f16 %f174, %rs48;\n"
    "  add.f32   %f175, %f277, %f174;\n"
    "  cvt.rn.f16.f32 %rs49, %f175;\n"
    "  cvt.f32.f16 %f277, %rs49;\n"
    "$L__BB8_59:\n"
    "  add.f32   %f177, %f278, %f277;\n"
    "  cvt.rn.f16.f32 %rs51, %f177;\n"
    "  cvt.f32.f16 %f278, %rs51;\n"
    "$L__BB8_60:\n"
    "  @%p30 bra   $L__BB8_62;\n"
    "  cvt.rn.f16.f32 %rs53, %f278;\n"
    "  shl.b64   %rd91, %rd17, 1;\n"
    "  add.s64   %rd92, %rd6, %rd91;\n"
    "  st.global.u16   [%rd92], %rs53;\n"
    "$L__BB8_62:\n"
    "  add.s32   %r52, %r84, 1024;\n"
    "  cvt.u64.u32   %rd18, %r52;\n"
    "  mul.wide.u32   %rd98, %r52, 2;\n"
    "  add.s64   %rd99, %rd3, %rd98;\n"
    "  ld.global.u16   %rs54, [%rd99];\n"
    "  cvt.f32.f16 %f280, %rs54;\n"
    "  @%p28 bra   $L__BB8_66;\n"
    "  shl.b64   %rd100, %rd18, 1;\n"
    "  add.s64   %rd101, %rd4, %rd100;\n"
    "  ld.global.u16   %rs55, [%rd101];\n"
    "  cvt.f32.f16 %f279, %rs55;\n"
    "  setp.eq.s64   %p42, %rd21, 0;\n"
    "  @%p42 bra   $L__BB8_65;\n"
    "  add.s64   %rd104, %rd1, %rd100;\n"
    "  ld.global.u16   %rs56, [%rd104];\n"
    "  cvt.f32.f16 %f182, %rs56;\n"
    "  add.f32   %f183, %f279, %f182;\n"
    "  cvt.rn.f16.f32 %rs57, %f183;\n"
    "  cvt.f32.f16 %f279, %rs57;\n"
    "$L__BB8_65:\n"
    "  add.f32   %f185, %f280, %f279;\n"
    "  cvt.rn.f16.f32 %rs59, %f185;\n"
    "  cvt.f32.f16 %f280, %rs59;\n"
    "$L__BB8_66:\n"
    "  @%p30 bra   $L__BB8_68;\n"
    "  cvt.rn.f16.f32 %rs61, %f280;\n"
    "  shl.b64   %rd105, %rd18, 1;\n"
    "  add.s64   %rd106, %rd6, %rd105;\n"
    "  st.global.u16   [%rd106], %rs61;\n"
    "$L__BB8_68:\n"
    "  add.f32   %f198, %f272, %f274;\n"
    "  add.f32   %f199, %f198, %f276;\n"
    "  add.f32   %f200, %f199, %f278;\n"
    "  add.f32   %f189, %f200, %f280;\n"
    "  mov.u32   %r53, 16;\n"
    "  shfl.sync.bfly.b32 %f188, %f189, %r53, 31, -1;\n"
    "  add.f32   %f191, %f189, %f188;\n"
    "  mov.u32   %r54, 8;\n"
    "  shfl.sync.bfly.b32 %f190, %f191, %r54, 31, -1;\n"
    "  add.f32   %f193, %f191, %f190;\n"
    "  mov.u32   %r55, 4;\n"
    "  shfl.sync.bfly.b32 %f192, %f193, %r55, 31, -1;\n"
    "  add.f32   %f195, %f193, %f192;\n"
    "  mov.u32   %r56, 2;\n"
    "  shfl.sync.bfly.b32 %f194, %f195, %r56, 31, -1;\n"
    "  add.f32   %f197, %f195, %f194;\n"
    "  mov.u32   %r57, 1;\n"
    "  shfl.sync.bfly.b32 %f196, %f197, %r57, 31, -1;\n"
    "  add.f32   %f55, %f197, %f196;\n"
    "  setp.ne.s32   %p44, %r3, 0;\n"
    "  @%p44 bra   $L__BB8_70;\n"
    "  st.shared.f32   [%r5], %f55;\n"
    "$L__BB8_70:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p45, %r4, 0;\n"
    "  @%p45 bra   $L__BB8_75;\n"
    "  setp.gt.u32   %p46, %r3, 7;\n"
    "  mov.f32   %f281, 0f00000000;\n"
    "  @%p46 bra   $L__BB8_73;\n"
    "  shl.b32   %r58, %r3, 2;\n"
    "  add.s32   %r60, %r24, %r58;\n"
    "  ld.shared.f32   %f281, [%r60];\n"
    "$L__BB8_73:\n"
    "  mov.u32   %r61, 16;\n"
    "  shfl.sync.bfly.b32 %f202, %f281, %r61, 31, -1;\n"
    "  add.f32   %f205, %f281, %f202;\n"
    "  mov.u32   %r62, 8;\n"
    "  shfl.sync.bfly.b32 %f204, %f205, %r62, 31, -1;\n"
    "  add.f32   %f207, %f205, %f204;\n"
    "  mov.u32   %r63, 4;\n"
    "  shfl.sync.bfly.b32 %f206, %f207, %r63, 31, -1;\n"
    "  add.f32   %f209, %f207, %f206;\n"
    "  mov.u32   %r64, 2;\n"
    "  shfl.sync.bfly.b32 %f208, %f209, %r64, 31, -1;\n"
    "  add.f32   %f211, %f209, %f208;\n"
    "  mov.u32   %r65, 1;\n"
    "  shfl.sync.bfly.b32 %f210, %f211, %r65, 31, -1;\n"
    "  add.f32   %f58, %f211, %f210;\n"
    "  @%p44 bra   $L__BB8_75;\n"
    "  mul.f32   %f212, %f58, 0f3A4CCCCD;\n"
    "  st.shared.f32   [_ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf], %f212;\n"
    "$L__BB8_75:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f223, [_ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf];\n"
    "  sub.f32   %f59, %f272, %f223;\n"
    "  sub.f32   %f60, %f274, %f223;\n"
    "  sub.f32   %f61, %f276, %f223;\n"
    "  sub.f32   %f62, %f278, %f223;\n"
    "  sub.f32   %f63, %f280, %f223;\n"
    "  mul.f32   %f224, %f60, %f60;\n"
    "  fma.rn.f32   %f225, %f59, %f59, %f224;\n"
    "  fma.rn.f32   %f226, %f61, %f61, %f225;\n"
    "  fma.rn.f32   %f227, %f62, %f62, %f226;\n"
    "  fma.rn.f32   %f214, %f63, %f63, %f227;\n"
    "  mov.u32   %r66, 16;\n"
    "  shfl.sync.bfly.b32 %f213, %f214, %r66, 31, -1;\n"
    "  add.f32   %f216, %f213, %f214;\n"
    "  mov.u32   %r67, 8;\n"
    "  shfl.sync.bfly.b32 %f215, %f216, %r67, 31, -1;\n"
    "  add.f32   %f218, %f215, %f216;\n"
    "  mov.u32   %r68, 4;\n"
    "  shfl.sync.bfly.b32 %f217, %f218, %r68, 31, -1;\n"
    "  add.f32   %f220, %f217, %f218;\n"
    "  mov.u32   %r69, 2;\n"
    "  shfl.sync.bfly.b32 %f219, %f220, %r69, 31, -1;\n"
    "  add.f32   %f222, %f219, %f220;\n"
    "  mov.u32   %r70, 1;\n"
    "  shfl.sync.bfly.b32 %f221, %f222, %r70, 31, -1;\n"
    "  add.f32   %f64, %f221, %f222;\n"
    "  @%p44 bra   $L__BB8_77;\n"
    "  st.shared.f32   [%r5], %f64;\n"
    "$L__BB8_77:\n"
    "  bar.sync 0;\n"
    "  @%p45 bra   $L__BB8_82;\n"
    "  setp.gt.u32   %p50, %r3, 7;\n"
    "  mov.f32   %f282, 0f00000000;\n"
    "  @%p50 bra   $L__BB8_80;\n"
    "  shl.b32   %r71, %r3, 2;\n"
    "  add.s32   %r73, %r24, %r71;\n"
    "  ld.shared.f32   %f282, [%r73];\n"
    "$L__BB8_80:\n"
    "  mov.u32   %r74, 16;\n"
    "  shfl.sync.bfly.b32 %f229, %f282, %r74, 31, -1;\n"
    "  add.f32   %f232, %f282, %f229;\n"
    "  mov.u32   %r75, 8;\n"
    "  shfl.sync.bfly.b32 %f231, %f232, %r75, 31, -1;\n"
    "  add.f32   %f234, %f232, %f231;\n"
    "  mov.u32   %r76, 4;\n"
    "  shfl.sync.bfly.b32 %f233, %f234, %r76, 31, -1;\n"
    "  add.f32   %f236, %f234, %f233;\n"
    "  mov.u32   %r77, 2;\n"
    "  shfl.sync.bfly.b32 %f235, %f236, %r77, 31, -1;\n"
    "  add.f32   %f238, %f236, %f235;\n"
    "  mov.u32   %r78, 1;\n"
    "  shfl.sync.bfly.b32 %f237, %f238, %r78, 31, -1;\n"
    "  add.f32   %f67, %f238, %f237;\n"
    "  @%p44 bra   $L__BB8_82;\n"
    "  fma.rn.f32   %f239, %f67, 0f3A4CCCCD, %f68;\n"
    "  rsqrt.approx.f32   %f240, %f239;\n"
    "  st.shared.f32   [_ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf], %f240;\n"
    "$L__BB8_82:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f256, [_ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf];\n"
    "  mul.f32   %f257, %f59, %f256;\n"
    "  cvta.to.global.u64   %rd107, %rd22;\n"
    "  shl.b64   %rd108, %rd14, 1;\n"
    "  add.s64   %rd109, %rd107, %rd108;\n"
    "  ld.global.u16   %rs62, [%rd109];\n"
    "  cvt.f32.f16 %f241, %rs62;\n"
    "  cvta.to.global.u64   %rd110, %rd23;\n"
    "  add.s64   %rd111, %rd110, %rd108;\n"
    "  ld.global.u16   %rs63, [%rd111];\n"
    "  cvt.f32.f16 %f242, %rs63;\n"
    "  fma.rn.f32   %f243, %f257, %f241, %f242;\n"
    "  cvt.rn.f16.f32 %rs64, %f243;\n"
    "  cvta.to.global.u64   %rd112, %rd25;\n"
    "  add.s64   %rd113, %rd2, %rd14;\n"
    "  shl.b64   %rd114, %rd113, 1;\n"
    "  add.s64   %rd115, %rd112, %rd114;\n"
    "  st.global.u16   [%rd115], %rs64;\n"
    "  mul.f32   %f258, %f60, %f256;\n"
    "  shl.b64   %rd116, %rd15, 1;\n"
    "  add.s64   %rd117, %rd107, %rd116;\n"
    "  ld.global.u16   %rs65, [%rd117];\n"
    "  cvt.f32.f16 %f244, %rs65;\n"
    "  add.s64   %rd118, %rd110, %rd116;\n"
    "  ld.global.u16   %rs66, [%rd118];\n"
    "  cvt.f32.f16 %f245, %rs66;\n"
    "  fma.rn.f32   %f246, %f258, %f244, %f245;\n"
    "  cvt.rn.f16.f32 %rs67, %f246;\n"
    "  add.s64   %rd119, %rd2, %rd15;\n"
    "  shl.b64   %rd120, %rd119, 1;\n"
    "  add.s64   %rd121, %rd112, %rd120;\n"
    "  st.global.u16   [%rd121], %rs67;\n"
    "  mul.f32   %f259, %f61, %f256;\n"
    "  shl.b64   %rd122, %rd16, 1;\n"
    "  add.s64   %rd123, %rd107, %rd122;\n"
    "  ld.global.u16   %rs68, [%rd123];\n"
    "  cvt.f32.f16 %f247, %rs68;\n"
    "  add.s64   %rd124, %rd110, %rd122;\n"
    "  ld.global.u16   %rs69, [%rd124];\n"
    "  cvt.f32.f16 %f248, %rs69;\n"
    "  fma.rn.f32   %f249, %f259, %f247, %f248;\n"
    "  cvt.rn.f16.f32 %rs70, %f249;\n"
    "  add.s64   %rd125, %rd2, %rd16;\n"
    "  shl.b64   %rd126, %rd125, 1;\n"
    "  add.s64   %rd127, %rd112, %rd126;\n"
    "  st.global.u16   [%rd127], %rs70;\n"
    "  mul.f32   %f260, %f62, %f256;\n"
    "  shl.b64   %rd128, %rd17, 1;\n"
    "  add.s64   %rd129, %rd107, %rd128;\n"
    "  ld.global.u16   %rs71, [%rd129];\n"
    "  cvt.f32.f16 %f250, %rs71;\n"
    "  add.s64   %rd130, %rd110, %rd128;\n"
    "  ld.global.u16   %rs72, [%rd130];\n"
    "  cvt.f32.f16 %f251, %rs72;\n"
    "  fma.rn.f32   %f252, %f260, %f250, %f251;\n"
    "  cvt.rn.f16.f32 %rs73, %f252;\n"
    "  add.s64   %rd131, %rd2, %rd17;\n"
    "  shl.b64   %rd132, %rd131, 1;\n"
    "  add.s64   %rd133, %rd112, %rd132;\n"
    "  st.global.u16   [%rd133], %rs73;\n"
    "  mul.f32   %f261, %f63, %f256;\n"
    "  shl.b64   %rd134, %rd18, 1;\n"
    "  add.s64   %rd135, %rd107, %rd134;\n"
    "  ld.global.u16   %rs74, [%rd135];\n"
    "  cvt.f32.f16 %f253, %rs74;\n"
    "  add.s64   %rd136, %rd110, %rd134;\n"
    "  ld.global.u16   %rs75, [%rd136];\n"
    "  cvt.f32.f16 %f254, %rs75;\n"
    "  fma.rn.f32   %f255, %f261, %f253, %f254;\n"
    "  cvt.rn.f16.f32 %rs76, %f255;\n"
    "  add.s64   %rd137, %rd2, %rd18;\n"
    "  shl.b64   %rd138, %rd137, 1;\n"
    "  add.s64   %rd139, %rd112, %rd138;\n"
    "  st.global.u16   [%rd139], %rs76;\n"
    "  bra.uni   $L__BB8_83;\n"
    "$L__BB8_2:\n"
    "  setp.ge.u32   %p5, %r84, %r19;\n"
    "  mov.f32   %f266, 0f00000000;\n"
    "  @%p5 bra   $L__BB8_18;\n"
    "  mov.f32   %f266, 0f00000000;\n"
    "  setp.eq.s64   %p6, %rd5, 0;\n"
    "  @%p6 bra   $L__BB8_13;\n"
    "  setp.eq.s64   %p7, %rd21, 0;\n"
    "  @%p7 bra   $L__BB8_9;\n"
    "  mov.u32   %r79, %r84;\n"
    "$L__BB8_6:\n"
    "  cvt.u64.u32   %rd8, %r79;\n"
    "  mul.wide.u32   %rd34, %r79, 2;\n"
    "  add.s64   %rd35, %rd3, %rd34;\n"
    "  ld.global.u16   %rs1, [%rd35];\n"
    "  cvt.f32.f16 %f71, %rs1;\n"
    "  add.s64   %rd36, %rd4, %rd34;\n"
    "  ld.global.u16   %rs2, [%rd36];\n"
    "  cvt.f32.f16 %f72, %rs2;\n"
    "  add.s64   %rd37, %rd1, %rd34;\n"
    "  ld.global.u16   %rs3, [%rd37];\n"
    "  cvt.f32.f16 %f73, %rs3;\n"
    "  add.f32   %f74, %f72, %f73;\n"
    "  cvt.rn.f16.f32 %rs4, %f74;\n"
    "  cvt.f32.f16 %f75, %rs4;\n"
    "  add.f32   %f76, %f71, %f75;\n"
    "  cvt.rn.f16.f32 %rs6, %f76;\n"
    "  cvt.f32.f16 %f77, %rs6;\n"
    "  setp.eq.s64   %p8, %rd7, 0;\n"
    "  @%p8 bra   $L__BB8_8;\n"
    "  cvt.rn.f16.f32 %rs8, %f77;\n"
    "  shl.b64   %rd38, %rd8, 1;\n"
    "  add.s64   %rd39, %rd6, %rd38;\n"
    "  st.global.u16   [%rd39], %rs8;\n"
    "$L__BB8_8:\n"
    "  cvt.u32.u64   %r27, %rd8;\n"
    "  add.f32   %f266, %f266, %f77;\n"
    "  add.s32   %r79, %r27, 256;\n"
    "  setp.lt.u32   %p9, %r79, %r19;\n"
    "  @%p9 bra   $L__BB8_6;\n"
    "  bra.uni   $L__BB8_18;\n"
    "$L__BB8_13:\n"
    "  setp.eq.s64   %p12, %rd7, 0;\n"
    "  @%p12 bra   $L__BB8_16;\n"
    "  mov.u32   %r81, %r84;\n"
    "$L__BB8_15:\n"
    "  mul.wide.u32   %rd45, %r81, 2;\n"
    "  add.s64   %rd46, %rd3, %rd45;\n"
    "  ld.global.u16   %rs14, [%rd46];\n"
    "  cvt.f32.f16 %f86, %rs14;\n"
    "  cvt.rn.f16.f32 %rs15, %f86;\n"
    "  add.s64   %rd47, %rd6, %rd45;\n"
    "  st.global.u16   [%rd47], %rs15;\n"
    "  add.f32   %f266, %f266, %f86;\n"
    "  add.s32   %r81, %r81, 256;\n"
    "  setp.lt.u32   %p13, %r81, %r19;\n"
    "  @%p13 bra   $L__BB8_15;\n"
    "  bra.uni   $L__BB8_18;\n"
    "$L__BB8_9:\n"
    "  mov.u32   %r80, %r84;\n"
    "$L__BB8_10:\n"
    "  cvt.u64.u32   %rd9, %r80;\n"
    "  mul.wide.u32   %rd40, %r80, 2;\n"
    "  add.s64   %rd41, %rd3, %rd40;\n"
    "  ld.global.u16   %rs9, [%rd41];\n"
    "  cvt.f32.f16 %f80, %rs9;\n"
    "  add.s64   %rd42, %rd4, %rd40;\n"
    "  ld.global.u16   %rs10, [%rd42];\n"
    "  cvt.f32.f16 %f81, %rs10;\n"
    "  add.f32   %f82, %f80, %f81;\n"
    "  cvt.rn.f16.f32 %rs11, %f82;\n"
    "  cvt.f32.f16 %f83, %rs11;\n"
    "  setp.eq.s64   %p10, %rd7, 0;\n"
    "  @%p10 bra   $L__BB8_12;\n"
    "  cvt.rn.f16.f32 %rs13, %f83;\n"
    "  shl.b64   %rd43, %rd9, 1;\n"
    "  add.s64   %rd44, %rd6, %rd43;\n"
    "  st.global.u16   [%rd44], %rs13;\n"
    "$L__BB8_12:\n"
    "  cvt.u32.u64   %r28, %rd9;\n"
    "  add.f32   %f266, %f266, %f83;\n"
    "  add.s32   %r80, %r28, 256;\n"
    "  setp.lt.u32   %p11, %r80, %r19;\n"
    "  @%p11 bra   $L__BB8_10;\n"
    "  bra.uni   $L__BB8_18;\n"
    "$L__BB8_16:\n"
    "  mov.u32   %r82, %r84;\n"
    "$L__BB8_17:\n"
    "  mul.wide.u32   %rd48, %r82, 2;\n"
    "  add.s64   %rd49, %rd3, %rd48;\n"
    "  ld.global.u16   %rs16, [%rd49];\n"
    "  cvt.f32.f16 %f89, %rs16;\n"
    "  add.f32   %f266, %f266, %f89;\n"
    "  add.s32   %r82, %r82, 256;\n"
    "  setp.lt.u32   %p14, %r82, %r19;\n"
    "  @%p14 bra   $L__BB8_17;\n"
    "$L__BB8_18:\n"
    "  mov.u32   %r29, 16;\n"
    "  shfl.sync.bfly.b32 %f90, %f266, %r29, 31, -1;\n"
    "  add.f32   %f93, %f266, %f90;\n"
    "  mov.u32   %r30, 8;\n"
    "  shfl.sync.bfly.b32 %f92, %f93, %r30, 31, -1;\n"
    "  add.f32   %f95, %f93, %f92;\n"
    "  mov.u32   %r31, 4;\n"
    "  shfl.sync.bfly.b32 %f94, %f95, %r31, 31, -1;\n"
    "  add.f32   %f97, %f95, %f94;\n"
    "  mov.u32   %r32, 2;\n"
    "  shfl.sync.bfly.b32 %f96, %f97, %r32, 31, -1;\n"
    "  add.f32   %f99, %f97, %f96;\n"
    "  mov.u32   %r33, 1;\n"
    "  shfl.sync.bfly.b32 %f98, %f99, %r33, 31, -1;\n"
    "  add.f32   %f12, %f99, %f98;\n"
    "  setp.ne.s32   %p15, %r3, 0;\n"
    "  @%p15 bra   $L__BB8_20;\n"
    "  st.shared.f32   [%r5], %f12;\n"
    "$L__BB8_20:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p16, %r4, 0;\n"
    "  @%p16 bra   $L__BB8_25;\n"
    "  setp.gt.u32   %p17, %r3, 7;\n"
    "  mov.f32   %f267, 0f00000000;\n"
    "  @%p17 bra   $L__BB8_23;\n"
    "  ld.shared.f32   %f267, [%r6];\n"
    "$L__BB8_23:\n"
    "  mov.u32   %r34, 16;\n"
    "  shfl.sync.bfly.b32 %f101, %f267, %r34, 31, -1;\n"
    "  add.f32   %f104, %f267, %f101;\n"
    "  mov.u32   %r35, 8;\n"
    "  shfl.sync.bfly.b32 %f103, %f104, %r35, 31, -1;\n"
    "  add.f32   %f106, %f104, %f103;\n"
    "  mov.u32   %r36, 4;\n"
    "  shfl.sync.bfly.b32 %f105, %f106, %r36, 31, -1;\n"
    "  add.f32   %f108, %f106, %f105;\n"
    "  mov.u32   %r37, 2;\n"
    "  shfl.sync.bfly.b32 %f107, %f108, %r37, 31, -1;\n"
    "  add.f32   %f110, %f108, %f107;\n"
    "  mov.u32   %r38, 1;\n"
    "  shfl.sync.bfly.b32 %f109, %f110, %r38, 31, -1;\n"
    "  add.f32   %f15, %f110, %f109;\n"
    "  @%p15 bra   $L__BB8_25;\n"
    "  cvt.rn.f32.u32   %f111, %r19;\n"
    "  div.rn.f32   %f112, %f15, %f111;\n"
    "  st.shared.f32   [_ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf], %f112;\n"
    "$L__BB8_25:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f16, [_ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf];\n"
    "  setp.eq.s64   %p20, %rd7, 0;\n"
    "  selp.b64   %rd10, %rd3, %rd6, %p20;\n"
    "  mov.f32   %f269, 0f00000000;\n"
    "  @%p5 bra   $L__BB8_28;\n"
    "  mov.f32   %f269, 0f00000000;\n"
    "  mov.u32   %r83, %r84;\n"
    "$L__BB8_27:\n"
    "  mul.wide.u32   %rd50, %r83, 2;\n"
    "  add.s64   %rd51, %rd10, %rd50;\n"
    "  ld.global.u16   %rs17, [%rd51];\n"
    "  cvt.f32.f16 %f115, %rs17;\n"
    "  sub.f32   %f116, %f115, %f16;\n"
    "  fma.rn.f32   %f269, %f116, %f116, %f269;\n"
    "  add.s32   %r83, %r83, 256;\n"
    "  setp.lt.u32   %p21, %r83, %r19;\n"
    "  @%p21 bra   $L__BB8_27;\n"
    "$L__BB8_28:\n"
    "  mov.u32   %r39, 16;\n"
    "  shfl.sync.bfly.b32 %f117, %f269, %r39, 31, -1;\n"
    "  add.f32   %f120, %f269, %f117;\n"
    "  mov.u32   %r40, 8;\n"
    "  shfl.sync.bfly.b32 %f119, %f120, %r40, 31, -1;\n"
    "  add.f32   %f122, %f120, %f119;\n"
    "  mov.u32   %r41, 4;\n"
    "  shfl.sync.bfly.b32 %f121, %f122, %r41, 31, -1;\n"
    "  add.f32   %f124, %f122, %f121;\n"
    "  mov.u32   %r42, 2;\n"
    "  shfl.sync.bfly.b32 %f123, %f124, %r42, 31, -1;\n"
    "  add.f32   %f126, %f124, %f123;\n"
    "  mov.u32   %r43, 1;\n"
    "  shfl.sync.bfly.b32 %f125, %f126, %r43, 31, -1;\n"
    "  add.f32   %f20, %f126, %f125;\n"
    "  @%p15 bra   $L__BB8_30;\n"
    "  st.shared.f32   [%r5], %f20;\n"
    "$L__BB8_30:\n"
    "  bar.sync 0;\n"
    "  @%p16 bra   $L__BB8_35;\n"
    "  setp.gt.u32   %p24, %r3, 7;\n"
    "  mov.f32   %f270, 0f00000000;\n"
    "  @%p24 bra   $L__BB8_33;\n"
    "  ld.shared.f32   %f270, [%r6];\n"
    "$L__BB8_33:\n"
    "  mov.u32   %r44, 16;\n"
    "  shfl.sync.bfly.b32 %f128, %f270, %r44, 31, -1;\n"
    "  add.f32   %f131, %f270, %f128;\n"
    "  mov.u32   %r45, 8;\n"
    "  shfl.sync.bfly.b32 %f130, %f131, %r45, 31, -1;\n"
    "  add.f32   %f133, %f131, %f130;\n"
    "  mov.u32   %r46, 4;\n"
    "  shfl.sync.bfly.b32 %f132, %f133, %r46, 31, -1;\n"
    "  add.f32   %f135, %f133, %f132;\n"
    "  mov.u32   %r47, 2;\n"
    "  shfl.sync.bfly.b32 %f134, %f135, %r47, 31, -1;\n"
    "  add.f32   %f137, %f135, %f134;\n"
    "  mov.u32   %r48, 1;\n"
    "  shfl.sync.bfly.b32 %f136, %f137, %r48, 31, -1;\n"
    "  add.f32   %f23, %f137, %f136;\n"
    "  @%p15 bra   $L__BB8_35;\n"
    "  cvt.rn.f32.u32   %f138, %r19;\n"
    "  div.rn.f32   %f139, %f23, %f138;\n"
    "  add.f32   %f140, %f139, %f68;\n"
    "  rsqrt.approx.f32   %f141, %f140;\n"
    "  st.shared.f32   [_ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf], %f141;\n"
    "$L__BB8_35:\n"
    "  bar.sync 0;\n"
    "  @%p5 bra   $L__BB8_83;\n"
    "  ld.shared.f32   %f24, [_ZZ21whisper_layernorm_f16PKtS0_S0_S0_S0_PtS1_jjfE5s_buf];\n"
    "  cvta.to.global.u64   %rd11, %rd22;\n"
    "  cvta.to.global.u64   %rd12, %rd23;\n"
    "  cvta.to.global.u64   %rd13, %rd25;\n"
    "$L__BB8_37:\n"
    "  cvt.u64.u32   %rd52, %r84;\n"
    "  mul.wide.u32   %rd53, %r84, 2;\n"
    "  add.s64   %rd54, %rd10, %rd53;\n"
    "  ld.global.u16   %rs18, [%rd54];\n"
    "  cvt.f32.f16 %f142, %rs18;\n"
    "  sub.f32   %f146, %f142, %f16;\n"
    "  mul.f32   %f147, %f24, %f146;\n"
    "  add.s64   %rd55, %rd11, %rd53;\n"
    "  ld.global.u16   %rs19, [%rd55];\n"
    "  cvt.f32.f16 %f143, %rs19;\n"
    "  add.s64   %rd56, %rd12, %rd53;\n"
    "  ld.global.u16   %rs20, [%rd56];\n"
    "  cvt.f32.f16 %f144, %rs20;\n"
    "  fma.rn.f32   %f145, %f147, %f143, %f144;\n"
    "  cvt.rn.f16.f32 %rs21, %f145;\n"
    "  add.s64   %rd57, %rd2, %rd52;\n"
    "  shl.b64   %rd58, %rd57, 1;\n"
    "  add.s64   %rd59, %rd13, %rd58;\n"
    "  st.global.u16   [%rd59], %rs21;\n"
    "  add.s32   %r84, %r84, 256;\n"
    "  setp.lt.u32   %p27, %r84, %r19;\n"
    "  @%p27 bra   $L__BB8_37;\n"
    "$L__BB8_83:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_split_qkv_bhsd(\n"
    "  .param .u64 whisper_split_qkv_bhsd_param_0,\n"
    "  .param .u64 whisper_split_qkv_bhsd_param_1,\n"
    "  .param .u64 whisper_split_qkv_bhsd_param_2,\n"
    "  .param .u64 whisper_split_qkv_bhsd_param_3,\n"
    "  .param .u32 whisper_split_qkv_bhsd_param_4,\n"
    "  .param .u32 whisper_split_qkv_bhsd_param_5,\n"
    "  .param .u32 whisper_split_qkv_bhsd_param_6,\n"
    "  .param .u32 whisper_split_qkv_bhsd_param_7\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<6>;\n"
    "  .reg .b32   %r<48>;\n"
    "  .reg .b64   %rd<76>;\n"
    "  ld.param.u64   %rd33, [whisper_split_qkv_bhsd_param_0];\n"
    "  ld.param.u64   %rd34, [whisper_split_qkv_bhsd_param_1];\n"
    "  ld.param.u64   %rd35, [whisper_split_qkv_bhsd_param_2];\n"
    "  ld.param.u64   %rd36, [whisper_split_qkv_bhsd_param_3];\n"
    "  ld.param.u32   %r7, [whisper_split_qkv_bhsd_param_4];\n"
    "  ld.param.u32   %r8, [whisper_split_qkv_bhsd_param_5];\n"
    "  ld.param.u32   %rd2, [whisper_split_qkv_bhsd_param_6];\n"
    "  ld.param.u32   %rd3, [whisper_split_qkv_bhsd_param_7];\n"
    "  cvt.u64.u32   %rd1, %r8;\n"
    "  mul.wide.u32   %rd37, %r8, %r7;\n"
    "  mul.lo.s64   %rd38, %rd37, %rd2;\n"
    "  mul.lo.s64   %rd4, %rd38, %rd3;\n"
    "  mov.u32 %r3, %ntid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  mul.wide.u32   %rd39, %r5, 256;\n"
    "  mov.u32 %r6, %tid.x;\n"
    "  cvt.u64.u32   %rd40, %r6;\n"
    "  add.s64   %rd69, %rd39, %rd40;\n"
    "  setp.ge.u64   %p1, %rd69, %rd4;\n"
    "  @%p1 bra   $L__BB9_12;\n"
    "  mul.lo.s64   %rd41, %rd3, %rd2;\n"
    "  mul.lo.s64   %rd6, %rd41, 3;\n"
    "  shl.b64   %rd7, %rd41, 4;\n"
    "  mul.wide.u32   %rd8, %r4, %r3;\n"
    "  cvta.to.global.u64   %rd9, %rd33;\n"
    "  cvta.to.global.u64   %rd10, %rd34;\n"
    "  cvta.to.global.u64   %rd11, %rd35;\n"
    "  cvta.to.global.u64   %rd12, %rd36;\n"
    "  cvt.u32.u64   %r9, %rd3;\n"
    "  cvt.u32.u64   %r14, %rd2;\n"
    "$L__BB9_2:\n"
    "  and.b64    %rd42, %rd69, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd42, 0;\n"
    "  @%p2 bra   $L__BB9_4;\n"
    "  div.u64   %rd70, %rd69, %rd3;\n"
    "  mul.lo.s64   %rd43, %rd70, %rd3;\n"
    "  sub.s64   %rd71, %rd69, %rd43;\n"
    "  bra.uni   $L__BB9_5;\n"
    "$L__BB9_4:\n"
    "  cvt.u32.u64   %r10, %rd69;\n"
    "  div.u32   %r11, %r10, %r9;\n"
    "  mul.lo.s32   %r12, %r11, %r9;\n"
    "  sub.s32   %r13, %r10, %r12;\n"
    "  cvt.u64.u32   %rd70, %r11;\n"
    "  cvt.u64.u32   %rd71, %r13;\n"
    "$L__BB9_5:\n"
    "  and.b64    %rd44, %rd70, -4294967296;\n"
    "  setp.eq.s64   %p3, %rd44, 0;\n"
    "  @%p3 bra   $L__BB9_7;\n"
    "  div.u64   %rd72, %rd70, %rd2;\n"
    "  mul.lo.s64   %rd45, %rd72, %rd2;\n"
    "  sub.s64   %rd73, %rd70, %rd45;\n"
    "  bra.uni   $L__BB9_8;\n"
    "$L__BB9_7:\n"
    "  cvt.u32.u64   %r15, %rd70;\n"
    "  div.u32   %r16, %r15, %r14;\n"
    "  mul.lo.s32   %r17, %r16, %r14;\n"
    "  sub.s32   %r18, %r15, %r17;\n"
    "  cvt.u64.u32   %rd72, %r16;\n"
    "  cvt.u64.u32   %rd73, %r18;\n"
    "$L__BB9_8:\n"
    "  and.b64    %rd46, %rd72, -4294967296;\n"
    "  setp.eq.s64   %p4, %rd46, 0;\n"
    "  @%p4 bra   $L__BB9_10;\n"
    "  div.u64   %rd74, %rd72, %rd1;\n"
    "  mul.lo.s64   %rd47, %rd74, %rd1;\n"
    "  sub.s64   %rd75, %rd72, %rd47;\n"
    "  bra.uni   $L__BB9_11;\n"
    "$L__BB9_10:\n"
    "  cvt.u32.u64   %r19, %rd1;\n"
    "  cvt.u32.u64   %r20, %rd72;\n"
    "  div.u32   %r21, %r20, %r19;\n"
    "  mul.lo.s32   %r22, %r21, %r19;\n"
    "  sub.s32   %r23, %r20, %r22;\n"
    "  cvt.u64.u32   %rd74, %r21;\n"
    "  cvt.u64.u32   %rd75, %r23;\n"
    "$L__BB9_11:\n"
    "  and.b64    %rd48, %rd74, 4294967295;\n"
    "  mul.lo.s64   %rd49, %rd48, %rd1;\n"
    "  add.s64   %rd50, %rd49, %rd75;\n"
    "  mul.lo.s64   %rd51, %rd6, %rd50;\n"
    "  mul.lo.s64   %rd52, %rd73, %rd3;\n"
    "  add.s64   %rd53, %rd52, %rd71;\n"
    "  add.s64   %rd54, %rd53, %rd51;\n"
    "  mul.lo.s64   %rd55, %rd48, %rd2;\n"
    "  add.s64   %rd56, %rd55, %rd73;\n"
    "  mul.lo.s64   %rd57, %rd56, %rd1;\n"
    "  add.s64   %rd58, %rd57, %rd75;\n"
    "  mul.lo.s64   %rd59, %rd58, %rd3;\n"
    "  add.s64   %rd60, %rd59, %rd71;\n"
    "  shl.b64   %rd61, %rd60, 4;\n"
    "  add.s64   %rd62, %rd10, %rd61;\n"
    "  shl.b64   %rd63, %rd54, 4;\n"
    "  add.s64   %rd64, %rd9, %rd63;\n"
    "  ld.global.v4.u32   {%r24, %r25, %r26, %r27}, [%rd64];\n"
    "  st.global.v4.u32   [%rd62], {%r24, %r25, %r26, %r27};\n"
    "  add.s64   %rd65, %rd11, %rd61;\n"
    "  add.s64   %rd66, %rd64, %rd7;\n"
    "  ld.global.v4.u32   {%r32, %r33, %r34, %r35}, [%rd66];\n"
    "  st.global.v4.u32   [%rd65], {%r32, %r33, %r34, %r35};\n"
    "  add.s64   %rd67, %rd12, %rd61;\n"
    "  add.s64   %rd68, %rd66, %rd7;\n"
    "  ld.global.v4.u32   {%r40, %r41, %r42, %r43}, [%rd68];\n"
    "  st.global.v4.u32   [%rd67], {%r40, %r41, %r42, %r43};\n"
    "  add.s64   %rd69, %rd69, %rd8;\n"
    "  setp.lt.u64   %p5, %rd69, %rd4;\n"
    "  @%p5 bra   $L__BB9_2;\n"
    "$L__BB9_12:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_split_kv_bhsd(\n"
    "  .param .u64 whisper_split_kv_bhsd_param_0,\n"
    "  .param .u64 whisper_split_kv_bhsd_param_1,\n"
    "  .param .u64 whisper_split_kv_bhsd_param_2,\n"
    "  .param .u32 whisper_split_kv_bhsd_param_3,\n"
    "  .param .u32 whisper_split_kv_bhsd_param_4,\n"
    "  .param .u32 whisper_split_kv_bhsd_param_5,\n"
    "  .param .u32 whisper_split_kv_bhsd_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<6>;\n"
    "  .reg .b32   %r<42>;\n"
    "  .reg .b64   %rd<72>;\n"
    "  ld.param.u64   %rd31, [whisper_split_kv_bhsd_param_0];\n"
    "  ld.param.u64   %rd32, [whisper_split_kv_bhsd_param_1];\n"
    "  ld.param.u64   %rd33, [whisper_split_kv_bhsd_param_2];\n"
    "  ld.param.u32   %r7, [whisper_split_kv_bhsd_param_3];\n"
    "  ld.param.u32   %r8, [whisper_split_kv_bhsd_param_4];\n"
    "  ld.param.u32   %r9, [whisper_split_kv_bhsd_param_5];\n"
    "  ld.param.u32   %r10, [whisper_split_kv_bhsd_param_6];\n"
    "  cvt.u64.u32   %rd1, %r8;\n"
    "  mul.wide.u32   %rd34, %r8, %r7;\n"
    "  cvt.u64.u32   %rd2, %r9;\n"
    "  mul.lo.s64   %rd35, %rd34, %rd2;\n"
    "  cvt.u64.u32   %rd3, %r10;\n"
    "  mul.lo.s64   %rd4, %rd35, %rd3;\n"
    "  mul.wide.u32   %rd5, %r10, %r9;\n"
    "  mov.u32 %r3, %ntid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  mul.wide.u32   %rd36, %r5, 256;\n"
    "  mov.u32 %r6, %tid.x;\n"
    "  cvt.u64.u32   %rd37, %r6;\n"
    "  add.s64   %rd65, %rd36, %rd37;\n"
    "  setp.ge.u64   %p1, %rd65, %rd4;\n"
    "  @%p1 bra   $L__BB10_12;\n"
    "  shl.b64   %rd7, %rd5, 1;\n"
    "  mul.wide.u32   %rd8, %r4, %r3;\n"
    "  cvta.to.global.u64   %rd9, %rd31;\n"
    "  cvta.to.global.u64   %rd10, %rd32;\n"
    "  cvt.u32.u64   %r11, %rd3;\n"
    "  cvta.to.global.u64   %rd61, %rd33;\n"
    "$L__BB10_2:\n"
    "  and.b64    %rd38, %rd65, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd38, 0;\n"
    "  @%p2 bra   $L__BB10_4;\n"
    "  div.u64   %rd66, %rd65, %rd3;\n"
    "  mul.lo.s64   %rd39, %rd66, %rd3;\n"
    "  sub.s64   %rd67, %rd65, %rd39;\n"
    "  bra.uni   $L__BB10_5;\n"
    "$L__BB10_4:\n"
    "  cvt.u32.u64   %r12, %rd65;\n"
    "  div.u32   %r13, %r12, %r11;\n"
    "  mul.lo.s32   %r14, %r13, %r11;\n"
    "  sub.s32   %r15, %r12, %r14;\n"
    "  cvt.u64.u32   %rd66, %r13;\n"
    "  cvt.u64.u32   %rd67, %r15;\n"
    "$L__BB10_5:\n"
    "  and.b64    %rd40, %rd66, -4294967296;\n"
    "  setp.eq.s64   %p3, %rd40, 0;\n"
    "  @%p3 bra   $L__BB10_7;\n"
    "  div.u64   %rd68, %rd66, %rd2;\n"
    "  mul.lo.s64   %rd41, %rd68, %rd2;\n"
    "  sub.s64   %rd69, %rd66, %rd41;\n"
    "  bra.uni   $L__BB10_8;\n"
    "$L__BB10_7:\n"
    "  cvt.u32.u64   %r16, %rd2;\n"
    "  cvt.u32.u64   %r17, %rd66;\n"
    "  div.u32   %r18, %r17, %r16;\n"
    "  mul.lo.s32   %r19, %r18, %r16;\n"
    "  sub.s32   %r20, %r17, %r19;\n"
    "  cvt.u64.u32   %rd68, %r18;\n"
    "  cvt.u64.u32   %rd69, %r20;\n"
    "$L__BB10_8:\n"
    "  and.b64    %rd42, %rd68, -4294967296;\n"
    "  setp.eq.s64   %p4, %rd42, 0;\n"
    "  @%p4 bra   $L__BB10_10;\n"
    "  div.u64   %rd70, %rd68, %rd1;\n"
    "  mul.lo.s64   %rd43, %rd70, %rd1;\n"
    "  sub.s64   %rd71, %rd68, %rd43;\n"
    "  bra.uni   $L__BB10_11;\n"
    "$L__BB10_10:\n"
    "  cvt.u32.u64   %r21, %rd1;\n"
    "  cvt.u32.u64   %r22, %rd68;\n"
    "  div.u32   %r23, %r22, %r21;\n"
    "  mul.lo.s32   %r24, %r23, %r21;\n"
    "  sub.s32   %r25, %r22, %r24;\n"
    "  cvt.u64.u32   %rd70, %r23;\n"
    "  cvt.u64.u32   %rd71, %r25;\n"
    "$L__BB10_11:\n"
    "  and.b64    %rd44, %rd70, 4294967295;\n"
    "  mul.lo.s64   %rd45, %rd44, %rd1;\n"
    "  add.s64   %rd46, %rd45, %rd71;\n"
    "  mul.lo.s64   %rd47, %rd7, %rd46;\n"
    "  mul.lo.s64   %rd48, %rd69, %rd3;\n"
    "  add.s64   %rd49, %rd48, %rd67;\n"
    "  add.s64   %rd50, %rd49, %rd47;\n"
    "  mul.lo.s64   %rd51, %rd44, %rd2;\n"
    "  add.s64   %rd52, %rd51, %rd69;\n"
    "  mul.lo.s64   %rd53, %rd52, %rd1;\n"
    "  add.s64   %rd54, %rd53, %rd71;\n"
    "  mul.lo.s64   %rd55, %rd54, %rd3;\n"
    "  add.s64   %rd56, %rd55, %rd67;\n"
    "  shl.b64   %rd57, %rd56, 4;\n"
    "  add.s64   %rd58, %rd10, %rd57;\n"
    "  shl.b64   %rd59, %rd50, 4;\n"
    "  add.s64   %rd60, %rd9, %rd59;\n"
    "  ld.global.v4.u32   {%r26, %r27, %r28, %r29}, [%rd60];\n"
    "  st.global.v4.u32   [%rd58], {%r26, %r27, %r28, %r29};\n"
    "  add.s64   %rd62, %rd61, %rd57;\n"
    "  shl.b64   %rd63, %rd5, 4;\n"
    "  add.s64   %rd64, %rd60, %rd63;\n"
    "  ld.global.v4.u32   {%r34, %r35, %r36, %r37}, [%rd64];\n"
    "  st.global.v4.u32   [%rd62], {%r34, %r35, %r36, %r37};\n"
    "  add.s64   %rd65, %rd65, %rd8;\n"
    "  setp.lt.u64   %p5, %rd65, %rd4;\n"
    "  @%p5 bra   $L__BB10_2;\n"
    "$L__BB10_12:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_bhsd_to_bsd(\n"
    "  .param .u64 whisper_bhsd_to_bsd_param_0,\n"
    "  .param .u64 whisper_bhsd_to_bsd_param_1,\n"
    "  .param .u32 whisper_bhsd_to_bsd_param_2,\n"
    "  .param .u32 whisper_bhsd_to_bsd_param_3,\n"
    "  .param .u32 whisper_bhsd_to_bsd_param_4,\n"
    "  .param .u32 whisper_bhsd_to_bsd_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<6>;\n"
    "  .reg .b32   %r<30>;\n"
    "  .reg .b64   %rd<59>;\n"
    "  ld.param.u64   %rd29, [whisper_bhsd_to_bsd_param_0];\n"
    "  ld.param.u64   %rd30, [whisper_bhsd_to_bsd_param_1];\n"
    "  ld.param.u32   %r5, [whisper_bhsd_to_bsd_param_2];\n"
    "  ld.param.u32   %r6, [whisper_bhsd_to_bsd_param_3];\n"
    "  ld.param.u32   %rd4, [whisper_bhsd_to_bsd_param_4];\n"
    "  ld.param.u32   %rd5, [whisper_bhsd_to_bsd_param_5];\n"
    "  cvta.to.global.u64   %rd1, %rd30;\n"
    "  cvta.to.global.u64   %rd2, %rd29;\n"
    "  cvt.u64.u32   %rd3, %r6;\n"
    "  mul.wide.u32   %rd31, %r6, %r5;\n"
    "  mul.lo.s64   %rd32, %rd31, %rd4;\n"
    "  mul.lo.s64   %rd6, %rd32, %rd5;\n"
    "  mov.u32 %r1, %ntid.x;\n"
    "  mov.u32 %r2, %nctaid.x;\n"
    "  mul.wide.u32   %rd7, %r2, %r1;\n"
    "  mov.u32 %r3, %ctaid.x;\n"
    "  mul.wide.u32   %rd33, %r3, 256;\n"
    "  mov.u32 %r4, %tid.x;\n"
    "  cvt.u64.u32   %rd34, %r4;\n"
    "  add.s64   %rd52, %rd33, %rd34;\n"
    "  setp.ge.u64   %p1, %rd52, %rd6;\n"
    "  @%p1 bra   $L__BB11_11;\n"
    "$L__BB11_1:\n"
    "  and.b64    %rd35, %rd52, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd35, 0;\n"
    "  @%p2 bra   $L__BB11_3;\n"
    "  div.u64   %rd53, %rd52, %rd5;\n"
    "  mul.lo.s64   %rd36, %rd53, %rd5;\n"
    "  sub.s64   %rd54, %rd52, %rd36;\n"
    "  bra.uni   $L__BB11_4;\n"
    "$L__BB11_3:\n"
    "  cvt.u32.u64   %r7, %rd5;\n"
    "  cvt.u32.u64   %r8, %rd52;\n"
    "  div.u32   %r9, %r8, %r7;\n"
    "  mul.lo.s32   %r10, %r9, %r7;\n"
    "  sub.s32   %r11, %r8, %r10;\n"
    "  cvt.u64.u32   %rd53, %r9;\n"
    "  cvt.u64.u32   %rd54, %r11;\n"
    "$L__BB11_4:\n"
    "  and.b64    %rd37, %rd53, -4294967296;\n"
    "  setp.eq.s64   %p3, %rd37, 0;\n"
    "  @%p3 bra   $L__BB11_6;\n"
    "  div.u64   %rd55, %rd53, %rd3;\n"
    "  mul.lo.s64   %rd38, %rd55, %rd3;\n"
    "  sub.s64   %rd56, %rd53, %rd38;\n"
    "  bra.uni   $L__BB11_7;\n"
    "$L__BB11_6:\n"
    "  cvt.u32.u64   %r12, %rd3;\n"
    "  cvt.u32.u64   %r13, %rd53;\n"
    "  div.u32   %r14, %r13, %r12;\n"
    "  mul.lo.s32   %r15, %r14, %r12;\n"
    "  sub.s32   %r16, %r13, %r15;\n"
    "  cvt.u64.u32   %rd55, %r14;\n"
    "  cvt.u64.u32   %rd56, %r16;\n"
    "$L__BB11_7:\n"
    "  and.b64    %rd39, %rd55, -4294967296;\n"
    "  setp.eq.s64   %p4, %rd39, 0;\n"
    "  @%p4 bra   $L__BB11_9;\n"
    "  div.u64   %rd57, %rd55, %rd4;\n"
    "  mul.lo.s64   %rd40, %rd57, %rd4;\n"
    "  sub.s64   %rd58, %rd55, %rd40;\n"
    "  bra.uni   $L__BB11_10;\n"
    "$L__BB11_9:\n"
    "  cvt.u32.u64   %r17, %rd4;\n"
    "  cvt.u32.u64   %r18, %rd55;\n"
    "  div.u32   %r19, %r18, %r17;\n"
    "  mul.lo.s32   %r20, %r19, %r17;\n"
    "  sub.s32   %r21, %r18, %r20;\n"
    "  cvt.u64.u32   %rd57, %r19;\n"
    "  cvt.u64.u32   %rd58, %r21;\n"
    "$L__BB11_10:\n"
    "  and.b64    %rd41, %rd57, 4294967295;\n"
    "  mul.lo.s64   %rd42, %rd41, %rd3;\n"
    "  add.s64   %rd43, %rd42, %rd56;\n"
    "  mul.lo.s64   %rd44, %rd43, %rd4;\n"
    "  add.s64   %rd45, %rd44, %rd58;\n"
    "  mul.lo.s64   %rd46, %rd45, %rd5;\n"
    "  add.s64   %rd47, %rd46, %rd54;\n"
    "  shl.b64   %rd48, %rd47, 4;\n"
    "  add.s64   %rd49, %rd2, %rd48;\n"
    "  shl.b64   %rd50, %rd52, 4;\n"
    "  add.s64   %rd51, %rd1, %rd50;\n"
    "  ld.global.v4.u32   {%r22, %r23, %r24, %r25}, [%rd49];\n"
    "  st.global.v4.u32   [%rd51], {%r22, %r23, %r24, %r25};\n"
    "  add.s64   %rd52, %rd52, %rd7;\n"
    "  setp.lt.u64   %p5, %rd52, %rd6;\n"
    "  @%p5 bra   $L__BB11_1;\n"
    "$L__BB11_11:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_enc_attn_f16_d64(\n"
    "  .param .u64 whisper_enc_attn_f16_d64_param_0,\n"
    "  .param .u64 whisper_enc_attn_f16_d64_param_1,\n"
    "  .param .u64 whisper_enc_attn_f16_d64_param_2,\n"
    "  .param .u64 whisper_enc_attn_f16_d64_param_3,\n"
    "  .param .u32 whisper_enc_attn_f16_d64_param_4,\n"
    "  .param .u32 whisper_enc_attn_f16_d64_param_5,\n"
    "  .param .f32 whisper_enc_attn_f16_d64_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<33>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<730>;\n"
    "  .reg .b32   %r<578>;\n"
    "  .reg .b64   %rd<142>;\n"
    "  .shared .align 16 .b8 _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sK[9216];\n"
    "  .shared .align 16 .b8 _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sV[9216];\n"
    "  ld.param.u64   %rd30, [whisper_enc_attn_f16_d64_param_0];\n"
    "  ld.param.u64   %rd31, [whisper_enc_attn_f16_d64_param_1];\n"
    "  ld.param.u64   %rd32, [whisper_enc_attn_f16_d64_param_2];\n"
    "  ld.param.u32   %r60, [whisper_enc_attn_f16_d64_param_4];\n"
    "  ld.param.u32   %r57, [whisper_enc_attn_f16_d64_param_5];\n"
    "  ld.param.f32   %f112, [whisper_enc_attn_f16_d64_param_6];\n"
    "  mov.u32 %r58, %ctaid.x;\n"
    "  mov.u32 %r59, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r59, %r60;\n"
    "  @%p1 bra   $L__BB12_47;\n"
    "  shl.b32   %r3, %r58, 7;\n"
    "  setp.ge.u32   %p2, %r3, %r57;\n"
    "  @%p2 bra   $L__BB12_47;\n"
    "  mov.u32 %r61, %tid.x;\n"
    "  and.b32    %r5, %r61, 3;\n"
    "  mul.wide.u32   %rd34, %r57, %r59;\n"
    "  shl.b64   %rd1, %rd34, 6;\n"
    "  setp.gt.u32   %p3, %r61, 1023;\n"
    "  @%p3 bra   $L__BB12_9;\n"
    "  shr.u32   %r62, %r61, 3;\n"
    "  add.s32   %r570, %r62, %r3;\n"
    "  add.s32   %r569, %r62, -64;\n"
    "  and.b32    %r63, %r62, 31;\n"
    "  cvt.u16.u32   %rs1, %r61;\n"
    "  and.b16    %rs2, %rs1, 7;\n"
    "  mul.wide.u16   %r64, %rs2, 8;\n"
    "  mad.lo.s32   %r65, %r63, 72, %r64;\n"
    "  shr.u32   %r66, %r61, 8;\n"
    "  mov.u32   %r67, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sK;\n"
    "  mad.lo.s32   %r68, %r66, 4608, %r67;\n"
    "  shl.b32   %r69, %r65, 1;\n"
    "  add.s32   %r568, %r68, %r69;\n"
    "  cvta.to.global.u64   %rd2, %rd30;\n"
    "  mov.u32   %r571, %r61;\n"
    "$L__BB12_4:\n"
    "  and.b32    %r13, %r571, 7;\n"
    "  setp.ge.u32   %p4, %r570, %r57;\n"
    "  mov.u32   %r572, 0;\n"
    "  mov.u32   %r573, %r572;\n"
    "  mov.u32   %r574, %r572;\n"
    "  mov.u32   %r575, %r572;\n"
    "  @%p4 bra   $L__BB12_6;\n"
    "  mul.wide.u32   %rd35, %r570, 64;\n"
    "  add.s64   %rd36, %rd35, %rd1;\n"
    "  shl.b64   %rd37, %rd36, 1;\n"
    "  add.s64   %rd38, %rd2, %rd37;\n"
    "  mul.wide.u32   %rd39, %r13, 16;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  ld.global.v4.u32   {%r572, %r573, %r574, %r575}, [%rd40];\n"
    "$L__BB12_6:\n"
    "  setp.lt.u32   %p5, %r571, 512;\n"
    "  mov.u32   %r576, %r568;\n"
    "  @%p5 bra   $L__BB12_8;\n"
    "  shr.u32   %r78, %r569, 5;\n"
    "  shl.b32   %r79, %r13, 3;\n"
    "  add.s32   %r80, %r569, 64;\n"
    "  and.b32    %r81, %r80, 31;\n"
    "  mad.lo.s32   %r82, %r81, 72, %r79;\n"
    "  mov.u32   %r83, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sV;\n"
    "  mad.lo.s32   %r84, %r78, 4608, %r83;\n"
    "  shl.b32   %r85, %r82, 1;\n"
    "  add.s32   %r576, %r84, %r85;\n"
    "$L__BB12_8:\n"
    "  st.shared.v4.u32   [%r576], {%r572, %r573, %r574, %r575};\n"
    "  add.s32   %r570, %r570, 32;\n"
    "  add.s32   %r569, %r569, 32;\n"
    "  add.s32   %r568, %r568, 4608;\n"
    "  add.s32   %r571, %r571, 256;\n"
    "  setp.lt.u32   %p6, %r571, 1024;\n"
    "  @%p6 bra   $L__BB12_4;\n"
    "$L__BB12_9:\n"
    "  bar.sync 0;\n"
    "  shr.u32   %r86, %r61, 1;\n"
    "  and.b32    %r29, %r86, 2147483632;\n"
    "  setp.lt.u32   %p7, %r61, 128;\n"
    "  @%p7 bra   $L__BB12_11;\n"
    "  bra.uni   $L__BB12_10;\n"
    "$L__BB12_11:\n"
    "  shr.u32   %r90, %r61, 6;\n"
    "  mov.u32   %r91, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sK;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r91;\n"
    "    cvta.shared.u64   %rd43, %tmp; }\n"
    "  mul.wide.u32   %rd44, %r90, 4608;\n"
    "  add.s64   %rd141, %rd43, %rd44;\n"
    "  bra.uni   $L__BB12_12;\n"
    "$L__BB12_10:\n"
    "  add.s32   %r87, %r29, -64;\n"
    "  shr.u32   %r88, %r87, 5;\n"
    "  mov.u32   %r89, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sV;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r89;\n"
    "    cvta.shared.u64   %rd41, %tmp; }\n"
    "  mul.wide.u32   %rd42, %r88, 4608;\n"
    "  add.s64   %rd141, %rd41, %rd42;\n"
    "$L__BB12_12:\n"
    "  and.b32    %r30, %r61, 15;\n"
    "  and.b32    %r116, %r29, 16;\n"
    "  or.b32    %r117, %r116, %r30;\n"
    "  and.b32    %r119, %r86, 8;\n"
    "  mad.lo.s32   %r120, %r117, 72, %r119;\n"
    "  mul.wide.u32   %rd49, %r120, 2;\n"
    "  add.s64   %rd45, %rd141, %rd49;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd45; cvt.u32.u64 %r92, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r93, %r94, %r95, %r96}, [%r92];\n"
    "  add.s64   %rd46, %rd45, 32;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd46; cvt.u32.u64 %r98, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r99, %r100, %r101, %r102}, [%r98];\n"
    "  add.s64   %rd47, %rd45, 64;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd47; cvt.u32.u64 %r104, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r105, %r106, %r107, %r108}, [%r104];\n"
    "  add.s64   %rd48, %rd45, 96;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd48; cvt.u32.u64 %r110, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r111, %r112, %r113, %r114}, [%r110];\n"
    "  bar.sync 0;\n"
    "  add.s32   %r121, %r57, 31;\n"
    "  shr.u32   %r122, %r121, 5;\n"
    "  setp.eq.s32   %p8, %r122, 0;\n"
    "  mov.f32   %f658, 0f00000000;\n"
    "  mov.f32   %f659, %f658;\n"
    "  mov.f32   %f660, %f658;\n"
    "  mov.f32   %f661, %f658;\n"
    "  mov.f32   %f662, %f658;\n"
    "  mov.f32   %f663, %f658;\n"
    "  mov.f32   %f664, %f658;\n"
    "  mov.f32   %f665, %f658;\n"
    "  mov.f32   %f666, %f658;\n"
    "  mov.f32   %f667, %f658;\n"
    "  mov.f32   %f668, %f658;\n"
    "  mov.f32   %f669, %f658;\n"
    "  mov.f32   %f670, %f658;\n"
    "  mov.f32   %f671, %f658;\n"
    "  mov.f32   %f672, %f658;\n"
    "  mov.f32   %f673, %f658;\n"
    "  mov.f32   %f674, %f658;\n"
    "  mov.f32   %f675, %f658;\n"
    "  mov.f32   %f676, %f658;\n"
    "  mov.f32   %f677, %f658;\n"
    "  mov.f32   %f678, %f658;\n"
    "  mov.f32   %f679, %f658;\n"
    "  mov.f32   %f680, %f658;\n"
    "  mov.f32   %f681, %f658;\n"
    "  mov.f32   %f682, %f658;\n"
    "  mov.f32   %f683, %f658;\n"
    "  mov.f32   %f684, %f658;\n"
    "  mov.f32   %f685, %f658;\n"
    "  mov.f32   %f686, %f658;\n"
    "  mov.f32   %f687, %f658;\n"
    "  mov.f32   %f688, %f658;\n"
    "  mov.f32   %f689, %f658;\n"
    "  mov.f32   %f726, %f658;\n"
    "  mov.f32   %f727, %f658;\n"
    "  @%p8 bra   $L__BB12_24;\n"
    "  shr.u32   %r47, %r61, 3;\n"
    "  mul.lo.s32   %r123, %r47, 72;\n"
    "  cvt.u64.u32   %rd50, %r123;\n"
    "  and.b32    %r48, %r61, 7;\n"
    "  shl.b32   %r124, %r61, 3;\n"
    "  and.b32    %r125, %r124, 56;\n"
    "  cvt.u64.u32   %rd6, %r125;\n"
    "  add.s64   %rd7, %rd50, %rd6;\n"
    "  setp.lt.u32   %p9, %r47, %r57;\n"
    "  @%p9 bra   $L__BB12_15;\n"
    "  bra.uni   $L__BB12_14;\n"
    "$L__BB12_15:\n"
    "  shl.b64   %rd55, %rd7, 1;\n"
    "  mov.u32   %r137, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sV;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r137;\n"
    "    cvta.shared.u64   %rd56, %tmp; }\n"
    "  add.s64   %rd53, %rd56, %rd55;\n"
    "  mov.u32   %r138, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sK;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r138;\n"
    "    cvta.shared.u64   %rd57, %tmp; }\n"
    "  add.s64   %rd51, %rd57, %rd55;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd51; cvt.u32.u64 %r133, t; }\n"
    "  mul.wide.u32   %rd58, %r47, 64;\n"
    "  add.s64   %rd59, %rd1, %rd6;\n"
    "  add.s64   %rd60, %rd59, %rd58;\n"
    "  shl.b64   %rd61, %rd60, 1;\n"
    "  add.s64   %rd52, %rd31, %rd61;\n"
    "  cp.async.cg.shared.global [%r133], [%rd52], 16;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd53; cvt.u32.u64 %r135, t; }\n"
    "  add.s64   %rd54, %rd32, %rd61;\n"
    "  cp.async.cg.shared.global [%r135], [%rd54], 16;\n"
    "  bra.uni   $L__BB12_16;\n"
    "$L__BB12_14:\n"
    "  cvt.u32.u64   %r126, %rd7;\n"
    "  shl.b32   %r127, %r126, 1;\n"
    "  mov.u32   %r128, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sV;\n"
    "  add.s32   %r129, %r128, %r127;\n"
    "  mov.u32   %r130, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sK;\n"
    "  add.s32   %r131, %r130, %r127;\n"
    "  mov.u32   %r132, 0;\n"
    "  st.shared.v4.u32   [%r131], {%r132, %r132, %r132, %r132};\n"
    "  st.shared.v4.u32   [%r129], {%r132, %r132, %r132, %r132};\n"
    "$L__BB12_16:\n"
    "  mul.f32   %f1, %f112, 0f3FB8AA3B;\n"
    "  cvt.u32.u64   %r49, %rd7;\n"
    "  add.s64   %rd8, %rd1, %rd6;\n"
    "  cp.async.commit_group;\n"
    "  add.s32   %r50, %r47, 32;\n"
    "  mul.lo.s32   %r140, %r48, 72;\n"
    "  and.b32    %r141, %r61, 8;\n"
    "  add.s32   %r142, %r140, %r141;\n"
    "  cvt.u64.u32   %rd9, %r142;\n"
    "  add.s32   %r143, %r140, 576;\n"
    "  add.s32   %r144, %r143, %r141;\n"
    "  cvt.u64.u32   %rd10, %r144;\n"
    "  add.s32   %r145, %r140, 1152;\n"
    "  add.s32   %r146, %r145, %r141;\n"
    "  cvt.u64.u32   %rd11, %r146;\n"
    "  add.s32   %r147, %r140, 1728;\n"
    "  add.s32   %r148, %r147, %r141;\n"
    "  cvt.u64.u32   %rd12, %r148;\n"
    "  or.b32    %r149, %r141, 16;\n"
    "  add.s32   %r150, %r140, %r149;\n"
    "  cvt.u64.u32   %rd13, %r150;\n"
    "  add.s32   %r151, %r143, %r149;\n"
    "  cvt.u64.u32   %rd14, %r151;\n"
    "  add.s32   %r152, %r145, %r149;\n"
    "  cvt.u64.u32   %rd15, %r152;\n"
    "  add.s32   %r153, %r147, %r149;\n"
    "  cvt.u64.u32   %rd16, %r153;\n"
    "  or.b32    %r154, %r141, 32;\n"
    "  add.s32   %r155, %r140, %r154;\n"
    "  cvt.u64.u32   %rd17, %r155;\n"
    "  add.s32   %r156, %r143, %r154;\n"
    "  cvt.u64.u32   %rd18, %r156;\n"
    "  add.s32   %r157, %r145, %r154;\n"
    "  cvt.u64.u32   %rd19, %r157;\n"
    "  add.s32   %r158, %r147, %r154;\n"
    "  cvt.u64.u32   %rd20, %r158;\n"
    "  or.b32    %r159, %r141, 48;\n"
    "  add.s32   %r160, %r140, %r159;\n"
    "  cvt.u64.u32   %rd21, %r160;\n"
    "  add.s32   %r161, %r143, %r159;\n"
    "  cvt.u64.u32   %rd22, %r161;\n"
    "  add.s32   %r162, %r145, %r159;\n"
    "  cvt.u64.u32   %rd23, %r162;\n"
    "  add.s32   %r163, %r147, %r159;\n"
    "  cvt.u64.u32   %rd24, %r163;\n"
    "  mul.lo.s32   %r164, %r30, 72;\n"
    "  cvt.u64.u32   %rd25, %r164;\n"
    "  mov.f32   %f658, 0f00000000;\n"
    "  mov.f32   %f691, 0fF149F2CA;\n"
    "  mov.u32   %r577, 0;\n"
    "  shl.b32   %r174, %r49, 1;\n"
    "  shl.b64   %rd110, %rd9, 1;\n"
    "  shl.b64   %rd111, %rd10, 1;\n"
    "  shl.b64   %rd112, %rd11, 1;\n"
    "  shl.b64   %rd113, %rd12, 1;\n"
    "  shl.b64   %rd114, %rd13, 1;\n"
    "  shl.b64   %rd115, %rd14, 1;\n"
    "  shl.b64   %rd116, %rd15, 1;\n"
    "  shl.b64   %rd117, %rd16, 1;\n"
    "  shl.b64   %rd118, %rd17, 1;\n"
    "  shl.b64   %rd119, %rd18, 1;\n"
    "  shl.b64   %rd120, %rd19, 1;\n"
    "  shl.b64   %rd121, %rd20, 1;\n"
    "  shl.b64   %rd122, %rd21, 1;\n"
    "  shl.b64   %rd123, %rd22, 1;\n"
    "  shl.b64   %rd124, %rd23, 1;\n"
    "  shl.b64   %rd125, %rd24, 1;\n"
    "  shl.b64   %rd128, %rd25, 1;\n"
    "  mov.f32   %f659, %f658;\n"
    "  mov.f32   %f660, %f658;\n"
    "  mov.f32   %f661, %f658;\n"
    "  mov.f32   %f662, %f658;\n"
    "  mov.f32   %f663, %f658;\n"
    "  mov.f32   %f664, %f658;\n"
    "  mov.f32   %f665, %f658;\n"
    "  mov.f32   %f666, %f658;\n"
    "  mov.f32   %f667, %f658;\n"
    "  mov.f32   %f668, %f658;\n"
    "  mov.f32   %f669, %f658;\n"
    "  mov.f32   %f670, %f658;\n"
    "  mov.f32   %f671, %f658;\n"
    "  mov.f32   %f672, %f658;\n"
    "  mov.f32   %f673, %f658;\n"
    "  mov.f32   %f674, %f658;\n"
    "  mov.f32   %f675, %f658;\n"
    "  mov.f32   %f676, %f658;\n"
    "  mov.f32   %f677, %f658;\n"
    "  mov.f32   %f678, %f658;\n"
    "  mov.f32   %f679, %f658;\n"
    "  mov.f32   %f680, %f658;\n"
    "  mov.f32   %f681, %f658;\n"
    "  mov.f32   %f682, %f658;\n"
    "  mov.f32   %f683, %f658;\n"
    "  mov.f32   %f684, %f658;\n"
    "  mov.f32   %f685, %f658;\n"
    "  mov.f32   %f686, %f658;\n"
    "  mov.f32   %f687, %f658;\n"
    "  mov.f32   %f688, %f658;\n"
    "  mov.f32   %f689, %f658;\n"
    "  mov.f32   %f727, %f658;\n"
    "  mov.f32   %f692, %f691;\n"
    "  mov.f32   %f726, %f658;\n"
    "$L__BB12_17:\n"
    "  add.s32   %r167, %r577, 1;\n"
    "  setp.lt.u32   %p10, %r167, %r122;\n"
    "  @%p10 bra   $L__BB12_19;\n"
    "  bra.uni   $L__BB12_18;\n"
    "$L__BB12_19:\n"
    "  not.b32   %r168, %r577;\n"
    "  and.b32    %r52, %r168, 1;\n"
    "  shl.b32   %r169, %r577, 5;\n"
    "  add.s32   %r170, %r50, %r169;\n"
    "  mul.lo.s32   %r171, %r52, 4608;\n"
    "  mov.u32   %r172, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sK;\n"
    "  add.s32   %r173, %r172, %r171;\n"
    "  add.s32   %r53, %r173, %r174;\n"
    "  mov.u32   %r175, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sV;\n"
    "  add.s32   %r176, %r175, %r171;\n"
    "  add.s32   %r54, %r176, %r174;\n"
    "  setp.lt.u32   %p11, %r170, %r57;\n"
    "  @%p11 bra   $L__BB12_21;\n"
    "  bra.uni   $L__BB12_20;\n"
    "$L__BB12_21:\n"
    "  mul.wide.u32   %rd66, %r52, 4608;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r172;\n"
    "    cvta.shared.u64   %rd67, %tmp; }\n"
    "  add.s64   %rd68, %rd67, %rd66;\n"
    "  shl.b64   %rd69, %rd7, 1;\n"
    "  add.s64   %rd62, %rd68, %rd69;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd62; cvt.u32.u64 %r178, t; }\n"
    "  mul.wide.u32   %rd70, %r170, 64;\n"
    "  add.s64   %rd71, %rd8, %rd70;\n"
    "  shl.b64   %rd72, %rd71, 1;\n"
    "  add.s64   %rd63, %rd31, %rd72;\n"
    "  cp.async.cg.shared.global [%r178], [%rd63], 16;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r175;\n"
    "    cvta.shared.u64   %rd73, %tmp; }\n"
    "  add.s64   %rd74, %rd73, %rd66;\n"
    "  add.s64   %rd64, %rd74, %rd69;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd64; cvt.u32.u64 %r180, t; }\n"
    "  add.s64   %rd65, %rd32, %rd72;\n"
    "  cp.async.cg.shared.global [%r180], [%rd65], 16;\n"
    "  bra.uni   $L__BB12_22;\n"
    "$L__BB12_18:\n"
    "  cp.async.wait_group 0;\n"
    "  bra.uni   $L__BB12_23;\n"
    "$L__BB12_20:\n"
    "  mov.u32   %r177, 0;\n"
    "  st.shared.v4.u32   [%r53], {%r177, %r177, %r177, %r177};\n"
    "  st.shared.v4.u32   [%r54], {%r177, %r177, %r177, %r177};\n"
    "$L__BB12_22:\n"
    "  cp.async.commit_group;\n"
    "  cp.async.wait_group 1;\n"
    "$L__BB12_23:\n"
    "  mov.u32   %r361, 1;\n"
    "  bar.sync 0;\n"
    "  and.b32    %r524, %r577, 1;\n"
    "  mov.u32   %r525, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sK;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r525;\n"
    "    cvta.shared.u64   %rd107, %tmp; }\n"
    "  mul.wide.u32   %rd108, %r524, 4608;\n"
    "  add.s64   %rd109, %rd107, %rd108;\n"
    "  add.s64   %rd75, %rd109, %rd110;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd75; cvt.u32.u64 %r186, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r187, %r188}, [%r186];\n"
    "  mov.f32   %f239, 0f00000000;\n"
    "  mov.f32   %f215, %f239;\n"
    "  mov.f32   %f216, %f239;\n"
    "  mov.f32   %f217, %f239;\n"
    "  mov.f32   %f218, %f239;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f215, %f216, %f217, %f218}, {%r93, %r94, %r95, %r96}, {%r187, %r188}, {%f215, %f216, %f217, %f218};\n"
    "  add.s64   %rd76, %rd109, %rd111;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd76; cvt.u32.u64 %r196, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r197, %r198}, [%r196];\n"
    "  mov.f32   %f223, %f239;\n"
    "  mov.f32   %f224, %f239;\n"
    "  mov.f32   %f225, %f239;\n"
    "  mov.f32   %f226, %f239;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f223, %f224, %f225, %f226}, {%r93, %r94, %r95, %r96}, {%r197, %r198}, {%f223, %f224, %f225, %f226};\n"
    "  add.s64   %rd77, %rd109, %rd112;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd77; cvt.u32.u64 %r206, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r207, %r208}, [%r206];\n"
    "  mov.f32   %f231, %f239;\n"
    "  mov.f32   %f232, %f239;\n"
    "  mov.f32   %f233, %f239;\n"
    "  mov.f32   %f234, %f239;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f231, %f232, %f233, %f234}, {%r93, %r94, %r95, %r96}, {%r207, %r208}, {%f231, %f232, %f233, %f234};\n"
    "  add.s64   %rd78, %rd109, %rd113;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd78; cvt.u32.u64 %r216, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r217, %r218}, [%r216];\n"
    "  mov.f32   %f240, %f239;\n"
    "  mov.f32   %f241, %f239;\n"
    "  mov.f32   %f242, %f239;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f239, %f240, %f241, %f242}, {%r93, %r94, %r95, %r96}, {%r217, %r218}, {%f239, %f240, %f241, %f242};\n"
    "  add.s64   %rd79, %rd109, %rd114;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd79; cvt.u32.u64 %r226, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r227, %r228}, [%r226];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f215, %f216, %f217, %f218}, {%r99, %r100, %r101, %r102}, {%r227, %r228}, {%f215, %f216, %f217, %f218};\n"
    "  add.s64   %rd80, %rd109, %rd115;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd80; cvt.u32.u64 %r236, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r237, %r238}, [%r236];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f223, %f224, %f225, %f226}, {%r99, %r100, %r101, %r102}, {%r237, %r238}, {%f223, %f224, %f225, %f226};\n"
    "  add.s64   %rd81, %rd109, %rd116;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd81; cvt.u32.u64 %r246, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r247, %r248}, [%r246];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f231, %f232, %f233, %f234}, {%r99, %r100, %r101, %r102}, {%r247, %r248}, {%f231, %f232, %f233, %f234};\n"
    "  add.s64   %rd82, %rd109, %rd117;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd82; cvt.u32.u64 %r256, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r257, %r258}, [%r256];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f239, %f240, %f241, %f242}, {%r99, %r100, %r101, %r102}, {%r257, %r258}, {%f239, %f240, %f241, %f242};\n"
    "  add.s64   %rd83, %rd109, %rd118;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd83; cvt.u32.u64 %r266, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r267, %r268}, [%r266];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f215, %f216, %f217, %f218}, {%r105, %r106, %r107, %r108}, {%r267, %r268}, {%f215, %f216, %f217, %f218};\n"
    "  add.s64   %rd84, %rd109, %rd119;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd84; cvt.u32.u64 %r276, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r277, %r278}, [%r276];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f223, %f224, %f225, %f226}, {%r105, %r106, %r107, %r108}, {%r277, %r278}, {%f223, %f224, %f225, %f226};\n"
    "  add.s64   %rd85, %rd109, %rd120;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd85; cvt.u32.u64 %r286, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r287, %r288}, [%r286];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f231, %f232, %f233, %f234}, {%r105, %r106, %r107, %r108}, {%r287, %r288}, {%f231, %f232, %f233, %f234};\n"
    "  add.s64   %rd86, %rd109, %rd121;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd86; cvt.u32.u64 %r296, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r297, %r298}, [%r296];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f239, %f240, %f241, %f242}, {%r105, %r106, %r107, %r108}, {%r297, %r298}, {%f239, %f240, %f241, %f242};\n"
    "  add.s64   %rd87, %rd109, %rd122;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd87; cvt.u32.u64 %r306, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r307, %r308}, [%r306];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f215, %f216, %f217, %f218}, {%r111, %r112, %r113, %r114}, {%r307, %r308}, {%f215, %f216, %f217, %f218};\n"
    "  add.s64   %rd88, %rd109, %rd123;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd88; cvt.u32.u64 %r316, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r317, %r318}, [%r316];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f223, %f224, %f225, %f226}, {%r111, %r112, %r113, %r114}, {%r317, %r318}, {%f223, %f224, %f225, %f226};\n"
    "  add.s64   %rd89, %rd109, %rd124;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd89; cvt.u32.u64 %r326, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r327, %r328}, [%r326];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f231, %f232, %f233, %f234}, {%r111, %r112, %r113, %r114}, {%r327, %r328}, {%f231, %f232, %f233, %f234};\n"
    "  add.s64   %rd90, %rd109, %rd125;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd90; cvt.u32.u64 %r336, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.shared.b16 {%r337, %r338}, [%r336];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f239, %f240, %f241, %f242}, {%r111, %r112, %r113, %r114}, {%r337, %r338}, {%f239, %f240, %f241, %f242};\n"
    "  shl.b32   %r526, %r5, 1;\n"
    "  shl.b32   %r527, %r577, 5;\n"
    "  or.b32    %r528, %r527, %r526;\n"
    "  or.b32    %r529, %r528, 1;\n"
    "  setp.lt.u32   %p13, %r528, %r57;\n"
    "  selp.f32   %f318, %f217, 0fF149F2CA, %p13;\n"
    "  mov.f32   %f321, 0fF149F2CA;\n"
    "  selp.f32   %f312, %f215, 0fF149F2CA, %p13;\n"
    "  setp.lt.u32   %p14, %r529, %r57;\n"
    "  selp.f32   %f319, %f218, 0fF149F2CA, %p14;\n"
    "  selp.f32   %f313, %f216, 0fF149F2CA, %p14;\n"
    "  max.f32 %f311, %f312, %f313;\n"
    "  max.f32 %f314, %f321, %f311;\n"
    "  max.f32 %f317, %f318, %f319;\n"
    "  max.f32 %f320, %f321, %f317;\n"
    "  or.b32    %r530, %r528, 8;\n"
    "  or.b32    %r531, %r528, 9;\n"
    "  setp.lt.u32   %p15, %r530, %r57;\n"
    "  selp.f32   %f330, %f225, 0fF149F2CA, %p15;\n"
    "  selp.f32   %f324, %f223, 0fF149F2CA, %p15;\n"
    "  setp.lt.u32   %p16, %r531, %r57;\n"
    "  selp.f32   %f331, %f226, 0fF149F2CA, %p16;\n"
    "  selp.f32   %f325, %f224, 0fF149F2CA, %p16;\n"
    "  max.f32 %f323, %f324, %f325;\n"
    "  max.f32 %f326, %f314, %f323;\n"
    "  max.f32 %f329, %f330, %f331;\n"
    "  max.f32 %f332, %f320, %f329;\n"
    "  or.b32    %r532, %r528, 16;\n"
    "  or.b32    %r533, %r528, 17;\n"
    "  setp.lt.u32   %p17, %r532, %r57;\n"
    "  selp.f32   %f342, %f233, 0fF149F2CA, %p17;\n"
    "  selp.f32   %f336, %f231, 0fF149F2CA, %p17;\n"
    "  setp.lt.u32   %p18, %r533, %r57;\n"
    "  selp.f32   %f343, %f234, 0fF149F2CA, %p18;\n"
    "  selp.f32   %f337, %f232, 0fF149F2CA, %p18;\n"
    "  max.f32 %f335, %f336, %f337;\n"
    "  max.f32 %f338, %f326, %f335;\n"
    "  max.f32 %f341, %f342, %f343;\n"
    "  max.f32 %f344, %f332, %f341;\n"
    "  or.b32    %r534, %r528, 24;\n"
    "  or.b32    %r535, %r528, 25;\n"
    "  setp.lt.u32   %p19, %r534, %r57;\n"
    "  selp.f32   %f354, %f241, 0fF149F2CA, %p19;\n"
    "  selp.f32   %f348, %f239, 0fF149F2CA, %p19;\n"
    "  setp.lt.u32   %p20, %r535, %r57;\n"
    "  selp.f32   %f355, %f242, 0fF149F2CA, %p20;\n"
    "  selp.f32   %f349, %f240, 0fF149F2CA, %p20;\n"
    "  max.f32 %f347, %f348, %f349;\n"
    "  max.f32 %f350, %f338, %f347;\n"
    "  max.f32 %f353, %f354, %f355;\n"
    "  max.f32 %f356, %f344, %f353;\n"
    "  mov.u32   %r360, 2;\n"
    "  shfl.sync.bfly.b32 %f359, %f350, %r360, 31, -1;\n"
    "  max.f32 %f361, %f350, %f359;\n"
    "  shfl.sync.bfly.b32 %f364, %f361, %r361, 31, -1;\n"
    "  max.f32 %f366, %f361, %f364;\n"
    "  shfl.sync.bfly.b32 %f369, %f356, %r360, 31, -1;\n"
    "  max.f32 %f371, %f356, %f369;\n"
    "  shfl.sync.bfly.b32 %f374, %f371, %r361, 31, -1;\n"
    "  max.f32 %f376, %f371, %f374;\n"
    "  max.f32 %f379, %f691, %f366;\n"
    "  max.f32 %f382, %f692, %f376;\n"
    "  sub.f32   %f573, %f691, %f379;\n"
    "  mul.f32   %f386, %f1, %f573;\n"
    "  ex2.approx.ftz.f32 %f385, %f386;\n"
    "  sub.f32   %f574, %f692, %f382;\n"
    "  mul.f32   %f388, %f1, %f574;\n"
    "  ex2.approx.ftz.f32 %f387, %f388;\n"
    "  mul.f32   %f681, %f385, %f681;\n"
    "  mul.f32   %f680, %f385, %f680;\n"
    "  mul.f32   %f679, %f387, %f679;\n"
    "  mul.f32   %f678, %f387, %f678;\n"
    "  mul.f32   %f677, %f385, %f677;\n"
    "  mul.f32   %f676, %f385, %f676;\n"
    "  mul.f32   %f675, %f387, %f675;\n"
    "  mul.f32   %f674, %f387, %f674;\n"
    "  mul.f32   %f673, %f385, %f673;\n"
    "  mul.f32   %f672, %f385, %f672;\n"
    "  mul.f32   %f671, %f387, %f671;\n"
    "  mul.f32   %f670, %f387, %f670;\n"
    "  mul.f32   %f669, %f385, %f669;\n"
    "  mul.f32   %f668, %f385, %f668;\n"
    "  mul.f32   %f667, %f387, %f667;\n"
    "  mul.f32   %f666, %f387, %f666;\n"
    "  mul.f32   %f665, %f385, %f665;\n"
    "  mul.f32   %f664, %f385, %f664;\n"
    "  mul.f32   %f663, %f387, %f663;\n"
    "  mul.f32   %f662, %f387, %f662;\n"
    "  mul.f32   %f661, %f385, %f661;\n"
    "  mul.f32   %f660, %f385, %f660;\n"
    "  mul.f32   %f659, %f387, %f659;\n"
    "  mul.f32   %f658, %f387, %f658;\n"
    "  mul.f32   %f682, %f385, %f682;\n"
    "  mul.f32   %f683, %f385, %f683;\n"
    "  mul.f32   %f684, %f387, %f684;\n"
    "  mul.f32   %f685, %f387, %f685;\n"
    "  mul.f32   %f686, %f385, %f686;\n"
    "  mul.f32   %f687, %f385, %f687;\n"
    "  mul.f32   %f688, %f387, %f688;\n"
    "  mul.f32   %f689, %f387, %f689;\n"
    "  sub.f32   %f575, %f312, %f379;\n"
    "  mul.f32   %f390, %f1, %f575;\n"
    "  ex2.approx.ftz.f32 %f389, %f390;\n"
    "  sub.f32   %f576, %f313, %f379;\n"
    "  mul.f32   %f392, %f1, %f576;\n"
    "  ex2.approx.ftz.f32 %f391, %f392;\n"
    "  sub.f32   %f577, %f318, %f382;\n"
    "  mul.f32   %f394, %f1, %f577;\n"
    "  ex2.approx.ftz.f32 %f393, %f394;\n"
    "  sub.f32   %f578, %f319, %f382;\n"
    "  mul.f32   %f396, %f1, %f578;\n"
    "  ex2.approx.ftz.f32 %f395, %f396;\n"
    "  sub.f32   %f579, %f324, %f379;\n"
    "  mul.f32   %f398, %f1, %f579;\n"
    "  ex2.approx.ftz.f32 %f397, %f398;\n"
    "  sub.f32   %f580, %f325, %f379;\n"
    "  mul.f32   %f400, %f1, %f580;\n"
    "  ex2.approx.ftz.f32 %f399, %f400;\n"
    "  sub.f32   %f581, %f330, %f382;\n"
    "  mul.f32   %f402, %f1, %f581;\n"
    "  ex2.approx.ftz.f32 %f401, %f402;\n"
    "  sub.f32   %f582, %f331, %f382;\n"
    "  mul.f32   %f404, %f1, %f582;\n"
    "  ex2.approx.ftz.f32 %f403, %f404;\n"
    "  add.f32   %f583, %f389, %f391;\n"
    "  add.f32   %f584, %f583, %f397;\n"
    "  add.f32   %f585, %f584, %f399;\n"
    "  add.f32   %f586, %f585, 0f00000000;\n"
    "  add.f32   %f587, %f393, %f395;\n"
    "  add.f32   %f588, %f587, %f401;\n"
    "  add.f32   %f589, %f588, %f403;\n"
    "  add.f32   %f590, %f589, 0f00000000;\n"
    "  cvt.rn.f16x2.f32 %r350, %f391, %f389;\n"
    "  cvt.rn.f16x2.f32 %r351, %f395, %f393;\n"
    "  cvt.rn.f16x2.f32 %r352, %f399, %f397;\n"
    "  cvt.rn.f16x2.f32 %r353, %f403, %f401;\n"
    "  sub.f32   %f591, %f336, %f379;\n"
    "  mul.f32   %f414, %f1, %f591;\n"
    "  ex2.approx.ftz.f32 %f413, %f414;\n"
    "  sub.f32   %f592, %f337, %f379;\n"
    "  mul.f32   %f416, %f1, %f592;\n"
    "  ex2.approx.ftz.f32 %f415, %f416;\n"
    "  sub.f32   %f593, %f342, %f382;\n"
    "  mul.f32   %f418, %f1, %f593;\n"
    "  ex2.approx.ftz.f32 %f417, %f418;\n"
    "  sub.f32   %f594, %f343, %f382;\n"
    "  mul.f32   %f420, %f1, %f594;\n"
    "  ex2.approx.ftz.f32 %f419, %f420;\n"
    "  sub.f32   %f595, %f348, %f379;\n"
    "  mul.f32   %f422, %f1, %f595;\n"
    "  ex2.approx.ftz.f32 %f421, %f422;\n"
    "  sub.f32   %f596, %f349, %f379;\n"
    "  mul.f32   %f424, %f1, %f596;\n"
    "  ex2.approx.ftz.f32 %f423, %f424;\n"
    "  sub.f32   %f597, %f354, %f382;\n"
    "  mul.f32   %f426, %f1, %f597;\n"
    "  ex2.approx.ftz.f32 %f425, %f426;\n"
    "  sub.f32   %f598, %f355, %f382;\n"
    "  mul.f32   %f428, %f1, %f598;\n"
    "  ex2.approx.ftz.f32 %f427, %f428;\n"
    "  add.f32   %f599, %f413, %f415;\n"
    "  add.f32   %f600, %f599, %f421;\n"
    "  add.f32   %f601, %f600, %f423;\n"
    "  add.f32   %f438, %f586, %f601;\n"
    "  add.f32   %f602, %f417, %f419;\n"
    "  add.f32   %f603, %f602, %f425;\n"
    "  add.f32   %f604, %f603, %f427;\n"
    "  add.f32   %f442, %f590, %f604;\n"
    "  cvt.rn.f16x2.f32 %r354, %f415, %f413;\n"
    "  cvt.rn.f16x2.f32 %r355, %f419, %f417;\n"
    "  cvt.rn.f16x2.f32 %r356, %f423, %f421;\n"
    "  cvt.rn.f16x2.f32 %r357, %f427, %f425;\n"
    "  shfl.sync.bfly.b32 %f437, %f438, %r360, 31, -1;\n"
    "  add.f32   %f440, %f438, %f437;\n"
    "  shfl.sync.bfly.b32 %f439, %f440, %r361, 31, -1;\n"
    "  add.f32   %f605, %f440, %f439;\n"
    "  fma.rn.f32   %f726, %f726, %f385, %f605;\n"
    "  shfl.sync.bfly.b32 %f441, %f442, %r360, 31, -1;\n"
    "  add.f32   %f444, %f442, %f441;\n"
    "  shfl.sync.bfly.b32 %f443, %f444, %r361, 31, -1;\n"
    "  add.f32   %f606, %f444, %f443;\n"
    "  fma.rn.f32   %f727, %f727, %f387, %f606;\n"
    "  mov.u32   %r536, _ZZ24whisper_enc_attn_f16_d64PKtS0_S0_PtjjfE2sV;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r536;\n"
    "    cvta.shared.u64   %rd126, %tmp; }\n"
    "  add.s64   %rd127, %rd126, %rd108;\n"
    "  add.s64   %rd91, %rd127, %rd128;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd91; cvt.u32.u64 %r362, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r363, %r364}, [%r362];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f681, %f680, %f679, %f678}, {%r350, %r351, %r352, %r353}, {%r363, %r364}, {%f681, %f680, %f679, %f678};\n"
    "  add.s64   %rd92, %rd91, 16;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd92; cvt.u32.u64 %r372, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r373, %r374}, [%r372];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f677, %f676, %f675, %f674}, {%r350, %r351, %r352, %r353}, {%r373, %r374}, {%f677, %f676, %f675, %f674};\n"
    "  add.s64   %rd93, %rd91, 32;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd93; cvt.u32.u64 %r382, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r383, %r384}, [%r382];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f673, %f672, %f671, %f670}, {%r350, %r351, %r352, %r353}, {%r383, %r384}, {%f673, %f672, %f671, %f670};\n"
    "  add.s64   %rd94, %rd91, 48;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd94; cvt.u32.u64 %r392, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r393, %r394}, [%r392];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f669, %f668, %f667, %f666}, {%r350, %r351, %r352, %r353}, {%r393, %r394}, {%f669, %f668, %f667, %f666};\n"
    "  add.s64   %rd95, %rd91, 64;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd95; cvt.u32.u64 %r402, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r403, %r404}, [%r402];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f665, %f664, %f663, %f662}, {%r350, %r351, %r352, %r353}, {%r403, %r404}, {%f665, %f664, %f663, %f662};\n"
    "  add.s64   %rd96, %rd91, 80;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd96; cvt.u32.u64 %r412, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r413, %r414}, [%r412];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f661, %f660, %f659, %f658}, {%r350, %r351, %r352, %r353}, {%r413, %r414}, {%f661, %f660, %f659, %f658};\n"
    "  add.s64   %rd97, %rd91, 96;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd97; cvt.u32.u64 %r422, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r423, %r424}, [%r422];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f682, %f683, %f684, %f685}, {%r350, %r351, %r352, %r353}, {%r423, %r424}, {%f682, %f683, %f684, %f685};\n"
    "  add.s64   %rd98, %rd91, 112;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd98; cvt.u32.u64 %r432, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r433, %r434}, [%r432];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f686, %f687, %f688, %f689}, {%r350, %r351, %r352, %r353}, {%r433, %r434}, {%f686, %f687, %f688, %f689};\n"
    "  add.s64   %rd99, %rd91, 2304;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd99; cvt.u32.u64 %r442, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r443, %r444}, [%r442];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f681, %f680, %f679, %f678}, {%r354, %r355, %r356, %r357}, {%r443, %r444}, {%f681, %f680, %f679, %f678};\n"
    "  add.s64   %rd100, %rd91, 2320;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd100; cvt.u32.u64 %r452, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r453, %r454}, [%r452];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f677, %f676, %f675, %f674}, {%r354, %r355, %r356, %r357}, {%r453, %r454}, {%f677, %f676, %f675, %f674};\n"
    "  add.s64   %rd101, %rd91, 2336;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd101; cvt.u32.u64 %r462, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r463, %r464}, [%r462];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f673, %f672, %f671, %f670}, {%r354, %r355, %r356, %r357}, {%r463, %r464}, {%f673, %f672, %f671, %f670};\n"
    "  add.s64   %rd102, %rd91, 2352;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd102; cvt.u32.u64 %r472, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r473, %r474}, [%r472];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f669, %f668, %f667, %f666}, {%r354, %r355, %r356, %r357}, {%r473, %r474}, {%f669, %f668, %f667, %f666};\n"
    "  add.s64   %rd103, %rd91, 2368;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd103; cvt.u32.u64 %r482, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r483, %r484}, [%r482];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f665, %f664, %f663, %f662}, {%r354, %r355, %r356, %r357}, {%r483, %r484}, {%f665, %f664, %f663, %f662};\n"
    "  add.s64   %rd104, %rd91, 2384;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd104; cvt.u32.u64 %r492, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r493, %r494}, [%r492];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f661, %f660, %f659, %f658}, {%r354, %r355, %r356, %r357}, {%r493, %r494}, {%f661, %f660, %f659, %f658};\n"
    "  add.s64   %rd105, %rd91, 2400;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd105; cvt.u32.u64 %r502, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r503, %r504}, [%r502];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f682, %f683, %f684, %f685}, {%r354, %r355, %r356, %r357}, {%r503, %r504}, {%f682, %f683, %f684, %f685};\n"
    "  add.s64   %rd106, %rd91, 2416;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd106; cvt.u32.u64 %r512, t; }\n"
    "  ldmatrix.sync.aligned.m8n8.x2.trans.shared.b16 {%r513, %r514}, [%r512];\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32 {%f686, %f687, %f688, %f689}, {%r354, %r355, %r356, %r357}, {%r513, %r514}, {%f686, %f687, %f688, %f689};\n"
    "  bar.sync 0;\n"
    "  mov.u32   %r577, %r167;\n"
    "  mov.f32   %f691, %f379;\n"
    "  mov.f32   %f692, %f382;\n"
    "  @%p10 bra   $L__BB12_17;\n"
    "$L__BB12_24:\n"
    "  mov.f32   %f728, 0f00000000;\n"
    "  setp.leu.f32   %p21, %f726, 0f00000000;\n"
    "  @%p21 bra   $L__BB12_26;\n"
    "  rcp.rn.f32   %f728, %f726;\n"
    "$L__BB12_26:\n"
    "  setp.leu.f32   %p22, %f727, 0f00000000;\n"
    "  mov.f32   %f729, 0f00000000;\n"
    "  @%p22 bra   $L__BB12_28;\n"
    "  rcp.rn.f32   %f729, %f727;\n"
    "$L__BB12_28:\n"
    "  mul.wide.u32   %rd140, %r57, %r59;\n"
    "  shl.b64   %rd139, %rd140, 6;\n"
    "  ld.param.u64   %rd138, [whisper_enc_attn_f16_d64_param_3];\n"
    "  shr.u32   %r567, %r61, 1;\n"
    "  and.b32    %r566, %r567, 2147483632;\n"
    "  add.s32   %r537, %r566, %r3;\n"
    "  and.b32    %r538, %r61, 31;\n"
    "  shr.u32   %r539, %r538, 2;\n"
    "  add.s32   %r540, %r537, %r539;\n"
    "  add.s32   %r56, %r540, 8;\n"
    "  setp.lt.u32   %p23, %r540, %r57;\n"
    "  mul.wide.u32   %rd129, %r540, 64;\n"
    "  add.s64   %rd26, %rd129, %rd139;\n"
    "  mul.wide.u32   %rd130, %r56, 64;\n"
    "  add.s64   %rd131, %rd130, %rd139;\n"
    "  shl.b32   %r541, %r5, 1;\n"
    "  cvt.u64.u32   %rd27, %r541;\n"
    "  add.s64   %rd132, %rd131, %rd27;\n"
    "  cvta.to.global.u64   %rd133, %rd138;\n"
    "  shl.b64   %rd134, %rd132, 1;\n"
    "  add.s64   %rd28, %rd133, %rd134;\n"
    "  @%p23 bra   $L__BB12_31;\n"
    "  bra.uni   $L__BB12_29;\n"
    "$L__BB12_31:\n"
    "  setp.ge.u32   %p25, %r56, %r57;\n"
    "  mul.f32   %f625, %f728, %f680;\n"
    "  mul.f32   %f626, %f728, %f681;\n"
    "  cvt.rn.f16x2.f32 %r550, %f625, %f626;\n"
    "  add.s64   %rd136, %rd26, %rd27;\n"
    "  shl.b64   %rd137, %rd136, 1;\n"
    "  add.s64   %rd29, %rd133, %rd137;\n"
    "  st.global.u32   [%rd29], %r550;\n"
    "  @%p25 bra   $L__BB12_33;\n"
    "  mul.f32   %f628, %f729, %f679;\n"
    "  mul.f32   %f627, %f729, %f678;\n"
    "  cvt.rn.f16x2.f32 %r551, %f627, %f628;\n"
    "  st.global.u32   [%rd28], %r551;\n"
    "$L__BB12_33:\n"
    "  mul.f32   %f629, %f728, %f676;\n"
    "  mul.f32   %f630, %f728, %f677;\n"
    "  cvt.rn.f16x2.f32 %r552, %f629, %f630;\n"
    "  st.global.u32   [%rd29+16], %r552;\n"
    "  @%p25 bra   $L__BB12_35;\n"
    "  mul.f32   %f632, %f729, %f675;\n"
    "  mul.f32   %f631, %f729, %f674;\n"
    "  cvt.rn.f16x2.f32 %r553, %f631, %f632;\n"
    "  st.global.u32   [%rd28+16], %r553;\n"
    "$L__BB12_35:\n"
    "  mul.f32   %f633, %f728, %f672;\n"
    "  mul.f32   %f634, %f728, %f673;\n"
    "  cvt.rn.f16x2.f32 %r554, %f633, %f634;\n"
    "  st.global.u32   [%rd29+32], %r554;\n"
    "  @%p25 bra   $L__BB12_37;\n"
    "  mul.f32   %f636, %f729, %f671;\n"
    "  mul.f32   %f635, %f729, %f670;\n"
    "  cvt.rn.f16x2.f32 %r555, %f635, %f636;\n"
    "  st.global.u32   [%rd28+32], %r555;\n"
    "$L__BB12_37:\n"
    "  mul.f32   %f637, %f728, %f668;\n"
    "  mul.f32   %f638, %f728, %f669;\n"
    "  cvt.rn.f16x2.f32 %r556, %f637, %f638;\n"
    "  st.global.u32   [%rd29+48], %r556;\n"
    "  @%p25 bra   $L__BB12_39;\n"
    "  mul.f32   %f640, %f729, %f667;\n"
    "  mul.f32   %f639, %f729, %f666;\n"
    "  cvt.rn.f16x2.f32 %r557, %f639, %f640;\n"
    "  st.global.u32   [%rd28+48], %r557;\n"
    "$L__BB12_39:\n"
    "  mul.f32   %f641, %f728, %f664;\n"
    "  mul.f32   %f642, %f728, %f665;\n"
    "  cvt.rn.f16x2.f32 %r558, %f641, %f642;\n"
    "  st.global.u32   [%rd29+64], %r558;\n"
    "  @%p25 bra   $L__BB12_41;\n"
    "  mul.f32   %f644, %f729, %f663;\n"
    "  mul.f32   %f643, %f729, %f662;\n"
    "  cvt.rn.f16x2.f32 %r559, %f643, %f644;\n"
    "  st.global.u32   [%rd28+64], %r559;\n"
    "$L__BB12_41:\n"
    "  mul.f32   %f645, %f728, %f660;\n"
    "  mul.f32   %f646, %f728, %f661;\n"
    "  cvt.rn.f16x2.f32 %r560, %f645, %f646;\n"
    "  st.global.u32   [%rd29+80], %r560;\n"
    "  @%p25 bra   $L__BB12_43;\n"
    "  mul.f32   %f648, %f729, %f659;\n"
    "  mul.f32   %f647, %f729, %f658;\n"
    "  cvt.rn.f16x2.f32 %r561, %f647, %f648;\n"
    "  st.global.u32   [%rd28+80], %r561;\n"
    "$L__BB12_43:\n"
    "  mul.f32   %f649, %f728, %f683;\n"
    "  mul.f32   %f650, %f728, %f682;\n"
    "  cvt.rn.f16x2.f32 %r562, %f649, %f650;\n"
    "  st.global.u32   [%rd29+96], %r562;\n"
    "  @%p25 bra   $L__BB12_45;\n"
    "  mul.f32   %f652, %f729, %f684;\n"
    "  mul.f32   %f651, %f729, %f685;\n"
    "  cvt.rn.f16x2.f32 %r563, %f651, %f652;\n"
    "  st.global.u32   [%rd28+96], %r563;\n"
    "$L__BB12_45:\n"
    "  mul.f32   %f653, %f728, %f687;\n"
    "  mul.f32   %f654, %f728, %f686;\n"
    "  cvt.rn.f16x2.f32 %r564, %f653, %f654;\n"
    "  st.global.u32   [%rd29+112], %r564;\n"
    "  @%p25 bra   $L__BB12_47;\n"
    "  mul.f32   %f656, %f729, %f688;\n"
    "  mul.f32   %f655, %f729, %f689;\n"
    "  cvt.rn.f16x2.f32 %r565, %f655, %f656;\n"
    "  st.global.u32   [%rd28+112], %r565;\n"
    "  bra.uni   $L__BB12_47;\n"
    "$L__BB12_29:\n"
    "  setp.ge.u32   %p24, %r56, %r57;\n"
    "  @%p24 bra   $L__BB12_47;\n"
    "  mul.f32   %f610, %f729, %f679;\n"
    "  mul.f32   %f609, %f729, %f678;\n"
    "  cvt.rn.f16x2.f32 %r542, %f609, %f610;\n"
    "  st.global.u32   [%rd28], %r542;\n"
    "  mul.f32   %f611, %f729, %f674;\n"
    "  mul.f32   %f612, %f729, %f675;\n"
    "  cvt.rn.f16x2.f32 %r543, %f611, %f612;\n"
    "  st.global.u32   [%rd28+16], %r543;\n"
    "  mul.f32   %f613, %f729, %f670;\n"
    "  mul.f32   %f614, %f729, %f671;\n"
    "  cvt.rn.f16x2.f32 %r544, %f613, %f614;\n"
    "  st.global.u32   [%rd28+32], %r544;\n"
    "  mul.f32   %f615, %f729, %f666;\n"
    "  mul.f32   %f616, %f729, %f667;\n"
    "  cvt.rn.f16x2.f32 %r545, %f615, %f616;\n"
    "  st.global.u32   [%rd28+48], %r545;\n"
    "  mul.f32   %f617, %f729, %f662;\n"
    "  mul.f32   %f618, %f729, %f663;\n"
    "  cvt.rn.f16x2.f32 %r546, %f617, %f618;\n"
    "  st.global.u32   [%rd28+64], %r546;\n"
    "  mul.f32   %f619, %f729, %f658;\n"
    "  mul.f32   %f620, %f729, %f659;\n"
    "  cvt.rn.f16x2.f32 %r547, %f619, %f620;\n"
    "  st.global.u32   [%rd28+80], %r547;\n"
    "  mul.f32   %f621, %f729, %f685;\n"
    "  mul.f32   %f622, %f729, %f684;\n"
    "  cvt.rn.f16x2.f32 %r548, %f621, %f622;\n"
    "  st.global.u32   [%rd28+96], %r548;\n"
    "  mul.f32   %f623, %f729, %f689;\n"
    "  mul.f32   %f624, %f729, %f688;\n"
    "  cvt.rn.f16x2.f32 %r549, %f623, %f624;\n"
    "  st.global.u32   [%rd28+112], %r549;\n"
    "$L__BB12_47:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_dec_embed_ln(\n"
    "  .param .u64 whisper_dec_embed_ln_param_0,\n"
    "  .param .u64 whisper_dec_embed_ln_param_1,\n"
    "  .param .u64 whisper_dec_embed_ln_param_2,\n"
    "  .param .u64 whisper_dec_embed_ln_param_3,\n"
    "  .param .u64 whisper_dec_embed_ln_param_4,\n"
    "  .param .u64 whisper_dec_embed_ln_param_5,\n"
    "  .param .u64 whisper_dec_embed_ln_param_6,\n"
    "  .param .u64 whisper_dec_embed_ln_param_7,\n"
    "  .param .u32 whisper_dec_embed_ln_param_8,\n"
    "  .param .u32 whisper_dec_embed_ln_param_9,\n"
    "  .param .u32 whisper_dec_embed_ln_param_10,\n"
    "  .param .u32 whisper_dec_embed_ln_param_11,\n"
    "  .param .f32 whisper_dec_embed_ln_param_12\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<18>;\n"
    "  .reg .b16   %rs<10>;\n"
    "  .reg .f32   %f<88>;\n"
    "  .reg .b32   %r<60>;\n"
    "  .reg .b64   %rd<48>;\n"
    "  .shared .align 4 .b8 _ZZ20whisper_dec_embed_lnE5s_sum[32];\n"
    "  .shared .align 4 .b8 _ZZ20whisper_dec_embed_lnE4s_sq[32];\n"
    "  ld.param.u64   %rd12, [whisper_dec_embed_ln_param_0];\n"
    "  ld.param.u64   %rd13, [whisper_dec_embed_ln_param_1];\n"
    "  ld.param.u64   %rd14, [whisper_dec_embed_ln_param_2];\n"
    "  ld.param.u64   %rd15, [whisper_dec_embed_ln_param_3];\n"
    "  ld.param.u64   %rd16, [whisper_dec_embed_ln_param_4];\n"
    "  ld.param.u64   %rd17, [whisper_dec_embed_ln_param_5];\n"
    "  ld.param.u64   %rd19, [whisper_dec_embed_ln_param_6];\n"
    "  ld.param.u64   %rd18, [whisper_dec_embed_ln_param_7];\n"
    "  ld.param.u32   %r15, [whisper_dec_embed_ln_param_8];\n"
    "  ld.param.u32   %r11, [whisper_dec_embed_ln_param_9];\n"
    "  ld.param.u32   %r12, [whisper_dec_embed_ln_param_10];\n"
    "  ld.param.u32   %r13, [whisper_dec_embed_ln_param_11];\n"
    "  ld.param.f32   %f17, [whisper_dec_embed_ln_param_12];\n"
    "  cvta.to.global.u64   %rd1, %rd19;\n"
    "  mov.u32 %r14, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r14, %r15;\n"
    "  @%p1 bra   $L__BB13_24;\n"
    "  mov.u32 %r59, %tid.x;\n"
    "  and.b32    %r3, %r59, 31;\n"
    "  shr.u32   %r4, %r59, 5;\n"
    "  cvt.u64.u32   %rd2, %r14;\n"
    "  cvt.u64.u32   %rd3, %r11;\n"
    "  mul.wide.u32   %rd4, %r14, %r11;\n"
    "  setp.ge.u32   %p2, %r59, %r11;\n"
    "  mov.f32   %f83, 0f00000000;\n"
    "  @%p2 bra   $L__BB13_4;\n"
    "  cvta.to.global.u64   %rd20, %rd12;\n"
    "  shl.b64   %rd21, %rd2, 2;\n"
    "  add.s64   %rd22, %rd20, %rd21;\n"
    "  ld.global.u32   %r17, [%rd22];\n"
    "  max.s32   %r18, %r17, 0;\n"
    "  cvta.to.global.u64   %rd23, %rd13;\n"
    "  ld.global.u32   %r19, [%rd23];\n"
    "  max.s32   %r20, %r19, 0;\n"
    "  cvta.to.global.u64   %rd5, %rd15;\n"
    "  cvta.to.global.u64   %rd6, %rd14;\n"
    "  add.s32   %r21, %r13, -1;\n"
    "  setp.lt.u32   %p3, %r20, %r13;\n"
    "  selp.b32   %r22, %r20, %r21, %p3;\n"
    "  cvt.u64.u32   %rd24, %r22;\n"
    "  mul.lo.s64   %rd7, %rd24, %rd3;\n"
    "  add.s32   %r23, %r12, -1;\n"
    "  setp.lt.u32   %p4, %r18, %r12;\n"
    "  selp.b32   %r24, %r18, %r23, %p4;\n"
    "  cvt.u64.u32   %rd25, %r24;\n"
    "  mul.lo.s64   %rd8, %rd25, %rd3;\n"
    "  mov.f32   %f83, 0f00000000;\n"
    "  mov.u32   %r57, %r59;\n"
    "$L__BB13_3:\n"
    "  cvt.u64.u32   %rd26, %r57;\n"
    "  add.s64   %rd27, %rd8, %rd26;\n"
    "  shl.b64   %rd28, %rd27, 1;\n"
    "  add.s64   %rd29, %rd6, %rd28;\n"
    "  ld.global.u16   %rs1, [%rd29];\n"
    "  cvt.f32.f16 %f20, %rs1;\n"
    "  add.s64   %rd30, %rd7, %rd26;\n"
    "  shl.b64   %rd31, %rd30, 1;\n"
    "  add.s64   %rd32, %rd5, %rd31;\n"
    "  ld.global.u16   %rs2, [%rd32];\n"
    "  cvt.f32.f16 %f21, %rs2;\n"
    "  add.f32   %f22, %f20, %f21;\n"
    "  cvt.rn.f16.f32 %rs3, %f22;\n"
    "  add.s64   %rd33, %rd4, %rd26;\n"
    "  shl.b64   %rd34, %rd33, 1;\n"
    "  add.s64   %rd35, %rd1, %rd34;\n"
    "  st.global.u16   [%rd35], %rs3;\n"
    "  cvt.f32.f16 %f23, %rs3;\n"
    "  add.f32   %f83, %f83, %f23;\n"
    "  add.s32   %r57, %r57, 256;\n"
    "  setp.lt.u32   %p5, %r57, %r11;\n"
    "  @%p5 bra   $L__BB13_3;\n"
    "$L__BB13_4:\n"
    "  mov.u32   %r25, 16;\n"
    "  shfl.sync.bfly.b32 %f24, %f83, %r25, 31, -1;\n"
    "  add.f32   %f27, %f83, %f24;\n"
    "  mov.u32   %r26, 8;\n"
    "  shfl.sync.bfly.b32 %f26, %f27, %r26, 31, -1;\n"
    "  add.f32   %f29, %f27, %f26;\n"
    "  mov.u32   %r27, 4;\n"
    "  shfl.sync.bfly.b32 %f28, %f29, %r27, 31, -1;\n"
    "  add.f32   %f31, %f29, %f28;\n"
    "  mov.u32   %r28, 2;\n"
    "  shfl.sync.bfly.b32 %f30, %f31, %r28, 31, -1;\n"
    "  add.f32   %f33, %f31, %f30;\n"
    "  mov.u32   %r29, 1;\n"
    "  shfl.sync.bfly.b32 %f32, %f33, %r29, 31, -1;\n"
    "  add.f32   %f4, %f33, %f32;\n"
    "  setp.ne.s32   %p6, %r3, 0;\n"
    "  @%p6 bra   $L__BB13_6;\n"
    "  shl.b32   %r30, %r4, 2;\n"
    "  mov.u32   %r31, _ZZ20whisper_dec_embed_lnE5s_sum;\n"
    "  add.s32   %r32, %r31, %r30;\n"
    "  st.shared.f32   [%r32], %f4;\n"
    "$L__BB13_6:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p7, %r4, 0;\n"
    "  @%p7 bra   $L__BB13_11;\n"
    "  setp.gt.u32   %p8, %r3, 7;\n"
    "  mov.f32   %f84, 0f00000000;\n"
    "  @%p8 bra   $L__BB13_9;\n"
    "  shl.b32   %r33, %r3, 2;\n"
    "  mov.u32   %r34, _ZZ20whisper_dec_embed_lnE5s_sum;\n"
    "  add.s32   %r35, %r34, %r33;\n"
    "  ld.shared.f32   %f84, [%r35];\n"
    "$L__BB13_9:\n"
    "  mov.u32   %r36, 16;\n"
    "  shfl.sync.bfly.b32 %f35, %f84, %r36, 31, -1;\n"
    "  add.f32   %f38, %f84, %f35;\n"
    "  mov.u32   %r37, 8;\n"
    "  shfl.sync.bfly.b32 %f37, %f38, %r37, 31, -1;\n"
    "  add.f32   %f40, %f38, %f37;\n"
    "  mov.u32   %r38, 4;\n"
    "  shfl.sync.bfly.b32 %f39, %f40, %r38, 31, -1;\n"
    "  add.f32   %f42, %f40, %f39;\n"
    "  mov.u32   %r39, 2;\n"
    "  shfl.sync.bfly.b32 %f41, %f42, %r39, 31, -1;\n"
    "  add.f32   %f44, %f42, %f41;\n"
    "  mov.u32   %r40, 1;\n"
    "  shfl.sync.bfly.b32 %f43, %f44, %r40, 31, -1;\n"
    "  add.f32   %f7, %f44, %f43;\n"
    "  @%p6 bra   $L__BB13_11;\n"
    "  cvt.rn.f32.u32   %f45, %r11;\n"
    "  div.rn.f32   %f46, %f7, %f45;\n"
    "  st.shared.f32   [_ZZ20whisper_dec_embed_lnE5s_sum], %f46;\n"
    "$L__BB13_11:\n"
    "  bar.sync 0;\n"
    "  mov.f32   %f86, 0f00000000;\n"
    "  ld.shared.f32   %f8, [_ZZ20whisper_dec_embed_lnE5s_sum];\n"
    "  @%p2 bra   $L__BB13_14;\n"
    "  mov.f32   %f86, 0f00000000;\n"
    "  mov.u32   %r58, %r59;\n"
    "$L__BB13_13:\n"
    "  cvt.u64.u32   %rd36, %r58;\n"
    "  add.s64   %rd37, %rd4, %rd36;\n"
    "  shl.b64   %rd38, %rd37, 1;\n"
    "  add.s64   %rd39, %rd1, %rd38;\n"
    "  ld.global.u16   %rs5, [%rd39];\n"
    "  cvt.f32.f16 %f49, %rs5;\n"
    "  sub.f32   %f50, %f49, %f8;\n"
    "  fma.rn.f32   %f86, %f50, %f50, %f86;\n"
    "  add.s32   %r58, %r58, 256;\n"
    "  setp.lt.u32   %p11, %r58, %r11;\n"
    "  @%p11 bra   $L__BB13_13;\n"
    "$L__BB13_14:\n"
    "  mov.u32   %r41, 16;\n"
    "  shfl.sync.bfly.b32 %f51, %f86, %r41, 31, -1;\n"
    "  add.f32   %f54, %f86, %f51;\n"
    "  mov.u32   %r42, 8;\n"
    "  shfl.sync.bfly.b32 %f53, %f54, %r42, 31, -1;\n"
    "  add.f32   %f56, %f54, %f53;\n"
    "  mov.u32   %r43, 4;\n"
    "  shfl.sync.bfly.b32 %f55, %f56, %r43, 31, -1;\n"
    "  add.f32   %f58, %f56, %f55;\n"
    "  mov.u32   %r44, 2;\n"
    "  shfl.sync.bfly.b32 %f57, %f58, %r44, 31, -1;\n"
    "  add.f32   %f60, %f58, %f57;\n"
    "  mov.u32   %r45, 1;\n"
    "  shfl.sync.bfly.b32 %f59, %f60, %r45, 31, -1;\n"
    "  add.f32   %f12, %f60, %f59;\n"
    "  @%p6 bra   $L__BB13_16;\n"
    "  shl.b32   %r46, %r4, 2;\n"
    "  mov.u32   %r47, _ZZ20whisper_dec_embed_lnE4s_sq;\n"
    "  add.s32   %r48, %r47, %r46;\n"
    "  st.shared.f32   [%r48], %f12;\n"
    "$L__BB13_16:\n"
    "  bar.sync 0;\n"
    "  @%p7 bra   $L__BB13_21;\n"
    "  setp.gt.u32   %p14, %r3, 7;\n"
    "  mov.f32   %f87, 0f00000000;\n"
    "  @%p14 bra   $L__BB13_19;\n"
    "  shl.b32   %r49, %r3, 2;\n"
    "  mov.u32   %r50, _ZZ20whisper_dec_embed_lnE4s_sq;\n"
    "  add.s32   %r51, %r50, %r49;\n"
    "  ld.shared.f32   %f87, [%r51];\n"
    "$L__BB13_19:\n"
    "  mov.u32   %r52, 16;\n"
    "  shfl.sync.bfly.b32 %f62, %f87, %r52, 31, -1;\n"
    "  add.f32   %f65, %f87, %f62;\n"
    "  mov.u32   %r53, 8;\n"
    "  shfl.sync.bfly.b32 %f64, %f65, %r53, 31, -1;\n"
    "  add.f32   %f67, %f65, %f64;\n"
    "  mov.u32   %r54, 4;\n"
    "  shfl.sync.bfly.b32 %f66, %f67, %r54, 31, -1;\n"
    "  add.f32   %f69, %f67, %f66;\n"
    "  mov.u32   %r55, 2;\n"
    "  shfl.sync.bfly.b32 %f68, %f69, %r55, 31, -1;\n"
    "  add.f32   %f71, %f69, %f68;\n"
    "  mov.u32   %r56, 1;\n"
    "  shfl.sync.bfly.b32 %f70, %f71, %r56, 31, -1;\n"
    "  add.f32   %f15, %f71, %f70;\n"
    "  @%p6 bra   $L__BB13_21;\n"
    "  cvt.rn.f32.u32   %f72, %r11;\n"
    "  div.rn.f32   %f73, %f15, %f72;\n"
    "  add.f32   %f74, %f73, %f17;\n"
    "  rsqrt.approx.f32   %f75, %f74;\n"
    "  st.shared.f32   [_ZZ20whisper_dec_embed_lnE4s_sq], %f75;\n"
    "$L__BB13_21:\n"
    "  bar.sync 0;\n"
    "  @%p2 bra   $L__BB13_24;\n"
    "  ld.shared.f32   %f16, [_ZZ20whisper_dec_embed_lnE4s_sq];\n"
    "  cvta.to.global.u64   %rd9, %rd16;\n"
    "  cvta.to.global.u64   %rd10, %rd17;\n"
    "  cvta.to.global.u64   %rd11, %rd18;\n"
    "$L__BB13_23:\n"
    "  cvt.u64.u32   %rd40, %r59;\n"
    "  add.s64   %rd41, %rd4, %rd40;\n"
    "  shl.b64   %rd42, %rd41, 1;\n"
    "  add.s64   %rd43, %rd1, %rd42;\n"
    "  ld.global.u16   %rs6, [%rd43];\n"
    "  cvt.f32.f16 %f76, %rs6;\n"
    "  sub.f32   %f80, %f76, %f8;\n"
    "  mul.f32   %f81, %f16, %f80;\n"
    "  mul.wide.u32   %rd44, %r59, 2;\n"
    "  add.s64   %rd45, %rd9, %rd44;\n"
    "  ld.global.u16   %rs7, [%rd45];\n"
    "  cvt.f32.f16 %f77, %rs7;\n"
    "  add.s64   %rd46, %rd10, %rd44;\n"
    "  ld.global.u16   %rs8, [%rd46];\n"
    "  cvt.f32.f16 %f78, %rs8;\n"
    "  fma.rn.f32   %f79, %f81, %f77, %f78;\n"
    "  cvt.rn.f16.f32 %rs9, %f79;\n"
    "  add.s64   %rd47, %rd11, %rd42;\n"
    "  st.global.u16   [%rd47], %rs9;\n"
    "  add.s32   %r59, %r59, 256;\n"
    "  setp.lt.u32   %p17, %r59, %r11;\n"
    "  @%p17 bra   $L__BB13_23;\n"
    "$L__BB13_24:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_self_attn_decode_d64(\n"
    "  .param .u64 whisper_self_attn_decode_d64_param_0,\n"
    "  .param .u64 whisper_self_attn_decode_d64_param_1,\n"
    "  .param .u64 whisper_self_attn_decode_d64_param_2,\n"
    "  .param .u64 whisper_self_attn_decode_d64_param_3,\n"
    "  .param .u64 whisper_self_attn_decode_d64_param_4,\n"
    "  .param .u32 whisper_self_attn_decode_d64_param_5,\n"
    "  .param .u32 whisper_self_attn_decode_d64_param_6,\n"
    "  .param .u32 whisper_self_attn_decode_d64_param_7,\n"
    "  .param .f32 whisper_self_attn_decode_d64_param_8\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<27>;\n"
    "  .reg .b16   %rs<26>;\n"
    "  .reg .f32   %f<377>;\n"
    "  .reg .b32   %r<143>;\n"
    "  .reg .b64   %rd<58>;\n"
    "  .shared .align 4 .b8 _ZZ28whisper_self_attn_decode_d64E2sm[64];\n"
    "  .shared .align 4 .b8 _ZZ28whisper_self_attn_decode_d64E2sl[64];\n"
    "  .shared .align 4 .b8 _ZZ28whisper_self_attn_decode_d64E2so[4096];\n"
    "  ld.param.u64   %rd8, [whisper_self_attn_decode_d64_param_0];\n"
    "  ld.param.u64   %rd9, [whisper_self_attn_decode_d64_param_1];\n"
    "  ld.param.u64   %rd10, [whisper_self_attn_decode_d64_param_2];\n"
    "  ld.param.u64   %rd12, [whisper_self_attn_decode_d64_param_4];\n"
    "  ld.param.u32   %r14, [whisper_self_attn_decode_d64_param_5];\n"
    "  ld.param.u32   %r11, [whisper_self_attn_decode_d64_param_6];\n"
    "  ld.param.u32   %r12, [whisper_self_attn_decode_d64_param_7];\n"
    "  ld.param.f32   %f146, [whisper_self_attn_decode_d64_param_8];\n"
    "  mov.u32 %r13, %ctaid.x;\n"
    "  div.u32   %r2, %r13, %r11;\n"
    "  setp.ge.u32   %p1, %r2, %r14;\n"
    "  @%p1 bra   $L__BB14_46;\n"
    "  cvta.to.global.u64   %rd13, %rd12;\n"
    "  mov.u32 %r15, %tid.x;\n"
    "  shr.u32   %r142, %r15, 3;\n"
    "  and.b32    %r5, %r15, 7;\n"
    "  ld.global.u32   %r16, [%rd13];\n"
    "  setp.lt.s32   %p2, %r16, 0;\n"
    "  setp.lt.u32   %p3, %r16, %r12;\n"
    "  add.s32   %r17, %r12, -1;\n"
    "  selp.b32   %r18, %r16, %r17, %p3;\n"
    "  selp.b32   %r6, 0, %r18, %p2;\n"
    "  mul.wide.u32   %rd1, %r11, 64;\n"
    "  mul.wide.u32   %rd14, %r11, %r2;\n"
    "  mul.lo.s64   %rd15, %rd14, 192;\n"
    "  rem.u32   %r19, %r13, %r11;\n"
    "  cvt.u64.u32   %rd16, %r19;\n"
    "  mul.wide.u32   %rd17, %r19, 64;\n"
    "  add.s64   %rd18, %rd15, %rd17;\n"
    "  cvta.to.global.u64   %rd19, %rd8;\n"
    "  shl.b64   %rd20, %rd18, 1;\n"
    "  add.s64   %rd2, %rd19, %rd20;\n"
    "  shl.b64   %rd21, %rd1, 1;\n"
    "  add.s64   %rd3, %rd2, %rd21;\n"
    "  mul.wide.u32   %rd22, %r2, %r11;\n"
    "  add.s64   %rd4, %rd22, %rd16;\n"
    "  cvt.u64.u32   %rd23, %r12;\n"
    "  mul.lo.s64   %rd24, %rd23, %rd4;\n"
    "  cvta.to.global.u64   %rd25, %rd9;\n"
    "  shl.b64   %rd26, %rd24, 7;\n"
    "  add.s64   %rd5, %rd25, %rd26;\n"
    "  cvta.to.global.u64   %rd27, %rd10;\n"
    "  add.s64   %rd6, %rd27, %rd26;\n"
    "  setp.eq.s32   %p4, %r142, 0;\n"
    "  @%p4 bra   $L__BB14_4;\n"
    "  setp.ne.s32   %p5, %r142, 1;\n"
    "  @%p5 bra   $L__BB14_5;\n"
    "  mul.wide.u32   %rd28, %r6, 8;\n"
    "  cvt.u64.u32   %rd29, %r5;\n"
    "  or.b64    %rd30, %rd28, %rd29;\n"
    "  shl.b64   %rd31, %rd30, 4;\n"
    "  add.s64   %rd32, %rd6, %rd31;\n"
    "  add.s64   %rd34, %rd3, %rd21;\n"
    "  mul.wide.u32   %rd35, %r5, 16;\n"
    "  add.s64   %rd36, %rd34, %rd35;\n"
    "  ld.global.v4.u32   {%r20, %r21, %r22, %r23}, [%rd36];\n"
    "  st.global.v4.u32   [%rd32], {%r20, %r21, %r22, %r23};\n"
    "  bra.uni   $L__BB14_5;\n"
    "$L__BB14_4:\n"
    "  mul.wide.u32   %rd37, %r6, 8;\n"
    "  cvt.u64.u32   %rd38, %r5;\n"
    "  or.b64    %rd39, %rd37, %rd38;\n"
    "  shl.b64   %rd40, %rd39, 4;\n"
    "  add.s64   %rd41, %rd5, %rd40;\n"
    "  mul.wide.u32   %rd42, %r5, 16;\n"
    "  add.s64   %rd43, %rd3, %rd42;\n"
    "  ld.global.v4.u32   {%r28, %r29, %r30, %r31}, [%rd43];\n"
    "  st.global.v4.u32   [%rd41], {%r28, %r29, %r30, %r31};\n"
    "$L__BB14_5:\n"
    "  bar.sync 0;\n"
    "  cvt.u64.u32   %rd7, %r5;\n"
    "  mul.wide.u32   %rd44, %r5, 16;\n"
    "  add.s64   %rd45, %rd2, %rd44;\n"
    "  ld.global.v4.u32   {%r36, %r37, %r38, %r39}, [%rd45];\n"
    "  cvt.u16.u32   %rs1, %r36;\n"
    "  shr.u32   %r44, %r36, 16;\n"
    "  cvt.u16.u32   %rs2, %r44;\n"
    "  cvt.f32.f16 %f147, %rs1;\n"
    "  cvt.f32.f16 %f148, %rs2;\n"
    "  cvt.u16.u32   %rs3, %r37;\n"
    "  shr.u32   %r45, %r37, 16;\n"
    "  cvt.u16.u32   %rs4, %r45;\n"
    "  cvt.f32.f16 %f149, %rs3;\n"
    "  cvt.f32.f16 %f150, %rs4;\n"
    "  cvt.u16.u32   %rs5, %r38;\n"
    "  shr.u32   %r46, %r38, 16;\n"
    "  cvt.u16.u32   %rs6, %r46;\n"
    "  cvt.f32.f16 %f151, %rs5;\n"
    "  cvt.f32.f16 %f152, %rs6;\n"
    "  cvt.u16.u32   %rs7, %r39;\n"
    "  shr.u32   %r47, %r39, 16;\n"
    "  cvt.u16.u32   %rs8, %r47;\n"
    "  cvt.f32.f16 %f153, %rs7;\n"
    "  cvt.f32.f16 %f154, %rs8;\n"
    "  add.s32   %r7, %r6, 1;\n"
    "  setp.ge.u32   %p6, %r142, %r7;\n"
    "  mov.f32   %f334, 0f00000000;\n"
    "  mov.f32   %f342, 0fF149F2CA;\n"
    "  mov.f32   %f335, %f334;\n"
    "  mov.f32   %f336, %f334;\n"
    "  mov.f32   %f337, %f334;\n"
    "  mov.f32   %f338, %f334;\n"
    "  mov.f32   %f339, %f334;\n"
    "  mov.f32   %f340, %f334;\n"
    "  mov.f32   %f341, %f334;\n"
    "  mov.f32   %f343, %f334;\n"
    "  @%p6 bra   $L__BB14_8;\n"
    "  mul.f32   %f175, %f146, 0f3FB8AA3B;\n"
    "  and.b32    %r48, %r15, 24;\n"
    "  mov.u32   %r49, 255;\n"
    "  shl.b32   %r8, %r49, %r48;\n"
    "  mul.f32   %f9, %f175, %f154;\n"
    "  mul.f32   %f10, %f175, %f153;\n"
    "  mul.f32   %f11, %f175, %f152;\n"
    "  mul.f32   %f12, %f175, %f151;\n"
    "  mul.f32   %f13, %f175, %f150;\n"
    "  mul.f32   %f14, %f175, %f149;\n"
    "  mul.f32   %f15, %f175, %f148;\n"
    "  mul.f32   %f16, %f175, %f147;\n"
    "  mov.f32   %f333, 0fF149F2CA;\n"
    "  mov.f32   %f334, 0f00000000;\n"
    "$L__BB14_7:\n"
    "  mul.wide.u32   %rd46, %r142, 8;\n"
    "  or.b64    %rd47, %rd46, %rd7;\n"
    "  shl.b64   %rd48, %rd47, 4;\n"
    "  add.s64   %rd49, %rd5, %rd48;\n"
    "  ld.global.v4.u32   {%r56, %r57, %r58, %r59}, [%rd49];\n"
    "  mov.u32   %r54, 1;\n"
    "  mov.u32   %r52, 2;\n"
    "  add.s64   %rd50, %rd6, %rd48;\n"
    "  ld.global.v4.u32   {%r64, %r65, %r66, %r67}, [%rd50];\n"
    "  cvt.u16.u32   %rs9, %r56;\n"
    "  shr.u32   %r72, %r56, 16;\n"
    "  cvt.u16.u32   %rs10, %r72;\n"
    "  cvt.f32.f16 %f176, %rs9;\n"
    "  cvt.f32.f16 %f177, %rs10;\n"
    "  mul.f32   %f205, %f177, %f15;\n"
    "  fma.rn.f32   %f206, %f176, %f16, %f205;\n"
    "  add.f32   %f207, %f206, 0f00000000;\n"
    "  cvt.u16.u32   %rs11, %r57;\n"
    "  shr.u32   %r73, %r57, 16;\n"
    "  cvt.u16.u32   %rs12, %r73;\n"
    "  cvt.f32.f16 %f178, %rs11;\n"
    "  cvt.f32.f16 %f179, %rs12;\n"
    "  mul.f32   %f208, %f179, %f13;\n"
    "  fma.rn.f32   %f209, %f178, %f14, %f208;\n"
    "  add.f32   %f210, %f207, %f209;\n"
    "  cvt.u16.u32   %rs13, %r58;\n"
    "  shr.u32   %r74, %r58, 16;\n"
    "  cvt.u16.u32   %rs14, %r74;\n"
    "  cvt.f32.f16 %f180, %rs13;\n"
    "  cvt.f32.f16 %f181, %rs14;\n"
    "  mul.f32   %f211, %f181, %f11;\n"
    "  fma.rn.f32   %f212, %f180, %f12, %f211;\n"
    "  add.f32   %f213, %f210, %f212;\n"
    "  cvt.u16.u32   %rs15, %r59;\n"
    "  shr.u32   %r75, %r59, 16;\n"
    "  cvt.u16.u32   %rs16, %r75;\n"
    "  cvt.f32.f16 %f182, %rs15;\n"
    "  cvt.f32.f16 %f183, %rs16;\n"
    "  mul.f32   %f214, %f183, %f9;\n"
    "  fma.rn.f32   %f215, %f182, %f10, %f214;\n"
    "  add.f32   %f193, %f213, %f215;\n"
    "  cvt.u16.u32   %rs17, %r64;\n"
    "  shr.u32   %r76, %r64, 16;\n"
    "  cvt.u16.u32   %rs18, %r76;\n"
    "  cvt.f32.f16 %f184, %rs17;\n"
    "  cvt.f32.f16 %f185, %rs18;\n"
    "  cvt.u16.u32   %rs19, %r65;\n"
    "  shr.u32   %r77, %r65, 16;\n"
    "  cvt.u16.u32   %rs20, %r77;\n"
    "  cvt.f32.f16 %f186, %rs19;\n"
    "  cvt.f32.f16 %f187, %rs20;\n"
    "  cvt.u16.u32   %rs21, %r66;\n"
    "  shr.u32   %r78, %r66, 16;\n"
    "  cvt.u16.u32   %rs22, %r78;\n"
    "  cvt.f32.f16 %f188, %rs21;\n"
    "  cvt.f32.f16 %f189, %rs22;\n"
    "  cvt.u16.u32   %rs23, %r67;\n"
    "  shr.u32   %r79, %r67, 16;\n"
    "  cvt.u16.u32   %rs24, %r79;\n"
    "  cvt.f32.f16 %f190, %rs23;\n"
    "  cvt.f32.f16 %f191, %rs24;\n"
    "  mov.u32   %r50, 4;\n"
    "  shfl.sync.bfly.b32 %f192, %f193, %r50, 31, %r8;\n"
    "  add.f32   %f195, %f193, %f192;\n"
    "  shfl.sync.bfly.b32 %f194, %f195, %r52, 31, %r8;\n"
    "  add.f32   %f197, %f195, %f194;\n"
    "  shfl.sync.bfly.b32 %f196, %f197, %r54, 31, %r8;\n"
    "  add.f32   %f200, %f197, %f196;\n"
    "  max.f32 %f342, %f333, %f200;\n"
    "  sub.f32   %f202, %f333, %f342;\n"
    "  ex2.approx.ftz.f32 %f201, %f202;\n"
    "  sub.f32   %f204, %f200, %f342;\n"
    "  ex2.approx.ftz.f32 %f203, %f204;\n"
    "  mul.f32   %f216, %f203, %f184;\n"
    "  fma.rn.f32   %f341, %f201, %f341, %f216;\n"
    "  mul.f32   %f217, %f203, %f185;\n"
    "  fma.rn.f32   %f340, %f201, %f340, %f217;\n"
    "  mul.f32   %f218, %f203, %f186;\n"
    "  fma.rn.f32   %f339, %f201, %f339, %f218;\n"
    "  mul.f32   %f219, %f203, %f187;\n"
    "  fma.rn.f32   %f338, %f201, %f338, %f219;\n"
    "  mul.f32   %f220, %f203, %f188;\n"
    "  fma.rn.f32   %f337, %f201, %f337, %f220;\n"
    "  mul.f32   %f221, %f203, %f189;\n"
    "  fma.rn.f32   %f336, %f201, %f336, %f221;\n"
    "  mul.f32   %f222, %f203, %f190;\n"
    "  fma.rn.f32   %f335, %f201, %f335, %f222;\n"
    "  mul.f32   %f223, %f203, %f191;\n"
    "  fma.rn.f32   %f334, %f201, %f334, %f223;\n"
    "  fma.rn.f32   %f343, %f343, %f201, %f203;\n"
    "  add.s32   %r142, %r142, 16;\n"
    "  setp.lt.u32   %p7, %r142, %r7;\n"
    "  mov.f32   %f333, %f342;\n"
    "  @%p7 bra   $L__BB14_7;\n"
    "$L__BB14_8:\n"
    "  and.b32    %r140, %r15, 7;\n"
    "  setp.ne.s32   %p8, %r140, 0;\n"
    "  @%p8 bra   $L__BB14_10;\n"
    "  shr.u32   %r139, %r15, 3;\n"
    "  shl.b32   %r80, %r139, 2;\n"
    "  mov.u32   %r81, _ZZ28whisper_self_attn_decode_d64E2sm;\n"
    "  add.s32   %r82, %r81, %r80;\n"
    "  st.shared.f32   [%r82], %f342;\n"
    "  mov.u32   %r83, _ZZ28whisper_self_attn_decode_d64E2sl;\n"
    "  add.s32   %r84, %r83, %r80;\n"
    "  st.shared.f32   [%r84], %f343;\n"
    "$L__BB14_10:\n"
    "  and.b32    %r141, %r15, 7;\n"
    "  shr.u32   %r138, %r15, 3;\n"
    "  shl.b32   %r85, %r138, 8;\n"
    "  mov.u32   %r86, _ZZ28whisper_self_attn_decode_d64E2so;\n"
    "  add.s32   %r87, %r86, %r85;\n"
    "  shl.b32   %r88, %r141, 5;\n"
    "  add.s32   %r89, %r87, %r88;\n"
    "  st.shared.f32   [%r89], %f341;\n"
    "  st.shared.f32   [%r89+4], %f340;\n"
    "  st.shared.f32   [%r89+8], %f339;\n"
    "  st.shared.f32   [%r89+12], %f338;\n"
    "  st.shared.f32   [%r89+16], %f337;\n"
    "  st.shared.f32   [%r89+20], %f336;\n"
    "  st.shared.f32   [%r89+24], %f335;\n"
    "  st.shared.f32   [%r89+28], %f334;\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p9, %r15, 63;\n"
    "  @%p9 bra   $L__BB14_46;\n"
    "  ld.shared.f32   %f47, [_ZZ28whisper_self_attn_decode_d64E2sm];\n"
    "  mov.f32   %f225, 0fF149F2CA;\n"
    "  max.f32 %f224, %f225, %f47;\n"
    "  ld.shared.f32   %f48, [_ZZ28whisper_self_attn_decode_d64E2sm+4];\n"
    "  max.f32 %f227, %f224, %f48;\n"
    "  ld.shared.f32   %f49, [_ZZ28whisper_self_attn_decode_d64E2sm+8];\n"
    "  max.f32 %f230, %f227, %f49;\n"
    "  ld.shared.f32   %f50, [_ZZ28whisper_self_attn_decode_d64E2sm+12];\n"
    "  max.f32 %f233, %f230, %f50;\n"
    "  ld.shared.f32   %f51, [_ZZ28whisper_self_attn_decode_d64E2sm+16];\n"
    "  max.f32 %f236, %f233, %f51;\n"
    "  ld.shared.f32   %f52, [_ZZ28whisper_self_attn_decode_d64E2sm+20];\n"
    "  max.f32 %f239, %f236, %f52;\n"
    "  ld.shared.f32   %f53, [_ZZ28whisper_self_attn_decode_d64E2sm+24];\n"
    "  max.f32 %f242, %f239, %f53;\n"
    "  ld.shared.f32   %f54, [_ZZ28whisper_self_attn_decode_d64E2sm+28];\n"
    "  max.f32 %f245, %f242, %f54;\n"
    "  ld.shared.f32   %f55, [_ZZ28whisper_self_attn_decode_d64E2sm+32];\n"
    "  max.f32 %f248, %f245, %f55;\n"
    "  ld.shared.f32   %f56, [_ZZ28whisper_self_attn_decode_d64E2sm+36];\n"
    "  max.f32 %f251, %f248, %f56;\n"
    "  ld.shared.f32   %f57, [_ZZ28whisper_self_attn_decode_d64E2sm+40];\n"
    "  max.f32 %f254, %f251, %f57;\n"
    "  ld.shared.f32   %f58, [_ZZ28whisper_self_attn_decode_d64E2sm+44];\n"
    "  max.f32 %f257, %f254, %f58;\n"
    "  ld.shared.f32   %f59, [_ZZ28whisper_self_attn_decode_d64E2sm+48];\n"
    "  max.f32 %f260, %f257, %f59;\n"
    "  ld.shared.f32   %f60, [_ZZ28whisper_self_attn_decode_d64E2sm+52];\n"
    "  max.f32 %f263, %f260, %f60;\n"
    "  ld.shared.f32   %f61, [_ZZ28whisper_self_attn_decode_d64E2sm+56];\n"
    "  max.f32 %f266, %f263, %f61;\n"
    "  ld.shared.f32   %f62, [_ZZ28whisper_self_attn_decode_d64E2sm+60];\n"
    "  max.f32 %f269, %f266, %f62;\n"
    "  ld.shared.f32   %f64, [_ZZ28whisper_self_attn_decode_d64E2sl];\n"
    "  setp.leu.f32   %p10, %f64, 0f00000000;\n"
    "  mov.f32   %f346, 0f00000000;\n"
    "  mov.f32   %f347, %f346;\n"
    "  @%p10 bra   $L__BB14_13;\n"
    "  sub.f32   %f275, %f47, %f269;\n"
    "  ex2.approx.ftz.f32 %f274, %f275;\n"
    "  fma.rn.f32   %f346, %f274, %f64, 0f00000000;\n"
    "  shl.b32   %r90, %r15, 2;\n"
    "  add.s32   %r92, %r86, %r90;\n"
    "  ld.shared.f32   %f276, [%r92];\n"
    "  fma.rn.f32   %f347, %f274, %f276, 0f00000000;\n"
    "$L__BB14_13:\n"
    "  ld.shared.f32   %f69, [_ZZ28whisper_self_attn_decode_d64E2sl+4];\n"
    "  setp.leu.f32   %p11, %f69, 0f00000000;\n"
    "  @%p11 bra   $L__BB14_15;\n"
    "  sub.f32   %f278, %f48, %f269;\n"
    "  ex2.approx.ftz.f32 %f277, %f278;\n"
    "  fma.rn.f32   %f346, %f277, %f69, %f346;\n"
    "  shl.b32   %r93, %r15, 2;\n"
    "  add.s32   %r95, %r86, %r93;\n"
    "  ld.shared.f32   %f279, [%r95+256];\n"
    "  fma.rn.f32   %f347, %f277, %f279, %f347;\n"
    "$L__BB14_15:\n"
    "  ld.shared.f32   %f74, [_ZZ28whisper_self_attn_decode_d64E2sl+8];\n"
    "  setp.leu.f32   %p12, %f74, 0f00000000;\n"
    "  @%p12 bra   $L__BB14_17;\n"
    "  sub.f32   %f281, %f49, %f269;\n"
    "  ex2.approx.ftz.f32 %f280, %f281;\n"
    "  fma.rn.f32   %f346, %f280, %f74, %f346;\n"
    "  shl.b32   %r96, %r15, 2;\n"
    "  add.s32   %r98, %r86, %r96;\n"
    "  ld.shared.f32   %f282, [%r98+512];\n"
    "  fma.rn.f32   %f347, %f280, %f282, %f347;\n"
    "$L__BB14_17:\n"
    "  ld.shared.f32   %f79, [_ZZ28whisper_self_attn_decode_d64E2sl+12];\n"
    "  setp.leu.f32   %p13, %f79, 0f00000000;\n"
    "  @%p13 bra   $L__BB14_19;\n"
    "  sub.f32   %f284, %f50, %f269;\n"
    "  ex2.approx.ftz.f32 %f283, %f284;\n"
    "  fma.rn.f32   %f346, %f283, %f79, %f346;\n"
    "  shl.b32   %r99, %r15, 2;\n"
    "  add.s32   %r101, %r86, %r99;\n"
    "  ld.shared.f32   %f285, [%r101+768];\n"
    "  fma.rn.f32   %f347, %f283, %f285, %f347;\n"
    "$L__BB14_19:\n"
    "  ld.shared.f32   %f84, [_ZZ28whisper_self_attn_decode_d64E2sl+16];\n"
    "  setp.leu.f32   %p14, %f84, 0f00000000;\n"
    "  @%p14 bra   $L__BB14_21;\n"
    "  sub.f32   %f287, %f51, %f269;\n"
    "  ex2.approx.ftz.f32 %f286, %f287;\n"
    "  fma.rn.f32   %f346, %f286, %f84, %f346;\n"
    "  shl.b32   %r102, %r15, 2;\n"
    "  add.s32   %r104, %r86, %r102;\n"
    "  ld.shared.f32   %f288, [%r104+1024];\n"
    "  fma.rn.f32   %f347, %f286, %f288, %f347;\n"
    "$L__BB14_21:\n"
    "  ld.shared.f32   %f89, [_ZZ28whisper_self_attn_decode_d64E2sl+20];\n"
    "  setp.leu.f32   %p15, %f89, 0f00000000;\n"
    "  @%p15 bra   $L__BB14_23;\n"
    "  sub.f32   %f290, %f52, %f269;\n"
    "  ex2.approx.ftz.f32 %f289, %f290;\n"
    "  fma.rn.f32   %f346, %f289, %f89, %f346;\n"
    "  shl.b32   %r105, %r15, 2;\n"
    "  add.s32   %r107, %r86, %r105;\n"
    "  ld.shared.f32   %f291, [%r107+1280];\n"
    "  fma.rn.f32   %f347, %f289, %f291, %f347;\n"
    "$L__BB14_23:\n"
    "  ld.shared.f32   %f94, [_ZZ28whisper_self_attn_decode_d64E2sl+24];\n"
    "  setp.leu.f32   %p16, %f94, 0f00000000;\n"
    "  @%p16 bra   $L__BB14_25;\n"
    "  sub.f32   %f293, %f53, %f269;\n"
    "  ex2.approx.ftz.f32 %f292, %f293;\n"
    "  fma.rn.f32   %f346, %f292, %f94, %f346;\n"
    "  shl.b32   %r108, %r15, 2;\n"
    "  add.s32   %r110, %r86, %r108;\n"
    "  ld.shared.f32   %f294, [%r110+1536];\n"
    "  fma.rn.f32   %f347, %f292, %f294, %f347;\n"
    "$L__BB14_25:\n"
    "  ld.shared.f32   %f99, [_ZZ28whisper_self_attn_decode_d64E2sl+28];\n"
    "  setp.leu.f32   %p17, %f99, 0f00000000;\n"
    "  @%p17 bra   $L__BB14_27;\n"
    "  sub.f32   %f296, %f54, %f269;\n"
    "  ex2.approx.ftz.f32 %f295, %f296;\n"
    "  fma.rn.f32   %f346, %f295, %f99, %f346;\n"
    "  shl.b32   %r111, %r15, 2;\n"
    "  add.s32   %r113, %r86, %r111;\n"
    "  ld.shared.f32   %f297, [%r113+1792];\n"
    "  fma.rn.f32   %f347, %f295, %f297, %f347;\n"
    "$L__BB14_27:\n"
    "  ld.shared.f32   %f104, [_ZZ28whisper_self_attn_decode_d64E2sl+32];\n"
    "  setp.leu.f32   %p18, %f104, 0f00000000;\n"
    "  @%p18 bra   $L__BB14_29;\n"
    "  sub.f32   %f299, %f55, %f269;\n"
    "  ex2.approx.ftz.f32 %f298, %f299;\n"
    "  fma.rn.f32   %f346, %f298, %f104, %f346;\n"
    "  shl.b32   %r114, %r15, 2;\n"
    "  add.s32   %r116, %r86, %r114;\n"
    "  ld.shared.f32   %f300, [%r116+2048];\n"
    "  fma.rn.f32   %f347, %f298, %f300, %f347;\n"
    "$L__BB14_29:\n"
    "  ld.shared.f32   %f109, [_ZZ28whisper_self_attn_decode_d64E2sl+36];\n"
    "  setp.leu.f32   %p19, %f109, 0f00000000;\n"
    "  @%p19 bra   $L__BB14_31;\n"
    "  sub.f32   %f302, %f56, %f269;\n"
    "  ex2.approx.ftz.f32 %f301, %f302;\n"
    "  fma.rn.f32   %f346, %f301, %f109, %f346;\n"
    "  shl.b32   %r117, %r15, 2;\n"
    "  add.s32   %r119, %r86, %r117;\n"
    "  ld.shared.f32   %f303, [%r119+2304];\n"
    "  fma.rn.f32   %f347, %f301, %f303, %f347;\n"
    "$L__BB14_31:\n"
    "  ld.shared.f32   %f114, [_ZZ28whisper_self_attn_decode_d64E2sl+40];\n"
    "  setp.leu.f32   %p20, %f114, 0f00000000;\n"
    "  @%p20 bra   $L__BB14_33;\n"
    "  sub.f32   %f305, %f57, %f269;\n"
    "  ex2.approx.ftz.f32 %f304, %f305;\n"
    "  fma.rn.f32   %f346, %f304, %f114, %f346;\n"
    "  shl.b32   %r120, %r15, 2;\n"
    "  add.s32   %r122, %r86, %r120;\n"
    "  ld.shared.f32   %f306, [%r122+2560];\n"
    "  fma.rn.f32   %f347, %f304, %f306, %f347;\n"
    "$L__BB14_33:\n"
    "  ld.shared.f32   %f119, [_ZZ28whisper_self_attn_decode_d64E2sl+44];\n"
    "  setp.leu.f32   %p21, %f119, 0f00000000;\n"
    "  @%p21 bra   $L__BB14_35;\n"
    "  sub.f32   %f308, %f58, %f269;\n"
    "  ex2.approx.ftz.f32 %f307, %f308;\n"
    "  fma.rn.f32   %f346, %f307, %f119, %f346;\n"
    "  shl.b32   %r123, %r15, 2;\n"
    "  add.s32   %r125, %r86, %r123;\n"
    "  ld.shared.f32   %f309, [%r125+2816];\n"
    "  fma.rn.f32   %f347, %f307, %f309, %f347;\n"
    "$L__BB14_35:\n"
    "  ld.shared.f32   %f124, [_ZZ28whisper_self_attn_decode_d64E2sl+48];\n"
    "  setp.leu.f32   %p22, %f124, 0f00000000;\n"
    "  @%p22 bra   $L__BB14_37;\n"
    "  sub.f32   %f311, %f59, %f269;\n"
    "  ex2.approx.ftz.f32 %f310, %f311;\n"
    "  fma.rn.f32   %f346, %f310, %f124, %f346;\n"
    "  shl.b32   %r126, %r15, 2;\n"
    "  add.s32   %r128, %r86, %r126;\n"
    "  ld.shared.f32   %f312, [%r128+3072];\n"
    "  fma.rn.f32   %f347, %f310, %f312, %f347;\n"
    "$L__BB14_37:\n"
    "  ld.shared.f32   %f129, [_ZZ28whisper_self_attn_decode_d64E2sl+52];\n"
    "  setp.leu.f32   %p23, %f129, 0f00000000;\n"
    "  @%p23 bra   $L__BB14_39;\n"
    "  sub.f32   %f314, %f60, %f269;\n"
    "  ex2.approx.ftz.f32 %f313, %f314;\n"
    "  fma.rn.f32   %f346, %f313, %f129, %f346;\n"
    "  shl.b32   %r129, %r15, 2;\n"
    "  add.s32   %r131, %r86, %r129;\n"
    "  ld.shared.f32   %f315, [%r131+3328];\n"
    "  fma.rn.f32   %f347, %f313, %f315, %f347;\n"
    "$L__BB14_39:\n"
    "  ld.shared.f32   %f134, [_ZZ28whisper_self_attn_decode_d64E2sl+56];\n"
    "  setp.leu.f32   %p24, %f134, 0f00000000;\n"
    "  @%p24 bra   $L__BB14_41;\n"
    "  sub.f32   %f317, %f61, %f269;\n"
    "  ex2.approx.ftz.f32 %f316, %f317;\n"
    "  fma.rn.f32   %f346, %f316, %f134, %f346;\n"
    "  shl.b32   %r132, %r15, 2;\n"
    "  add.s32   %r134, %r86, %r132;\n"
    "  ld.shared.f32   %f318, [%r134+3584];\n"
    "  fma.rn.f32   %f347, %f316, %f318, %f347;\n"
    "$L__BB14_41:\n"
    "  ld.shared.f32   %f139, [_ZZ28whisper_self_attn_decode_d64E2sl+60];\n"
    "  setp.leu.f32   %p25, %f139, 0f00000000;\n"
    "  @%p25 bra   $L__BB14_43;\n"
    "  sub.f32   %f320, %f62, %f269;\n"
    "  ex2.approx.ftz.f32 %f319, %f320;\n"
    "  fma.rn.f32   %f346, %f319, %f139, %f346;\n"
    "  shl.b32   %r135, %r15, 2;\n"
    "  add.s32   %r137, %r86, %r135;\n"
    "  ld.shared.f32   %f321, [%r137+3840];\n"
    "  fma.rn.f32   %f347, %f319, %f321, %f347;\n"
    "$L__BB14_43:\n"
    "  setp.leu.f32   %p26, %f346, 0f00000000;\n"
    "  mov.f32   %f376, 0f00000000;\n"
    "  @%p26 bra   $L__BB14_45;\n"
    "  rcp.rn.f32   %f376, %f346;\n"
    "$L__BB14_45:\n"
    "  ld.param.u64   %rd57, [whisper_self_attn_decode_d64_param_3];\n"
    "  mul.f32   %f323, %f347, %f376;\n"
    "  cvt.rn.f16.f32 %rs25, %f323;\n"
    "  cvt.u64.u32   %rd51, %r15;\n"
    "  shl.b64   %rd52, %rd4, 6;\n"
    "  add.s64   %rd53, %rd52, %rd51;\n"
    "  cvta.to.global.u64   %rd54, %rd57;\n"
    "  shl.b64   %rd55, %rd53, 1;\n"
    "  add.s64   %rd56, %rd54, %rd55;\n"
    "  st.global.u16   [%rd56], %rs25;\n"
    "$L__BB14_46:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_cross_attn_splitk_d64(\n"
    "  .param .u64 whisper_cross_attn_splitk_d64_param_0,\n"
    "  .param .u64 whisper_cross_attn_splitk_d64_param_1,\n"
    "  .param .u64 whisper_cross_attn_splitk_d64_param_2,\n"
    "  .param .u64 whisper_cross_attn_splitk_d64_param_3,\n"
    "  .param .u64 whisper_cross_attn_splitk_d64_param_4,\n"
    "  .param .u32 whisper_cross_attn_splitk_d64_param_5,\n"
    "  .param .u32 whisper_cross_attn_splitk_d64_param_6,\n"
    "  .param .u32 whisper_cross_attn_splitk_d64_param_7,\n"
    "  .param .u32 whisper_cross_attn_splitk_d64_param_8,\n"
    "  .param .f32 whisper_cross_attn_splitk_d64_param_9\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<29>;\n"
    "  .reg .b16   %rs<26>;\n"
    "  .reg .f32   %f<378>;\n"
    "  .reg .b32   %r<132>;\n"
    "  .reg .b64   %rd<58>;\n"
    "  .shared .align 4 .b8 _ZZ29whisper_cross_attn_splitk_d64E2sm[64];\n"
    "  .shared .align 4 .b8 _ZZ29whisper_cross_attn_splitk_d64E2sl[64];\n"
    "  .shared .align 4 .b8 _ZZ29whisper_cross_attn_splitk_d64E2so[4096];\n"
    "  ld.param.u64   %rd19, [whisper_cross_attn_splitk_d64_param_0];\n"
    "  ld.param.u64   %rd20, [whisper_cross_attn_splitk_d64_param_1];\n"
    "  ld.param.u64   %rd21, [whisper_cross_attn_splitk_d64_param_2];\n"
    "  ld.param.u32   %r16, [whisper_cross_attn_splitk_d64_param_5];\n"
    "  ld.param.u32   %r11, [whisper_cross_attn_splitk_d64_param_6];\n"
    "  ld.param.u32   %r12, [whisper_cross_attn_splitk_d64_param_7];\n"
    "  ld.param.u32   %r13, [whisper_cross_attn_splitk_d64_param_8];\n"
    "  mov.u32 %r14, %ctaid.x;\n"
    "  mov.u32 %r15, %ctaid.y;\n"
    "  div.u32   %r3, %r14, %r11;\n"
    "  setp.ge.u32   %p1, %r3, %r16;\n"
    "  setp.ge.u32   %p2, %r15, %r13;\n"
    "  or.pred    %p3, %p2, %p1;\n"
    "  @%p3 bra   $L__BB15_52;\n"
    "  cvta.to.global.u64   %rd24, %rd19;\n"
    "  mov.u32 %r17, %tid.x;\n"
    "  and.b32    %r18, %r17, 7;\n"
    "  mul.wide.u32   %rd25, %r3, %r11;\n"
    "  rem.u32   %r19, %r14, %r11;\n"
    "  cvt.u64.u32   %rd26, %r19;\n"
    "  add.s64   %rd1, %rd25, %rd26;\n"
    "  shl.b64   %rd27, %rd1, 7;\n"
    "  add.s64   %rd28, %rd24, %rd27;\n"
    "  cvt.u64.u32   %rd3, %r18;\n"
    "  shl.b32   %r20, %r17, 4;\n"
    "  cvt.u64.u32   %rd29, %r20;\n"
    "  and.b64    %rd30, %rd29, 112;\n"
    "  add.s64   %rd31, %rd28, %rd30;\n"
    "  ld.global.v4.u32   {%r21, %r22, %r23, %r24}, [%rd31];\n"
    "  cvt.u16.u32   %rs1, %r21;\n"
    "  shr.u32   %r29, %r21, 16;\n"
    "  cvt.u16.u32   %rs2, %r29;\n"
    "  cvt.f32.f16 %f147, %rs1;\n"
    "  cvt.f32.f16 %f148, %rs2;\n"
    "  cvt.u16.u32   %rs3, %r22;\n"
    "  shr.u32   %r30, %r22, 16;\n"
    "  cvt.u16.u32   %rs4, %r30;\n"
    "  cvt.f32.f16 %f149, %rs3;\n"
    "  cvt.f32.f16 %f150, %rs4;\n"
    "  cvt.u16.u32   %rs5, %r23;\n"
    "  shr.u32   %r31, %r23, 16;\n"
    "  cvt.u16.u32   %rs6, %r31;\n"
    "  cvt.f32.f16 %f151, %rs5;\n"
    "  cvt.f32.f16 %f152, %rs6;\n"
    "  cvt.u16.u32   %rs7, %r24;\n"
    "  shr.u32   %r32, %r24, 16;\n"
    "  cvt.u16.u32   %rs8, %r32;\n"
    "  cvt.f32.f16 %f153, %rs7;\n"
    "  cvt.f32.f16 %f154, %rs8;\n"
    "  cvt.u64.u32   %rd4, %r12;\n"
    "  cvt.u64.u32   %rd5, %r15;\n"
    "  mul.wide.u32   %rd6, %r15, %r12;\n"
    "  cvt.u64.u32   %rd7, %r13;\n"
    "  and.b64    %rd32, %rd6, -4294967296;\n"
    "  setp.eq.s64   %p4, %rd32, 0;\n"
    "  @%p4 bra   $L__BB15_3;\n"
    "  div.u64   %rd56, %rd6, %rd7;\n"
    "  bra.uni   $L__BB15_4;\n"
    "$L__BB15_3:\n"
    "  cvt.u32.u64   %r33, %rd7;\n"
    "  cvt.u32.u64   %r34, %rd6;\n"
    "  div.u32   %r35, %r34, %r33;\n"
    "  cvt.u64.u32   %rd56, %r35;\n"
    "$L__BB15_4:\n"
    "  mul.lo.s64   %rd33, %rd4, %rd1;\n"
    "  shl.b64   %rd11, %rd33, 6;\n"
    "  add.s32   %r36, %r15, 1;\n"
    "  cvt.u64.u32   %rd34, %r36;\n"
    "  mul.lo.s64   %rd12, %rd34, %rd4;\n"
    "  and.b64    %rd35, %rd12, -4294967296;\n"
    "  setp.eq.s64   %p5, %rd35, 0;\n"
    "  @%p5 bra   $L__BB15_6;\n"
    "  div.u64   %rd57, %rd12, %rd7;\n"
    "  bra.uni   $L__BB15_7;\n"
    "$L__BB15_6:\n"
    "  cvt.u32.u64   %r37, %rd7;\n"
    "  cvt.u32.u64   %r38, %rd12;\n"
    "  div.u32   %r39, %r38, %r37;\n"
    "  cvt.u64.u32   %rd57, %r39;\n"
    "$L__BB15_7:\n"
    "  shr.u32   %r130, %r17, 3;\n"
    "  cvt.u32.u64   %r40, %rd56;\n"
    "  add.s32   %r131, %r130, %r40;\n"
    "  cvt.u32.u64   %r7, %rd57;\n"
    "  setp.ge.u32   %p6, %r131, %r7;\n"
    "  mov.f32   %f335, 0f00000000;\n"
    "  mov.f32   %f343, 0fF149F2CA;\n"
    "  mov.f32   %f336, %f335;\n"
    "  mov.f32   %f337, %f335;\n"
    "  mov.f32   %f338, %f335;\n"
    "  mov.f32   %f339, %f335;\n"
    "  mov.f32   %f340, %f335;\n"
    "  mov.f32   %f341, %f335;\n"
    "  mov.f32   %f342, %f335;\n"
    "  mov.f32   %f344, %f335;\n"
    "  @%p6 bra   $L__BB15_10;\n"
    "  ld.param.f32   %f324, [whisper_cross_attn_splitk_d64_param_9];\n"
    "  mul.f32   %f175, %f324, 0f3FB8AA3B;\n"
    "  and.b32    %r41, %r17, 24;\n"
    "  mov.u32   %r42, 255;\n"
    "  shl.b32   %r8, %r42, %r41;\n"
    "  shl.b64   %rd36, %rd11, 1;\n"
    "  add.s64   %rd16, %rd21, %rd36;\n"
    "  add.s64   %rd17, %rd20, %rd36;\n"
    "  mul.f32   %f9, %f175, %f154;\n"
    "  mul.f32   %f10, %f175, %f153;\n"
    "  mul.f32   %f11, %f175, %f152;\n"
    "  mul.f32   %f12, %f175, %f151;\n"
    "  mul.f32   %f13, %f175, %f150;\n"
    "  mul.f32   %f14, %f175, %f149;\n"
    "  mul.f32   %f15, %f175, %f148;\n"
    "  mul.f32   %f16, %f175, %f147;\n"
    "  mov.f32   %f334, 0fF149F2CA;\n"
    "  mov.f32   %f335, 0f00000000;\n"
    "$L__BB15_9:\n"
    "  mul.wide.u32   %rd39, %r131, 8;\n"
    "  or.b64    %rd40, %rd39, %rd3;\n"
    "  shl.b64   %rd41, %rd40, 4;\n"
    "  add.s64   %rd37, %rd17, %rd41;\n"
    "  ld.global.cs.v4.u32 {%r43, %r44, %r45, %r46}, [%rd37];\n"
    "  add.s64   %rd38, %rd16, %rd41;\n"
    "  ld.global.cs.v4.u32 {%r47, %r48, %r49, %r50}, [%rd38];\n"
    "  cvt.u16.u32   %rs9, %r43;\n"
    "  shr.u32   %r57, %r43, 16;\n"
    "  cvt.u16.u32   %rs10, %r57;\n"
    "  cvt.f32.f16 %f176, %rs9;\n"
    "  cvt.f32.f16 %f177, %rs10;\n"
    "  mul.f32   %f205, %f177, %f15;\n"
    "  fma.rn.f32   %f206, %f176, %f16, %f205;\n"
    "  add.f32   %f207, %f206, 0f00000000;\n"
    "  cvt.u16.u32   %rs11, %r44;\n"
    "  shr.u32   %r58, %r44, 16;\n"
    "  cvt.u16.u32   %rs12, %r58;\n"
    "  cvt.f32.f16 %f178, %rs11;\n"
    "  cvt.f32.f16 %f179, %rs12;\n"
    "  mul.f32   %f208, %f179, %f13;\n"
    "  fma.rn.f32   %f209, %f178, %f14, %f208;\n"
    "  add.f32   %f210, %f207, %f209;\n"
    "  cvt.u16.u32   %rs13, %r45;\n"
    "  shr.u32   %r59, %r45, 16;\n"
    "  cvt.u16.u32   %rs14, %r59;\n"
    "  cvt.f32.f16 %f180, %rs13;\n"
    "  cvt.f32.f16 %f181, %rs14;\n"
    "  mul.f32   %f211, %f181, %f11;\n"
    "  fma.rn.f32   %f212, %f180, %f12, %f211;\n"
    "  add.f32   %f213, %f210, %f212;\n"
    "  cvt.u16.u32   %rs15, %r46;\n"
    "  shr.u32   %r60, %r46, 16;\n"
    "  cvt.u16.u32   %rs16, %r60;\n"
    "  cvt.f32.f16 %f182, %rs15;\n"
    "  cvt.f32.f16 %f183, %rs16;\n"
    "  mul.f32   %f214, %f183, %f9;\n"
    "  fma.rn.f32   %f215, %f182, %f10, %f214;\n"
    "  add.f32   %f193, %f213, %f215;\n"
    "  cvt.u16.u32   %rs17, %r47;\n"
    "  shr.u32   %r61, %r47, 16;\n"
    "  cvt.u16.u32   %rs18, %r61;\n"
    "  cvt.f32.f16 %f184, %rs17;\n"
    "  cvt.f32.f16 %f185, %rs18;\n"
    "  cvt.u16.u32   %rs19, %r48;\n"
    "  shr.u32   %r62, %r48, 16;\n"
    "  cvt.u16.u32   %rs20, %r62;\n"
    "  cvt.f32.f16 %f186, %rs19;\n"
    "  cvt.f32.f16 %f187, %rs20;\n"
    "  cvt.u16.u32   %rs21, %r49;\n"
    "  shr.u32   %r63, %r49, 16;\n"
    "  cvt.u16.u32   %rs22, %r63;\n"
    "  cvt.f32.f16 %f188, %rs21;\n"
    "  cvt.f32.f16 %f189, %rs22;\n"
    "  cvt.u16.u32   %rs23, %r50;\n"
    "  shr.u32   %r64, %r50, 16;\n"
    "  cvt.u16.u32   %rs24, %r64;\n"
    "  cvt.f32.f16 %f190, %rs23;\n"
    "  cvt.f32.f16 %f191, %rs24;\n"
    "  mov.u32   %r51, 4;\n"
    "  shfl.sync.bfly.b32 %f192, %f193, %r51, 31, %r8;\n"
    "  add.f32   %f195, %f193, %f192;\n"
    "  mov.u32   %r53, 2;\n"
    "  shfl.sync.bfly.b32 %f194, %f195, %r53, 31, %r8;\n"
    "  add.f32   %f197, %f195, %f194;\n"
    "  mov.u32   %r55, 1;\n"
    "  shfl.sync.bfly.b32 %f196, %f197, %r55, 31, %r8;\n"
    "  add.f32   %f200, %f197, %f196;\n"
    "  max.f32 %f343, %f334, %f200;\n"
    "  sub.f32   %f202, %f334, %f343;\n"
    "  ex2.approx.ftz.f32 %f201, %f202;\n"
    "  sub.f32   %f204, %f200, %f343;\n"
    "  ex2.approx.ftz.f32 %f203, %f204;\n"
    "  mul.f32   %f216, %f203, %f184;\n"
    "  fma.rn.f32   %f342, %f201, %f342, %f216;\n"
    "  mul.f32   %f217, %f203, %f185;\n"
    "  fma.rn.f32   %f341, %f201, %f341, %f217;\n"
    "  mul.f32   %f218, %f203, %f186;\n"
    "  fma.rn.f32   %f340, %f201, %f340, %f218;\n"
    "  mul.f32   %f219, %f203, %f187;\n"
    "  fma.rn.f32   %f339, %f201, %f339, %f219;\n"
    "  mul.f32   %f220, %f203, %f188;\n"
    "  fma.rn.f32   %f338, %f201, %f338, %f220;\n"
    "  mul.f32   %f221, %f203, %f189;\n"
    "  fma.rn.f32   %f337, %f201, %f337, %f221;\n"
    "  mul.f32   %f222, %f203, %f190;\n"
    "  fma.rn.f32   %f336, %f201, %f336, %f222;\n"
    "  mul.f32   %f223, %f203, %f191;\n"
    "  fma.rn.f32   %f335, %f201, %f335, %f223;\n"
    "  fma.rn.f32   %f344, %f344, %f201, %f203;\n"
    "  add.s32   %r131, %r131, 16;\n"
    "  setp.lt.u32   %p7, %r131, %r7;\n"
    "  mov.f32   %f334, %f343;\n"
    "  @%p7 bra   $L__BB15_9;\n"
    "$L__BB15_10:\n"
    "  cvt.u32.u64   %r65, %rd3;\n"
    "  setp.ne.s32   %p8, %r65, 0;\n"
    "  @%p8 bra   $L__BB15_12;\n"
    "  shr.u32   %r129, %r17, 3;\n"
    "  shl.b32   %r66, %r129, 2;\n"
    "  mov.u32   %r67, _ZZ29whisper_cross_attn_splitk_d64E2sm;\n"
    "  add.s32   %r68, %r67, %r66;\n"
    "  st.shared.f32   [%r68], %f343;\n"
    "  mov.u32   %r69, _ZZ29whisper_cross_attn_splitk_d64E2sl;\n"
    "  add.s32   %r70, %r69, %r66;\n"
    "  st.shared.f32   [%r70], %f344;\n"
    "$L__BB15_12:\n"
    "  shr.u32   %r126, %r17, 3;\n"
    "  shl.b32   %r72, %r126, 8;\n"
    "  mov.u32   %r73, _ZZ29whisper_cross_attn_splitk_d64E2so;\n"
    "  add.s32   %r74, %r73, %r72;\n"
    "  shl.b32   %r75, %r65, 5;\n"
    "  add.s32   %r76, %r74, %r75;\n"
    "  st.shared.f32   [%r76], %f342;\n"
    "  st.shared.f32   [%r76+4], %f341;\n"
    "  st.shared.f32   [%r76+8], %f340;\n"
    "  st.shared.f32   [%r76+12], %f339;\n"
    "  st.shared.f32   [%r76+16], %f338;\n"
    "  st.shared.f32   [%r76+20], %f337;\n"
    "  st.shared.f32   [%r76+24], %f336;\n"
    "  st.shared.f32   [%r76+28], %f335;\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p9, %r17, 63;\n"
    "  @%p9 bra   $L__BB15_52;\n"
    "  ld.shared.f32   %f47, [_ZZ29whisper_cross_attn_splitk_d64E2sm];\n"
    "  mov.f32   %f225, 0fF149F2CA;\n"
    "  max.f32 %f224, %f225, %f47;\n"
    "  ld.shared.f32   %f48, [_ZZ29whisper_cross_attn_splitk_d64E2sm+4];\n"
    "  max.f32 %f227, %f224, %f48;\n"
    "  ld.shared.f32   %f49, [_ZZ29whisper_cross_attn_splitk_d64E2sm+8];\n"
    "  max.f32 %f230, %f227, %f49;\n"
    "  ld.shared.f32   %f50, [_ZZ29whisper_cross_attn_splitk_d64E2sm+12];\n"
    "  max.f32 %f233, %f230, %f50;\n"
    "  ld.shared.f32   %f51, [_ZZ29whisper_cross_attn_splitk_d64E2sm+16];\n"
    "  max.f32 %f236, %f233, %f51;\n"
    "  ld.shared.f32   %f52, [_ZZ29whisper_cross_attn_splitk_d64E2sm+20];\n"
    "  max.f32 %f239, %f236, %f52;\n"
    "  ld.shared.f32   %f53, [_ZZ29whisper_cross_attn_splitk_d64E2sm+24];\n"
    "  max.f32 %f242, %f239, %f53;\n"
    "  ld.shared.f32   %f54, [_ZZ29whisper_cross_attn_splitk_d64E2sm+28];\n"
    "  max.f32 %f245, %f242, %f54;\n"
    "  ld.shared.f32   %f55, [_ZZ29whisper_cross_attn_splitk_d64E2sm+32];\n"
    "  max.f32 %f248, %f245, %f55;\n"
    "  ld.shared.f32   %f56, [_ZZ29whisper_cross_attn_splitk_d64E2sm+36];\n"
    "  max.f32 %f251, %f248, %f56;\n"
    "  ld.shared.f32   %f57, [_ZZ29whisper_cross_attn_splitk_d64E2sm+40];\n"
    "  max.f32 %f254, %f251, %f57;\n"
    "  ld.shared.f32   %f58, [_ZZ29whisper_cross_attn_splitk_d64E2sm+44];\n"
    "  max.f32 %f257, %f254, %f58;\n"
    "  ld.shared.f32   %f59, [_ZZ29whisper_cross_attn_splitk_d64E2sm+48];\n"
    "  max.f32 %f260, %f257, %f59;\n"
    "  ld.shared.f32   %f60, [_ZZ29whisper_cross_attn_splitk_d64E2sm+52];\n"
    "  max.f32 %f263, %f260, %f60;\n"
    "  ld.shared.f32   %f61, [_ZZ29whisper_cross_attn_splitk_d64E2sm+56];\n"
    "  max.f32 %f266, %f263, %f61;\n"
    "  ld.shared.f32   %f62, [_ZZ29whisper_cross_attn_splitk_d64E2sm+60];\n"
    "  max.f32 %f269, %f266, %f62;\n"
    "  ld.shared.f32   %f64, [_ZZ29whisper_cross_attn_splitk_d64E2sl];\n"
    "  setp.leu.f32   %p10, %f64, 0f00000000;\n"
    "  mov.f32   %f347, 0f00000000;\n"
    "  mov.f32   %f348, %f347;\n"
    "  @%p10 bra   $L__BB15_15;\n"
    "  sub.f32   %f275, %f47, %f269;\n"
    "  ex2.approx.ftz.f32 %f274, %f275;\n"
    "  fma.rn.f32   %f347, %f274, %f64, 0f00000000;\n"
    "  shl.b32   %r77, %r17, 2;\n"
    "  add.s32   %r79, %r73, %r77;\n"
    "  ld.shared.f32   %f276, [%r79];\n"
    "  fma.rn.f32   %f348, %f274, %f276, 0f00000000;\n"
    "$L__BB15_15:\n"
    "  ld.shared.f32   %f69, [_ZZ29whisper_cross_attn_splitk_d64E2sl+4];\n"
    "  setp.leu.f32   %p11, %f69, 0f00000000;\n"
    "  @%p11 bra   $L__BB15_17;\n"
    "  sub.f32   %f278, %f48, %f269;\n"
    "  ex2.approx.ftz.f32 %f277, %f278;\n"
    "  fma.rn.f32   %f347, %f277, %f69, %f347;\n"
    "  shl.b32   %r80, %r17, 2;\n"
    "  add.s32   %r82, %r73, %r80;\n"
    "  ld.shared.f32   %f279, [%r82+256];\n"
    "  fma.rn.f32   %f348, %f277, %f279, %f348;\n"
    "$L__BB15_17:\n"
    "  ld.shared.f32   %f74, [_ZZ29whisper_cross_attn_splitk_d64E2sl+8];\n"
    "  setp.leu.f32   %p12, %f74, 0f00000000;\n"
    "  @%p12 bra   $L__BB15_19;\n"
    "  sub.f32   %f281, %f49, %f269;\n"
    "  ex2.approx.ftz.f32 %f280, %f281;\n"
    "  fma.rn.f32   %f347, %f280, %f74, %f347;\n"
    "  shl.b32   %r83, %r17, 2;\n"
    "  add.s32   %r85, %r73, %r83;\n"
    "  ld.shared.f32   %f282, [%r85+512];\n"
    "  fma.rn.f32   %f348, %f280, %f282, %f348;\n"
    "$L__BB15_19:\n"
    "  ld.shared.f32   %f79, [_ZZ29whisper_cross_attn_splitk_d64E2sl+12];\n"
    "  setp.leu.f32   %p13, %f79, 0f00000000;\n"
    "  @%p13 bra   $L__BB15_21;\n"
    "  sub.f32   %f284, %f50, %f269;\n"
    "  ex2.approx.ftz.f32 %f283, %f284;\n"
    "  fma.rn.f32   %f347, %f283, %f79, %f347;\n"
    "  shl.b32   %r86, %r17, 2;\n"
    "  add.s32   %r88, %r73, %r86;\n"
    "  ld.shared.f32   %f285, [%r88+768];\n"
    "  fma.rn.f32   %f348, %f283, %f285, %f348;\n"
    "$L__BB15_21:\n"
    "  ld.shared.f32   %f84, [_ZZ29whisper_cross_attn_splitk_d64E2sl+16];\n"
    "  setp.leu.f32   %p14, %f84, 0f00000000;\n"
    "  @%p14 bra   $L__BB15_23;\n"
    "  sub.f32   %f287, %f51, %f269;\n"
    "  ex2.approx.ftz.f32 %f286, %f287;\n"
    "  fma.rn.f32   %f347, %f286, %f84, %f347;\n"
    "  shl.b32   %r89, %r17, 2;\n"
    "  add.s32   %r91, %r73, %r89;\n"
    "  ld.shared.f32   %f288, [%r91+1024];\n"
    "  fma.rn.f32   %f348, %f286, %f288, %f348;\n"
    "$L__BB15_23:\n"
    "  ld.shared.f32   %f89, [_ZZ29whisper_cross_attn_splitk_d64E2sl+20];\n"
    "  setp.leu.f32   %p15, %f89, 0f00000000;\n"
    "  @%p15 bra   $L__BB15_25;\n"
    "  sub.f32   %f290, %f52, %f269;\n"
    "  ex2.approx.ftz.f32 %f289, %f290;\n"
    "  fma.rn.f32   %f347, %f289, %f89, %f347;\n"
    "  shl.b32   %r92, %r17, 2;\n"
    "  add.s32   %r94, %r73, %r92;\n"
    "  ld.shared.f32   %f291, [%r94+1280];\n"
    "  fma.rn.f32   %f348, %f289, %f291, %f348;\n"
    "$L__BB15_25:\n"
    "  ld.shared.f32   %f94, [_ZZ29whisper_cross_attn_splitk_d64E2sl+24];\n"
    "  setp.leu.f32   %p16, %f94, 0f00000000;\n"
    "  @%p16 bra   $L__BB15_27;\n"
    "  sub.f32   %f293, %f53, %f269;\n"
    "  ex2.approx.ftz.f32 %f292, %f293;\n"
    "  fma.rn.f32   %f347, %f292, %f94, %f347;\n"
    "  shl.b32   %r95, %r17, 2;\n"
    "  add.s32   %r97, %r73, %r95;\n"
    "  ld.shared.f32   %f294, [%r97+1536];\n"
    "  fma.rn.f32   %f348, %f292, %f294, %f348;\n"
    "$L__BB15_27:\n"
    "  ld.shared.f32   %f99, [_ZZ29whisper_cross_attn_splitk_d64E2sl+28];\n"
    "  setp.leu.f32   %p17, %f99, 0f00000000;\n"
    "  @%p17 bra   $L__BB15_29;\n"
    "  sub.f32   %f296, %f54, %f269;\n"
    "  ex2.approx.ftz.f32 %f295, %f296;\n"
    "  fma.rn.f32   %f347, %f295, %f99, %f347;\n"
    "  shl.b32   %r98, %r17, 2;\n"
    "  add.s32   %r100, %r73, %r98;\n"
    "  ld.shared.f32   %f297, [%r100+1792];\n"
    "  fma.rn.f32   %f348, %f295, %f297, %f348;\n"
    "$L__BB15_29:\n"
    "  ld.shared.f32   %f104, [_ZZ29whisper_cross_attn_splitk_d64E2sl+32];\n"
    "  setp.leu.f32   %p18, %f104, 0f00000000;\n"
    "  @%p18 bra   $L__BB15_31;\n"
    "  sub.f32   %f299, %f55, %f269;\n"
    "  ex2.approx.ftz.f32 %f298, %f299;\n"
    "  fma.rn.f32   %f347, %f298, %f104, %f347;\n"
    "  shl.b32   %r101, %r17, 2;\n"
    "  add.s32   %r103, %r73, %r101;\n"
    "  ld.shared.f32   %f300, [%r103+2048];\n"
    "  fma.rn.f32   %f348, %f298, %f300, %f348;\n"
    "$L__BB15_31:\n"
    "  ld.shared.f32   %f109, [_ZZ29whisper_cross_attn_splitk_d64E2sl+36];\n"
    "  setp.leu.f32   %p19, %f109, 0f00000000;\n"
    "  @%p19 bra   $L__BB15_33;\n"
    "  sub.f32   %f302, %f56, %f269;\n"
    "  ex2.approx.ftz.f32 %f301, %f302;\n"
    "  fma.rn.f32   %f347, %f301, %f109, %f347;\n"
    "  shl.b32   %r104, %r17, 2;\n"
    "  add.s32   %r106, %r73, %r104;\n"
    "  ld.shared.f32   %f303, [%r106+2304];\n"
    "  fma.rn.f32   %f348, %f301, %f303, %f348;\n"
    "$L__BB15_33:\n"
    "  ld.shared.f32   %f114, [_ZZ29whisper_cross_attn_splitk_d64E2sl+40];\n"
    "  setp.leu.f32   %p20, %f114, 0f00000000;\n"
    "  @%p20 bra   $L__BB15_35;\n"
    "  sub.f32   %f305, %f57, %f269;\n"
    "  ex2.approx.ftz.f32 %f304, %f305;\n"
    "  fma.rn.f32   %f347, %f304, %f114, %f347;\n"
    "  shl.b32   %r107, %r17, 2;\n"
    "  add.s32   %r109, %r73, %r107;\n"
    "  ld.shared.f32   %f306, [%r109+2560];\n"
    "  fma.rn.f32   %f348, %f304, %f306, %f348;\n"
    "$L__BB15_35:\n"
    "  ld.shared.f32   %f119, [_ZZ29whisper_cross_attn_splitk_d64E2sl+44];\n"
    "  setp.leu.f32   %p21, %f119, 0f00000000;\n"
    "  @%p21 bra   $L__BB15_37;\n"
    "  sub.f32   %f308, %f58, %f269;\n"
    "  ex2.approx.ftz.f32 %f307, %f308;\n"
    "  fma.rn.f32   %f347, %f307, %f119, %f347;\n"
    "  shl.b32   %r110, %r17, 2;\n"
    "  add.s32   %r112, %r73, %r110;\n"
    "  ld.shared.f32   %f309, [%r112+2816];\n"
    "  fma.rn.f32   %f348, %f307, %f309, %f348;\n"
    "$L__BB15_37:\n"
    "  ld.shared.f32   %f124, [_ZZ29whisper_cross_attn_splitk_d64E2sl+48];\n"
    "  setp.leu.f32   %p22, %f124, 0f00000000;\n"
    "  @%p22 bra   $L__BB15_39;\n"
    "  sub.f32   %f311, %f59, %f269;\n"
    "  ex2.approx.ftz.f32 %f310, %f311;\n"
    "  fma.rn.f32   %f347, %f310, %f124, %f347;\n"
    "  shl.b32   %r113, %r17, 2;\n"
    "  add.s32   %r115, %r73, %r113;\n"
    "  ld.shared.f32   %f312, [%r115+3072];\n"
    "  fma.rn.f32   %f348, %f310, %f312, %f348;\n"
    "$L__BB15_39:\n"
    "  ld.shared.f32   %f129, [_ZZ29whisper_cross_attn_splitk_d64E2sl+52];\n"
    "  setp.leu.f32   %p23, %f129, 0f00000000;\n"
    "  @%p23 bra   $L__BB15_41;\n"
    "  sub.f32   %f314, %f60, %f269;\n"
    "  ex2.approx.ftz.f32 %f313, %f314;\n"
    "  fma.rn.f32   %f347, %f313, %f129, %f347;\n"
    "  shl.b32   %r116, %r17, 2;\n"
    "  add.s32   %r118, %r73, %r116;\n"
    "  ld.shared.f32   %f315, [%r118+3328];\n"
    "  fma.rn.f32   %f348, %f313, %f315, %f348;\n"
    "$L__BB15_41:\n"
    "  ld.shared.f32   %f134, [_ZZ29whisper_cross_attn_splitk_d64E2sl+56];\n"
    "  setp.leu.f32   %p24, %f134, 0f00000000;\n"
    "  @%p24 bra   $L__BB15_43;\n"
    "  sub.f32   %f317, %f61, %f269;\n"
    "  ex2.approx.ftz.f32 %f316, %f317;\n"
    "  fma.rn.f32   %f347, %f316, %f134, %f347;\n"
    "  shl.b32   %r119, %r17, 2;\n"
    "  add.s32   %r121, %r73, %r119;\n"
    "  ld.shared.f32   %f318, [%r121+3584];\n"
    "  fma.rn.f32   %f348, %f316, %f318, %f348;\n"
    "$L__BB15_43:\n"
    "  ld.shared.f32   %f139, [_ZZ29whisper_cross_attn_splitk_d64E2sl+60];\n"
    "  setp.leu.f32   %p25, %f139, 0f00000000;\n"
    "  @%p25 bra   $L__BB15_45;\n"
    "  sub.f32   %f320, %f62, %f269;\n"
    "  ex2.approx.ftz.f32 %f319, %f320;\n"
    "  fma.rn.f32   %f347, %f319, %f139, %f347;\n"
    "  shl.b32   %r122, %r17, 2;\n"
    "  add.s32   %r124, %r73, %r122;\n"
    "  ld.shared.f32   %f321, [%r124+3840];\n"
    "  fma.rn.f32   %f348, %f319, %f321, %f348;\n"
    "$L__BB15_45:\n"
    "  ld.param.u32   %r127, [whisper_cross_attn_splitk_d64_param_8];\n"
    "  setp.eq.s32   %p26, %r127, 1;\n"
    "  @%p26 bra   $L__BB15_49;\n"
    "  bra.uni   $L__BB15_46;\n"
    "$L__BB15_49:\n"
    "  setp.leu.f32   %p28, %f347, 0f00000000;\n"
    "  mov.f32   %f377, 0f00000000;\n"
    "  @%p28 bra   $L__BB15_51;\n"
    "  rcp.rn.f32   %f377, %f347;\n"
    "$L__BB15_51:\n"
    "  ld.param.u64   %rd55, [whisper_cross_attn_splitk_d64_param_3];\n"
    "  shl.b64   %rd54, %rd1, 6;\n"
    "  mul.f32   %f323, %f348, %f377;\n"
    "  cvt.rn.f16.f32 %rs25, %f323;\n"
    "  cvt.u64.u32   %rd48, %r17;\n"
    "  add.s64   %rd49, %rd54, %rd48;\n"
    "  cvta.to.global.u64   %rd50, %rd55;\n"
    "  shl.b64   %rd51, %rd49, 1;\n"
    "  add.s64   %rd52, %rd50, %rd51;\n"
    "  st.global.u16   [%rd52], %rs25;\n"
    "  bra.uni   $L__BB15_52;\n"
    "$L__BB15_46:\n"
    "  ld.param.u64   %rd53, [whisper_cross_attn_splitk_d64_param_4];\n"
    "  ld.param.u32   %r128, [whisper_cross_attn_splitk_d64_param_8];\n"
    "  mul.wide.u32   %rd42, %r14, %r128;\n"
    "  add.s64   %rd43, %rd42, %rd5;\n"
    "  cvta.to.global.u64   %rd44, %rd53;\n"
    "  mul.lo.s64   %rd45, %rd43, 264;\n"
    "  add.s64   %rd18, %rd44, %rd45;\n"
    "  setp.ne.s32   %p27, %r17, 0;\n"
    "  @%p27 bra   $L__BB15_48;\n"
    "  st.global.f32   [%rd18], %f269;\n"
    "  st.global.f32   [%rd18+4], %f347;\n"
    "$L__BB15_48:\n"
    "  add.s32   %r125, %r17, 2;\n"
    "  mul.wide.u32   %rd46, %r125, 4;\n"
    "  add.s64   %rd47, %rd18, %rd46;\n"
    "  st.global.f32   [%rd47], %f348;\n"
    "$L__BB15_52:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_cross_attn_reduce_d64(\n"
    "  .param .u64 whisper_cross_attn_reduce_d64_param_0,\n"
    "  .param .u64 whisper_cross_attn_reduce_d64_param_1,\n"
    "  .param .u32 whisper_cross_attn_reduce_d64_param_2,\n"
    "  .param .u32 whisper_cross_attn_reduce_d64_param_3\n"
    ")\n"
    ".maxntid 64, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<20>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<119>;\n"
    "  .reg .b32   %r<46>;\n"
    "  .reg .b64   %rd<96>;\n"
    "  ld.param.u64   %rd14, [whisper_cross_attn_reduce_d64_param_0];\n"
    "  ld.param.u64   %rd15, [whisper_cross_attn_reduce_d64_param_1];\n"
    "  ld.param.u32   %r24, [whisper_cross_attn_reduce_d64_param_2];\n"
    "  ld.param.u32   %r21, [whisper_cross_attn_reduce_d64_param_3];\n"
    "  mov.u32 %r22, %ctaid.x;\n"
    "  mov.u32 %r23, %tid.x;\n"
    "  setp.ge.u32   %p1, %r22, %r24;\n"
    "  setp.gt.u32   %p2, %r23, 63;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  @%p3 bra   $L__BB16_28;\n"
    "  cvt.u64.u32   %rd1, %r22;\n"
    "  setp.eq.s32   %p4, %r21, 0;\n"
    "  mov.f32   %f97, 0fF149F2CA;\n"
    "  @%p4 bra   $L__BB16_8;\n"
    "  add.s32   %r26, %r21, -1;\n"
    "  and.b32    %r41, %r21, 3;\n"
    "  setp.lt.u32   %p5, %r26, 3;\n"
    "  mov.f32   %f97, 0fF149F2CA;\n"
    "  mov.u32   %r40, 0;\n"
    "  @%p5 bra   $L__BB16_5;\n"
    "  sub.s32   %r39, %r21, %r41;\n"
    "  cvt.u64.u32   %rd16, %r21;\n"
    "  mul.lo.s64   %rd17, %rd16, %rd1;\n"
    "  mul.lo.s64   %rd2, %rd17, 66;\n"
    "  cvta.to.global.u64   %rd3, %rd14;\n"
    "  mov.f32   %f97, 0fF149F2CA;\n"
    "  mov.u32   %r40, 0;\n"
    "$L__BB16_4:\n"
    "  mul.wide.u32   %rd18, %r40, 66;\n"
    "  add.s64   %rd19, %rd18, %rd2;\n"
    "  shl.b64   %rd20, %rd19, 2;\n"
    "  add.s64   %rd21, %rd3, %rd20;\n"
    "  ld.global.f32   %f51, [%rd21];\n"
    "  max.f32 %f49, %f97, %f51;\n"
    "  ld.global.f32   %f54, [%rd21+264];\n"
    "  max.f32 %f52, %f49, %f54;\n"
    "  ld.global.f32   %f57, [%rd21+528];\n"
    "  max.f32 %f55, %f52, %f57;\n"
    "  ld.global.f32   %f60, [%rd21+792];\n"
    "  max.f32 %f97, %f55, %f60;\n"
    "  add.s32   %r40, %r40, 4;\n"
    "  add.s32   %r39, %r39, -4;\n"
    "  setp.ne.s32   %p6, %r39, 0;\n"
    "  @%p6 bra   $L__BB16_4;\n"
    "$L__BB16_5:\n"
    "  setp.eq.s32   %p7, %r41, 0;\n"
    "  @%p7 bra   $L__BB16_8;\n"
    "  mul.wide.u32   %rd22, %r40, 66;\n"
    "  cvt.u64.u32   %rd23, %r21;\n"
    "  mul.lo.s64   %rd24, %rd23, %rd1;\n"
    "  mul.lo.s64   %rd25, %rd24, 66;\n"
    "  add.s64   %rd26, %rd25, %rd22;\n"
    "  cvta.to.global.u64   %rd27, %rd14;\n"
    "  shl.b64   %rd28, %rd26, 2;\n"
    "  add.s64   %rd93, %rd27, %rd28;\n"
    "$L__BB16_7:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.f32   %f63, [%rd93];\n"
    "  max.f32 %f97, %f97, %f63;\n"
    "  add.s64   %rd93, %rd93, 264;\n"
    "  add.s32   %r41, %r41, -1;\n"
    "  setp.ne.s32   %p8, %r41, 0;\n"
    "  @%p8 bra   $L__BB16_7;\n"
    "$L__BB16_8:\n"
    "  mov.f32   %f118, 0f00000000;\n"
    "  mov.f32   %f100, %f118;\n"
    "  mov.f32   %f101, %f118;\n"
    "  @%p4 bra   $L__BB16_25;\n"
    "  add.s32   %r29, %r21, -1;\n"
    "  setp.lt.u32   %p10, %r29, 3;\n"
    "  mov.f32   %f101, 0f00000000;\n"
    "  mov.u32   %r44, 0;\n"
    "  mov.f32   %f100, %f101;\n"
    "  @%p10 bra   $L__BB16_20;\n"
    "  and.b32    %r31, %r21, 3;\n"
    "  sub.s32   %r43, %r21, %r31;\n"
    "  mov.f32   %f101, 0f00000000;\n"
    "  mov.u32   %r44, 0;\n"
    "  cvt.u64.u32   %rd30, %r21;\n"
    "  mul.lo.s64   %rd31, %rd30, %rd1;\n"
    "  mul.lo.s64   %rd32, %rd31, 66;\n"
    "  cvta.to.global.u64   %rd34, %rd14;\n"
    "$L__BB16_11:\n"
    "  mul.wide.u32   %rd29, %r44, 66;\n"
    "  add.s64   %rd33, %rd29, %rd32;\n"
    "  shl.b64   %rd35, %rd33, 2;\n"
    "  add.s64   %rd7, %rd34, %rd35;\n"
    "  ld.global.f32   %f10, [%rd7+4];\n"
    "  setp.leu.f32   %p11, %f10, 0f00000000;\n"
    "  @%p11 bra   $L__BB16_13;\n"
    "  ld.global.f32   %f73, [%rd7];\n"
    "  sub.f32   %f72, %f73, %f97;\n"
    "  ex2.approx.ftz.f32 %f71, %f72;\n"
    "  fma.rn.f32   %f100, %f10, %f71, %f100;\n"
    "  add.s32   %r32, %r23, 2;\n"
    "  mul.wide.u32   %rd44, %r32, 4;\n"
    "  add.s64   %rd45, %rd7, %rd44;\n"
    "  ld.global.f32   %f74, [%rd45];\n"
    "  fma.rn.f32   %f101, %f71, %f74, %f101;\n"
    "$L__BB16_13:\n"
    "  ld.global.f32   %f15, [%rd7+268];\n"
    "  setp.leu.f32   %p12, %f15, 0f00000000;\n"
    "  @%p12 bra   $L__BB16_15;\n"
    "  ld.global.f32   %f77, [%rd7+264];\n"
    "  sub.f32   %f76, %f77, %f97;\n"
    "  ex2.approx.ftz.f32 %f75, %f76;\n"
    "  fma.rn.f32   %f100, %f15, %f75, %f100;\n"
    "  add.s32   %r33, %r23, 2;\n"
    "  mul.wide.u32   %rd54, %r33, 4;\n"
    "  add.s64   %rd55, %rd7, %rd54;\n"
    "  ld.global.f32   %f78, [%rd55+264];\n"
    "  fma.rn.f32   %f101, %f75, %f78, %f101;\n"
    "$L__BB16_15:\n"
    "  ld.global.f32   %f20, [%rd7+532];\n"
    "  setp.leu.f32   %p13, %f20, 0f00000000;\n"
    "  @%p13 bra   $L__BB16_17;\n"
    "  ld.global.f32   %f81, [%rd7+528];\n"
    "  sub.f32   %f80, %f81, %f97;\n"
    "  ex2.approx.ftz.f32 %f79, %f80;\n"
    "  fma.rn.f32   %f100, %f20, %f79, %f100;\n"
    "  add.s32   %r34, %r23, 2;\n"
    "  mul.wide.u32   %rd64, %r34, 4;\n"
    "  add.s64   %rd65, %rd7, %rd64;\n"
    "  ld.global.f32   %f82, [%rd65+528];\n"
    "  fma.rn.f32   %f101, %f79, %f82, %f101;\n"
    "$L__BB16_17:\n"
    "  ld.global.f32   %f25, [%rd7+796];\n"
    "  setp.leu.f32   %p14, %f25, 0f00000000;\n"
    "  @%p14 bra   $L__BB16_19;\n"
    "  ld.global.f32   %f85, [%rd7+792];\n"
    "  sub.f32   %f84, %f85, %f97;\n"
    "  ex2.approx.ftz.f32 %f83, %f84;\n"
    "  fma.rn.f32   %f100, %f25, %f83, %f100;\n"
    "  add.s32   %r35, %r23, 2;\n"
    "  mul.wide.u32   %rd74, %r35, 4;\n"
    "  add.s64   %rd75, %rd7, %rd74;\n"
    "  ld.global.f32   %f86, [%rd75+792];\n"
    "  fma.rn.f32   %f101, %f83, %f86, %f101;\n"
    "$L__BB16_19:\n"
    "  add.s32   %r44, %r44, 4;\n"
    "  add.s32   %r43, %r43, -4;\n"
    "  setp.ne.s32   %p15, %r43, 0;\n"
    "  @%p15 bra   $L__BB16_11;\n"
    "$L__BB16_20:\n"
    "  and.b32    %r45, %r21, 3;\n"
    "  setp.eq.s32   %p16, %r45, 0;\n"
    "  @%p16 bra   $L__BB16_25;\n"
    "  mul.wide.u32   %rd76, %r44, 66;\n"
    "  cvt.u64.u32   %rd77, %r21;\n"
    "  mul.lo.s64   %rd78, %rd77, %rd1;\n"
    "  mul.lo.s64   %rd79, %rd78, 66;\n"
    "  add.s32   %r37, %r23, 2;\n"
    "  cvt.u64.u32   %rd80, %r37;\n"
    "  add.s64   %rd81, %rd79, %rd76;\n"
    "  add.s64   %rd82, %rd81, %rd80;\n"
    "  cvta.to.global.u64   %rd83, %rd14;\n"
    "  shl.b64   %rd84, %rd82, 2;\n"
    "  add.s64   %rd95, %rd83, %rd84;\n"
    "  shl.b64   %rd85, %rd81, 2;\n"
    "  add.s64   %rd86, %rd83, %rd85;\n"
    "  add.s64   %rd94, %rd86, 4;\n"
    "$L__BB16_22:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.f32   %f36, [%rd94];\n"
    "  setp.leu.f32   %p17, %f36, 0f00000000;\n"
    "  @%p17 bra   $L__BB16_24;\n"
    "  ld.global.f32   %f89, [%rd94+-4];\n"
    "  sub.f32   %f88, %f89, %f97;\n"
    "  ex2.approx.ftz.f32 %f87, %f88;\n"
    "  fma.rn.f32   %f100, %f36, %f87, %f100;\n"
    "  ld.global.f32   %f90, [%rd95];\n"
    "  fma.rn.f32   %f101, %f87, %f90, %f101;\n"
    "$L__BB16_24:\n"
    "  add.s64   %rd95, %rd95, 264;\n"
    "  add.s64   %rd94, %rd94, 264;\n"
    "  add.s32   %r45, %r45, -1;\n"
    "  setp.ne.s32   %p18, %r45, 0;\n"
    "  @%p18 bra   $L__BB16_22;\n"
    "$L__BB16_25:\n"
    "  setp.leu.f32   %p19, %f100, 0f00000000;\n"
    "  @%p19 bra   $L__BB16_27;\n"
    "  rcp.rn.f32   %f118, %f100;\n"
    "$L__BB16_27:\n"
    "  mul.f32   %f92, %f101, %f118;\n"
    "  cvt.rn.f16.f32 %rs1, %f92;\n"
    "  cvt.u64.u32   %rd87, %r23;\n"
    "  shl.b64   %rd88, %rd1, 6;\n"
    "  add.s64   %rd89, %rd88, %rd87;\n"
    "  cvta.to.global.u64   %rd90, %rd15;\n"
    "  shl.b64   %rd91, %rd89, 1;\n"
    "  add.s64   %rd92, %rd90, %rd91;\n"
    "  st.global.u16   [%rd92], %rs1;\n"
    "$L__BB16_28:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_f16_gemv_m1(\n"
    "  .param .u64 whisper_f16_gemv_m1_param_0,\n"
    "  .param .u64 whisper_f16_gemv_m1_param_1,\n"
    "  .param .u64 whisper_f16_gemv_m1_param_2,\n"
    "  .param .u64 whisper_f16_gemv_m1_param_3,\n"
    "  .param .u32 whisper_f16_gemv_m1_param_4,\n"
    "  .param .u32 whisper_f16_gemv_m1_param_5,\n"
    "  .param .u32 whisper_f16_gemv_m1_param_6\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<10>;\n"
    "  .reg .b16   %rs<51>;\n"
    "  .reg .f32   %f<140>;\n"
    "  .reg .b32   %r<87>;\n"
    "  .reg .b64   %rd<30>;\n"
    "  ld.param.u64   %rd4, [whisper_f16_gemv_m1_param_0];\n"
    "  ld.param.u64   %rd5, [whisper_f16_gemv_m1_param_1];\n"
    "  ld.param.u64   %rd6, [whisper_f16_gemv_m1_param_2];\n"
    "  ld.param.u64   %rd7, [whisper_f16_gemv_m1_param_3];\n"
    "  ld.param.u32   %r12, [whisper_f16_gemv_m1_param_4];\n"
    "  ld.param.u32   %r8, [whisper_f16_gemv_m1_param_5];\n"
    "  ld.param.u32   %r9, [whisper_f16_gemv_m1_param_6];\n"
    "  mov.u32 %r10, %tid.x;\n"
    "  and.b32    %r1, %r10, 31;\n"
    "  shr.u32   %r13, %r10, 5;\n"
    "  mov.u32 %r11, %ctaid.x;\n"
    "  shl.b32   %r14, %r11, 2;\n"
    "  add.s32   %r2, %r14, %r13;\n"
    "  setp.ge.u32   %p1, %r2, %r12;\n"
    "  @%p1 bra   $L__BB17_15;\n"
    "  cvt.u64.u32   %rd1, %r2;\n"
    "  mul.wide.u32   %rd2, %r2, %r8;\n"
    "  or.b32    %r85, %r1, 32;\n"
    "  setp.ge.u32   %p2, %r85, %r8;\n"
    "  mov.f32   %f136, 0f00000000;\n"
    "  mov.u32   %r86, %r1;\n"
    "  @%p2 bra   $L__BB17_5;\n"
    "  cvta.to.global.u64   %rd3, %rd4;\n"
    "  mov.f32   %f136, 0f00000000;\n"
    "$L__BB17_3:\n"
    "  add.s32   %r23, %r85, -32;\n"
    "  cvt.u64.u32   %rd10, %r23;\n"
    "  mul.wide.u32   %rd11, %r23, 16;\n"
    "  add.s64   %rd12, %rd3, %rd11;\n"
    "  ld.global.v4.u32   {%r24, %r25, %r26, %r27}, [%rd12];\n"
    "  add.s64   %rd13, %rd2, %rd10;\n"
    "  shl.b64   %rd14, %rd13, 4;\n"
    "  add.s64   %rd8, %rd5, %rd14;\n"
    "  ld.global.cs.v4.u32 {%r15, %r16, %r17, %r18}, [%rd8];\n"
    "  mul.wide.u32   %rd15, %r85, 16;\n"
    "  add.s64   %rd16, %rd3, %rd15;\n"
    "  ld.global.v4.u32   {%r32, %r33, %r34, %r35}, [%rd16];\n"
    "  add.s64   %rd9, %rd8, 512;\n"
    "  ld.global.cs.v4.u32 {%r19, %r20, %r21, %r22}, [%rd9];\n"
    "  cvt.u16.u32   %rs1, %r24;\n"
    "  shr.u32   %r40, %r24, 16;\n"
    "  cvt.u16.u32   %rs2, %r40;\n"
    "  cvt.f32.f16 %f17, %rs1;\n"
    "  cvt.f32.f16 %f18, %rs2;\n"
    "  cvt.u16.u32   %rs3, %r15;\n"
    "  shr.u32   %r41, %r15, 16;\n"
    "  cvt.u16.u32   %rs4, %r41;\n"
    "  cvt.f32.f16 %f19, %rs3;\n"
    "  cvt.f32.f16 %f20, %rs4;\n"
    "  mul.f32   %f49, %f18, %f20;\n"
    "  fma.rn.f32   %f50, %f17, %f19, %f49;\n"
    "  add.f32   %f51, %f136, %f50;\n"
    "  cvt.u16.u32   %rs5, %r25;\n"
    "  shr.u32   %r42, %r25, 16;\n"
    "  cvt.u16.u32   %rs6, %r42;\n"
    "  cvt.f32.f16 %f21, %rs5;\n"
    "  cvt.f32.f16 %f22, %rs6;\n"
    "  cvt.u16.u32   %rs7, %r16;\n"
    "  shr.u32   %r43, %r16, 16;\n"
    "  cvt.u16.u32   %rs8, %r43;\n"
    "  cvt.f32.f16 %f23, %rs7;\n"
    "  cvt.f32.f16 %f24, %rs8;\n"
    "  mul.f32   %f52, %f22, %f24;\n"
    "  fma.rn.f32   %f53, %f21, %f23, %f52;\n"
    "  add.f32   %f54, %f51, %f53;\n"
    "  cvt.u16.u32   %rs9, %r26;\n"
    "  shr.u32   %r44, %r26, 16;\n"
    "  cvt.u16.u32   %rs10, %r44;\n"
    "  cvt.f32.f16 %f25, %rs9;\n"
    "  cvt.f32.f16 %f26, %rs10;\n"
    "  cvt.u16.u32   %rs11, %r17;\n"
    "  shr.u32   %r45, %r17, 16;\n"
    "  cvt.u16.u32   %rs12, %r45;\n"
    "  cvt.f32.f16 %f27, %rs11;\n"
    "  cvt.f32.f16 %f28, %rs12;\n"
    "  mul.f32   %f55, %f26, %f28;\n"
    "  fma.rn.f32   %f56, %f25, %f27, %f55;\n"
    "  add.f32   %f57, %f54, %f56;\n"
    "  cvt.u16.u32   %rs13, %r27;\n"
    "  shr.u32   %r46, %r27, 16;\n"
    "  cvt.u16.u32   %rs14, %r46;\n"
    "  cvt.f32.f16 %f29, %rs13;\n"
    "  cvt.f32.f16 %f30, %rs14;\n"
    "  cvt.u16.u32   %rs15, %r18;\n"
    "  shr.u32   %r47, %r18, 16;\n"
    "  cvt.u16.u32   %rs16, %r47;\n"
    "  cvt.f32.f16 %f31, %rs15;\n"
    "  cvt.f32.f16 %f32, %rs16;\n"
    "  mul.f32   %f58, %f30, %f32;\n"
    "  fma.rn.f32   %f59, %f29, %f31, %f58;\n"
    "  add.f32   %f60, %f57, %f59;\n"
    "  cvt.u16.u32   %rs17, %r32;\n"
    "  shr.u32   %r48, %r32, 16;\n"
    "  cvt.u16.u32   %rs18, %r48;\n"
    "  cvt.f32.f16 %f33, %rs17;\n"
    "  cvt.f32.f16 %f34, %rs18;\n"
    "  cvt.u16.u32   %rs19, %r19;\n"
    "  shr.u32   %r49, %r19, 16;\n"
    "  cvt.u16.u32   %rs20, %r49;\n"
    "  cvt.f32.f16 %f35, %rs19;\n"
    "  cvt.f32.f16 %f36, %rs20;\n"
    "  mul.f32   %f61, %f34, %f36;\n"
    "  fma.rn.f32   %f62, %f33, %f35, %f61;\n"
    "  add.f32   %f63, %f60, %f62;\n"
    "  cvt.u16.u32   %rs21, %r33;\n"
    "  shr.u32   %r50, %r33, 16;\n"
    "  cvt.u16.u32   %rs22, %r50;\n"
    "  cvt.f32.f16 %f37, %rs21;\n"
    "  cvt.f32.f16 %f38, %rs22;\n"
    "  cvt.u16.u32   %rs23, %r20;\n"
    "  shr.u32   %r51, %r20, 16;\n"
    "  cvt.u16.u32   %rs24, %r51;\n"
    "  cvt.f32.f16 %f39, %rs23;\n"
    "  cvt.f32.f16 %f40, %rs24;\n"
    "  mul.f32   %f64, %f38, %f40;\n"
    "  fma.rn.f32   %f65, %f37, %f39, %f64;\n"
    "  add.f32   %f66, %f63, %f65;\n"
    "  cvt.u16.u32   %rs25, %r34;\n"
    "  shr.u32   %r52, %r34, 16;\n"
    "  cvt.u16.u32   %rs26, %r52;\n"
    "  cvt.f32.f16 %f41, %rs25;\n"
    "  cvt.f32.f16 %f42, %rs26;\n"
    "  cvt.u16.u32   %rs27, %r21;\n"
    "  shr.u32   %r53, %r21, 16;\n"
    "  cvt.u16.u32   %rs28, %r53;\n"
    "  cvt.f32.f16 %f43, %rs27;\n"
    "  cvt.f32.f16 %f44, %rs28;\n"
    "  mul.f32   %f67, %f42, %f44;\n"
    "  fma.rn.f32   %f68, %f41, %f43, %f67;\n"
    "  add.f32   %f69, %f66, %f68;\n"
    "  cvt.u16.u32   %rs29, %r35;\n"
    "  shr.u32   %r54, %r35, 16;\n"
    "  cvt.u16.u32   %rs30, %r54;\n"
    "  cvt.f32.f16 %f45, %rs29;\n"
    "  cvt.f32.f16 %f46, %rs30;\n"
    "  cvt.u16.u32   %rs31, %r22;\n"
    "  shr.u32   %r55, %r22, 16;\n"
    "  cvt.u16.u32   %rs32, %r55;\n"
    "  cvt.f32.f16 %f47, %rs31;\n"
    "  cvt.f32.f16 %f48, %rs32;\n"
    "  mul.f32   %f70, %f46, %f48;\n"
    "  fma.rn.f32   %f71, %f45, %f47, %f70;\n"
    "  add.f32   %f136, %f69, %f71;\n"
    "  add.s32   %r85, %r85, 64;\n"
    "  setp.lt.u32   %p3, %r85, %r8;\n"
    "  @%p3 bra   $L__BB17_3;\n"
    "  add.s32   %r86, %r85, -32;\n"
    "$L__BB17_5:\n"
    "  setp.ge.u32   %p4, %r86, %r8;\n"
    "  @%p4 bra   $L__BB17_7;\n"
    "  cvt.u64.u32   %rd18, %r86;\n"
    "  cvta.to.global.u64   %rd19, %rd4;\n"
    "  mul.wide.u32   %rd20, %r86, 16;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  ld.global.v4.u32   {%r60, %r61, %r62, %r63}, [%rd21];\n"
    "  add.s64   %rd22, %rd2, %rd18;\n"
    "  shl.b64   %rd23, %rd22, 4;\n"
    "  add.s64   %rd17, %rd5, %rd23;\n"
    "  ld.global.cs.v4.u32 {%r56, %r57, %r58, %r59}, [%rd17];\n"
    "  cvt.u16.u32   %rs33, %r60;\n"
    "  shr.u32   %r68, %r60, 16;\n"
    "  cvt.u16.u32   %rs34, %r68;\n"
    "  cvt.f32.f16 %f72, %rs33;\n"
    "  cvt.f32.f16 %f73, %rs34;\n"
    "  cvt.u16.u32   %rs35, %r56;\n"
    "  shr.u32   %r69, %r56, 16;\n"
    "  cvt.u16.u32   %rs36, %r69;\n"
    "  cvt.f32.f16 %f74, %rs35;\n"
    "  cvt.f32.f16 %f75, %rs36;\n"
    "  mul.f32   %f88, %f73, %f75;\n"
    "  fma.rn.f32   %f89, %f72, %f74, %f88;\n"
    "  add.f32   %f90, %f136, %f89;\n"
    "  cvt.u16.u32   %rs37, %r61;\n"
    "  shr.u32   %r70, %r61, 16;\n"
    "  cvt.u16.u32   %rs38, %r70;\n"
    "  cvt.f32.f16 %f76, %rs37;\n"
    "  cvt.f32.f16 %f77, %rs38;\n"
    "  cvt.u16.u32   %rs39, %r57;\n"
    "  shr.u32   %r71, %r57, 16;\n"
    "  cvt.u16.u32   %rs40, %r71;\n"
    "  cvt.f32.f16 %f78, %rs39;\n"
    "  cvt.f32.f16 %f79, %rs40;\n"
    "  mul.f32   %f91, %f77, %f79;\n"
    "  fma.rn.f32   %f92, %f76, %f78, %f91;\n"
    "  add.f32   %f93, %f90, %f92;\n"
    "  cvt.u16.u32   %rs41, %r62;\n"
    "  shr.u32   %r72, %r62, 16;\n"
    "  cvt.u16.u32   %rs42, %r72;\n"
    "  cvt.f32.f16 %f80, %rs41;\n"
    "  cvt.f32.f16 %f81, %rs42;\n"
    "  cvt.u16.u32   %rs43, %r58;\n"
    "  shr.u32   %r73, %r58, 16;\n"
    "  cvt.u16.u32   %rs44, %r73;\n"
    "  cvt.f32.f16 %f82, %rs43;\n"
    "  cvt.f32.f16 %f83, %rs44;\n"
    "  mul.f32   %f94, %f81, %f83;\n"
    "  fma.rn.f32   %f95, %f80, %f82, %f94;\n"
    "  add.f32   %f96, %f93, %f95;\n"
    "  cvt.u16.u32   %rs45, %r63;\n"
    "  shr.u32   %r74, %r63, 16;\n"
    "  cvt.u16.u32   %rs46, %r74;\n"
    "  cvt.f32.f16 %f84, %rs45;\n"
    "  cvt.f32.f16 %f85, %rs46;\n"
    "  cvt.u16.u32   %rs47, %r59;\n"
    "  shr.u32   %r75, %r59, 16;\n"
    "  cvt.u16.u32   %rs48, %r75;\n"
    "  cvt.f32.f16 %f86, %rs47;\n"
    "  cvt.f32.f16 %f87, %rs48;\n"
    "  mul.f32   %f97, %f85, %f87;\n"
    "  fma.rn.f32   %f98, %f84, %f86, %f97;\n"
    "  add.f32   %f136, %f96, %f98;\n"
    "$L__BB17_7:\n"
    "  mov.u32   %r76, 16;\n"
    "  shfl.sync.bfly.b32 %f99, %f136, %r76, 31, -1;\n"
    "  add.f32   %f102, %f136, %f99;\n"
    "  mov.u32   %r77, 8;\n"
    "  shfl.sync.bfly.b32 %f101, %f102, %r77, 31, -1;\n"
    "  add.f32   %f104, %f102, %f101;\n"
    "  mov.u32   %r78, 4;\n"
    "  shfl.sync.bfly.b32 %f103, %f104, %r78, 31, -1;\n"
    "  add.f32   %f106, %f104, %f103;\n"
    "  mov.u32   %r79, 2;\n"
    "  shfl.sync.bfly.b32 %f105, %f106, %r79, 31, -1;\n"
    "  add.f32   %f108, %f106, %f105;\n"
    "  mov.u32   %r80, 1;\n"
    "  shfl.sync.bfly.b32 %f107, %f108, %r80, 31, -1;\n"
    "  add.f32   %f139, %f108, %f107;\n"
    "  setp.ne.s32   %p5, %r1, 0;\n"
    "  @%p5 bra   $L__BB17_15;\n"
    "  setp.eq.s64   %p6, %rd6, 0;\n"
    "  @%p6 bra   $L__BB17_10;\n"
    "  cvta.to.global.u64   %rd24, %rd6;\n"
    "  shl.b64   %rd25, %rd1, 1;\n"
    "  add.s64   %rd26, %rd24, %rd25;\n"
    "  ld.global.u16   %rs49, [%rd26];\n"
    "  cvt.f32.f16 %f109, %rs49;\n"
    "  add.f32   %f139, %f139, %f109;\n"
    "$L__BB17_10:\n"
    "  setp.eq.s32   %p7, %r9, 0;\n"
    "  @%p7 bra   $L__BB17_14;\n"
    "  mul.f32   %f9, %f139, 0f3F3504F3;\n"
    "  abs.f32   %f110, %f9;\n"
    "  setp.ltu.f32   %p8, %f110, 0f3F8060FE;\n"
    "  setp.ge.f32   %p9, %f110, 0f3F8060FE;\n"
    "  mul.f32   %f111, %f9, %f9;\n"
    "  selp.f32   %f112, %f110, %f111, %p9;\n"
    "  selp.f32   %f113, 0f38EB4C3A, 0f38B1E96A, %p9;\n"
    "  selp.f32   %f114, 0fBAAE005B, 0fBA574D20, %p9;\n"
    "  fma.rn.f32   %f115, %f113, %f112, %f114;\n"
    "  selp.f32   %f116, 0f3C09919F, 0f3BAAD5EA, %p9;\n"
    "  fma.rn.f32   %f117, %f115, %f112, %f116;\n"
    "  selp.f32   %f118, 0fBD24D99A, 0fBCDC1BE7, %p9;\n"
    "  fma.rn.f32   %f119, %f117, %f112, %f118;\n"
    "  selp.f32   %f120, 0f3E235519, 0f3DE718AF, %p9;\n"
    "  fma.rn.f32   %f121, %f119, %f112, %f120;\n"
    "  selp.f32   %f122, 0f3F69B4F9, 0fBEC093AC, %p9;\n"
    "  fma.rn.f32   %f123, %f121, %f112, %f122;\n"
    "  selp.f32   %f124, 0f3F210A14, 0f3E0375D3, %p9;\n"
    "  fma.rn.f32   %f125, %f123, %f112, %f124;\n"
    "  neg.f32   %f126, %f110;\n"
    "  selp.f32   %f127, %f126, %f9, %p9;\n"
    "  fma.rn.f32   %f138, %f125, %f127, %f127;\n"
    "  @%p8 bra   $L__BB17_13;\n"
    "  ex2.approx.ftz.f32   %f128, %f138;\n"
    "  mov.f32   %f129, 0f3F800000;\n"
    "  sub.f32   %f130, %f129, %f128;\n"
    "  mov.b32   %r81, %f130;\n"
    "  mov.b32   %r82, %f9;\n"
    "  and.b32    %r83, %r82, -2147483648;\n"
    "  or.b32    %r84, %r83, %r81;\n"
    "  mov.b32   %f138, %r84;\n"
    "$L__BB17_13:\n"
    "  add.f32   %f131, %f138, 0f3F800000;\n"
    "  mul.f32   %f132, %f139, 0f3F000000;\n"
    "  mul.f32   %f139, %f132, %f131;\n"
    "$L__BB17_14:\n"
    "  cvt.rn.f16.f32 %rs50, %f139;\n"
    "  cvta.to.global.u64   %rd27, %rd7;\n"
    "  shl.b64   %rd28, %rd1, 1;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  st.global.u16   [%rd29], %rs50;\n"
    "$L__BB17_15:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_f16_mma_smallm(\n"
    "  .param .u64 whisper_f16_mma_smallm_param_0,\n"
    "  .param .u64 whisper_f16_mma_smallm_param_1,\n"
    "  .param .u64 whisper_f16_mma_smallm_param_2,\n"
    "  .param .u64 whisper_f16_mma_smallm_param_3,\n"
    "  .param .u32 whisper_f16_mma_smallm_param_4,\n"
    "  .param .u32 whisper_f16_mma_smallm_param_5,\n"
    "  .param .u32 whisper_f16_mma_smallm_param_6,\n"
    "  .param .u32 whisper_f16_mma_smallm_param_7\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .local .align 16 .b8   __local_depot18[32];\n"
    "  .reg .b64   %SP;\n"
    "  .reg .b64   %SPL;\n"
    "  .reg .pred   %p<27>;\n"
    "  .reg .b16   %rs<69>;\n"
    "  .reg .f32   %f<304>;\n"
    "  .reg .b32   %r<164>;\n"
    "  .reg .b64   %rd<81>;\n"
    "  mov.u64   %SPL, __local_depot18;\n"
    "  ld.param.u64   %rd16, [whisper_f16_mma_smallm_param_0];\n"
    "  ld.param.u64   %rd14, [whisper_f16_mma_smallm_param_1];\n"
    "  ld.param.u64   %rd15, [whisper_f16_mma_smallm_param_2];\n"
    "  ld.param.u64   %rd17, [whisper_f16_mma_smallm_param_3];\n"
    "  ld.param.u32   %r18, [whisper_f16_mma_smallm_param_4];\n"
    "  ld.param.u32   %r19, [whisper_f16_mma_smallm_param_5];\n"
    "  ld.param.u32   %r20, [whisper_f16_mma_smallm_param_6];\n"
    "  ld.param.u32   %r21, [whisper_f16_mma_smallm_param_7];\n"
    "  cvta.to.global.u64   %rd1, %rd16;\n"
    "  cvta.to.global.u64   %rd2, %rd17;\n"
    "  add.u64   %rd3, %SPL, 0;\n"
    "  mov.u32 %r22, %tid.x;\n"
    "  and.b32    %r1, %r22, 31;\n"
    "  shr.u32   %r24, %r22, 5;\n"
    "  mov.u32 %r23, %ctaid.x;\n"
    "  shl.b32   %r25, %r23, 2;\n"
    "  add.s32   %r2, %r25, %r24;\n"
    "  setp.ge.u32   %p1, %r2, %r19;\n"
    "  @%p1 bra   $L__BB18_38;\n"
    "  cvt.u64.u32   %rd4, %r2;\n"
    "  cvt.u64.u32   %rd5, %r20;\n"
    "  mov.f32   %f297, 0f00000000;\n"
    "  st.local.v4.f32   [%rd3], {%f297, %f297, %f297, %f297};\n"
    "  st.local.v4.f32   [%rd3+16], {%f297, %f297, %f297, %f297};\n"
    "  setp.ge.u32   %p2, %r1, %r20;\n"
    "  @%p2 bra   $L__BB18_12;\n"
    "  and.b32    %r3, %r18, 3;\n"
    "  sub.s32   %r4, %r18, %r3;\n"
    "  mul.lo.s64   %rd6, %rd4, %rd5;\n"
    "  mov.u32   %r158, %r1;\n"
    "$L__BB18_3:\n"
    "  cvt.u64.u32   %rd7, %r158;\n"
    "  add.s64   %rd20, %rd6, %rd7;\n"
    "  shl.b64   %rd21, %rd20, 4;\n"
    "  add.s64   %rd19, %rd14, %rd21;\n"
    "  ld.global.cs.v4.u32 {%r26, %r27, %r28, %r29}, [%rd19];\n"
    "  cvt.u16.u32   %rs1, %r26;\n"
    "  shr.u32   %r30, %r26, 16;\n"
    "  cvt.u16.u32   %rs2, %r30;\n"
    "  cvt.f32.f16 %f37, %rs1;\n"
    "  cvt.f32.f16 %f38, %rs2;\n"
    "  cvt.u16.u32   %rs3, %r27;\n"
    "  shr.u32   %r31, %r27, 16;\n"
    "  cvt.u16.u32   %rs4, %r31;\n"
    "  cvt.f32.f16 %f39, %rs3;\n"
    "  cvt.f32.f16 %f40, %rs4;\n"
    "  cvt.u16.u32   %rs5, %r28;\n"
    "  shr.u32   %r32, %r28, 16;\n"
    "  cvt.u16.u32   %rs6, %r32;\n"
    "  cvt.f32.f16 %f41, %rs5;\n"
    "  cvt.f32.f16 %f42, %rs6;\n"
    "  cvt.u16.u32   %rs7, %r29;\n"
    "  shr.u32   %r33, %r29, 16;\n"
    "  cvt.u16.u32   %rs8, %r33;\n"
    "  cvt.f32.f16 %f43, %rs7;\n"
    "  cvt.f32.f16 %f44, %rs8;\n"
    "  setp.eq.s32   %p3, %r18, 0;\n"
    "  @%p3 bra   $L__BB18_11;\n"
    "  add.s32   %r35, %r18, -1;\n"
    "  setp.lt.u32   %p4, %r35, 3;\n"
    "  mov.u32   %r161, 0;\n"
    "  @%p4 bra   $L__BB18_7;\n"
    "  mov.u32   %r161, 0;\n"
    "  mov.u32   %r160, %r4;\n"
    "$L__BB18_6:\n"
    "  cvt.u64.u32   %rd22, %r161;\n"
    "  mul.lo.s64   %rd23, %rd22, %rd5;\n"
    "  add.s64   %rd24, %rd23, %rd7;\n"
    "  shl.b64   %rd25, %rd24, 4;\n"
    "  add.s64   %rd26, %rd1, %rd25;\n"
    "  ld.global.v4.u32   {%r37, %r38, %r39, %r40}, [%rd26];\n"
    "  cvt.u16.u32   %rs9, %r37;\n"
    "  shr.u32   %r45, %r37, 16;\n"
    "  cvt.u16.u32   %rs10, %r45;\n"
    "  cvt.f32.f16 %f45, %rs9;\n"
    "  cvt.f32.f16 %f46, %rs10;\n"
    "  mul.f32   %f77, %f38, %f46;\n"
    "  fma.rn.f32   %f78, %f37, %f45, %f77;\n"
    "  mul.wide.u32   %rd27, %r161, 4;\n"
    "  add.s64   %rd28, %rd3, %rd27;\n"
    "  ld.local.f32   %f79, [%rd28];\n"
    "  add.f32   %f80, %f79, %f78;\n"
    "  cvt.u16.u32   %rs11, %r38;\n"
    "  shr.u32   %r46, %r38, 16;\n"
    "  cvt.u16.u32   %rs12, %r46;\n"
    "  cvt.f32.f16 %f47, %rs11;\n"
    "  cvt.f32.f16 %f48, %rs12;\n"
    "  mul.f32   %f81, %f40, %f48;\n"
    "  fma.rn.f32   %f82, %f39, %f47, %f81;\n"
    "  add.f32   %f83, %f80, %f82;\n"
    "  cvt.u16.u32   %rs13, %r39;\n"
    "  shr.u32   %r47, %r39, 16;\n"
    "  cvt.u16.u32   %rs14, %r47;\n"
    "  cvt.f32.f16 %f49, %rs13;\n"
    "  cvt.f32.f16 %f50, %rs14;\n"
    "  mul.f32   %f84, %f42, %f50;\n"
    "  fma.rn.f32   %f85, %f41, %f49, %f84;\n"
    "  add.f32   %f86, %f83, %f85;\n"
    "  cvt.u16.u32   %rs15, %r40;\n"
    "  shr.u32   %r48, %r40, 16;\n"
    "  cvt.u16.u32   %rs16, %r48;\n"
    "  cvt.f32.f16 %f51, %rs15;\n"
    "  cvt.f32.f16 %f52, %rs16;\n"
    "  mul.f32   %f87, %f44, %f52;\n"
    "  fma.rn.f32   %f88, %f43, %f51, %f87;\n"
    "  add.f32   %f89, %f86, %f88;\n"
    "  st.local.f32   [%rd28], %f89;\n"
    "  add.s32   %r49, %r161, 1;\n"
    "  cvt.u64.u32   %rd29, %r49;\n"
    "  mul.lo.s64   %rd30, %rd29, %rd5;\n"
    "  add.s64   %rd31, %rd30, %rd7;\n"
    "  shl.b64   %rd32, %rd31, 4;\n"
    "  add.s64   %rd33, %rd1, %rd32;\n"
    "  ld.global.v4.u32   {%r50, %r51, %r52, %r53}, [%rd33];\n"
    "  cvt.u16.u32   %rs17, %r50;\n"
    "  shr.u32   %r58, %r50, 16;\n"
    "  cvt.u16.u32   %rs18, %r58;\n"
    "  cvt.f32.f16 %f53, %rs17;\n"
    "  cvt.f32.f16 %f54, %rs18;\n"
    "  mul.f32   %f90, %f38, %f54;\n"
    "  fma.rn.f32   %f91, %f37, %f53, %f90;\n"
    "  ld.local.f32   %f92, [%rd28+4];\n"
    "  add.f32   %f93, %f92, %f91;\n"
    "  cvt.u16.u32   %rs19, %r51;\n"
    "  shr.u32   %r59, %r51, 16;\n"
    "  cvt.u16.u32   %rs20, %r59;\n"
    "  cvt.f32.f16 %f55, %rs19;\n"
    "  cvt.f32.f16 %f56, %rs20;\n"
    "  mul.f32   %f94, %f40, %f56;\n"
    "  fma.rn.f32   %f95, %f39, %f55, %f94;\n"
    "  add.f32   %f96, %f93, %f95;\n"
    "  cvt.u16.u32   %rs21, %r52;\n"
    "  shr.u32   %r60, %r52, 16;\n"
    "  cvt.u16.u32   %rs22, %r60;\n"
    "  cvt.f32.f16 %f57, %rs21;\n"
    "  cvt.f32.f16 %f58, %rs22;\n"
    "  mul.f32   %f97, %f42, %f58;\n"
    "  fma.rn.f32   %f98, %f41, %f57, %f97;\n"
    "  add.f32   %f99, %f96, %f98;\n"
    "  cvt.u16.u32   %rs23, %r53;\n"
    "  shr.u32   %r61, %r53, 16;\n"
    "  cvt.u16.u32   %rs24, %r61;\n"
    "  cvt.f32.f16 %f59, %rs23;\n"
    "  cvt.f32.f16 %f60, %rs24;\n"
    "  mul.f32   %f100, %f44, %f60;\n"
    "  fma.rn.f32   %f101, %f43, %f59, %f100;\n"
    "  add.f32   %f102, %f99, %f101;\n"
    "  st.local.f32   [%rd28+4], %f102;\n"
    "  add.s32   %r62, %r161, 2;\n"
    "  cvt.u64.u32   %rd34, %r62;\n"
    "  mul.lo.s64   %rd35, %rd34, %rd5;\n"
    "  add.s64   %rd36, %rd35, %rd7;\n"
    "  shl.b64   %rd37, %rd36, 4;\n"
    "  add.s64   %rd38, %rd1, %rd37;\n"
    "  ld.global.v4.u32   {%r63, %r64, %r65, %r66}, [%rd38];\n"
    "  cvt.u16.u32   %rs25, %r63;\n"
    "  shr.u32   %r71, %r63, 16;\n"
    "  cvt.u16.u32   %rs26, %r71;\n"
    "  cvt.f32.f16 %f61, %rs25;\n"
    "  cvt.f32.f16 %f62, %rs26;\n"
    "  mul.f32   %f103, %f38, %f62;\n"
    "  fma.rn.f32   %f104, %f37, %f61, %f103;\n"
    "  ld.local.f32   %f105, [%rd28+8];\n"
    "  add.f32   %f106, %f105, %f104;\n"
    "  cvt.u16.u32   %rs27, %r64;\n"
    "  shr.u32   %r72, %r64, 16;\n"
    "  cvt.u16.u32   %rs28, %r72;\n"
    "  cvt.f32.f16 %f63, %rs27;\n"
    "  cvt.f32.f16 %f64, %rs28;\n"
    "  mul.f32   %f107, %f40, %f64;\n"
    "  fma.rn.f32   %f108, %f39, %f63, %f107;\n"
    "  add.f32   %f109, %f106, %f108;\n"
    "  cvt.u16.u32   %rs29, %r65;\n"
    "  shr.u32   %r73, %r65, 16;\n"
    "  cvt.u16.u32   %rs30, %r73;\n"
    "  cvt.f32.f16 %f65, %rs29;\n"
    "  cvt.f32.f16 %f66, %rs30;\n"
    "  mul.f32   %f110, %f42, %f66;\n"
    "  fma.rn.f32   %f111, %f41, %f65, %f110;\n"
    "  add.f32   %f112, %f109, %f111;\n"
    "  cvt.u16.u32   %rs31, %r66;\n"
    "  shr.u32   %r74, %r66, 16;\n"
    "  cvt.u16.u32   %rs32, %r74;\n"
    "  cvt.f32.f16 %f67, %rs31;\n"
    "  cvt.f32.f16 %f68, %rs32;\n"
    "  mul.f32   %f113, %f44, %f68;\n"
    "  fma.rn.f32   %f114, %f43, %f67, %f113;\n"
    "  add.f32   %f115, %f112, %f114;\n"
    "  st.local.f32   [%rd28+8], %f115;\n"
    "  add.s32   %r75, %r161, 3;\n"
    "  cvt.u64.u32   %rd39, %r75;\n"
    "  mul.lo.s64   %rd40, %rd39, %rd5;\n"
    "  add.s64   %rd41, %rd40, %rd7;\n"
    "  shl.b64   %rd42, %rd41, 4;\n"
    "  add.s64   %rd43, %rd1, %rd42;\n"
    "  ld.global.v4.u32   {%r76, %r77, %r78, %r79}, [%rd43];\n"
    "  cvt.u16.u32   %rs33, %r76;\n"
    "  shr.u32   %r84, %r76, 16;\n"
    "  cvt.u16.u32   %rs34, %r84;\n"
    "  cvt.f32.f16 %f69, %rs33;\n"
    "  cvt.f32.f16 %f70, %rs34;\n"
    "  mul.f32   %f116, %f38, %f70;\n"
    "  fma.rn.f32   %f117, %f37, %f69, %f116;\n"
    "  ld.local.f32   %f118, [%rd28+12];\n"
    "  add.f32   %f119, %f118, %f117;\n"
    "  cvt.u16.u32   %rs35, %r77;\n"
    "  shr.u32   %r85, %r77, 16;\n"
    "  cvt.u16.u32   %rs36, %r85;\n"
    "  cvt.f32.f16 %f71, %rs35;\n"
    "  cvt.f32.f16 %f72, %rs36;\n"
    "  mul.f32   %f120, %f40, %f72;\n"
    "  fma.rn.f32   %f121, %f39, %f71, %f120;\n"
    "  add.f32   %f122, %f119, %f121;\n"
    "  cvt.u16.u32   %rs37, %r78;\n"
    "  shr.u32   %r86, %r78, 16;\n"
    "  cvt.u16.u32   %rs38, %r86;\n"
    "  cvt.f32.f16 %f73, %rs37;\n"
    "  cvt.f32.f16 %f74, %rs38;\n"
    "  mul.f32   %f123, %f42, %f74;\n"
    "  fma.rn.f32   %f124, %f41, %f73, %f123;\n"
    "  add.f32   %f125, %f122, %f124;\n"
    "  cvt.u16.u32   %rs39, %r79;\n"
    "  shr.u32   %r87, %r79, 16;\n"
    "  cvt.u16.u32   %rs40, %r87;\n"
    "  cvt.f32.f16 %f75, %rs39;\n"
    "  cvt.f32.f16 %f76, %rs40;\n"
    "  mul.f32   %f126, %f44, %f76;\n"
    "  fma.rn.f32   %f127, %f43, %f75, %f126;\n"
    "  add.f32   %f128, %f125, %f127;\n"
    "  st.local.f32   [%rd28+12], %f128;\n"
    "  add.s32   %r161, %r161, 4;\n"
    "  add.s32   %r160, %r160, -4;\n"
    "  setp.ne.s32   %p5, %r160, 0;\n"
    "  @%p5 bra   $L__BB18_6;\n"
    "$L__BB18_7:\n"
    "  setp.eq.s32   %p6, %r3, 0;\n"
    "  @%p6 bra   $L__BB18_11;\n"
    "  setp.eq.s32   %p7, %r3, 1;\n"
    "  cvt.u64.u32   %rd44, %r161;\n"
    "  mul.lo.s64   %rd45, %rd44, %rd5;\n"
    "  add.s64   %rd46, %rd45, %rd7;\n"
    "  shl.b64   %rd47, %rd46, 4;\n"
    "  add.s64   %rd48, %rd1, %rd47;\n"
    "  ld.global.v4.u32   {%r88, %r89, %r90, %r91}, [%rd48];\n"
    "  cvt.u16.u32   %rs41, %r88;\n"
    "  shr.u32   %r96, %r88, 16;\n"
    "  cvt.u16.u32   %rs42, %r96;\n"
    "  cvt.f32.f16 %f129, %rs41;\n"
    "  cvt.f32.f16 %f130, %rs42;\n"
    "  mul.f32   %f137, %f38, %f130;\n"
    "  fma.rn.f32   %f138, %f37, %f129, %f137;\n"
    "  mul.wide.u32   %rd49, %r161, 4;\n"
    "  add.s64   %rd8, %rd3, %rd49;\n"
    "  ld.local.f32   %f139, [%rd8];\n"
    "  add.f32   %f140, %f139, %f138;\n"
    "  cvt.u16.u32   %rs43, %r89;\n"
    "  shr.u32   %r97, %r89, 16;\n"
    "  cvt.u16.u32   %rs44, %r97;\n"
    "  cvt.f32.f16 %f131, %rs43;\n"
    "  cvt.f32.f16 %f132, %rs44;\n"
    "  mul.f32   %f141, %f40, %f132;\n"
    "  fma.rn.f32   %f142, %f39, %f131, %f141;\n"
    "  add.f32   %f143, %f140, %f142;\n"
    "  cvt.u16.u32   %rs45, %r90;\n"
    "  shr.u32   %r98, %r90, 16;\n"
    "  cvt.u16.u32   %rs46, %r98;\n"
    "  cvt.f32.f16 %f133, %rs45;\n"
    "  cvt.f32.f16 %f134, %rs46;\n"
    "  mul.f32   %f144, %f42, %f134;\n"
    "  fma.rn.f32   %f145, %f41, %f133, %f144;\n"
    "  add.f32   %f146, %f143, %f145;\n"
    "  cvt.u16.u32   %rs47, %r91;\n"
    "  shr.u32   %r99, %r91, 16;\n"
    "  cvt.u16.u32   %rs48, %r99;\n"
    "  cvt.f32.f16 %f135, %rs47;\n"
    "  cvt.f32.f16 %f136, %rs48;\n"
    "  mul.f32   %f147, %f44, %f136;\n"
    "  fma.rn.f32   %f148, %f43, %f135, %f147;\n"
    "  add.f32   %f149, %f146, %f148;\n"
    "  st.local.f32   [%rd8], %f149;\n"
    "  @%p7 bra   $L__BB18_11;\n"
    "  setp.eq.s32   %p8, %r3, 2;\n"
    "  add.s32   %r100, %r161, 1;\n"
    "  cvt.u64.u32   %rd50, %r100;\n"
    "  mul.lo.s64   %rd51, %rd50, %rd5;\n"
    "  add.s64   %rd52, %rd51, %rd7;\n"
    "  shl.b64   %rd53, %rd52, 4;\n"
    "  add.s64   %rd54, %rd1, %rd53;\n"
    "  ld.global.v4.u32   {%r101, %r102, %r103, %r104}, [%rd54];\n"
    "  cvt.u16.u32   %rs49, %r101;\n"
    "  shr.u32   %r109, %r101, 16;\n"
    "  cvt.u16.u32   %rs50, %r109;\n"
    "  cvt.f32.f16 %f150, %rs49;\n"
    "  cvt.f32.f16 %f151, %rs50;\n"
    "  mul.f32   %f158, %f38, %f151;\n"
    "  fma.rn.f32   %f159, %f37, %f150, %f158;\n"
    "  ld.local.f32   %f160, [%rd8+4];\n"
    "  add.f32   %f161, %f160, %f159;\n"
    "  cvt.u16.u32   %rs51, %r102;\n"
    "  shr.u32   %r110, %r102, 16;\n"
    "  cvt.u16.u32   %rs52, %r110;\n"
    "  cvt.f32.f16 %f152, %rs51;\n"
    "  cvt.f32.f16 %f153, %rs52;\n"
    "  mul.f32   %f162, %f40, %f153;\n"
    "  fma.rn.f32   %f163, %f39, %f152, %f162;\n"
    "  add.f32   %f164, %f161, %f163;\n"
    "  cvt.u16.u32   %rs53, %r103;\n"
    "  shr.u32   %r111, %r103, 16;\n"
    "  cvt.u16.u32   %rs54, %r111;\n"
    "  cvt.f32.f16 %f154, %rs53;\n"
    "  cvt.f32.f16 %f155, %rs54;\n"
    "  mul.f32   %f165, %f42, %f155;\n"
    "  fma.rn.f32   %f166, %f41, %f154, %f165;\n"
    "  add.f32   %f167, %f164, %f166;\n"
    "  cvt.u16.u32   %rs55, %r104;\n"
    "  shr.u32   %r112, %r104, 16;\n"
    "  cvt.u16.u32   %rs56, %r112;\n"
    "  cvt.f32.f16 %f156, %rs55;\n"
    "  cvt.f32.f16 %f157, %rs56;\n"
    "  mul.f32   %f168, %f44, %f157;\n"
    "  fma.rn.f32   %f169, %f43, %f156, %f168;\n"
    "  add.f32   %f170, %f167, %f169;\n"
    "  st.local.f32   [%rd8+4], %f170;\n"
    "  @%p8 bra   $L__BB18_11;\n"
    "  add.s32   %r113, %r161, 2;\n"
    "  cvt.u64.u32   %rd55, %r113;\n"
    "  mul.lo.s64   %rd56, %rd55, %rd5;\n"
    "  add.s64   %rd57, %rd56, %rd7;\n"
    "  shl.b64   %rd58, %rd57, 4;\n"
    "  add.s64   %rd59, %rd1, %rd58;\n"
    "  ld.global.v4.u32   {%r114, %r115, %r116, %r117}, [%rd59];\n"
    "  cvt.u16.u32   %rs57, %r114;\n"
    "  shr.u32   %r122, %r114, 16;\n"
    "  cvt.u16.u32   %rs58, %r122;\n"
    "  cvt.f32.f16 %f171, %rs57;\n"
    "  cvt.f32.f16 %f172, %rs58;\n"
    "  mul.f32   %f179, %f38, %f172;\n"
    "  fma.rn.f32   %f180, %f37, %f171, %f179;\n"
    "  ld.local.f32   %f181, [%rd8+8];\n"
    "  add.f32   %f182, %f181, %f180;\n"
    "  cvt.u16.u32   %rs59, %r115;\n"
    "  shr.u32   %r123, %r115, 16;\n"
    "  cvt.u16.u32   %rs60, %r123;\n"
    "  cvt.f32.f16 %f173, %rs59;\n"
    "  cvt.f32.f16 %f174, %rs60;\n"
    "  mul.f32   %f183, %f40, %f174;\n"
    "  fma.rn.f32   %f184, %f39, %f173, %f183;\n"
    "  add.f32   %f185, %f182, %f184;\n"
    "  cvt.u16.u32   %rs61, %r116;\n"
    "  shr.u32   %r124, %r116, 16;\n"
    "  cvt.u16.u32   %rs62, %r124;\n"
    "  cvt.f32.f16 %f175, %rs61;\n"
    "  cvt.f32.f16 %f176, %rs62;\n"
    "  mul.f32   %f186, %f42, %f176;\n"
    "  fma.rn.f32   %f187, %f41, %f175, %f186;\n"
    "  add.f32   %f188, %f185, %f187;\n"
    "  cvt.u16.u32   %rs63, %r117;\n"
    "  shr.u32   %r125, %r117, 16;\n"
    "  cvt.u16.u32   %rs64, %r125;\n"
    "  cvt.f32.f16 %f177, %rs63;\n"
    "  cvt.f32.f16 %f178, %rs64;\n"
    "  mul.f32   %f189, %f44, %f178;\n"
    "  fma.rn.f32   %f190, %f43, %f177, %f189;\n"
    "  add.f32   %f191, %f188, %f190;\n"
    "  st.local.f32   [%rd8+8], %f191;\n"
    "$L__BB18_11:\n"
    "  cvt.u32.u64   %r126, %rd7;\n"
    "  add.s32   %r158, %r126, 32;\n"
    "  setp.lt.u32   %p9, %r158, %r20;\n"
    "  @%p9 bra   $L__BB18_3;\n"
    "$L__BB18_12:\n"
    "  setp.eq.s64   %p10, %rd15, 0;\n"
    "  @%p10 bra   $L__BB18_14;\n"
    "  cvta.to.global.u64   %rd60, %rd15;\n"
    "  shl.b64   %rd61, %rd4, 1;\n"
    "  add.s64   %rd62, %rd60, %rd61;\n"
    "  ld.global.u16   %rs65, [%rd62];\n"
    "  cvt.f32.f16 %f297, %rs65;\n"
    "$L__BB18_14:\n"
    "  setp.eq.s32   %p11, %r18, 0;\n"
    "  @%p11 bra   $L__BB18_38;\n"
    "  cvt.u64.u32   %rd9, %r19;\n"
    "  and.b32    %r12, %r18, 1;\n"
    "  setp.eq.s32   %p12, %r18, 1;\n"
    "  mov.u64   %rd80, 0;\n"
    "  @%p12 bra   $L__BB18_31;\n"
    "  sub.s32   %r163, %r18, %r12;\n"
    "  mov.u32   %r162, 0;\n"
    "$L__BB18_17:\n"
    "  cvt.u64.u32   %rd10, %r162;\n"
    "  mul.wide.u32   %rd64, %r162, 4;\n"
    "  add.s64   %rd11, %rd3, %rd64;\n"
    "  ld.local.f32   %f195, [%rd11];\n"
    "  mov.u32   %r128, 16;\n"
    "  shfl.sync.bfly.b32 %f194, %f195, %r128, 31, -1;\n"
    "  add.f32   %f197, %f195, %f194;\n"
    "  mov.u32   %r129, 8;\n"
    "  shfl.sync.bfly.b32 %f196, %f197, %r129, 31, -1;\n"
    "  add.f32   %f199, %f197, %f196;\n"
    "  mov.u32   %r130, 4;\n"
    "  shfl.sync.bfly.b32 %f198, %f199, %r130, 31, -1;\n"
    "  add.f32   %f201, %f199, %f198;\n"
    "  mov.u32   %r131, 2;\n"
    "  shfl.sync.bfly.b32 %f200, %f201, %r131, 31, -1;\n"
    "  add.f32   %f203, %f201, %f200;\n"
    "  mov.u32   %r132, 1;\n"
    "  shfl.sync.bfly.b32 %f202, %f203, %r132, 31, -1;\n"
    "  add.f32   %f11, %f203, %f202;\n"
    "  setp.ne.s32   %p13, %r1, 0;\n"
    "  @%p13 bra   $L__BB18_23;\n"
    "  setp.eq.s32   %p14, %r21, 0;\n"
    "  add.f32   %f299, %f297, %f11;\n"
    "  @%p14 bra   $L__BB18_22;\n"
    "  mul.f32   %f13, %f299, 0f3F3504F3;\n"
    "  abs.f32   %f204, %f13;\n"
    "  setp.ltu.f32   %p15, %f204, 0f3F8060FE;\n"
    "  setp.ge.f32   %p16, %f204, 0f3F8060FE;\n"
    "  mul.f32   %f205, %f13, %f13;\n"
    "  selp.f32   %f206, %f204, %f205, %p16;\n"
    "  selp.f32   %f207, 0f38EB4C3A, 0f38B1E96A, %p16;\n"
    "  selp.f32   %f208, 0fBAAE005B, 0fBA574D20, %p16;\n"
    "  fma.rn.f32   %f209, %f207, %f206, %f208;\n"
    "  selp.f32   %f210, 0f3C09919F, 0f3BAAD5EA, %p16;\n"
    "  fma.rn.f32   %f211, %f209, %f206, %f210;\n"
    "  selp.f32   %f212, 0fBD24D99A, 0fBCDC1BE7, %p16;\n"
    "  fma.rn.f32   %f213, %f211, %f206, %f212;\n"
    "  selp.f32   %f214, 0f3E235519, 0f3DE718AF, %p16;\n"
    "  fma.rn.f32   %f215, %f213, %f206, %f214;\n"
    "  selp.f32   %f216, 0f3F69B4F9, 0fBEC093AC, %p16;\n"
    "  fma.rn.f32   %f217, %f215, %f206, %f216;\n"
    "  selp.f32   %f218, 0f3F210A14, 0f3E0375D3, %p16;\n"
    "  fma.rn.f32   %f219, %f217, %f206, %f218;\n"
    "  neg.f32   %f220, %f204;\n"
    "  selp.f32   %f221, %f220, %f13, %p16;\n"
    "  fma.rn.f32   %f298, %f219, %f221, %f221;\n"
    "  @%p15 bra   $L__BB18_21;\n"
    "  ex2.approx.ftz.f32   %f222, %f298;\n"
    "  mov.f32   %f223, 0f3F800000;\n"
    "  sub.f32   %f224, %f223, %f222;\n"
    "  mov.b32   %r133, %f224;\n"
    "  mov.b32   %r134, %f13;\n"
    "  and.b32    %r135, %r134, -2147483648;\n"
    "  or.b32    %r136, %r135, %r133;\n"
    "  mov.b32   %f298, %r136;\n"
    "$L__BB18_21:\n"
    "  add.f32   %f225, %f298, 0f3F800000;\n"
    "  mul.f32   %f226, %f299, 0f3F000000;\n"
    "  mul.f32   %f299, %f226, %f225;\n"
    "$L__BB18_22:\n"
    "  cvt.rn.f16.f32 %rs66, %f299;\n"
    "  mul.lo.s64   %rd65, %rd10, %rd9;\n"
    "  add.s64   %rd66, %rd65, %rd4;\n"
    "  shl.b64   %rd67, %rd66, 1;\n"
    "  add.s64   %rd68, %rd2, %rd67;\n"
    "  st.global.u16   [%rd68], %rs66;\n"
    "$L__BB18_23:\n"
    "  ld.local.f32   %f229, [%rd11+4];\n"
    "  shfl.sync.bfly.b32 %f228, %f229, %r128, 31, -1;\n"
    "  add.f32   %f231, %f229, %f228;\n"
    "  shfl.sync.bfly.b32 %f230, %f231, %r129, 31, -1;\n"
    "  add.f32   %f233, %f231, %f230;\n"
    "  shfl.sync.bfly.b32 %f232, %f233, %r130, 31, -1;\n"
    "  add.f32   %f235, %f233, %f232;\n"
    "  shfl.sync.bfly.b32 %f234, %f235, %r131, 31, -1;\n"
    "  add.f32   %f237, %f235, %f234;\n"
    "  shfl.sync.bfly.b32 %f236, %f237, %r132, 31, -1;\n"
    "  @%p13 bra   $L__BB18_29;\n"
    "  setp.eq.s32   %p18, %r21, 0;\n"
    "  add.f32   %f238, %f237, %f236;\n"
    "  add.f32   %f301, %f297, %f238;\n"
    "  @%p18 bra   $L__BB18_28;\n"
    "  mul.f32   %f22, %f301, 0f3F3504F3;\n"
    "  abs.f32   %f239, %f22;\n"
    "  setp.ltu.f32   %p19, %f239, 0f3F8060FE;\n"
    "  setp.ge.f32   %p20, %f239, 0f3F8060FE;\n"
    "  mul.f32   %f240, %f22, %f22;\n"
    "  selp.f32   %f241, %f239, %f240, %p20;\n"
    "  selp.f32   %f242, 0f38EB4C3A, 0f38B1E96A, %p20;\n"
    "  selp.f32   %f243, 0fBAAE005B, 0fBA574D20, %p20;\n"
    "  fma.rn.f32   %f244, %f242, %f241, %f243;\n"
    "  selp.f32   %f245, 0f3C09919F, 0f3BAAD5EA, %p20;\n"
    "  fma.rn.f32   %f246, %f244, %f241, %f245;\n"
    "  selp.f32   %f247, 0fBD24D99A, 0fBCDC1BE7, %p20;\n"
    "  fma.rn.f32   %f248, %f246, %f241, %f247;\n"
    "  selp.f32   %f249, 0f3E235519, 0f3DE718AF, %p20;\n"
    "  fma.rn.f32   %f250, %f248, %f241, %f249;\n"
    "  selp.f32   %f251, 0f3F69B4F9, 0fBEC093AC, %p20;\n"
    "  fma.rn.f32   %f252, %f250, %f241, %f251;\n"
    "  selp.f32   %f253, 0f3F210A14, 0f3E0375D3, %p20;\n"
    "  fma.rn.f32   %f254, %f252, %f241, %f253;\n"
    "  neg.f32   %f255, %f239;\n"
    "  selp.f32   %f256, %f255, %f22, %p20;\n"
    "  fma.rn.f32   %f300, %f254, %f256, %f256;\n"
    "  @%p19 bra   $L__BB18_27;\n"
    "  ex2.approx.ftz.f32   %f257, %f300;\n"
    "  mov.f32   %f258, 0f3F800000;\n"
    "  sub.f32   %f259, %f258, %f257;\n"
    "  mov.b32   %r142, %f259;\n"
    "  mov.b32   %r143, %f22;\n"
    "  and.b32    %r144, %r143, -2147483648;\n"
    "  or.b32    %r145, %r144, %r142;\n"
    "  mov.b32   %f300, %r145;\n"
    "$L__BB18_27:\n"
    "  add.f32   %f260, %f300, 0f3F800000;\n"
    "  mul.f32   %f261, %f301, 0f3F000000;\n"
    "  mul.f32   %f301, %f261, %f260;\n"
    "$L__BB18_28:\n"
    "  cvt.rn.f16.f32 %rs67, %f301;\n"
    "  cvt.u32.u64   %r146, %rd10;\n"
    "  add.s32   %r147, %r146, 1;\n"
    "  cvt.u64.u32   %rd69, %r147;\n"
    "  mul.lo.s64   %rd70, %rd69, %rd9;\n"
    "  add.s64   %rd71, %rd70, %rd4;\n"
    "  shl.b64   %rd72, %rd71, 1;\n"
    "  add.s64   %rd73, %rd2, %rd72;\n"
    "  st.global.u16   [%rd73], %rs67;\n"
    "$L__BB18_29:\n"
    "  cvt.u32.u64   %r148, %rd10;\n"
    "  add.s32   %r162, %r148, 2;\n"
    "  add.s32   %r163, %r163, -2;\n"
    "  setp.ne.s32   %p21, %r163, 0;\n"
    "  @%p21 bra   $L__BB18_17;\n"
    "  cvt.u64.u32   %rd80, %r162;\n"
    "$L__BB18_31:\n"
    "  setp.eq.s32   %p22, %r12, 0;\n"
    "  @%p22 bra   $L__BB18_38;\n"
    "  setp.ne.s32   %p23, %r1, 0;\n"
    "  shl.b64   %rd74, %rd80, 2;\n"
    "  add.s64   %rd75, %rd3, %rd74;\n"
    "  ld.local.f32   %f264, [%rd75];\n"
    "  mov.u32   %r149, 16;\n"
    "  shfl.sync.bfly.b32 %f263, %f264, %r149, 31, -1;\n"
    "  add.f32   %f266, %f264, %f263;\n"
    "  mov.u32   %r150, 8;\n"
    "  shfl.sync.bfly.b32 %f265, %f266, %r150, 31, -1;\n"
    "  add.f32   %f268, %f266, %f265;\n"
    "  mov.u32   %r151, 4;\n"
    "  shfl.sync.bfly.b32 %f267, %f268, %r151, 31, -1;\n"
    "  add.f32   %f270, %f268, %f267;\n"
    "  mov.u32   %r152, 2;\n"
    "  shfl.sync.bfly.b32 %f269, %f270, %r152, 31, -1;\n"
    "  add.f32   %f272, %f270, %f269;\n"
    "  mov.u32   %r153, 1;\n"
    "  shfl.sync.bfly.b32 %f271, %f272, %r153, 31, -1;\n"
    "  add.f32   %f28, %f272, %f271;\n"
    "  @%p23 bra   $L__BB18_38;\n"
    "  setp.eq.s32   %p24, %r21, 0;\n"
    "  add.f32   %f303, %f297, %f28;\n"
    "  @%p24 bra   $L__BB18_37;\n"
    "  mul.f32   %f30, %f303, 0f3F3504F3;\n"
    "  abs.f32   %f273, %f30;\n"
    "  setp.ltu.f32   %p25, %f273, 0f3F8060FE;\n"
    "  setp.ge.f32   %p26, %f273, 0f3F8060FE;\n"
    "  mul.f32   %f274, %f30, %f30;\n"
    "  selp.f32   %f275, %f273, %f274, %p26;\n"
    "  selp.f32   %f276, 0f38EB4C3A, 0f38B1E96A, %p26;\n"
    "  selp.f32   %f277, 0fBAAE005B, 0fBA574D20, %p26;\n"
    "  fma.rn.f32   %f278, %f276, %f275, %f277;\n"
    "  selp.f32   %f279, 0f3C09919F, 0f3BAAD5EA, %p26;\n"
    "  fma.rn.f32   %f280, %f278, %f275, %f279;\n"
    "  selp.f32   %f281, 0fBD24D99A, 0fBCDC1BE7, %p26;\n"
    "  fma.rn.f32   %f282, %f280, %f275, %f281;\n"
    "  selp.f32   %f283, 0f3E235519, 0f3DE718AF, %p26;\n"
    "  fma.rn.f32   %f284, %f282, %f275, %f283;\n"
    "  selp.f32   %f285, 0f3F69B4F9, 0fBEC093AC, %p26;\n"
    "  fma.rn.f32   %f286, %f284, %f275, %f285;\n"
    "  selp.f32   %f287, 0f3F210A14, 0f3E0375D3, %p26;\n"
    "  fma.rn.f32   %f288, %f286, %f275, %f287;\n"
    "  neg.f32   %f289, %f273;\n"
    "  selp.f32   %f290, %f289, %f30, %p26;\n"
    "  fma.rn.f32   %f302, %f288, %f290, %f290;\n"
    "  @%p25 bra   $L__BB18_36;\n"
    "  ex2.approx.ftz.f32   %f291, %f302;\n"
    "  mov.f32   %f292, 0f3F800000;\n"
    "  sub.f32   %f293, %f292, %f291;\n"
    "  mov.b32   %r154, %f293;\n"
    "  mov.b32   %r155, %f30;\n"
    "  and.b32    %r156, %r155, -2147483648;\n"
    "  or.b32    %r157, %r156, %r154;\n"
    "  mov.b32   %f302, %r157;\n"
    "$L__BB18_36:\n"
    "  add.f32   %f294, %f302, 0f3F800000;\n"
    "  mul.f32   %f295, %f303, 0f3F000000;\n"
    "  mul.f32   %f303, %f295, %f294;\n"
    "$L__BB18_37:\n"
    "  cvt.rn.f16.f32 %rs68, %f303;\n"
    "  mul.lo.s64   %rd76, %rd80, %rd9;\n"
    "  add.s64   %rd77, %rd76, %rd4;\n"
    "  shl.b64   %rd78, %rd77, 1;\n"
    "  add.s64   %rd79, %rd2, %rd78;\n"
    "  st.global.u16   [%rd79], %rs68;\n"
    "$L__BB18_38:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_argmax_step(\n"
    "  .param .u64 whisper_argmax_step_param_0,\n"
    "  .param .u64 whisper_argmax_step_param_1,\n"
    "  .param .u64 whisper_argmax_step_param_2,\n"
    "  .param .u64 whisper_argmax_step_param_3,\n"
    "  .param .u32 whisper_argmax_step_param_4,\n"
    "  .param .u32 whisper_argmax_step_param_5,\n"
    "  .param .u32 whisper_argmax_step_param_6,\n"
    "  .param .u32 whisper_argmax_step_param_7,\n"
    "  .param .u32 whisper_argmax_step_param_8,\n"
    "  .param .u32 whisper_argmax_step_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<86>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<48>;\n"
    "  .reg .b32   %r<91>;\n"
    "  .reg .b64   %rd<27>;\n"
    "  .shared .align 4 .b8 _ZZ19whisper_argmax_stepE5s_val[32];\n"
    "  .shared .align 4 .b8 _ZZ19whisper_argmax_stepE5s_idx[32];\n"
    "  ld.param.u64   %rd7, [whisper_argmax_step_param_0];\n"
    "  ld.param.u64   %rd4, [whisper_argmax_step_param_1];\n"
    "  ld.param.u64   %rd5, [whisper_argmax_step_param_2];\n"
    "  ld.param.u64   %rd6, [whisper_argmax_step_param_3];\n"
    "  ld.param.u32   %r37, [whisper_argmax_step_param_4];\n"
    "  ld.param.u32   %r31, [whisper_argmax_step_param_5];\n"
    "  ld.param.u32   %r32, [whisper_argmax_step_param_6];\n"
    "  ld.param.u32   %r33, [whisper_argmax_step_param_7];\n"
    "  ld.param.u32   %r34, [whisper_argmax_step_param_8];\n"
    "  ld.param.u32   %r35, [whisper_argmax_step_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd7;\n"
    "  mov.u32 %r36, %ctaid.x;\n"
    "  setp.ge.u32   %p19, %r36, %r37;\n"
    "  @%p19 bra   $L__BB19_32;\n"
    "  mov.u32 %r85, %tid.x;\n"
    "  and.b32    %r3, %r85, 31;\n"
    "  shr.u32   %r4, %r85, 5;\n"
    "  cvt.u64.u32   %rd2, %r36;\n"
    "  mul.wide.u32   %rd3, %r36, %r32;\n"
    "  setp.ge.u32   %p20, %r85, %r31;\n"
    "  mov.u32   %r89, 0;\n"
    "  mov.f32   %f46, 0fFF7FFFFF;\n"
    "  @%p20 bra   $L__BB19_9;\n"
    "  mov.f32   %f46, 0fFF7FFFFF;\n"
    "  mov.u32   %r89, 0;\n"
    "  setp.eq.s32   %p21, %r34, 0;\n"
    "  @%p21 bra   $L__BB19_6;\n"
    "$L__BB19_3:\n"
    "  cvt.u64.u32   %rd8, %r85;\n"
    "  add.s64   %rd9, %rd3, %rd8;\n"
    "  shl.b64   %rd10, %rd9, 2;\n"
    "  add.s64   %rd11, %rd1, %rd10;\n"
    "  ld.global.f32   %f2, [%rd11];\n"
    "  setp.gt.f32   %p23, %f2, %f46;\n"
    "  mov.pred   %p77, -1;\n"
    "  @%p23 bra   $L__BB19_5;\n"
    "  setp.eq.f32   %p24, %f2, %f46;\n"
    "  setp.lt.u32   %p25, %r85, %r89;\n"
    "  and.pred    %p77, %p25, %p24;\n"
    "$L__BB19_5:\n"
    "  selp.f32   %f46, %f2, %f46, %p77;\n"
    "  selp.b32   %r89, %r85, %r89, %p77;\n"
    "  add.s32   %r85, %r85, 256;\n"
    "  setp.lt.u32   %p26, %r85, %r31;\n"
    "  @%p26 bra   $L__BB19_3;\n"
    "  bra.uni   $L__BB19_9;\n"
    "$L__BB19_6:\n"
    "  cvt.u64.u32   %rd12, %r85;\n"
    "  add.s64   %rd13, %rd3, %rd12;\n"
    "  shl.b64   %rd14, %rd13, 1;\n"
    "  add.s64   %rd15, %rd1, %rd14;\n"
    "  ld.global.u16   %rs1, [%rd15];\n"
    "  cvt.f32.f16 %f26, %rs1;\n"
    "  setp.gt.f32   %p28, %f26, %f46;\n"
    "  mov.pred   %p78, -1;\n"
    "  @%p28 bra   $L__BB19_8;\n"
    "  setp.eq.f32   %p29, %f26, %f46;\n"
    "  setp.lt.u32   %p30, %r85, %r89;\n"
    "  and.pred    %p78, %p30, %p29;\n"
    "$L__BB19_8:\n"
    "  selp.f32   %f46, %f26, %f46, %p78;\n"
    "  selp.b32   %r89, %r85, %r89, %p78;\n"
    "  add.s32   %r85, %r85, 256;\n"
    "  setp.lt.u32   %p31, %r85, %r31;\n"
    "  @%p31 bra   $L__BB19_6;\n"
    "$L__BB19_9:\n"
    "  mov.u32   %r45, 16;\n"
    "  shfl.sync.bfly.b32 %f27, %f46, %r45, 31, -1;\n"
    "  shfl.sync.bfly.b32 %r43, %r89, %r45, 31, -1;\n"
    "  setp.gt.f32   %p33, %f27, %f46;\n"
    "  mov.pred   %p80, -1;\n"
    "  mov.pred   %p79, %p80;\n"
    "  @%p33 bra   $L__BB19_11;\n"
    "  setp.eq.f32   %p34, %f27, %f46;\n"
    "  setp.lt.u32   %p35, %r43, %r89;\n"
    "  and.pred    %p79, %p34, %p35;\n"
    "$L__BB19_11:\n"
    "  selp.f32   %f30, %f27, %f46, %p79;\n"
    "  mov.u32   %r49, 8;\n"
    "  shfl.sync.bfly.b32 %f29, %f30, %r49, 31, -1;\n"
    "  selp.b32   %r48, %r43, %r89, %p79;\n"
    "  shfl.sync.bfly.b32 %r47, %r48, %r49, 31, -1;\n"
    "  setp.gt.f32   %p37, %f29, %f30;\n"
    "  @%p37 bra   $L__BB19_13;\n"
    "  setp.eq.f32   %p38, %f29, %f30;\n"
    "  setp.lt.u32   %p39, %r47, %r48;\n"
    "  and.pred    %p80, %p38, %p39;\n"
    "$L__BB19_13:\n"
    "  selp.f32   %f32, %f29, %f30, %p80;\n"
    "  mov.u32   %r53, 4;\n"
    "  shfl.sync.bfly.b32 %f31, %f32, %r53, 31, -1;\n"
    "  selp.b32   %r52, %r47, %r48, %p80;\n"
    "  shfl.sync.bfly.b32 %r51, %r52, %r53, 31, -1;\n"
    "  setp.gt.f32   %p41, %f31, %f32;\n"
    "  mov.pred   %p82, -1;\n"
    "  mov.pred   %p81, %p82;\n"
    "  @%p41 bra   $L__BB19_15;\n"
    "  setp.eq.f32   %p42, %f31, %f32;\n"
    "  setp.lt.u32   %p43, %r51, %r52;\n"
    "  and.pred    %p81, %p42, %p43;\n"
    "$L__BB19_15:\n"
    "  selp.f32   %f34, %f31, %f32, %p81;\n"
    "  mov.u32   %r57, 2;\n"
    "  shfl.sync.bfly.b32 %f33, %f34, %r57, 31, -1;\n"
    "  selp.b32   %r56, %r51, %r52, %p81;\n"
    "  shfl.sync.bfly.b32 %r55, %r56, %r57, 31, -1;\n"
    "  setp.gt.f32   %p45, %f33, %f34;\n"
    "  @%p45 bra   $L__BB19_17;\n"
    "  setp.eq.f32   %p46, %f33, %f34;\n"
    "  setp.lt.u32   %p47, %r55, %r56;\n"
    "  and.pred    %p82, %p46, %p47;\n"
    "$L__BB19_17:\n"
    "  selp.f32   %f36, %f33, %f34, %p82;\n"
    "  mov.u32   %r61, 1;\n"
    "  shfl.sync.bfly.b32 %f35, %f36, %r61, 31, -1;\n"
    "  selp.b32   %r60, %r55, %r56, %p82;\n"
    "  shfl.sync.bfly.b32 %r59, %r60, %r61, 31, -1;\n"
    "  setp.gt.f32   %p49, %f35, %f36;\n"
    "  mov.pred   %p83, -1;\n"
    "  @%p49 bra   $L__BB19_19;\n"
    "  setp.eq.f32   %p50, %f35, %f36;\n"
    "  setp.lt.u32   %p51, %r59, %r60;\n"
    "  and.pred    %p83, %p50, %p51;\n"
    "$L__BB19_19:\n"
    "  selp.f32   %f17, %f35, %f36, %p83;\n"
    "  selp.b32   %r23, %r59, %r60, %p83;\n"
    "  setp.ne.s32   %p52, %r3, 0;\n"
    "  @%p52 bra   $L__BB19_21;\n"
    "  shl.b32   %r62, %r4, 2;\n"
    "  mov.u32   %r63, _ZZ19whisper_argmax_stepE5s_val;\n"
    "  add.s32   %r64, %r63, %r62;\n"
    "  st.shared.f32   [%r64], %f17;\n"
    "  mov.u32   %r65, _ZZ19whisper_argmax_stepE5s_idx;\n"
    "  add.s32   %r66, %r65, %r62;\n"
    "  st.shared.u32   [%r66], %r23;\n"
    "$L__BB19_21:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p53, %r4, 0;\n"
    "  @%p53 bra   $L__BB19_32;\n"
    "  setp.gt.u32   %p54, %r3, 7;\n"
    "  mov.u32   %r90, -1;\n"
    "  mov.f32   %f47, 0fFF7FFFFF;\n"
    "  @%p54 bra   $L__BB19_24;\n"
    "  shl.b32   %r68, %r3, 2;\n"
    "  mov.u32   %r69, _ZZ19whisper_argmax_stepE5s_val;\n"
    "  add.s32   %r70, %r69, %r68;\n"
    "  ld.shared.f32   %f47, [%r70];\n"
    "  mov.u32   %r71, _ZZ19whisper_argmax_stepE5s_idx;\n"
    "  add.s32   %r72, %r71, %r68;\n"
    "  ld.shared.u32   %r90, [%r72];\n"
    "$L__BB19_24:\n"
    "  mov.u32   %r76, 4;\n"
    "  shfl.sync.bfly.b32 %f38, %f47, %r76, 31, -1;\n"
    "  shfl.sync.bfly.b32 %r74, %r90, %r76, 31, -1;\n"
    "  setp.gt.f32   %p56, %f38, %f47;\n"
    "  mov.pred   %p85, -1;\n"
    "  mov.pred   %p84, %p85;\n"
    "  @%p56 bra   $L__BB19_26;\n"
    "  setp.eq.f32   %p57, %f38, %f47;\n"
    "  setp.lt.u32   %p58, %r74, %r90;\n"
    "  and.pred    %p84, %p57, %p58;\n"
    "$L__BB19_26:\n"
    "  selp.f32   %f41, %f38, %f47, %p84;\n"
    "  mov.u32   %r80, 2;\n"
    "  shfl.sync.bfly.b32 %f40, %f41, %r80, 31, -1;\n"
    "  selp.b32   %r79, %r74, %r90, %p84;\n"
    "  shfl.sync.bfly.b32 %r78, %r79, %r80, 31, -1;\n"
    "  setp.gt.f32   %p60, %f40, %f41;\n"
    "  @%p60 bra   $L__BB19_28;\n"
    "  setp.eq.f32   %p61, %f40, %f41;\n"
    "  setp.lt.u32   %p62, %r78, %r79;\n"
    "  and.pred    %p85, %p61, %p62;\n"
    "$L__BB19_28:\n"
    "  selp.f32   %f43, %f40, %f41, %p85;\n"
    "  mov.u32   %r84, 1;\n"
    "  shfl.sync.bfly.b32 %f42, %f43, %r84, 31, -1;\n"
    "  selp.b32   %r83, %r78, %r79, %p85;\n"
    "  shfl.sync.bfly.b32 %r82, %r83, %r84, 31, -1;\n"
    "  setp.gt.f32   %p63, %f42, %f43;\n"
    "  setp.eq.f32   %p64, %f42, %f43;\n"
    "  setp.lt.u32   %p65, %r82, %r83;\n"
    "  and.pred    %p66, %p64, %p65;\n"
    "  or.pred    %p67, %p63, %p66;\n"
    "  selp.b32   %r29, %r82, %r83, %p67;\n"
    "  @%p52 bra   $L__BB19_32;\n"
    "  cvta.to.global.u64   %rd16, %rd4;\n"
    "  shl.b64   %rd17, %rd2, 2;\n"
    "  add.s64   %rd18, %rd16, %rd17;\n"
    "  st.global.u32   [%rd18], %r29;\n"
    "  setp.eq.s64   %p69, %rd5, 0;\n"
    "  setp.eq.s32   %p70, %r35, 0;\n"
    "  or.pred    %p71, %p69, %p70;\n"
    "  setp.eq.s64   %p72, %rd6, 0;\n"
    "  or.pred    %p73, %p72, %p71;\n"
    "  @%p73 bra   $L__BB19_32;\n"
    "  cvta.to.global.u64   %rd19, %rd6;\n"
    "  ld.global.u32   %r30, [%rd19];\n"
    "  setp.lt.s32   %p74, %r30, 0;\n"
    "  setp.ge.u32   %p75, %r30, %r33;\n"
    "  or.pred    %p76, %p74, %p75;\n"
    "  @%p76 bra   $L__BB19_32;\n"
    "  cvt.u64.u32   %rd20, %r33;\n"
    "  mul.lo.s64   %rd21, %rd2, %rd20;\n"
    "  cvt.u64.u32   %rd22, %r30;\n"
    "  add.s64   %rd23, %rd21, %rd22;\n"
    "  cvta.to.global.u64   %rd24, %rd5;\n"
    "  shl.b64   %rd25, %rd23, 2;\n"
    "  add.s64   %rd26, %rd24, %rd25;\n"
    "  st.global.u32   [%rd26], %r29;\n"
    "$L__BB19_32:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_cast_f16_to_f32(\n"
    "  .param .u64 whisper_cast_f16_to_f32_param_0,\n"
    "  .param .u64 whisper_cast_f16_to_f32_param_1,\n"
    "  .param .u64 whisper_cast_f16_to_f32_param_2\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<2>;\n"
    "  .reg .b32   %r<7>;\n"
    "  .reg .b64   %rd<17>;\n"
    "  ld.param.u64   %rd7, [whisper_cast_f16_to_f32_param_0];\n"
    "  ld.param.u64   %rd8, [whisper_cast_f16_to_f32_param_1];\n"
    "  ld.param.u64   %rd9, [whisper_cast_f16_to_f32_param_2];\n"
    "  mov.u32 %r3, %ntid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  mul.wide.u32   %rd10, %r5, 256;\n"
    "  mov.u32 %r6, %tid.x;\n"
    "  cvt.u64.u32   %rd11, %r6;\n"
    "  add.s64   %rd16, %rd10, %rd11;\n"
    "  setp.ge.u64   %p1, %rd16, %rd9;\n"
    "  @%p1 bra   $L__BB20_3;\n"
    "  cvta.to.global.u64   %rd2, %rd8;\n"
    "  mul.wide.u32   %rd3, %r4, %r3;\n"
    "  cvta.to.global.u64   %rd4, %rd7;\n"
    "$L__BB20_2:\n"
    "  shl.b64   %rd12, %rd16, 1;\n"
    "  add.s64   %rd13, %rd4, %rd12;\n"
    "  ld.global.u16   %rs1, [%rd13];\n"
    "  cvt.f32.f16 %f1, %rs1;\n"
    "  shl.b64   %rd14, %rd16, 2;\n"
    "  add.s64   %rd15, %rd2, %rd14;\n"
    "  st.global.f32   [%rd15], %f1;\n"
    "  add.s64   %rd16, %rd16, %rd3;\n"
    "  setp.lt.u64   %p2, %rd16, %rd9;\n"
    "  @%p2 bra   $L__BB20_2;\n"
    "$L__BB20_3:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_randn_f16(\n"
    "  .param .u64 whisper_randn_f16_param_0,\n"
    "  .param .u64 whisper_randn_f16_param_1,\n"
    "  .param .u32 whisper_randn_f16_param_2,\n"
    "  .param .f32 whisper_randn_f16_param_3,\n"
    "  .param .f32 whisper_randn_f16_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<13>;\n"
    "  .reg .b32   %r<24>;\n"
    "  .reg .b64   %rd<13>;\n"
    "  ld.param.u64   %rd5, [whisper_randn_f16_param_0];\n"
    "  ld.param.u64   %rd6, [whisper_randn_f16_param_1];\n"
    "  ld.param.u32   %r2, [whisper_randn_f16_param_2];\n"
    "  ld.param.f32   %f1, [whisper_randn_f16_param_3];\n"
    "  ld.param.f32   %f2, [whisper_randn_f16_param_4];\n"
    "  mov.u32 %r3, %ntid.x;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  mul.wide.u32   %rd1, %r4, %r3;\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  mul.wide.u32   %rd7, %r5, 256;\n"
    "  mov.u32 %r6, %tid.x;\n"
    "  cvt.u64.u32   %rd8, %r6;\n"
    "  add.s64   %rd12, %rd7, %rd8;\n"
    "  setp.ge.u64   %p1, %rd12, %rd6;\n"
    "  @%p1 bra   $L__BB21_3;\n"
    "  mul.lo.s32   %r1, %r2, -1640531535;\n"
    "  cvta.to.global.u64   %rd9, %rd5;\n"
    "$L__BB21_2:\n"
    "  cvt.u32.u64   %r7, %rd12;\n"
    "  mad.lo.s32   %r8, %r7, 747796405, -1403630843;\n"
    "  xor.b32    %r9, %r8, %r2;\n"
    "  shr.u32   %r10, %r9, 28;\n"
    "  add.s32   %r11, %r10, 4;\n"
    "  shr.u32   %r12, %r9, %r11;\n"
    "  xor.b32    %r13, %r12, %r9;\n"
    "  mul.lo.s32   %r14, %r13, 277803737;\n"
    "  shr.u32   %r15, %r14, 22;\n"
    "  xor.b32    %r16, %r15, %r14;\n"
    "  mad.lo.s32   %r17, %r16, 1664525, 1013904223;\n"
    "  xor.b32    %r18, %r17, %r1;\n"
    "  shr.u32   %r19, %r18, 16;\n"
    "  and.b32    %r20, %r16, 65535;\n"
    "  cvt.rn.f32.u32   %f4, %r20;\n"
    "  shr.u32   %r21, %r14, 16;\n"
    "  cvt.rn.f32.u32   %f5, %r21;\n"
    "  add.f32   %f6, %f5, %f4;\n"
    "  and.b32    %r22, %r18, 65535;\n"
    "  xor.b32    %r23, %r22, %r19;\n"
    "  cvt.rn.f32.u32   %f7, %r23;\n"
    "  add.f32   %f8, %f6, %f7;\n"
    "  cvt.rn.f32.u32   %f9, %r19;\n"
    "  add.f32   %f10, %f8, %f9;\n"
    "  fma.rn.f32   %f11, %f10, 0f37800000, 0fC0000000;\n"
    "  mul.f32   %f12, %f11, 0f3FDDB3D7;\n"
    "  fma.rn.f32   %f3, %f12, %f2, %f1;\n"
    "  cvt.rn.f16.f32 %rs1, %f3;\n"
    "  shl.b64   %rd10, %rd12, 1;\n"
    "  add.s64   %rd11, %rd9, %rd10;\n"
    "  st.global.u16   [%rd11], %rs1;\n"
    "  add.s64   %rd12, %rd12, %rd1;\n"
    "  setp.lt.u64   %p2, %rd12, %rd6;\n"
    "  @%p2 bra   $L__BB21_2;\n"
    "$L__BB21_3:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_pos_set(\n"
    "  .param .u64 whisper_pos_set_param_0,\n"
    "  .param .u32 whisper_pos_set_param_1\n"
    ")\n"
    ".maxntid 32, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .b32   %r<3>;\n"
    "  .reg .b64   %rd<3>;\n"
    "  ld.param.u64   %rd1, [whisper_pos_set_param_0];\n"
    "  ld.param.u32   %r1, [whisper_pos_set_param_1];\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  setp.ne.s32   %p1, %r2, 0;\n"
    "  @%p1 bra   $L__BB22_2;\n"
    "  cvta.to.global.u64   %rd2, %rd1;\n"
    "  st.global.u32   [%rd2], %r1;\n"
    "$L__BB22_2:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry whisper_pos_advance(\n"
    "  .param .u64 whisper_pos_advance_param_0,\n"
    "  .param .u32 whisper_pos_advance_param_1\n"
    ")\n"
    ".maxntid 32, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .b32   %r<5>;\n"
    "  .reg .b64   %rd<3>;\n"
    "  ld.param.u64   %rd1, [whisper_pos_advance_param_0];\n"
    "  ld.param.u32   %r1, [whisper_pos_advance_param_1];\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  setp.ne.s32   %p1, %r2, 0;\n"
    "  @%p1 bra   $L__BB23_2;\n"
    "  cvta.to.global.u64   %rd2, %rd1;\n"
    "  ld.global.u32   %r3, [%rd2];\n"
    "  add.s32   %r4, %r3, %r1;\n"
    "  st.global.u32   [%rd2], %r4;\n"
    "$L__BB23_2:\n"
    "  ret;\n"
    "}\n";
/* END GENERATED RT_WHISPER_PTX */

enum {
    RT_WH_FN_AUDIO_FRAME = 0,
    RT_WH_FN_DFT_POWER,
    RT_WH_FN_LOG_MEL_NORM,
    RT_WH_FN_CONV1D_WPREP,
    RT_WH_FN_IM2COL_CONV1,
    RT_WH_FN_GELU_IM2COL_S2,
    RT_WH_FN_GELU_EXACT_V4,
    RT_WH_FN_GELU_ADD_POS,
    RT_WH_FN_LAYERNORM_F16,
    RT_WH_FN_SPLIT_QKV_BHSD,
    RT_WH_FN_SPLIT_KV_BHSD,
    RT_WH_FN_BHSD_TO_BSD,
    RT_WH_FN_ENC_ATTN_F16,
    RT_WH_FN_DEC_EMBED_LN,
    RT_WH_FN_SELF_ATTN_D64,
    RT_WH_FN_CROSS_SPLITK_D64,
    RT_WH_FN_CROSS_REDUCE_D64,
    RT_WH_FN_F16_GEMV_M1,
    RT_WH_FN_F16_MMA_SMALLM,
    RT_WH_FN_ARGMAX_STEP,
    RT_WH_FN_CAST_F16_F32,
    RT_WH_FN_RANDN_F16,
    RT_WH_FN_POS_SET,
    RT_WH_FN_POS_ADVANCE,
    RT_WH_FN_COUNT
};

typedef struct {
    CUcontext owner_ctx;
    CUmodule mod;
    CUfunction fn[RT_WH_FN_COUNT];
} RtWhisperState;

static void rt_wh_shutdown(RtState *st) {
    RtWhisperState *ws = st ? (RtWhisperState *)st->wh_state : NULL;
    if (!ws) return;
    if (ws->mod && st->is_cuda && st->cu.loaded && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck &&
        st->cu.cuModuleUnload && ws->owner_ctx == st->cu.ctx) {
        (void)st->cu.cuModuleUnload(ws->mod);
    } else if (ws->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)ws->mod);
    }
    free(ws);
    st->wh_state = NULL;
}

static bool rt_wh_mul2(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_wh_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t ab = 0;
    return !__builtin_mul_overflow(a, b, &ab) && !__builtin_mul_overflow(ab, c, out);
}

static bool rt_wh_mul4(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t *out) {
    uint64_t ab = 0, abc = 0;
    return !__builtin_mul_overflow(a, b, &ab) && !__builtin_mul_overflow(ab, c, &abc) &&
           !__builtin_mul_overflow(abc, d, out);
}

static bool rt_wh_fits(const RtSlot *s, RtDtype dt, uint64_t need) {
    return s && s->is_cuda && s->dtype == dt && s->numel >= 0 && (uint64_t)s->numel >= need;
}

static unsigned rt_wh_grid_cap(uint64_t items, unsigned bx, unsigned cap) {
    uint64_t g = (items + (uint64_t)bx - 1u) / (uint64_t)bx;
    if (g > (uint64_t)cap) g = (uint64_t)cap;
    return (unsigned)g;
}

static int rt_wh_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return -1;
}

static bool rt_wh_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        rt_wh_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "Whisper kernels require a physical CUDA backend");
        return false;
    }
    RtWhisperState *ws = (RtWhisperState *)st->wh_state;
    if (ws && ws->mod && ws->owner_ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) {
        rt_wh_err(errcode, "ERR_CAPTURE", errbuf, errsz, "call WHISPER_PREPARE before CUDA Graph capture");
        return false;
    }
    if (!ws) {
        ws = (RtWhisperState *)calloc(1, sizeof(*ws));
        if (!ws) {
            rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "Whisper state allocation failed");
            return false;
        }
        st->wh_state = ws;
    }
    if (ws->mod && st->cu.cuModuleUnload && !st->poisoned) (void)st->cu.cuModuleUnload(ws->mod);
    memset(ws, 0, sizeof(*ws));
    CUresult r = st->cu.cuModuleLoadDataEx(&ws->mod, RT_WHISPER_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !ws->mod) {
        rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleLoadDataEx(whisper) failed: %d", (int)r);
        return false;
    }
    static const char *const k_names[RT_WH_FN_COUNT] = {
        "whisper_audio_frame",
        "whisper_dft_power",
        "whisper_log_mel_norm",
        "whisper_conv1d_wprep",
        "whisper_im2col_conv1",
        "whisper_gelu_im2col_s2",
        "whisper_gelu_exact_v4",
        "whisper_gelu_add_pos",
        "whisper_layernorm_f16",
        "whisper_split_qkv_bhsd",
        "whisper_split_kv_bhsd",
        "whisper_bhsd_to_bsd",
        "whisper_enc_attn_f16_d64",
        "whisper_dec_embed_ln",
        "whisper_self_attn_decode_d64",
        "whisper_cross_attn_splitk_d64",
        "whisper_cross_attn_reduce_d64",
        "whisper_f16_gemv_m1",
        "whisper_f16_mma_smallm",
        "whisper_argmax_step",
        "whisper_cast_f16_to_f32",
        "whisper_randn_f16",
        "whisper_pos_set",
        "whisper_pos_advance"
    };
    for (int i = 0; i < RT_WH_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&ws->fn[i], ws->mod, k_names[i]);
        if (r != CUDA_SUCCESS || !ws->fn[i]) {
            st->cu.cuModuleUnload(ws->mod);
            memset(ws, 0, sizeof(*ws));
            rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", k_names[i], (int)r);
            return false;
        }
    }
    ws->owner_ctx = st->cu.ctx;
    return true;
}

static bool rt_wh_slot(RtState *st, const char *tok, bool opt, RtSlot **out, uint64_t *hout) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (hout) *hout = h;
    if (h == 0) {
        if (!opt) return false;
        *out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda) return false;
    *out = s;
    return true;
}

static int rt_wh_launch(RtState *st, int fn_id, unsigned gx, unsigned gy, unsigned bx,
                        void **params, const uint64_t *hs, int nh,
                        char *errcode, char *errbuf, size_t errsz) {
    if (nh > 0 && !rt_cuda_flash_capture_slots(st, hs, nh, errcode, errbuf, errsz)) return -1;
    RtWhisperState *ws = (RtWhisperState *)st->wh_state;
    CUresult r = st->cu.cuLaunchKernel(ws->fn[fn_id], gx, gy, 1u, bx, 1u, 1u,
                                       0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "whisper kernel %d launch failed: %d", fn_id, (int)r);
    }
    st->cuda_launches++;
    return 1;
}

/* Host Slaney Mel filterbank + periodic-Hann DFT matrix upload: WHISPER_MEL_TABLES dft_out fb_out */
static int rt_wh_mel_tables(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_wh_err(errcode, "ERR_CAPTURE", errbuf, errsz, "WHISPER_MEL_TABLES outside capture");
    RtSlot *sdft = NULL, *sfb = NULL;
    if (!rt_wh_slot(st, a[0], false, &sdft, NULL) || !rt_wh_slot(st, a[1], false, &sfb, NULL) ||
        sdft->dtype != DT_F32 || sfb->dtype != DT_F32 ||
        sdft->numel < (int64_t)402 * 400 || sfb->numel < (int64_t)128 * 201) {
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_MEL_TABLES expects f32 dft[402*400] fb[128*201]");
    }
    float *dft = (float *)malloc(sizeof(float) * 402u * 400u);
    float *fb = (float *)calloc(128u * 201u, sizeof(float));
    if (!dft || !fb) {
        free(dft); free(fb);
        return rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "WHISPER_MEL_TABLES host alloc failed");
    }
    const double two_pi = 6.283185307179586476925286766559;
    double hann[400];
    for (int n = 0; n < 400; ++n) hann[n] = 0.5 * (1.0 - cos(two_pi * (double)n / 400.0));
    for (int k = 0; k < 201; ++k) {
        for (int n = 0; n < 400; ++n) {
            double ang = two_pi * (double)k * (double)n / 400.0;
            dft[(size_t)k * 400u + (size_t)n] = (float)(hann[n] * cos(ang));
            dft[(size_t)(201 + k) * 400u + (size_t)n] = (float)(-hann[n] * sin(ang));
        }
    }
    const double f_sp = 200.0 / 3.0;
    const double min_log_hz = 1000.0;
    const double min_log_mel = min_log_hz / f_sp;
    const double logstep = log(6.4) / 27.0;
    double m_min = 0.0;
    double m_max = min_log_mel + log(8000.0 / min_log_hz) / logstep;
    double hz_pts[130];
    for (int i = 0; i < 130; ++i) {
        double m = m_min + (m_max - m_min) * (double)i / 129.0;
        hz_pts[i] = m < min_log_mel ? f_sp * m : min_log_hz * exp(logstep * (m - min_log_mel));
    }
    for (int m = 0; m < 128; ++m) {
        double f_lo = hz_pts[m], f_mid = hz_pts[m + 1], f_hi = hz_pts[m + 2];
        double enorm = 2.0 / (f_hi - f_lo);
        for (int k = 0; k < 201; ++k) {
            double ff = 8000.0 * (double)k / 200.0;
            double lo = (ff - f_lo) / (f_mid - f_lo);
            double hi = (f_hi - ff) / (f_hi - f_mid);
            double v = lo < hi ? lo : hi;
            if (v < 0.0) v = 0.0;
            fb[(size_t)m * 201u + (size_t)k] = (float)(v * enorm);
        }
    }
    CUresult r1 = st->cu.cuMemcpyHtoD_v2(sdft->dev_ptr, dft, sizeof(float) * 402u * 400u);
    CUresult r2 = st->cu.cuMemcpyHtoD_v2(sfb->dev_ptr, fb, sizeof(float) * 128u * 201u);
    free(dft);
    free(fb);
    if (r1 != CUDA_SUCCESS || r2 != CUDA_SUCCESS) {
        return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "WHISPER_MEL_TABLES upload failed");
    }
    return 1;
}

/* Host WAV loader (PCM16/PCM32/IEEE-F32 16kHz -> padded/truncated F32 on GPU):
 * WHISPER_WAV_LOAD_F32 path dst clip_idx n_samples */
static int rt_wh_wav_load(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_wh_err(errcode, "ERR_CAPTURE", errbuf, errsz, "WHISPER_WAV_LOAD_F32 outside capture");
    RtSlot *dst = NULL;
    int clip_idx = 0, n_samples = 0;
    uint64_t need = 0;
    if (!rt_wh_slot(st, a[1], false, &dst, NULL) || dst->dtype != DT_F32 ||
        !rt_parse_int(a[2], &clip_idx) || !rt_parse_int(a[3], &n_samples) ||
        clip_idx < 0 || n_samples < 1 ||
        !rt_wh_mul2((uint64_t)(uint32_t)clip_idx + 1u, (uint64_t)(uint32_t)n_samples, &need) ||
        !rt_wh_fits(dst, DT_F32, need)) {
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_WAV_LOAD_F32 expects path dst clip_idx n_samples");
    }
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, a[0], false, &ref, &pcode, &pmsg)) {
        return rt_wh_err(errcode, pcode ? pcode : "ERR_ACCESS", errbuf, errsz, "%s", pmsg ? pmsg : "path denied");
    }
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) return rt_wh_err(errcode, "ERR_IO", errbuf, errsz, "%s", RT_PG_MSG_OPEN);
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode)) {
        close(fd); return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "wav path is not a regular file");
    }
    FILE *fp = fdopen(fd, "rb");
    if (!fp) { close(fd); return rt_wh_err(errcode, "ERR_IO", errbuf, errsz, "fdopen failed"); }
    if (fseek(fp, 0, SEEK_END) != 0) { fclose(fp); return rt_wh_err(errcode, "ERR_IO", errbuf, errsz, "wav seek failed"); }
    long fsz = ftell(fp);
    if (fsz < 44 || fsz > 256L * 1024L * 1024L || fseek(fp, 0, SEEK_SET) != 0) {
        fclose(fp); return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid wav size");
    }
    uint8_t *raw = (uint8_t *)malloc((size_t)fsz);
    if (!raw || fread(raw, 1, (size_t)fsz, fp) != (size_t)fsz) {
        free(raw); fclose(fp); return rt_wh_err(errcode, "ERR_IO", errbuf, errsz, "wav read failed");
    }
    fclose(fp);
    if (memcmp(raw, "RIFF", 4) != 0 || memcmp(raw + 8, "WAVE", 4) != 0) {
        free(raw); return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "not a RIFF/WAVE file");
    }
    uint16_t fmt_tag = 0, nch = 0, bps = 0;
    uint32_t sr = 0, data_off = 0, data_sz = 0;
    size_t pos = 12u;
    while ((size_t)fsz - pos >= 8u) {
        uint32_t csz = 0;
        memcpy(&csz, raw + pos + 4u, 4u);
        size_t body = pos + 8u;
        if ((size_t)csz > (size_t)fsz - body) break;
        if (memcmp(raw + pos, "fmt ", 4) == 0) {
            if (csz < 16u) {
                fmt_tag = 0;
                break;
            }
            memcpy(&fmt_tag, raw + body, 2u);
            memcpy(&nch, raw + body + 2u, 2u);
            memcpy(&sr, raw + body + 4u, 4u);
            memcpy(&bps, raw + body + 14u, 2u);
        } else if (memcmp(raw + pos, "data", 4) == 0) {
            data_off = (uint32_t)body;
            data_sz = csz;
            break;
        }
        size_t pad = (size_t)(csz & 1u);
        if (pad > (size_t)fsz - body - (size_t)csz) break;
        pos = body + (size_t)csz + pad;
    }
    if (data_off == 0 || sr != 16000u || nch < 1u ||
        !((fmt_tag == 1u && (bps == 16u || bps == 32u)) || (fmt_tag == 3u && bps == 32u))) {
        free(raw);
        return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                         "unsupported wav (need 16kHz PCM16/PCM32/F32, got tag=%u sr=%u bps=%u)",
                         (unsigned)fmt_tag, (unsigned)sr, (unsigned)bps);
    }
    float *buf = (float *)calloc((size_t)n_samples, sizeof(float));
    if (!buf) { free(raw); return rt_wh_err(errcode, "ERR_OOM", errbuf, errsz, "wav f32 alloc failed"); }
    size_t frame_bytes = (size_t)nch * (size_t)(bps / 8u);
    size_t nframes = frame_bytes > 0 ? (size_t)data_sz / frame_bytes : 0;
    size_t lim = nframes < (size_t)n_samples ? nframes : (size_t)n_samples;
    const uint8_t *dp = raw + data_off;
    for (size_t i = 0; i < lim; ++i) {
        double acc = 0.0;
        for (uint16_t c = 0; c < nch; ++c) {
            const uint8_t *p = dp + i * frame_bytes + (size_t)c * (size_t)(bps / 8u);
            if (fmt_tag == 1u && bps == 16u) {
                int16_t s16 = 0; memcpy(&s16, p, 2); acc += (double)s16 / 32768.0;
            } else if (fmt_tag == 1u && bps == 32u) {
                int32_t s32 = 0; memcpy(&s32, p, 4); acc += (double)s32 / 2147483648.0;
            } else {
                float sf = 0.0f; memcpy(&sf, p, 4u); acc += isfinite(sf) ? (double)sf : 0.0;
            }
        }
        buf[i] = (float)(acc / (double)nch);
    }
    free(raw);
    CUdeviceptr dp_dst = dst->dev_ptr + (CUdeviceptr)((uint64_t)(uint32_t)clip_idx * (uint64_t)(uint32_t)n_samples * sizeof(float));
    CUresult r = st->cu.cuMemcpyHtoD_v2(dp_dst, buf, (size_t)n_samples * sizeof(float));
    free(buf);
    if (r != CUDA_SUCCESS) return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "wav upload failed: %d", (int)r);
    return 1;
}

RT_NOINLINE static int rt_cuda_whisper_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                        char *payload, size_t psz,
                                        char *errcode, char *errbuf, size_t errsz) {
    (void)payload; (void)psz;
    if (strncmp(verb, "WHISPER_", 8) != 0) return 0;
    char **a = toks + 3;
    int na = ntoks - 3;

    if (strcmp(verb, "WHISPER_PREPARE") == 0) {
        if (na != 0) return rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "WHISPER_PREPARE takes no args");
        return rt_wh_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "WHISPER_ZERO") == 0) {
        RtSlot *dst = NULL;
        uint64_t hs[1];
        if (na != 1 || !rt_wh_slot(st, a[0], false, &dst, &hs[0])) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_ZERO expects slot");
        }
        if (!rt_cuda_flash_capture_slots(st, hs, 1, errcode, errbuf, errsz)) return -1;
        size_t nb = dst->numel > 0 ? (size_t)dst->numel * rt_dtype_size(dst->dtype) : 0u;
        if (nb == 0u) return 1;
        CUresult r = st->cu.cuMemsetD8Async(dst->dev_ptr, 0, nb, st->cu.stream);
        if (r != CUDA_SUCCESS) return rt_wh_err(errcode, "ERR_CUDA", errbuf, errsz, "cuMemsetD8Async failed: %d", (int)r);
        return 1;
    }
    if (strcmp(verb, "WHISPER_MEL_TABLES") == 0) {
        if (na != 2) return rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "WHISPER_MEL_TABLES expects dft_out fb_out");
        return rt_wh_mel_tables(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_WAV_LOAD_F32") == 0) {
        if (na != 4) return rt_wh_err(errcode, "ERR_PARSE", errbuf, errsz, "WHISPER_WAV_LOAD_F32 expects path dst clip_idx n_samples");
        return rt_wh_wav_load(st, a, errcode, errbuf, errsz);
    }
    if (!rt_wh_ensure_module(st, errcode, errbuf, errsz)) return -1;

    if (strcmp(verb, "WHISPER_AUDIO_FRAME") == 0) {
        RtSlot *wav = NULL, *fr = NULL;
        uint64_t hs[2], n_wav = 0, n_fr = 0, bf = 0;
        int B = 0, ns = 0, nf = 0;
        if (na != 5 || !rt_wh_slot(st, a[0], false, &wav, &hs[0]) || !rt_wh_slot(st, a[1], false, &fr, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &ns) || !rt_parse_int(a[4], &nf) ||
            B < 1 || ns < 400 || nf < 1 || wav == fr ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)ns, &n_wav) ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)nf, &bf) ||
            bf > 0x7fffffffULL || !rt_wh_mul2(bf, 400u, &n_fr) ||
            !rt_wh_fits(wav, DT_F32, n_wav) || !rt_wh_fits(fr, DT_F32, n_fr)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_AUDIO_FRAME bad args");
        }
        CUdeviceptr pw = wav->dev_ptr, pf = fr->dev_ptr;
        uint32_t ub = (uint32_t)B, uns = (uint32_t)ns, unf = (uint32_t)nf;
        void *params[] = {&pw, &pf, &ub, &uns, &unf};
        return rt_wh_launch(st, RT_WH_FN_AUDIO_FRAME, (unsigned)bf, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_DFT_POWER") == 0) {
        RtSlot *dft = NULL, *pw = NULL;
        uint64_t hs[2], n_dft = 0, n_pw = 0;
        int nr = 0;
        if (na != 3 || !rt_wh_slot(st, a[0], false, &dft, &hs[0]) || !rt_wh_slot(st, a[1], false, &pw, &hs[1]) ||
            !rt_parse_int(a[2], &nr) || nr < 1 || dft == pw ||
            !rt_wh_mul2((uint64_t)(uint32_t)nr, 402u, &n_dft) ||
            !rt_wh_mul2((uint64_t)(uint32_t)nr, 201u, &n_pw) ||
            ((n_pw + 255u) / 256u) > 0x7fffffffULL ||
            !rt_wh_fits(dft, DT_F32, n_dft) || !rt_wh_fits(pw, DT_F32, n_pw)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_DFT_POWER bad args");
        }
        CUdeviceptr pd = dft->dev_ptr, pp = pw->dev_ptr;
        uint64_t unr = (uint64_t)(uint32_t)nr;
        void *params[] = {&pd, &pp, &unr};
        unsigned gx = (unsigned)((n_pw + 255ULL) / 256ULL);
        return rt_wh_launch(st, RT_WH_FN_DFT_POWER, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_LOG_MEL_NORM") == 0) {
        RtSlot *mi = NULL, *mo = NULL;
        uint64_t hs[2], n_mi = 0, n_mo = 0, clip_end = 0, clip_off = 0;
        int B = 0, nm = 0, nf = 0, dst_clip = 0;
        if ((na != 5 && na != 6) || !rt_wh_slot(st, a[0], false, &mi, &hs[0]) || !rt_wh_slot(st, a[1], false, &mo, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &nm) || !rt_parse_int(a[4], &nf) ||
            (na == 6 && !rt_parse_int(a[5], &dst_clip)) ||
            B < 1 || nm < 1 || nf < 1 || dst_clip < 0 || mi == mo ||
            mi->dtype != DT_F32 || (mo->dtype != DT_F16 && mo->dtype != DT_F32) ||
            __builtin_add_overflow((uint64_t)(uint32_t)dst_clip, (uint64_t)(uint32_t)B, &clip_end) ||
            !rt_wh_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)nm, (uint64_t)(uint32_t)nf, &n_mi) ||
            !rt_wh_mul3(clip_end, (uint64_t)(uint32_t)nm, (uint64_t)(uint32_t)nf, &n_mo) ||
            !rt_wh_mul3((uint64_t)(uint32_t)dst_clip, (uint64_t)(uint32_t)nm, (uint64_t)(uint32_t)nf, &clip_off) ||
            !rt_wh_fits(mi, DT_F32, n_mi) || !rt_wh_fits(mo, mo->dtype, n_mo)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_LOG_MEL_NORM bad args");
        }
        size_t esz = mo->dtype == DT_F16 ? 2u : 4u;
        CUdeviceptr pi = mi->dev_ptr;
        CUdeviceptr po = mo->dev_ptr + (CUdeviceptr)(clip_off * (uint64_t)esz);
        uint32_t ub = (uint32_t)B, unm = (uint32_t)nm, unf = (uint32_t)nf, of16 = mo->dtype == DT_F16 ? 1u : 0u;
        void *params[] = {&pi, &po, &ub, &unm, &unf, &of16};
        return rt_wh_launch(st, RT_WH_FN_LOG_MEL_NORM, ub, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_CONV1D_WPREP") == 0) {
        RtSlot *wi = NULL, *wo = NULL;
        uint64_t hs[2], tot = 0;
        int co = 0, ci = 0, K = 0;
        if (na != 5 || !rt_wh_slot(st, a[0], false, &wi, &hs[0]) || !rt_wh_slot(st, a[1], false, &wo, &hs[1]) ||
            !rt_parse_int(a[2], &co) || !rt_parse_int(a[3], &ci) || !rt_parse_int(a[4], &K) ||
            co < 1 || ci < 1 || K < 1 || wi == wo ||
            !rt_wh_mul3((uint64_t)(uint32_t)co, (uint64_t)(uint32_t)ci, (uint64_t)(uint32_t)K, &tot) ||
            ((tot + 255u) / 256u) > 0x7fffffffULL ||
            !rt_wh_fits(wi, DT_F16, tot) || !rt_wh_fits(wo, DT_F16, tot)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_CONV1D_WPREP bad args");
        }
        CUdeviceptr pi = wi->dev_ptr, po = wo->dev_ptr;
        uint32_t uco = (uint32_t)co, uci = (uint32_t)ci, uk = (uint32_t)K;
        void *params[] = {&pi, &po, &uco, &uci, &uk};
        unsigned gx = (unsigned)((tot + 255ULL) / 256ULL);
        return rt_wh_launch(st, RT_WH_FN_CONV1D_WPREP, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_IM2COL_CONV1") == 0) {
        RtSlot *mel = NULL, *col = NULL;
        uint64_t hs[2], n_mel = 0, n_col = 0;
        int B = 0, ci = 0, T = 0;
        if (na != 5 || !rt_wh_slot(st, a[0], false, &mel, &hs[0]) || !rt_wh_slot(st, a[1], false, &col, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &ci) || !rt_parse_int(a[4], &T) ||
            B < 1 || ci < 1 || T < 1 || mel == col ||
            !rt_wh_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)ci, (uint64_t)(uint32_t)T, &n_mel) ||
            !rt_wh_mul2(n_mel, 3u, &n_col) || ((n_col + 255u) / 256u) > 0x7fffffffULL ||
            !rt_wh_fits(mel, DT_F16, n_mel) || !rt_wh_fits(col, DT_F16, n_col)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_IM2COL_CONV1 bad args");
        }
        CUdeviceptr pm = mel->dev_ptr, pc = col->dev_ptr;
        uint32_t ub = (uint32_t)B, uci = (uint32_t)ci, ut = (uint32_t)T;
        void *params[] = {&pm, &pc, &ub, &uci, &ut};
        unsigned gx = (unsigned)((n_col + 255ULL) / 256ULL);
        return rt_wh_launch(st, RT_WH_FN_IM2COL_CONV1, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_GELU_IM2COL_S2") == 0) {
        RtSlot *xi = NULL, *col = NULL;
        uint64_t hs[2], n_xi = 0, n_col = 0, n_vec = 0;
        int B = 0, ti = 0, ci = 0;
        if (na != 5 || !rt_wh_slot(st, a[0], false, &xi, &hs[0]) || !rt_wh_slot(st, a[1], false, &col, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &ti) || !rt_parse_int(a[4], &ci) ||
            B < 1 || ti < 2 || (ti & 1) || ci < 8 || (ci & 7) || xi == col ||
            !rt_wh_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)ti, (uint64_t)(uint32_t)ci, &n_xi) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)(ti >> 1), 3u, (uint64_t)(uint32_t)ci, &n_col) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)(ti >> 1), 3u, (uint64_t)(uint32_t)(ci >> 3), &n_vec) ||
            ((n_vec + 255u) / 256u) > 0x7fffffffULL ||
            !rt_wh_fits(xi, DT_F16, n_xi) || !rt_wh_fits(col, DT_F16, n_col)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_GELU_IM2COL_S2 bad args");
        }
        CUdeviceptr px = xi->dev_ptr, pc = col->dev_ptr;
        uint32_t ub = (uint32_t)B, uti = (uint32_t)ti, uci = (uint32_t)ci;
        void *params[] = {&px, &pc, &ub, &uti, &uci};
        unsigned gx = (unsigned)((n_vec + 255ULL) / 256ULL);
        return rt_wh_launch(st, RT_WH_FN_GELU_IM2COL_S2, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_GELU_EXACT") == 0) {
        RtSlot *x = NULL, *y = NULL;
        uint64_t hs[2];
        int64_t n = 0;
        if (na != 3 || !rt_wh_slot(st, a[0], false, &x, &hs[0]) || !rt_wh_slot(st, a[1], false, &y, &hs[1]) ||
            !rt_parse_i64(a[2], &n) || n < 8 || (n & 7) ||
            !rt_wh_fits(x, DT_F16, (uint64_t)n) || !rt_wh_fits(y, DT_F16, (uint64_t)n)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_GELU_EXACT expects f16 x y n(mult of 8)");
        }
        CUdeviceptr px = x->dev_ptr, py = y->dev_ptr;
        uint64_t n8 = (uint64_t)n >> 3;
        unsigned gx = rt_wh_grid_cap(n8, 256u, 65535u);
        void *params[] = {&px, &py, &n8};
        return rt_wh_launch(st, RT_WH_FN_GELU_EXACT_V4, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_GELU_ADD_POS") == 0) {
        RtSlot *x = NULL, *pos = NULL, *out = NULL;
        uint64_t hs[3], n_pos = 0, n_x = 0, n_vec = 0;
        int B = 0, S = 0, D = 0;
        if (na != 6 || !rt_wh_slot(st, a[0], false, &x, &hs[0]) || !rt_wh_slot(st, a[1], false, &pos, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &out, &hs[2]) ||
            !rt_parse_int(a[3], &B) || !rt_parse_int(a[4], &S) || !rt_parse_int(a[5], &D) ||
            B < 1 || S < 1 || D < 8 || (D & 7) || out == pos ||
            !rt_wh_mul2((uint64_t)(uint32_t)S, (uint64_t)(uint32_t)D, &n_pos) ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, n_pos, &n_x) ||
            !rt_wh_mul3((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)(D >> 3), &n_vec) ||
            !rt_wh_fits(x, DT_F16, n_x) || !rt_wh_fits(pos, DT_F16, n_pos) || !rt_wh_fits(out, DT_F16, n_x)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_GELU_ADD_POS bad args");
        }
        CUdeviceptr px = x->dev_ptr, pp = pos->dev_ptr, po = out->dev_ptr;
        uint32_t ub = (uint32_t)B, us = (uint32_t)S, ud8 = (uint32_t)(D >> 3);
        unsigned gx = rt_wh_grid_cap(n_vec, 256u, 65535u);
        void *params[] = {&px, &pp, &po, &ub, &us, &ud8};
        return rt_wh_launch(st, RT_WH_FN_GELU_ADD_POS, gx, 1u, 256u, params, hs, 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_LAYERNORM_F16") == 0) {
        RtSlot *x = NULL, *r = NULL, *rb = NULL, *w = NULL, *b = NULL, *xs = NULL, *y = NULL;
        uint64_t hs[7], n_md = 0;
        int M = 0, D = 0;
        char *end = NULL;
        if (na != 10 ||
            !rt_wh_slot(st, a[0], false, &x, &hs[0]) || !rt_wh_slot(st, a[1], true, &r, &hs[1]) ||
            !rt_wh_slot(st, a[2], true, &rb, &hs[2]) || !rt_wh_slot(st, a[3], false, &w, &hs[3]) ||
            !rt_wh_slot(st, a[4], false, &b, &hs[4]) || !rt_wh_slot(st, a[5], true, &xs, &hs[5]) ||
            !rt_wh_slot(st, a[6], false, &y, &hs[6]) ||
            !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &D) || M < 1 || D < 2 ||
            !rt_wh_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)D, &n_md) ||
            !rt_wh_fits(x, DT_F16, n_md) || (r && !rt_wh_fits(r, DT_F16, n_md)) ||
            (rb && !rt_wh_fits(rb, DT_F16, (uint64_t)(uint32_t)D)) ||
            !rt_wh_fits(w, DT_F16, (uint64_t)(uint32_t)D) || !rt_wh_fits(b, DT_F16, (uint64_t)(uint32_t)D) ||
            (xs && !rt_wh_fits(xs, DT_F16, n_md)) || !rt_wh_fits(y, DT_F16, n_md) ||
            y == w || y == b || y == r || y == rb || (xs && (y == xs || xs == w || xs == b || xs == r || xs == rb))) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_LAYERNORM_F16 bad args");
        }
        double eps = strtod(a[9], &end);
        if (!end || *end || !isfinite(eps) || eps < 0.0) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_LAYERNORM_F16 bad eps");
        }
        CUdeviceptr px = x->dev_ptr, pr = r ? r->dev_ptr : 0, prb = rb ? rb->dev_ptr : 0;
        CUdeviceptr pw = w->dev_ptr, pb = b->dev_ptr, pxs = xs ? xs->dev_ptr : 0, py = y->dev_ptr;
        uint32_t um = (uint32_t)M, ud = (uint32_t)D;
        float feps = (float)eps;
        void *params[] = {&px, &pr, &prb, &pw, &pb, &pxs, &py, &um, &ud, &feps};
        return rt_wh_launch(st, RT_WH_FN_LAYERNORM_F16, um, 1u, 256u, params, hs, 7, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_SPLIT_QKV_BHSD") == 0) {
        RtSlot *qkv = NULL, *q = NULL, *k = NULL, *v = NULL;
        uint64_t hs[4], n_one = 0, n_qkv = 0, n_vec = 0;
        int B = 0, S = 0, H = 0, D = 0;
        if (na != 8 || !rt_wh_slot(st, a[0], false, &qkv, &hs[0]) || !rt_wh_slot(st, a[1], false, &q, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &k, &hs[2]) || !rt_wh_slot(st, a[3], false, &v, &hs[3]) ||
            !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &S) || !rt_parse_int(a[6], &H) || !rt_parse_int(a[7], &D) ||
            B < 1 || S < 1 || H < 1 || D < 8 || (D & 7) ||
            q == k || q == v || k == v || q == qkv || k == qkv || v == qkv ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)D, &n_one) ||
            !rt_wh_mul2(n_one, 3u, &n_qkv) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)(D >> 3), &n_vec) ||
            !rt_wh_fits(qkv, DT_F16, n_qkv) || !rt_wh_fits(q, DT_F16, n_one) ||
            !rt_wh_fits(k, DT_F16, n_one) || !rt_wh_fits(v, DT_F16, n_one)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_SPLIT_QKV_BHSD bad args");
        }
        CUdeviceptr pqkv = qkv->dev_ptr, pq = q->dev_ptr, pk = k->dev_ptr, pv = v->dev_ptr;
        uint32_t ub = (uint32_t)B, us = (uint32_t)S, uh = (uint32_t)H, ud8 = (uint32_t)(D >> 3);
        unsigned gx = rt_wh_grid_cap(n_vec, 256u, 65535u);
        void *params[] = {&pqkv, &pq, &pk, &pv, &ub, &us, &uh, &ud8};
        return rt_wh_launch(st, RT_WH_FN_SPLIT_QKV_BHSD, gx, 1u, 256u, params, hs, 4, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_SPLIT_KV_BHSD") == 0) {
        RtSlot *kv = NULL, *k = NULL, *v = NULL;
        uint64_t hs[3], n_one = 0, n_kv = 0, n_vec = 0;
        int B = 0, S = 0, H = 0, D = 0;
        if (na != 7 || !rt_wh_slot(st, a[0], false, &kv, &hs[0]) || !rt_wh_slot(st, a[1], false, &k, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &v, &hs[2]) ||
            !rt_parse_int(a[3], &B) || !rt_parse_int(a[4], &S) || !rt_parse_int(a[5], &H) || !rt_parse_int(a[6], &D) ||
            B < 1 || S < 1 || H < 1 || D < 8 || (D & 7) ||
            k == v || k == kv || v == kv ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)D, &n_one) ||
            !rt_wh_mul2(n_one, 2u, &n_kv) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)(D >> 3), &n_vec) ||
            !rt_wh_fits(kv, DT_F16, n_kv) || !rt_wh_fits(k, DT_F16, n_one) || !rt_wh_fits(v, DT_F16, n_one)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_SPLIT_KV_BHSD bad args");
        }
        CUdeviceptr pkv = kv->dev_ptr, pk = k->dev_ptr, pv = v->dev_ptr;
        uint32_t ub = (uint32_t)B, us = (uint32_t)S, uh = (uint32_t)H, ud8 = (uint32_t)(D >> 3);
        unsigned gx = rt_wh_grid_cap(n_vec, 256u, 65535u);
        void *params[] = {&pkv, &pk, &pv, &ub, &us, &uh, &ud8};
        return rt_wh_launch(st, RT_WH_FN_SPLIT_KV_BHSD, gx, 1u, 256u, params, hs, 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_BHSD_TO_BSD") == 0) {
        RtSlot *in = NULL, *out = NULL;
        uint64_t hs[2], n_tot = 0, n_vec = 0;
        int B = 0, H = 0, S = 0, D = 0;
        if (na != 6 || !rt_wh_slot(st, a[0], false, &in, &hs[0]) || !rt_wh_slot(st, a[1], false, &out, &hs[1]) ||
            !rt_parse_int(a[2], &B) || !rt_parse_int(a[3], &H) || !rt_parse_int(a[4], &S) || !rt_parse_int(a[5], &D) ||
            B < 1 || H < 1 || S < 1 || D < 8 || (D & 7) || in == out ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)D, &n_tot) ||
            !rt_wh_mul4((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, (uint64_t)(uint32_t)S, (uint64_t)(uint32_t)(D >> 3), &n_vec) ||
            !rt_wh_fits(in, DT_F16, n_tot) || !rt_wh_fits(out, DT_F16, n_tot)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_BHSD_TO_BSD bad args");
        }
        CUdeviceptr pi = in->dev_ptr, po = out->dev_ptr;
        uint32_t ub = (uint32_t)B, uh = (uint32_t)H, us = (uint32_t)S, ud8 = (uint32_t)(D >> 3);
        unsigned gx = rt_wh_grid_cap(n_vec, 256u, 65535u);
        void *params[] = {&pi, &po, &ub, &uh, &us, &ud8};
        return rt_wh_launch(st, RT_WH_FN_BHSD_TO_BSD, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_ENC_ATTN_F16") == 0) {
        RtSlot *q = NULL, *k = NULL, *v = NULL, *o = NULL;
        uint64_t hs[4], bh64 = 0, n_tot = 0;
        int B = 0, H = 0, S = 0, D = 0;
        char *end = NULL;
        if (na != 9 ||
            !rt_wh_slot(st, a[0], false, &q, &hs[0]) || !rt_wh_slot(st, a[1], false, &k, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &v, &hs[2]) || !rt_wh_slot(st, a[3], false, &o, &hs[3]) ||
            !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &H) || !rt_parse_int(a[6], &S) || !rt_parse_int(a[7], &D) ||
            B < 1 || H < 1 || S < 1 || D != 64 || o == q || o == k || o == v ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, &bh64) || bh64 > 65535u ||
            !rt_wh_mul3(bh64, (uint64_t)(uint32_t)S, 64u, &n_tot) ||
            !rt_wh_fits(q, DT_F16, n_tot) || !rt_wh_fits(k, DT_F16, n_tot) ||
            !rt_wh_fits(v, DT_F16, n_tot) || !rt_wh_fits(o, DT_F16, n_tot)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_ENC_ATTN_F16 expects D=64 f16");
        }
        double sc = strtod(a[8], &end);
        if (!end || *end || !isfinite(sc)) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad scale");
        CUdeviceptr pq = q->dev_ptr, pk = k->dev_ptr, pv = v->dev_ptr, po = o->dev_ptr;
        uint32_t bh = (uint32_t)bh64, us = (uint32_t)S;
        float fsc = (float)sc;
        unsigned gx = (unsigned)(((uint64_t)us + 127u) / 128u);
        void *params[] = {&pq, &pk, &pv, &po, &bh, &us, &fsc};
        return rt_wh_launch(st, RT_WH_FN_ENC_ATTN_F16, gx, bh, 256u, params, hs, 4, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_DEC_EMBED_LN") == 0) {
        RtSlot *tok = NULL, *pp = NULL, *te = NULL, *pe = NULL, *lw = NULL, *lb = NULL, *ho = NULL, *xo = NULL;
        uint64_t hs[8], n_bd = 0, n_vd = 0, n_pd = 0;
        int B = 0, D = 0, V = 0, mp = 0;
        char *end = NULL;
        if (na != 13 ||
            !rt_wh_slot(st, a[0], false, &tok, &hs[0]) || !rt_wh_slot(st, a[1], false, &pp, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &te, &hs[2]) || !rt_wh_slot(st, a[3], false, &pe, &hs[3]) ||
            !rt_wh_slot(st, a[4], false, &lw, &hs[4]) || !rt_wh_slot(st, a[5], false, &lb, &hs[5]) ||
            !rt_wh_slot(st, a[6], false, &ho, &hs[6]) || !rt_wh_slot(st, a[7], false, &xo, &hs[7]) ||
            !rt_parse_int(a[8], &B) || !rt_parse_int(a[9], &D) || !rt_parse_int(a[10], &V) || !rt_parse_int(a[11], &mp) ||
            B < 1 || D < 2 || V < 1 || mp < 1 ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)D, &n_bd) ||
            !rt_wh_mul2((uint64_t)(uint32_t)V, (uint64_t)(uint32_t)D, &n_vd) ||
            !rt_wh_mul2((uint64_t)(uint32_t)mp, (uint64_t)(uint32_t)D, &n_pd) ||
            !rt_wh_fits(tok, DT_I32, (uint64_t)(uint32_t)B) || !rt_wh_fits(pp, DT_I32, 1u) ||
            !rt_wh_fits(te, DT_F16, n_vd) || !rt_wh_fits(pe, DT_F16, n_pd) ||
            !rt_wh_fits(lw, DT_F16, (uint64_t)(uint32_t)D) || !rt_wh_fits(lb, DT_F16, (uint64_t)(uint32_t)D) ||
            !rt_wh_fits(ho, DT_F16, n_bd) || !rt_wh_fits(xo, DT_F16, n_bd) ||
            ho == xo || ho == te || ho == pe || ho == lw || ho == lb ||
            xo == te || xo == pe || xo == lw || xo == lb) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_DEC_EMBED_LN bad args");
        }
        double eps = strtod(a[12], &end);
        if (!end || *end || !isfinite(eps) || eps < 0.0) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_DEC_EMBED_LN bad eps");
        }
        CUdeviceptr ptok = tok->dev_ptr, ppos = pp->dev_ptr, pte = te->dev_ptr, ppe = pe->dev_ptr;
        CUdeviceptr plw = lw->dev_ptr, plb = lb->dev_ptr, pho = ho->dev_ptr, pxo = xo->dev_ptr;
        uint32_t ub = (uint32_t)B, ud = (uint32_t)D, uv = (uint32_t)V, ump = (uint32_t)mp;
        float feps = (float)eps;
        void *params[] = {&ptok, &ppos, &pte, &ppe, &plw, &plb, &pho, &pxo, &ub, &ud, &uv, &ump, &feps};
        return rt_wh_launch(st, RT_WH_FN_DEC_EMBED_LN, ub, 1u, 256u, params, hs, 8, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_SELF_ATTN_DECODE") == 0) {
        RtSlot *qkv = NULL, *sk = NULL, *sv = NULL, *out = NULL, *pp = NULL;
        uint64_t hs[5], bh64 = 0, n_out = 0, n_qkv = 0, n_kv = 0;
        int B = 0, H = 0, max_t = 0, D = 0;
        char *end = NULL;
        if (na != 10 ||
            !rt_wh_slot(st, a[0], false, &qkv, &hs[0]) || !rt_wh_slot(st, a[1], false, &sk, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &sv, &hs[2]) || !rt_wh_slot(st, a[3], false, &out, &hs[3]) ||
            !rt_wh_slot(st, a[4], false, &pp, &hs[4]) ||
            !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &H) || !rt_parse_int(a[7], &max_t) || !rt_parse_int(a[8], &D) ||
            B < 1 || H < 1 || max_t < 1 || D != 64 ||
            sk == sv || sk == qkv || sv == qkv || out == qkv || out == sk || out == sv ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, &bh64) || bh64 > 0x7fffffffULL ||
            !rt_wh_mul2(bh64, 64u, &n_out) || !rt_wh_mul2(n_out, 3u, &n_qkv) ||
            !rt_wh_mul2(n_out, (uint64_t)(uint32_t)max_t, &n_kv) ||
            !rt_wh_fits(qkv, DT_F16, n_qkv) || !rt_wh_fits(sk, DT_F16, n_kv) ||
            !rt_wh_fits(sv, DT_F16, n_kv) || !rt_wh_fits(out, DT_F16, n_out) || !rt_wh_fits(pp, DT_I32, 1u)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_SELF_ATTN_DECODE expects D=64 f16");
        }
        double sc = strtod(a[9], &end);
        if (!end || *end || !isfinite(sc)) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad scale");
        CUdeviceptr pqkv = qkv->dev_ptr, psk = sk->dev_ptr, psv = sv->dev_ptr, po = out->dev_ptr, ppp = pp->dev_ptr;
        uint32_t ub = (uint32_t)B, uh = (uint32_t)H, umt = (uint32_t)max_t;
        float fsc = (float)sc;
        void *params[] = {&pqkv, &psk, &psv, &po, &ppp, &ub, &uh, &umt, &fsc};
        return rt_wh_launch(st, RT_WH_FN_SELF_ATTN_D64, (unsigned)bh64, 1u, 128u, params, hs, 5, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_CROSS_ATTN_DECODE") == 0) {
        RtSlot *q = NULL, *ck = NULL, *cv = NULL, *out = NULL, *scr = NULL;
        uint64_t hs[5], bh64 = 0, n_q = 0, n_kv = 0, n_scr = 0;
        int B = 0, H = 0, S = 0, D = 0, splits = 0;
        char *end = NULL;
        if (na != 11 ||
            !rt_wh_slot(st, a[0], false, &q, &hs[0]) || !rt_wh_slot(st, a[1], false, &ck, &hs[1]) ||
            !rt_wh_slot(st, a[2], false, &cv, &hs[2]) || !rt_wh_slot(st, a[3], false, &out, &hs[3]) ||
            !rt_wh_slot(st, a[4], true, &scr, &hs[4]) ||
            !rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &H) || !rt_parse_int(a[7], &S) ||
            !rt_parse_int(a[8], &D) || !rt_parse_int(a[9], &splits) ||
            B < 1 || H < 1 || S < 1 || D != 64 || splits < 1 || splits > 64 ||
            out == q || out == ck || out == cv ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)H, &bh64) || bh64 > 0x7fffffffULL ||
            !rt_wh_mul2(bh64, 64u, &n_q) || !rt_wh_mul2(n_q, (uint64_t)(uint32_t)S, &n_kv) ||
            !rt_wh_mul3(bh64, (uint64_t)(uint32_t)splits, 66u, &n_scr) ||
            !rt_wh_fits(q, DT_F16, n_q) || !rt_wh_fits(ck, DT_F16, n_kv) ||
            !rt_wh_fits(cv, DT_F16, n_kv) || !rt_wh_fits(out, DT_F16, n_q) ||
            (splits > 1 && !rt_wh_fits(scr, DT_F32, n_scr))) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_CROSS_ATTN_DECODE bad args");
        }
        double sc = strtod(a[10], &end);
        if (!end || *end || !isfinite(sc)) return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad scale");
        CUdeviceptr pq = q->dev_ptr, pck = ck->dev_ptr, pcv = cv->dev_ptr, po = out->dev_ptr;
        CUdeviceptr pscr = scr ? scr->dev_ptr : 0;
        uint32_t ub = (uint32_t)B, uh = (uint32_t)H, us = (uint32_t)S, usp = (uint32_t)splits;
        float fsc = (float)sc;
        void *p1[] = {&pq, &pck, &pcv, &po, &pscr, &ub, &uh, &us, &usp, &fsc};
        if (rt_wh_launch(st, RT_WH_FN_CROSS_SPLITK_D64, (unsigned)bh64, usp, 128u, p1, hs, 5, errcode, errbuf, errsz) < 0) return -1;
        if (splits > 1) {
            uint32_t bh = (uint32_t)bh64;
            void *p2[] = {&pscr, &po, &bh, &usp};
            if (rt_wh_launch(st, RT_WH_FN_CROSS_REDUCE_D64, bh, 1u, 64u, p2, NULL, 0, errcode, errbuf, errsz) < 0) return -1;
        }
        return 1;
    }
    if (strcmp(verb, "WHISPER_F16_GEMM_SMALLM") == 0) {
        RtSlot *x = NULL, *w = NULL, *bias = NULL, *out = NULL;
        uint64_t hs[4], n_x = 0, n_w = 0, n_o = 0;
        int M = 0, N = 0, K = 0, gelu = 0;
        if (na != 8 ||
            !rt_wh_slot(st, a[0], false, &x, &hs[0]) || !rt_wh_slot(st, a[1], false, &w, &hs[1]) ||
            !rt_wh_slot(st, a[2], true, &bias, &hs[2]) || !rt_wh_slot(st, a[3], false, &out, &hs[3]) ||
            !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) || !rt_parse_int(a[7], &gelu) ||
            M < 1 || M > 8 || N < 1 || K < 8 || (K & 7) || (gelu & ~1) ||
            out == x || out == w || (bias && out == bias) ||
            !rt_wh_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)K, &n_x) ||
            !rt_wh_mul2((uint64_t)(uint32_t)N, (uint64_t)(uint32_t)K, &n_w) ||
            !rt_wh_mul2((uint64_t)(uint32_t)M, (uint64_t)(uint32_t)N, &n_o) ||
            !rt_wh_fits(x, DT_F16, n_x) || !rt_wh_fits(w, DT_F16, n_w) ||
            (bias && !rt_wh_fits(bias, DT_F16, (uint64_t)(uint32_t)N)) || !rt_wh_fits(out, DT_F16, n_o)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_F16_GEMM_SMALLM expects M in 1..8, K%8==0");
        }
        CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, pb = bias ? bias->dev_ptr : 0, po = out->dev_ptr;
        uint32_t um = (uint32_t)M, un = (uint32_t)N, uk8 = (uint32_t)(K >> 3), ugelu = (uint32_t)gelu;
        unsigned gx = (unsigned)(((uint64_t)un + 3u) / 4u);
        if (M == 1) {
            void *params[] = {&px, &pw, &pb, &po, &un, &uk8, &ugelu};
            return rt_wh_launch(st, RT_WH_FN_F16_GEMV_M1, gx, 1u, 128u, params, hs, 4, errcode, errbuf, errsz);
        }
        void *params[] = {&px, &pw, &pb, &po, &um, &un, &uk8, &ugelu};
        return rt_wh_launch(st, RT_WH_FN_F16_MMA_SMALLM, gx, 1u, 128u, params, hs, 4, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_ARGMAX_STEP") == 0) {
        RtSlot *lg = NULL, *to = NULL, *ho = NULL, *pp = NULL;
        uint64_t hs[4], n_lg = 0, n_ho = 0;
        int B = 0, V = 0, ldv = 0, max_t = 0, wh = 0;
        if (na != 9 ||
            !rt_wh_slot(st, a[0], false, &lg, &hs[0]) || !rt_wh_slot(st, a[1], false, &to, &hs[1]) ||
            !rt_wh_slot(st, a[2], true, &ho, &hs[2]) || !rt_wh_slot(st, a[3], true, &pp, &hs[3]) ||
            !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &V) || !rt_parse_int(a[6], &ldv) ||
            !rt_parse_int(a[7], &max_t) || !rt_parse_int(a[8], &wh) ||
            B < 1 || V < 1 || ldv < V || max_t < 1 ||
            (lg->dtype != DT_F16 && lg->dtype != DT_F32) ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)ldv, &n_lg) ||
            !rt_wh_mul2((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)max_t, &n_ho) ||
            !rt_wh_fits(lg, lg->dtype, n_lg) || !rt_wh_fits(to, DT_I32, (uint64_t)(uint32_t)B) ||
            (ho && !rt_wh_fits(ho, DT_I32, n_ho)) || (pp && !rt_wh_fits(pp, DT_I32, 1u)) ||
            (ho && to == ho) || (pp && (to == pp || ho == pp))) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_ARGMAX_STEP bad args");
        }
        CUdeviceptr plg = lg->dev_ptr, pto = to->dev_ptr, pho = ho ? ho->dev_ptr : 0, ppp = pp ? pp->dev_ptr : 0;
        uint32_t ub = (uint32_t)B, uv = (uint32_t)V, uld = (uint32_t)ldv, umt = (uint32_t)max_t;
        uint32_t isf = lg->dtype == DT_F32 ? 1u : 0u, uwh = wh ? 1u : 0u;
        void *params[] = {&plg, &pto, &pho, &ppp, &ub, &uv, &uld, &umt, &isf, &uwh};
        return rt_wh_launch(st, RT_WH_FN_ARGMAX_STEP, ub, 1u, 256u, params, hs, 4, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_CAST_F16_TO_F32") == 0) {
        RtSlot *src = NULL, *dst = NULL;
        uint64_t hs[2];
        int64_t n = 0;
        if (na != 3 || !rt_wh_slot(st, a[0], false, &src, &hs[0]) || !rt_wh_slot(st, a[1], false, &dst, &hs[1]) ||
            !rt_parse_i64(a[2], &n) || n < 1 ||
            !rt_wh_fits(src, DT_F16, (uint64_t)n) || !rt_wh_fits(dst, DT_F32, (uint64_t)n)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_CAST_F16_TO_F32 bad args");
        }
        CUdeviceptr ps = src->dev_ptr, pd = dst->dev_ptr;
        uint64_t un = (uint64_t)n;
        unsigned gx = rt_wh_grid_cap(un, 256u, 65535u);
        void *params[] = {&ps, &pd, &un};
        return rt_wh_launch(st, RT_WH_FN_CAST_F16_F32, gx, 1u, 256u, params, hs, 2, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_RANDN_F16") == 0) {
        RtSlot *dst = NULL;
        uint64_t hs[1];
        int seed = 0;
        char *e1 = NULL, *e2 = NULL;
        if (na != 4 || !rt_wh_slot(st, a[0], false, &dst, &hs[0]) || dst->dtype != DT_F16 ||
            !rt_parse_int(a[1], &seed)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_RANDN_F16 expects dst seed mean std");
        }
        double mean = strtod(a[2], &e1), sd = strtod(a[3], &e2);
        if (!e1 || *e1 || !e2 || *e2 || !isfinite(mean) || !isfinite(sd)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "WHISPER_RANDN_F16 bad mean/std");
        }
        if (dst->numel <= 0) return 1;
        CUdeviceptr pd = dst->dev_ptr;
        uint64_t un = (uint64_t)dst->numel;
        uint32_t us = (uint32_t)seed;
        float fm = (float)mean, fs = (float)sd;
        unsigned gx = rt_wh_grid_cap(un, 256u, 65535u);
        void *params[] = {&pd, &un, &us, &fm, &fs};
        return rt_wh_launch(st, RT_WH_FN_RANDN_F16, gx, 1u, 256u, params, hs, 1, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "WHISPER_POS_SET") == 0 || strcmp(verb, "WHISPER_POS_ADVANCE") == 0) {
        RtSlot *pp = NULL;
        uint64_t hs[1];
        int val = 0;
        if (na != 2 || !rt_wh_slot(st, a[0], false, &pp, &hs[0]) || pp->dtype != DT_I32 ||
            pp->numel < 1 || !rt_parse_int(a[1], &val)) {
            return rt_wh_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "%s expects i32_slot int", verb);
        }
        CUdeviceptr ppp = pp->dev_ptr;
        int32_t v32 = (int32_t)val;
        void *params[] = {&ppp, &v32};
        int fn = strcmp(verb, "WHISPER_POS_SET") == 0 ? RT_WH_FN_POS_SET : RT_WH_FN_POS_ADVANCE;
        return rt_wh_launch(st, fn, 1u, 1u, 32u, params, hs, 1, errcode, errbuf, errsz);
    }

    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_WHISPER_H */
