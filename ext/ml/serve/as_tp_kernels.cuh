#ifndef AS_TP_KERNELS_CUH
#define AS_TP_KERNELS_CUH

#include <cuda_runtime.h>
#include <cuda_bf16.h>
#include <stdint.h>
#include <limits.h>
#include <math.h>
#include "alien_serve_cuda.h"

/* ============================================================================
 * AlienServe-Scale Multi-GPU Tensor-Parallel & GQA-8 CUDA Kernels
 * Targets: sm_80 (Ampere) + sm_90a (Hopper), 0 stack frame, 0 spills.
 * Zero NCCL, zero RMW P2P atomics, plain non-nc global loads on staging/flags.
 * ============================================================================ */

#if !defined(AS_TP_HELPERS_CUH) && !defined(AS_TP_STEP_META_DEFINED)
#define AS_TP_STEP_META_DEFINED
struct AsTpStepMeta {
    uint64_t step_gen;
    uint64_t expected_prev_gen;
    int32_t  prev_num_outputs;
    uint32_t _pad;
};
#endif

struct AsTpArgmaxCand {
    float   val;
    int32_t id;
};

struct alignas(64) AsTpPaddedU32 {
    uint32_t v;
    uint8_t  _pad[60];
};

struct alignas(64) AsTpPaddedU64 {
    uint64_t v;
    uint8_t  _pad[56];
};

struct AsTpFusedPtrs {
    __nv_bfloat16* stage[AS_TP_MAX_RANKS]; /* stage[p]: [2][tp_size][max_fused_rows][H] */
    AsTpPaddedU32* flags[AS_TP_MAX_RANKS]; /* flags[p]: [2][tp_size][max_fused_rows] */
};

/* ----------------------------------------------------------------------------
 * Exact IEEE Finite Bit-Checks (immune to --use_fast_math)
 * ---------------------------------------------------------------------------- */
#ifndef AS_FINITE_HELPERS_DEFINED
#define AS_FINITE_HELPERS_DEFINED
static __device__ __forceinline__ bool as_bf16_is_finite(__nv_bfloat16 x) {
    uint16_t u = *reinterpret_cast<const uint16_t*>(&x);
    return (u & 0x7F80u) != 0x7F80u;
}

static __device__ __forceinline__ bool as_f32_is_finite(float x) {
    uint32_t u = __float_as_uint(x);
    return (u & 0x7F800000u) != 0x7F800000u;
}
#endif

/* ----------------------------------------------------------------------------
 * Inline PTX System-Scope Memory-Ordering & Timer Helpers
 * (Exact proven sequences from bench/ml/serve_scale/tp2_qual_spike.cu)
 * ---------------------------------------------------------------------------- */
static __device__ __forceinline__ void as_st_rel_sys_u32(volatile uint32_t* ptr, uint32_t val) {
    asm volatile("st.release.sys.global.u32 [%0], %1;"
                 :: "l"(const_cast<uint32_t*>(ptr)), "r"(val) : "memory");
}

static __device__ __forceinline__ uint32_t as_ld_acq_sys_u32(const volatile uint32_t* ptr) {
    uint32_t val;
    asm volatile("ld.acquire.sys.global.u32 %0, [%1];"
                 : "=r"(val) : "l"(const_cast<const uint32_t*>(ptr)) : "memory");
    return val;
}

static __device__ __forceinline__ uint32_t as_ld_rlx_sys_u32(const volatile uint32_t* ptr) {
    uint32_t val;
    asm volatile("ld.relaxed.sys.global.u32 %0, [%1];"
                 : "=r"(val) : "l"(const_cast<const uint32_t*>(ptr)) : "memory");
    return val;
}

static __device__ __forceinline__ void as_st_rel_sys_u64(volatile uint64_t* ptr, uint64_t val) {
    asm volatile("st.release.sys.global.u64 [%0], %1;"
                 :: "l"(const_cast<uint64_t*>(ptr)), "l"(val) : "memory");
}

static __device__ __forceinline__ uint64_t as_ld_acq_sys_u64(const volatile uint64_t* ptr) {
    uint64_t val;
    asm volatile("ld.acquire.sys.global.u64 %0, [%1];"
                 : "=l"(val) : "l"(const_cast<const uint64_t*>(ptr)) : "memory");
    return val;
}

static __device__ __forceinline__ uint64_t as_globaltimer_ns() {
    uint64_t t;
    asm volatile("mov.u64 %0, %%globaltimer;" : "=l"(t));
    return t;
}

static __device__ __forceinline__ bool as_u32_ge(uint32_t obs, uint32_t target) {
    return (int32_t)(obs - target) >= 0;
}

static __device__ __forceinline__ uint4 as_ld_global_u4_no_nc(const uint4* ptr) {
    uint4 v;
    asm volatile("ld.global.v4.u32 {%0, %1, %2, %3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w)
                 : "l"(ptr)
                 : "memory");
    return v;
}

static __device__ __forceinline__ void as_st_global_u4(uint4* ptr, uint4 v) {
    asm volatile("st.global.v4.u32 [%0], {%1, %2, %3, %4};"
                 :: "l"(ptr), "r"(v.x), "r"(v.y), "r"(v.z), "r"(v.w)
                 : "memory");
}

static __device__ __forceinline__ float as_tp_warp_reduce_sum_down(float v) {
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        v = __fadd_rn(v, __shfl_down_sync(0xffffffffu, v, off));
    }
    return v;
}

/* Constant-index pointer selectors (prevents param-array local-memory spills) */
static __device__ __forceinline__ __nv_bfloat16* as_select_stage(const AsTpFusedPtrs& p, int idx) {
    if (idx == 0) return p.stage[0];
    if (idx == 1) return p.stage[1];
    if (idx == 2) return p.stage[2];
    if (idx == 3) return p.stage[3];
    if (idx == 4) return p.stage[4];
    if (idx == 5) return p.stage[5];
    if (idx == 6) return p.stage[6];
    return p.stage[7];
}

static __device__ __forceinline__ AsTpPaddedU32* as_select_flags(const AsTpFusedPtrs& p, int idx) {
    if (idx == 0) return p.flags[0];
    if (idx == 1) return p.flags[1];
    if (idx == 2) return p.flags[2];
    if (idx == 3) return p.flags[3];
    if (idx == 4) return p.flags[4];
    if (idx == 5) return p.flags[5];
    if (idx == 6) return p.flags[6];
    return p.flags[7];
}

/* ----------------------------------------------------------------------------
 * 1. GQA-8 Tensor Core m16n8k16 Paged FlashAttention-2 Prefill
 *    128 threads = 4 warps, BQ = 8 query tokens x 8 Q-heads / CTA = 1 KV head.
 *    Each warp owns 2 Q-heads (qh0, qh1) packed into M=16 (rows 0..7 = qh0,
 *    rows 8..15 = qh1). 2-stage cp.async into sm_k[2][16][136] / sm_v[2][16][136].
 *    Supports arbitrary kv_start = prefill_kv_len - prefill_tok_len, exact causal
 *    and tail masks, 0 spills on sm_80 and sm_90a.
 * ---------------------------------------------------------------------------- */
__global__ void k_paged_flash_prefill_gqa8(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ q_in,
    const __nv_bfloat16* __restrict__ kv_layer,
    const int32_t* __restrict__ block_table,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t n_kv_heads,
    float sm_scale
) {
    int pseq  = blockIdx.x;
    int q_blk = blockIdx.y;
    int kvh   = blockIdx.z;
    if (pseq >= desc->num_prefill_seqs) return;

    int tok_off  = desc->prefill_tok_off[pseq];
    int tok_len  = desc->prefill_tok_len[pseq];
    int kv_len   = desc->prefill_kv_len[pseq];
    int seq_slot = desc->prefill_seq_slot[pseq];

    int q_blk_start = q_blk * 8;
    if (q_blk_start >= tok_len) return;

    int warp = threadIdx.x >> 5; /* 0..3 */
    int lane = threadIdx.x & 31;
    int gid  = lane >> 2;        /* 0..7 = query token within 8-token tile */
    int tid  = lane & 3;         /* 0..3 */
    int qh0  = kvh * 8 + warp * 2;
    int qh1  = qh0 + 1;

    int r_local = q_blk_start + gid;
    int kv_start = kv_len - tok_len;
    int qpos = -1;
    if (r_local < tok_len) {
        int tp = desc->token_pos[tok_off + r_local];
        qpos = (tp >= 0) ? tp : (kv_start + r_local);
    }

    uint32_t q_reg[8][4];
    const __nv_bfloat16* q_r0 = (r_local < tok_len)
        ? (q_in + ((size_t)(tok_off + r_local) * n_q_heads + qh0) * 128) : nullptr;
    const __nv_bfloat16* q_r1 = (r_local < tok_len)
        ? (q_in + ((size_t)(tok_off + r_local) * n_q_heads + qh1) * 128) : nullptr;

    #pragma unroll
    for (int kt = 0; kt < 8; ++kt) {
        int c0 = kt * 16 + tid * 2;
        int c2 = c0 + 8;
        q_reg[kt][0] = q_r0 ? *reinterpret_cast<const uint32_t*>(q_r0 + c0) : 0u;
        q_reg[kt][1] = q_r1 ? *reinterpret_cast<const uint32_t*>(q_r1 + c0) : 0u;
        q_reg[kt][2] = q_r0 ? *reinterpret_cast<const uint32_t*>(q_r0 + c2) : 0u;
        q_reg[kt][3] = q_r1 ? *reinterpret_cast<const uint32_t*>(q_r1 + c2) : 0u;
    }

    int last_q_local = q_blk_start + 7;
    if (last_q_local >= tok_len) last_q_local = tok_len - 1;
    int last_tp = desc->token_pos[tok_off + last_q_local];
    int max_causal_kv = ((last_tp >= 0) ? last_tp : (kv_start + last_q_local)) + 1;
    if (max_causal_kv > kv_len) max_causal_kv = kv_len;

    const int32_t* seq_bt = block_table + (size_t)seq_slot * AS_MAX_BLOCKS_PER_SEQ;
    size_t kv_stride   = (size_t)n_kv_heads * AS_BLOCK_SIZE * AS_HEAD_DIM;
    size_t blk_stride  = kv_stride * 2;
    size_t head_off    = (size_t)kvh * AS_BLOCK_SIZE * AS_HEAD_DIM;

    __shared__ __align__(16) __nv_bfloat16 sm_k[2][16][136];
    __shared__ __align__(16) __nv_bfloat16 sm_v[2][16][136];

    auto issue_kv = [&](int lb, int stg) {
        int phys_blk = seq_bt[lb];
        int k_base_pos = lb << 4;
        size_t blk_base = (size_t)phys_blk * blk_stride + head_off;
        const uint4* ks = reinterpret_cast<const uint4*>(kv_layer + blk_base);
        const uint4* vs = reinterpret_cast<const uint4*>(kv_layer + blk_base + kv_stride);
        #pragma unroll
        for (int i = 0; i < 2; ++i) {
            int idx = threadIdx.x + i * 128;
            int r = idx >> 4;
            int vc = idx & 15;
            int sb = (k_base_pos + r < kv_len) ? 16 : 0;
            cp_async_16_pred(&sm_k[stg][r][vc * 8], ks + r * 16 + vc, sb);
            cp_async_16_pred(&sm_v[stg][r][vc * 8], vs + r * 16 + vc, sb);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    float o_reg[16][4];
    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) {
        o_reg[nt][0] = 0.0f; o_reg[nt][1] = 0.0f; o_reg[nt][2] = 0.0f; o_reg[nt][3] = 0.0f;
    }
    float m0 = -INFINITY, m1 = -INFINITY;
    float l0 = 0.0f,      l1 = 0.0f;

    int num_blks = (max_causal_kv + 15) >> 4;
    if (num_blks > 0) {
        int stg = 0;
        issue_kv(0, 0);

        int k_row = ((lane >> 4) << 3) | (lane & 7);
        int k_sub = ((lane >> 3) & 1) << 3;
        int v_row = lane & 15;

        for (int lb = 0; lb < num_blks; ++lb) {
            if (lb + 1 < num_blks) {
                issue_kv(lb + 1, stg ^ 1);
                asm volatile("cp.async.wait_group 1;\n" ::: "memory");
            } else {
                asm volatile("cp.async.wait_group 0;\n" ::: "memory");
            }
            __syncthreads();

            float s0_0 = 0.0f, s0_1 = 0.0f, s0_2 = 0.0f, s0_3 = 0.0f;
            float s1_0 = 0.0f, s1_1 = 0.0f, s1_2 = 0.0f, s1_3 = 0.0f;
            #pragma unroll
            for (int kt = 0; kt < 8; ++kt) {
                uint32_t kb0, kb1, kc0, kc1;
                ldmatrix_x4(kb0, kb1, kc0, kc1, &sm_k[stg][k_row][kt * 16 + k_sub]);
                mma_m16n8k16_bf16(s0_0, s0_1, s0_2, s0_3,
                                  q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], kb0, kb1);
                mma_m16n8k16_bf16(s1_0, s1_1, s1_2, s1_3,
                                  q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], kc0, kc1);
            }

            /* Both qh0 (rows 0..7) and qh1 (rows 8..15) share the exact same query token qpos! */
            int k_base_pos = lb << 4;
            int k0 = k_base_pos + tid * 2;
            int k1 = k0 + 1;
            int k2 = k0 + 8;
            int k3 = k0 + 9;
            bool v0 = (qpos >= 0 && k0 <= qpos && k0 < kv_len);
            bool v1 = (qpos >= 0 && k1 <= qpos && k1 < kv_len);
            bool v2 = (qpos >= 0 && k2 <= qpos && k2 < kv_len);
            bool v3 = (qpos >= 0 && k3 <= qpos && k3 < kv_len);

            s0_0 = v0 ? (s0_0 * sm_scale) : -INFINITY;
            s0_1 = v1 ? (s0_1 * sm_scale) : -INFINITY;
            s1_0 = v2 ? (s1_0 * sm_scale) : -INFINITY;
            s1_1 = v3 ? (s1_1 * sm_scale) : -INFINITY;

            s0_2 = v0 ? (s0_2 * sm_scale) : -INFINITY;
            s0_3 = v1 ? (s0_3 * sm_scale) : -INFINITY;
            s1_2 = v2 ? (s1_2 * sm_scale) : -INFINITY;
            s1_3 = v3 ? (s1_3 * sm_scale) : -INFINITY;

            float rm0 = quad_reduce_max(fmaxf(fmaxf(s0_0, s0_1), fmaxf(s1_0, s1_1)));
            float rm1 = quad_reduce_max(fmaxf(fmaxf(s0_2, s0_3), fmaxf(s1_2, s1_3)));

            float nm0 = fmaxf(m0, rm0);
            float nm1 = fmaxf(m1, rm1);
            float alpha0 = (m0 == -INFINITY || nm0 == -INFINITY) ? 0.0f : expf(m0 - nm0);
            float alpha1 = (m1 == -INFINITY || nm1 == -INFINITY) ? 0.0f : expf(m1 - nm1);

            float p0_0 = (s0_0 > -INFINITY && nm0 > -INFINITY) ? expf(s0_0 - nm0) : 0.0f;
            float p0_1 = (s0_1 > -INFINITY && nm0 > -INFINITY) ? expf(s0_1 - nm0) : 0.0f;
            float p1_0 = (s1_0 > -INFINITY && nm0 > -INFINITY) ? expf(s1_0 - nm0) : 0.0f;
            float p1_1 = (s1_1 > -INFINITY && nm0 > -INFINITY) ? expf(s1_1 - nm0) : 0.0f;

            float p0_2 = (s0_2 > -INFINITY && nm1 > -INFINITY) ? expf(s0_2 - nm1) : 0.0f;
            float p0_3 = (s0_3 > -INFINITY && nm1 > -INFINITY) ? expf(s0_3 - nm1) : 0.0f;
            float p1_2 = (s1_2 > -INFINITY && nm1 > -INFINITY) ? expf(s1_2 - nm1) : 0.0f;
            float p1_3 = (s1_3 > -INFINITY && nm1 > -INFINITY) ? expf(s1_3 - nm1) : 0.0f;

            float rl0 = quad_reduce_sum((p0_0 + p0_1) + (p1_0 + p1_1));
            float rl1 = quad_reduce_sum((p0_2 + p0_3) + (p1_2 + p1_3));
            m0 = nm0; l0 = l0 * alpha0 + rl0;
            m1 = nm1; l1 = l1 * alpha1 + rl1;

            uint32_t pa0 = pack_bf16x2(p0_0, p0_1);
            uint32_t pa1 = pack_bf16x2(p0_2, p0_3);
            uint32_t pa2 = pack_bf16x2(p1_0, p1_1);
            uint32_t pa3 = pack_bf16x2(p1_2, p1_3);

            #pragma unroll
            for (int nt = 0; nt < 16; nt += 2) {
                o_reg[nt][0]   *= alpha0; o_reg[nt][1]   *= alpha0; o_reg[nt][2]   *= alpha1; o_reg[nt][3]   *= alpha1;
                o_reg[nt+1][0] *= alpha0; o_reg[nt+1][1] *= alpha0; o_reg[nt+1][2] *= alpha1; o_reg[nt+1][3] *= alpha1;
                int v_col = nt * 8 + ((lane >> 4) << 3);
                uint32_t vb0_0, vb1_0, vb0_1, vb1_1;
                ldmatrix_x4_trans(vb0_0, vb1_0, vb0_1, vb1_1, &sm_v[stg][v_row][v_col]);
                mma_m16n8k16_bf16(o_reg[nt][0],   o_reg[nt][1],   o_reg[nt][2],   o_reg[nt][3],   pa0, pa1, pa2, pa3, vb0_0, vb1_0);
                mma_m16n8k16_bf16(o_reg[nt+1][0], o_reg[nt+1][1], o_reg[nt+1][2], o_reg[nt+1][3], pa0, pa1, pa2, pa3, vb0_1, vb1_1);
            }
            __syncthreads();
            stg ^= 1;
        }
    }

    float inv_l0 = (l0 > 0.0f) ? (1.0f / l0) : 0.0f;
    float inv_l1 = (l1 > 0.0f) ? (1.0f / l1) : 0.0f;
    __nv_bfloat16* o_r0 = (r_local < tok_len)
        ? (out + ((size_t)(tok_off + r_local) * n_q_heads + qh0) * 128) : nullptr;
    __nv_bfloat16* o_r1 = (r_local < tok_len)
        ? (out + ((size_t)(tok_off + r_local) * n_q_heads + qh1) * 128) : nullptr;

    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) {
        int col = nt * 8 + tid * 2;
        if (o_r0) *reinterpret_cast<__nv_bfloat162*>(o_r0 + col) = __floats2bfloat162_rn(o_reg[nt][0] * inv_l0, o_reg[nt][1] * inv_l0);
        if (o_r1) *reinterpret_cast<__nv_bfloat162*>(o_r1 + col) = __floats2bfloat162_rn(o_reg[nt][2] * inv_l1, o_reg[nt][3] * inv_l1);
    }
}

/* ----------------------------------------------------------------------------
 * 2. Double-Buffered Epoch-Indexed Fused AllReduce + ResidualAdd + RMSNorm
 *    Serves BOTH P2PFused (receiver-HBM payload & flags) and HostFused
 *    (mapped-host payload & flags). When norm_out == nullptr || weight == nullptr,
 *    performs fused AllReduce + ResidualAdd only (for split final layer).
 * ---------------------------------------------------------------------------- */
__global__ void k_tp_ar_add_rmsnorm(
    __nv_bfloat16* __restrict__ norm_out,
    __nv_bfloat16* __restrict__ hidden,
    const __nv_bfloat16* __restrict__ local_in,
    const __nv_bfloat16* __restrict__ weight,
    AsTpFusedPtrs ptrs,
    uint32_t* __restrict__ d_epoch,
    volatile uint32_t* h_abort,
    const AsStepDesc* __restrict__ desc,
    int32_t valid_rows_ovr,
    int32_t M_exec,
    int32_t M_eff,
    int32_t max_fused_rows,
    int32_t H,
    int32_t rank,
    int32_t tp_size,
    float eps,
    uint64_t timeout_ns
) {
    int t = blockIdx.x;
    int valid_rows = (valid_rows_ovr > 0) ? valid_rows_ovr : (desc ? desc->num_tokens : M_exec);
    int eff_rows = (M_eff > M_exec) ? M_eff : M_exec;
    if (eff_rows < valid_rows) eff_rows = valid_rows;
    if (t >= eff_rows) return;

    __shared__ uint32_t sm_abort;
    __shared__ uint32_t sm_ep;
    __shared__ float sm_red[8];

    /* 1. Pre-write abort check BEFORE touching peer staging or epoch! */
    if (threadIdx.x == 0) {
        sm_abort = as_ld_rlx_sys_u32(h_abort);
    }
    __syncthreads();
    if (sm_abort != 0u) return;

    int vecs = H >> 3;

    /* Zero-fill padded rows [valid_rows, M_eff) without wasting PCIe traffic */
    if (t >= valid_rows || t >= M_exec) {
        uint4 z = {0u, 0u, 0u, 0u};
        uint4* h_u4 = reinterpret_cast<uint4*>(hidden + (size_t)t * H);
        uint4* y_u4 = (norm_out != nullptr) ? reinterpret_cast<uint4*>(norm_out + (size_t)t * H) : nullptr;
        for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
            h_u4[i] = z;
            if (y_u4 != nullptr) y_u4[i] = z;
        }
        return;
    }

    if (threadIdx.x == 0) {
        sm_ep = d_epoch[t] + 1u;
    }
    __syncthreads();

    uint32_t ep = sm_ep;
    uint32_t buf = ep & 1u;

    /* 2. Store local_in[t] to every remote peer p != rank via plain uint4 stores */
    const uint4* src_u4 = reinterpret_cast<const uint4*>(local_in + (size_t)t * H);
    size_t send_slice_off = (((size_t)buf * tp_size + rank) * max_fused_rows + t) * H;
    for (int p = 0; p < tp_size; ++p) {
        if (p == rank) continue;
        __nv_bfloat16* p_stage = as_select_stage(ptrs, p);
        uint4* dst_peer_u4 = reinterpret_cast<uint4*>(p_stage + send_slice_off);
        for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
            as_st_global_u4(dst_peer_u4 + i, src_u4[i]);
        }
    }

    /* 3. CTA barrier -> Thread 0 updates epoch, release-stores remote flags, acquire-polls own flags */
    __syncthreads();

    if (threadIdx.x == 0) {
        d_epoch[t] = ep;
        size_t send_flag_idx = ((size_t)buf * tp_size + rank) * max_fused_rows + t;
        for (int p = 0; p < tp_size; ++p) {
            if (p != rank) {
                AsTpPaddedU32* pf = as_select_flags(ptrs, p);
                as_st_rel_sys_u32(&pf[send_flag_idx].v, ep);
            }
        }

        AsTpPaddedU32* mf = as_select_flags(ptrs, rank);
        uint32_t abort_local = 0u;
        uint64_t t0 = as_globaltimer_ns();
        for (int p = 0; p < tp_size; ++p) {
            if (p == rank) continue;
            const uint32_t* poll_ptr = &mf[((size_t)buf * tp_size + p) * max_fused_rows + t].v;
            uint32_t iter = 0u;
            for (;;) {
                uint32_t obs = as_ld_acq_sys_u32(poll_ptr);
                if (as_u32_ge(obs, ep)) break;
                if ((++iter & 255u) == 0u) {
                    if (as_ld_rlx_sys_u32(h_abort) != 0u || (as_globaltimer_ns() - t0) > timeout_ns) {
                        as_st_rel_sys_u32(h_abort, 2u);
                        abort_local = 1u;
                        break;
                    }
                }
            }
            if (abort_local != 0u) break;
        }
        sm_abort = abort_local;
    }
    __syncthreads();
    if (sm_abort != 0u) return;

    /* 4. Canonical ascending rank-order k=0..tp_size-1 FP32 sum -> add fp32(h_old) -> single BF16 round */
    __nv_bfloat16* my_stage = as_select_stage(ptrs, rank);
    uint4* h_u4 = reinterpret_cast<uint4*>(hidden + (size_t)t * H);
    bool do_norm = (norm_out != nullptr && weight != nullptr);

    float sum_sq = 0.0f;
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        float ax0 = 0.0f, ay0 = 0.0f, ax1 = 0.0f, ay1 = 0.0f;
        float ax2 = 0.0f, ay2 = 0.0f, ax3 = 0.0f, ay3 = 0.0f;
        for (int k = 0; k < tp_size; ++k) {
            uint4 vk;
            if (k == rank) {
                vk = src_u4[i];
            } else {
                const uint4* rk_u4 = reinterpret_cast<const uint4*>(
                    my_stage + (((size_t)buf * tp_size + k) * max_fused_rows + t) * H
                );
                vk = as_ld_global_u4_no_nc(rk_u4 + i);
            }
            const __nv_bfloat162* bp = reinterpret_cast<const __nv_bfloat162*>(&vk);
            float2 f0 = __bfloat1622float2(bp[0]);
            float2 f1 = __bfloat1622float2(bp[1]);
            float2 f2 = __bfloat1622float2(bp[2]);
            float2 f3 = __bfloat1622float2(bp[3]);
            if (k == 0) {
                ax0 = f0.x; ay0 = f0.y; ax1 = f1.x; ay1 = f1.y;
                ax2 = f2.x; ay2 = f2.y; ax3 = f3.x; ay3 = f3.y;
            } else {
                ax0 = __fadd_rn(ax0, f0.x); ay0 = __fadd_rn(ay0, f0.y);
                ax1 = __fadd_rn(ax1, f1.x); ay1 = __fadd_rn(ay1, f1.y);
                ax2 = __fadd_rn(ax2, f2.x); ay2 = __fadd_rn(ay2, f2.y);
                ax3 = __fadd_rn(ax3, f3.x); ay3 = __fadd_rn(ay3, f3.y);
            }
        }

        uint4 hv = h_u4[i];
        uint4 sv;
        const __nv_bfloat162* bh = reinterpret_cast<const __nv_bfloat162*>(&hv);
        __nv_bfloat162* bs = reinterpret_cast<__nv_bfloat162*>(&sv);

        float2 fh0 = __bfloat1622float2(bh[0]);
        float2 fh1 = __bfloat1622float2(bh[1]);
        float2 fh2 = __bfloat1622float2(bh[2]);
        float2 fh3 = __bfloat1622float2(bh[3]);

        __nv_bfloat162 hn0 = __floats2bfloat162_rn(__fadd_rn(fh0.x, ax0), __fadd_rn(fh0.y, ay0));
        __nv_bfloat162 hn1 = __floats2bfloat162_rn(__fadd_rn(fh1.x, ax1), __fadd_rn(fh1.y, ay1));
        __nv_bfloat162 hn2 = __floats2bfloat162_rn(__fadd_rn(fh2.x, ax2), __fadd_rn(fh2.y, ay2));
        __nv_bfloat162 hn3 = __floats2bfloat162_rn(__fadd_rn(fh3.x, ax3), __fadd_rn(fh3.y, ay3));
        bs[0] = hn0; bs[1] = hn1; bs[2] = hn2; bs[3] = hn3;
        h_u4[i] = sv;

        if (do_norm) {
            float2 nf0 = __bfloat1622float2(hn0);
            float2 nf1 = __bfloat1622float2(hn1);
            float2 nf2 = __bfloat1622float2(hn2);
            float2 nf3 = __bfloat1622float2(hn3);
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf0.x, nf0.x));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf0.y, nf0.y));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf1.x, nf1.x));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf1.y, nf1.y));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf2.x, nf2.x));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf2.y, nf2.y));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf3.x, nf3.x));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf3.y, nf3.y));
        }
    }

    if (!do_norm) return;

    sum_sq = as_tp_warp_reduce_sum_down(sum_sq);
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    int nwarps = blockDim.x >> 5;
    if (lane == 0) sm_red[warp] = sum_sq;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < nwarps) ? sm_red[lane] : 0.0f;
        v = as_tp_warp_reduce_sum_down(v);
        if (lane == 0) {
            sm_red[0] = __fdiv_rn(1.0f, __fsqrt_rn(__fadd_rn(__fdiv_rn(v, (float)H), eps)));
        }
    }
    __syncthreads();
    float inv_rms = sm_red[0];

    const uint4* w_u4 = reinterpret_cast<const uint4*>(weight);
    uint4* y_u4 = reinterpret_cast<uint4*>(norm_out + (size_t)t * H);
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 sv = h_u4[i];
        uint4 wv = w_u4[i];
        uint4 yv;
        const __nv_bfloat162* sp = reinterpret_cast<const __nv_bfloat162*>(&sv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 sf = __bfloat1622float2(sp[j]);
            float2 wf = __bfloat1622float2(wp[j]);
            yp[j] = __floats2bfloat162_rn(__fmul_rn(__fmul_rn(sf.x, inv_rms), wf.x),
                                          __fmul_rn(__fmul_rn(sf.y, inv_rms), wf.y));
        }
        y_u4[i] = yv;
    }
}

/* ----------------------------------------------------------------------------
 * 3. Method 1 PeerDMA & Split Final-Layer Kernels
 * ---------------------------------------------------------------------------- */
__global__ void k_inc_u32(uint32_t* __restrict__ ptr) {
    if (blockIdx.x == 0 && threadIdx.x == 0) {
        *ptr = (*ptr) + 1u;
    }
}

__global__ void k_wait_dma_flag(
    const AsTpPaddedU32* my_flags,
    uint32_t* __restrict__ d_wait_ep,
    volatile uint32_t* h_abort,
    uint32_t* __restrict__ d_local_abort,
    int32_t num_peers,
    uint64_t timeout_ns
) {
    if (blockIdx.x != 0 || threadIdx.x != 0) return;
    if (as_ld_rlx_sys_u32(h_abort) != 0u) {
        *d_local_abort = 1u;
        return;
    }
    uint32_t ep = (*d_wait_ep) + 1u;
    *d_wait_ep = ep;
    uint64_t t0 = as_globaltimer_ns();
    uint32_t aborted = 0u;
    for (int p = 0; p < num_peers; ++p) {
        const uint32_t* poll_ptr = &my_flags[p].v;
        uint32_t iter = 0u;
        for (;;) {
            uint32_t obs = as_ld_acq_sys_u32(poll_ptr);
            if (as_u32_ge(obs, ep)) break;
            if ((++iter & 255u) == 0u) {
                if (as_ld_rlx_sys_u32(h_abort) != 0u || (as_globaltimer_ns() - t0) > timeout_ns) {
                    as_st_rel_sys_u32(h_abort, 2u);
                    aborted = 1u;
                    break;
                }
            }
        }
        if (aborted != 0u) break;
    }
    *d_local_abort = aborted;
}

/* peer_recv layout: [tp_size - 1][peer_row_stride_rows][H]
 * Remote peer k != rank resides in lane ((k < rank) ? k : (k - 1)). */
__global__ void k_add_multi_rmsnorm(
    __nv_bfloat16* __restrict__ norm_out,
    __nv_bfloat16* __restrict__ hidden,
    const __nv_bfloat16* __restrict__ local_proj,
    __nv_bfloat16* peer_recv,
    const __nv_bfloat16* __restrict__ weight,
    const AsStepDesc* __restrict__ desc,
    int32_t row_offset,
    int32_t row_limit,
    int32_t valid_rows_ovr,
    int32_t M_eff,
    int32_t peer_row_stride_rows,
    int32_t H,
    int32_t rank,
    int32_t tp_size,
    float eps,
    const uint32_t* __restrict__ d_local_abort
) {
    int local_t = blockIdx.x;
    if (row_limit > 0 && local_t >= row_limit) return;
    int row = row_offset + local_t;
    int valid_rows = (valid_rows_ovr > 0) ? valid_rows_ovr : (desc ? desc->num_tokens : (row_offset + row_limit));
    int eff_rows = (M_eff > valid_rows) ? M_eff : valid_rows;
    if (row >= eff_rows) return;

    __shared__ uint32_t sm_abort;
    __shared__ float sm_red[8];
    if (threadIdx.x == 0) {
        sm_abort = (d_local_abort != nullptr) ? *d_local_abort : 0u;
    }
    __syncthreads();
    if (sm_abort != 0u) return;

    int vecs = H >> 3;
    uint4* h_u4 = reinterpret_cast<uint4*>(hidden + (size_t)row * H);
    uint4* y_u4 = reinterpret_cast<uint4*>(norm_out + (size_t)row * H);

    if (row >= valid_rows) {
        uint4 z = {0u, 0u, 0u, 0u};
        for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
            h_u4[i] = z;
            y_u4[i] = z;
        }
        return;
    }

    const uint4* local_u4 = reinterpret_cast<const uint4*>(local_proj + (size_t)row * H);
    const uint4* w_u4 = reinterpret_cast<const uint4*>(weight);
    size_t lane_elems = (size_t)peer_row_stride_rows * H;

    float sum_sq = 0.0f;
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        float ax0 = 0.0f, ay0 = 0.0f, ax1 = 0.0f, ay1 = 0.0f;
        float ax2 = 0.0f, ay2 = 0.0f, ax3 = 0.0f, ay3 = 0.0f;
        for (int k = 0; k < tp_size; ++k) {
            uint4 vk;
            if (k == rank) {
                vk = local_u4[i];
            } else {
                int p_lane = (k < rank) ? k : (k - 1);
                const uint4* recv_u4 = reinterpret_cast<const uint4*>(
                    peer_recv + (size_t)p_lane * lane_elems + (size_t)row * H
                );
                vk = as_ld_global_u4_no_nc(recv_u4 + i);
            }
            const __nv_bfloat162* bp = reinterpret_cast<const __nv_bfloat162*>(&vk);
            float2 f0 = __bfloat1622float2(bp[0]);
            float2 f1 = __bfloat1622float2(bp[1]);
            float2 f2 = __bfloat1622float2(bp[2]);
            float2 f3 = __bfloat1622float2(bp[3]);
            if (k == 0) {
                ax0 = f0.x; ay0 = f0.y; ax1 = f1.x; ay1 = f1.y;
                ax2 = f2.x; ay2 = f2.y; ax3 = f3.x; ay3 = f3.y;
            } else {
                ax0 = __fadd_rn(ax0, f0.x); ay0 = __fadd_rn(ay0, f0.y);
                ax1 = __fadd_rn(ax1, f1.x); ay1 = __fadd_rn(ay1, f1.y);
                ax2 = __fadd_rn(ax2, f2.x); ay2 = __fadd_rn(ay2, f2.y);
                ax3 = __fadd_rn(ax3, f3.x); ay3 = __fadd_rn(ay3, f3.y);
            }
        }

        uint4 hv = h_u4[i];
        uint4 sv;
        const __nv_bfloat162* bh = reinterpret_cast<const __nv_bfloat162*>(&hv);
        __nv_bfloat162* bs = reinterpret_cast<__nv_bfloat162*>(&sv);

        float2 fh0 = __bfloat1622float2(bh[0]);
        float2 fh1 = __bfloat1622float2(bh[1]);
        float2 fh2 = __bfloat1622float2(bh[2]);
        float2 fh3 = __bfloat1622float2(bh[3]);

        __nv_bfloat162 hn0 = __floats2bfloat162_rn(__fadd_rn(fh0.x, ax0), __fadd_rn(fh0.y, ay0));
        __nv_bfloat162 hn1 = __floats2bfloat162_rn(__fadd_rn(fh1.x, ax1), __fadd_rn(fh1.y, ay1));
        __nv_bfloat162 hn2 = __floats2bfloat162_rn(__fadd_rn(fh2.x, ax2), __fadd_rn(fh2.y, ay2));
        __nv_bfloat162 hn3 = __floats2bfloat162_rn(__fadd_rn(fh3.x, ax3), __fadd_rn(fh3.y, ay3));
        bs[0] = hn0; bs[1] = hn1; bs[2] = hn2; bs[3] = hn3;
        h_u4[i] = sv;

        float2 nf0 = __bfloat1622float2(hn0);
        float2 nf1 = __bfloat1622float2(hn1);
        float2 nf2 = __bfloat1622float2(hn2);
        float2 nf3 = __bfloat1622float2(hn3);
        sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf0.x, nf0.x));
        sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf0.y, nf0.y));
        sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf1.x, nf1.x));
        sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf1.y, nf1.y));
        sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf2.x, nf2.x));
        sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf2.y, nf2.y));
        sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf3.x, nf3.x));
        sum_sq = __fadd_rn(sum_sq, __fmul_rn(nf3.y, nf3.y));
    }

    sum_sq = as_tp_warp_reduce_sum_down(sum_sq);
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    int nwarps = blockDim.x >> 5;
    if (lane == 0) sm_red[warp] = sum_sq;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < nwarps) ? sm_red[lane] : 0.0f;
        v = as_tp_warp_reduce_sum_down(v);
        if (lane == 0) {
            sm_red[0] = __fdiv_rn(1.0f, __fsqrt_rn(__fadd_rn(__fdiv_rn(v, (float)H), eps)));
        }
    }
    __syncthreads();
    float inv_rms = sm_red[0];

    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 sv = h_u4[i];
        uint4 wv = w_u4[i];
        uint4 yv;
        const __nv_bfloat162* sp = reinterpret_cast<const __nv_bfloat162*>(&sv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 sf = __bfloat1622float2(sp[j]);
            float2 wf = __bfloat1622float2(wp[j]);
            yp[j] = __floats2bfloat162_rn(__fmul_rn(__fmul_rn(sf.x, inv_rms), wf.x),
                                          __fmul_rn(__fmul_rn(sf.y, inv_rms), wf.y));
        }
        y_u4[i] = yv;
    }
}

/* Non-aliasing final-layer residual update: writes d_hidden[row] ONCE. */
__global__ void k_add_multi_only(
    __nv_bfloat16* __restrict__ hidden,
    const __nv_bfloat16* __restrict__ local_proj,
    __nv_bfloat16* peer_recv,
    const AsStepDesc* __restrict__ desc,
    int32_t row_offset,
    int32_t row_limit,
    int32_t valid_rows_ovr,
    int32_t M_eff,
    int32_t peer_row_stride_rows,
    int32_t H,
    int32_t rank,
    int32_t tp_size,
    const uint32_t* __restrict__ d_local_abort
) {
    int local_t = blockIdx.x;
    if (row_limit > 0 && local_t >= row_limit) return;
    int row = row_offset + local_t;
    int valid_rows = (valid_rows_ovr > 0) ? valid_rows_ovr : (desc ? desc->num_tokens : (row_offset + row_limit));
    int eff_rows = (M_eff > valid_rows) ? M_eff : valid_rows;
    if (row >= eff_rows) return;

    __shared__ uint32_t sm_abort;
    if (threadIdx.x == 0) {
        sm_abort = (d_local_abort != nullptr) ? *d_local_abort : 0u;
    }
    __syncthreads();
    if (sm_abort != 0u) return;

    int vecs = H >> 3;
    uint4* h_u4 = reinterpret_cast<uint4*>(hidden + (size_t)row * H);

    if (row >= valid_rows) {
        uint4 z = {0u, 0u, 0u, 0u};
        for (int i = threadIdx.x; i < vecs; i += blockDim.x) h_u4[i] = z;
        return;
    }

    const uint4* local_u4 = reinterpret_cast<const uint4*>(local_proj + (size_t)row * H);
    size_t lane_elems = (size_t)peer_row_stride_rows * H;

    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        float ax0 = 0.0f, ay0 = 0.0f, ax1 = 0.0f, ay1 = 0.0f;
        float ax2 = 0.0f, ay2 = 0.0f, ax3 = 0.0f, ay3 = 0.0f;
        for (int k = 0; k < tp_size; ++k) {
            uint4 vk;
            if (k == rank) {
                vk = local_u4[i];
            } else {
                int p_lane = (k < rank) ? k : (k - 1);
                const uint4* recv_u4 = reinterpret_cast<const uint4*>(
                    peer_recv + (size_t)p_lane * lane_elems + (size_t)row * H
                );
                vk = as_ld_global_u4_no_nc(recv_u4 + i);
            }
            const __nv_bfloat162* bp = reinterpret_cast<const __nv_bfloat162*>(&vk);
            float2 f0 = __bfloat1622float2(bp[0]);
            float2 f1 = __bfloat1622float2(bp[1]);
            float2 f2 = __bfloat1622float2(bp[2]);
            float2 f3 = __bfloat1622float2(bp[3]);
            if (k == 0) {
                ax0 = f0.x; ay0 = f0.y; ax1 = f1.x; ay1 = f1.y;
                ax2 = f2.x; ay2 = f2.y; ax3 = f3.x; ay3 = f3.y;
            } else {
                ax0 = __fadd_rn(ax0, f0.x); ay0 = __fadd_rn(ay0, f0.y);
                ax1 = __fadd_rn(ax1, f1.x); ay1 = __fadd_rn(ay1, f1.y);
                ax2 = __fadd_rn(ax2, f2.x); ay2 = __fadd_rn(ay2, f2.y);
                ax3 = __fadd_rn(ax3, f3.x); ay3 = __fadd_rn(ay3, f3.y);
            }
        }

        uint4 hv = h_u4[i];
        uint4 sv;
        const __nv_bfloat162* bh = reinterpret_cast<const __nv_bfloat162*>(&hv);
        __nv_bfloat162* bs = reinterpret_cast<__nv_bfloat162*>(&sv);

        float2 fh0 = __bfloat1622float2(bh[0]);
        float2 fh1 = __bfloat1622float2(bh[1]);
        float2 fh2 = __bfloat1622float2(bh[2]);
        float2 fh3 = __bfloat1622float2(bh[3]);

        bs[0] = __floats2bfloat162_rn(__fadd_rn(fh0.x, ax0), __fadd_rn(fh0.y, ay0));
        bs[1] = __floats2bfloat162_rn(__fadd_rn(fh1.x, ax1), __fadd_rn(fh1.y, ay1));
        bs[2] = __floats2bfloat162_rn(__fadd_rn(fh2.x, ax2), __fadd_rn(fh2.y, ay2));
        bs[3] = __floats2bfloat162_rn(__fadd_rn(fh3.x, ax3), __fadd_rn(fh3.y, ay3));
        h_u4[i] = sv;
    }
}

/* Strictly read-only final gather + RMSNorm; zero-fills [num_logits_rows, M_logits_eff). */
__global__ void k_gather_final_rmsnorm_ro(
    __nv_bfloat16* __restrict__ logits_hidden,
    const __nv_bfloat16* __restrict__ hidden,
    const __nv_bfloat16* __restrict__ weight,
    const AsStepDesc* __restrict__ desc,
    int32_t M_logits_eff,
    int32_t H,
    float eps,
    const uint32_t* __restrict__ d_local_abort = nullptr
) {
    int lr = blockIdx.x;
    int num_lr = desc->num_logits_rows;
    int eff = (M_logits_eff > num_lr) ? M_logits_eff : num_lr;
    if (lr >= eff) return;

    __shared__ uint32_t sm_abort;
    __shared__ float sm_red[8];
    if (threadIdx.x == 0) {
        sm_abort = (d_local_abort != nullptr) ? *d_local_abort : 0u;
    }
    __syncthreads();
    if (sm_abort != 0u) return;

    int vecs = H >> 3;
    uint4* y_u4 = reinterpret_cast<uint4*>(logits_hidden + (size_t)lr * H);
    if (lr >= num_lr) {
        uint4 z = {0u, 0u, 0u, 0u};
        for (int i = threadIdx.x; i < vecs; i += blockDim.x) y_u4[i] = z;
        return;
    }

    int t = desc->logits_tok_idx[lr];
    const uint4* h_u4 = reinterpret_cast<const uint4*>(hidden + (size_t)t * H);
    const uint4* w_u4 = reinterpret_cast<const uint4*>(weight);

    float sum_sq = 0.0f;
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 hv = h_u4[i];
        const __nv_bfloat162* hp = reinterpret_cast<const __nv_bfloat162*>(&hv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 hf = __bfloat1622float2(hp[j]);
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(hf.x, hf.x));
            sum_sq = __fadd_rn(sum_sq, __fmul_rn(hf.y, hf.y));
        }
    }

    sum_sq = as_tp_warp_reduce_sum_down(sum_sq);
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    int nwarps = blockDim.x >> 5;
    if (lane == 0) sm_red[warp] = sum_sq;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < nwarps) ? sm_red[lane] : 0.0f;
        v = as_tp_warp_reduce_sum_down(v);
        if (lane == 0) {
            sm_red[0] = __fdiv_rn(1.0f, __fsqrt_rn(__fadd_rn(__fdiv_rn(v, (float)H), eps)));
        }
    }
    __syncthreads();
    float inv_rms = sm_red[0];

    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        uint4 hv = h_u4[i];
        uint4 wv = w_u4[i];
        uint4 yv;
        const __nv_bfloat162* hp = reinterpret_cast<const __nv_bfloat162*>(&hv);
        const __nv_bfloat162* wp = reinterpret_cast<const __nv_bfloat162*>(&wv);
        __nv_bfloat162* yp = reinterpret_cast<__nv_bfloat162*>(&yv);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 hf = __bfloat1622float2(hp[j]);
            float2 wf = __bfloat1622float2(wp[j]);
            yp[j] = __floats2bfloat162_rn(__fmul_rn(__fmul_rn(hf.x, inv_rms), wf.x),
                                          __fmul_rn(__fmul_rn(hf.y, inv_rms), wf.y));
        }
        y_u4[i] = yv;
    }
}

/* Tiny helper to zero-fill BF16 padded rows [valid_rows, M_eff) for any GEMM operand */
__global__ void k_zero_bf16_rows(
    __nv_bfloat16* __restrict__ buf,
    const AsStepDesc* __restrict__ desc,
    int32_t valid_rows_ovr,
    int32_t M_eff,
    int32_t cols
) {
    int valid = (valid_rows_ovr >= 0) ? valid_rows_ovr : (desc ? desc->num_tokens : 0);
    int row = valid + blockIdx.x;
    if (row >= M_eff) return;
    __nv_bfloat16* dst = buf + (size_t)row * cols;
    int vecs = cols >> 3;
    uint4* dst_u4 = reinterpret_cast<uint4*>(dst);
    uint4 z = {0u, 0u, 0u, 0u};
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        dst_u4[i] = z;
    }
    int tail_start = vecs << 3;
    for (int c = tail_start + threadIdx.x; c < cols; c += blockDim.x) {
        dst[c] = __float2bfloat16(0.0f);
    }
}

/* ----------------------------------------------------------------------------
 * 4. 64-Bit Monotonic Vocab-Sharded Greedy Sampling & TP Embed Prev-Out Wait
 * ---------------------------------------------------------------------------- */
__global__ void k_local_argmax_row(
    AsTpArgmaxCand* h_argmax_buf_rank,      /* [AS_MAX_BATCH] for this (slot, rank) */
    AsTpPaddedU64*  h_argmax_flags_rank,    /* [AS_MAX_BATCH] for this (slot, rank) */
    const __nv_bfloat16* __restrict__ logits_local,
    const AsStepDesc* __restrict__ desc,
    const AsTpStepMeta* __restrict__ meta,
    int32_t v_off,
    int32_t v_local,
    const uint32_t* __restrict__ d_local_abort = nullptr
) {
    int row = blockIdx.x;
    if (row >= desc->num_logits_rows) return;

    __shared__ uint32_t sm_abort;
    __shared__ float sm_val[32];
    __shared__ int32_t sm_id[32];
    if (threadIdx.x == 0) {
        sm_abort = (d_local_abort != nullptr) ? *d_local_abort : 0u;
    }
    __syncthreads();
    if (sm_abort != 0u) return;

    const __nv_bfloat16* lrow = logits_local + (size_t)row * v_local;
    float best_val = -INFINITY;
    int32_t best_id = INT32_MAX;

    const bool aligned16 = ((reinterpret_cast<uintptr_t>(lrow) & 15u) == 0u);
    const int n_vec = aligned16 ? (v_local >> 3) : 0;
    const int tail_base = n_vec << 3;
    for (int vi = threadIdx.x; vi < n_vec; vi += blockDim.x) {
        uint4 v4 = __ldg(reinterpret_cast<const uint4*>(lrow) + vi);
        const __nv_bfloat16* bp = reinterpret_cast<const __nv_bfloat16*>(&v4);
        int32_t base_gid = v_off + (vi << 3);
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            __nv_bfloat16 bx = bp[k];
            if (as_bf16_is_finite(bx)) {
                float v = __bfloat162float(bx);
                int32_t gid = base_gid + k;
                if (v > best_val || (v == best_val && gid < best_id)) {
                    best_val = v;
                    best_id = gid;
                }
            }
        }
    }
    for (int i = tail_base + threadIdx.x; i < v_local; i += blockDim.x) {
        __nv_bfloat16 bx = lrow[i];
        if (as_bf16_is_finite(bx)) {
            float v = __bfloat162float(bx);
            int32_t gid = v_off + i;
            if (v > best_val || (v == best_val && gid < best_id)) {
                best_val = v;
                best_id = gid;
            }
        }
    }

    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        float ov = __shfl_down_sync(0xffffffffu, best_val, off);
        int32_t oi = __shfl_down_sync(0xffffffffu, best_id, off);
        if (ov > best_val || (ov == best_val && oi < best_id)) {
            best_val = ov;
            best_id = oi;
        }
    }

    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    int nwarps = blockDim.x >> 5;
    if (lane == 0) {
        sm_val[warp] = best_val;
        sm_id[warp]  = best_id;
    }
    __syncthreads();

    if (warp == 0) {
        float v = (lane < nwarps) ? sm_val[lane] : -INFINITY;
        int32_t id = (lane < nwarps) ? sm_id[lane] : INT32_MAX;
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) {
            float ov = __shfl_down_sync(0xffffffffu, v, off);
            int32_t oi = __shfl_down_sync(0xffffffffu, id, off);
            if (ov > v || (ov == v && oi < id)) {
                v = ov;
                id = oi;
            }
        }
        if (lane == 0) {
            h_argmax_buf_rank[row].val = v;
            h_argmax_buf_rank[row].id  = id;
        }
    }
    __syncthreads();
    if (threadIdx.x == 0) {
        as_st_rel_sys_u64(&h_argmax_flags_rank[row].v, meta->step_gen);
    }
}

__global__ void k_reduce_global_argmax(
    int32_t* h_sampled_shared,              /* [AS_MAX_BATCH] for this slot */
    int32_t* __restrict__ d_sampled_0,      /* [AS_MAX_BATCH] on rank 0 (optional) */
    AsTpPaddedU64* h_sampled_flag,          /* [1] for this slot */
    const AsTpArgmaxCand* h_argmax_buf,     /* [tp_size][AS_MAX_BATCH] for this slot */
    const AsTpPaddedU64* h_argmax_flags,    /* [tp_size][AS_MAX_BATCH] for this slot */
    const AsStepDesc* __restrict__ desc,
    const AsTpStepMeta* __restrict__ meta,
    volatile uint32_t* h_abort,
    int32_t tp_size,
    uint64_t timeout_ns
) {
    if (blockIdx.x != 0) return;
    int num_lr = desc->num_logits_rows;
    if (num_lr <= 0) return;

    __shared__ uint32_t sm_abort;
    if (threadIdx.x == 0) {
        sm_abort = as_ld_rlx_sys_u32(h_abort);
    }
    __syncthreads();
    if (sm_abort != 0u) return;

    int row = threadIdx.x;
    uint64_t target_gen = meta->step_gen;

    if (row < num_lr) {
        uint64_t t0 = as_globaltimer_ns();
        for (int r = 0; r < tp_size; ++r) {
            const uint64_t* fptr = &h_argmax_flags[(size_t)r * AS_MAX_BATCH + row].v;
            uint32_t iter = 0u;
            bool aborted = false;
            for (;;) {
                uint64_t obs = as_ld_acq_sys_u64(fptr);
                if (obs >= target_gen) break;
                if ((++iter & 255u) == 0u) {
                    if (as_ld_rlx_sys_u32(h_abort) != 0u || (as_globaltimer_ns() - t0) > timeout_ns) {
                        as_st_rel_sys_u32(h_abort, 2u);
                        atomicExch(&sm_abort, 1u);
                        aborted = true;
                        break;
                    }
                }
            }
            if (aborted) break;
        }
    }
    __syncthreads();
    if (sm_abort != 0u) return;

    if (row < num_lr) {
        float best_val = -INFINITY;
        int32_t best_id = INT32_MAX;
        for (int r = 0; r < tp_size; ++r) {
            AsTpArgmaxCand c = h_argmax_buf[(size_t)r * AS_MAX_BATCH + row];
            if (as_f32_is_finite(c.val) && c.id != INT32_MAX) {
                if (c.val > best_val || (c.val == best_val && c.id < best_id)) {
                    best_val = c.val;
                    best_id = c.id;
                }
            }
        }
        int32_t out_tok = (best_id == INT32_MAX) ? -1 : best_id;
        h_sampled_shared[row] = out_tok;
        if (d_sampled_0 != nullptr) d_sampled_0[row] = out_tok;
    }
    __syncthreads();
    if (threadIdx.x == 0) {
        as_st_rel_sys_u64(&h_sampled_flag->v, target_gen);
    }
}

__global__ void k_publish_u64_flag(
    uint64_t* flag_ptr,
    const AsTpStepMeta* __restrict__ meta
) {
    if (blockIdx.x == 0 && threadIdx.x == 0) {
        as_st_rel_sys_u64(flag_ptr, meta->step_gen);
    }
}

/* TP-aware embedding lookup with 64-bit monotonic prev_out wait & M_eff zero-fill */
__global__ void k_tp_embed_tokens(
    __nv_bfloat16* __restrict__ out,
    const __nv_bfloat16* __restrict__ embed,
    const AsStepDesc* __restrict__ desc,
    const AsTpStepMeta* __restrict__ meta,
    const volatile uint64_t* prev_flag,
    const int32_t* prev_sampled,
    volatile uint32_t* h_abort,
    int32_t H,
    int32_t vocab_size,
    uint64_t timeout_ns,
    int32_t row_offset = 0,
    int32_t M_eff = 0
) {
    int t = row_offset + blockIdx.x;
    int vecs = H >> 3;
    uint4* dst = reinterpret_cast<uint4*>(out + (size_t)t * H);
    if (t >= desc->num_tokens) {
        if (M_eff > 0 && t < M_eff) {
            uint4 z = {0u, 0u, 0u, 0u};
            for (int i = threadIdx.x; i < vecs; i += blockDim.x) dst[i] = z;
        }
        return;
    }

    int prev_idx = desc->token_prev_out[t];
    int32_t tok_id = 0;

    if (prev_idx >= 0) {
        __shared__ uint32_t sm_abort;
        __shared__ int32_t sm_tok;
        if (threadIdx.x == 0) {
            uint32_t ab = as_ld_rlx_sys_u32(h_abort);
            if (ab == 0u && prev_flag != nullptr && meta != nullptr) {
                uint64_t target = meta->expected_prev_gen;
                uint64_t t0 = as_globaltimer_ns();
                uint32_t iter = 0u;
                for (;;) {
                    if (as_ld_acq_sys_u64(prev_flag) >= target) break;
                    if ((++iter & 255u) == 0u) {
                        if (as_ld_rlx_sys_u32(h_abort) != 0u || (as_globaltimer_ns() - t0) > timeout_ns) {
                            as_st_rel_sys_u32(h_abort, 2u);
                            ab = 1u;
                            break;
                        }
                    }
                }
            }
            sm_abort = ab;
            int32_t raw_tok = 0;
            if (ab == 0u && prev_sampled != nullptr &&
                (meta == nullptr || prev_idx < meta->prev_num_outputs)) {
                raw_tok = prev_sampled[prev_idx];
            }
            if ((unsigned)raw_tok >= (unsigned)vocab_size) raw_tok = 0;
            sm_tok = raw_tok;
        }
        __syncthreads();
        if (sm_abort != 0u) return;
        tok_id = sm_tok;
    } else {
        tok_id = desc->token_ids[t];
        if ((unsigned)tok_id >= (unsigned)vocab_size) tok_id = 0;
    }

    const uint4* src = reinterpret_cast<const uint4*>(embed + (size_t)tok_id * H);
    for (int i = threadIdx.x; i < vecs; i += blockDim.x) {
        dst[i] = src[i];
    }
}

/* ----------------------------------------------------------------------------
 * 5. Startup Self-Test & Test-Hook Kernels
 * ---------------------------------------------------------------------------- */
__host__ __device__ static inline uint32_t as_selftest_mix32(uint32_t x) {
    x ^= x >> 16; x *= 0x7feb352du;
    x ^= x >> 15; x *= 0x846ca68bu;
    x ^= x >> 16; return x;
}

__host__ __device__ static inline uint16_t as_selftest_bf16_bits(
    uint32_t layer, uint32_t rank, uint32_t row, uint32_t col
) {
    uint32_t h = as_selftest_mix32(
        layer * 0x85ebca77u ^ rank * 0x27d4eb2fu ^ row * 0x165667b1u ^ col * 0xd3a2646cu
    );
    uint16_t sign = (uint16_t)((h >> 31) << 15);
    uint16_t exp  = (uint16_t)((123u + ((h >> 8) % 3u)) << 7);
    uint16_t mant = (uint16_t)(h & 0x7fu);
    return (uint16_t)(sign | exp | mant);
}

/* Tests 8-byte single-copy atomicity across 0x00000000FFFFFFFFULL -> 0x0000000100000000ULL */
__global__ void k_selftest_u64_writer(
    volatile uint64_t* flag_ptr,
    volatile uint32_t* done_ptr,
    int32_t iters
) {
    if (blockIdx.x != 0 || threadIdx.x != 0) return;
    constexpr uint64_t V_LO = 0x00000000FFFFFFFFULL;
    constexpr uint64_t V_HI = 0x0000000100000000ULL;
    for (int i = 0; i < iters; ++i) {
        as_st_rel_sys_u64(flag_ptr, (i & 1) ? V_LO : V_HI);
    }
    as_st_rel_sys_u64(flag_ptr, V_HI);
    as_st_rel_sys_u32(done_ptr, 1u);
}

__global__ void k_selftest_u64_reader(
    const volatile uint64_t* flag_ptr,
    const volatile uint32_t* done_ptr,
    uint32_t* __restrict__ d_torn_count,
    uint64_t* __restrict__ d_last_obs,
    uint64_t timeout_ns
) {
    if (blockIdx.x != 0 || threadIdx.x != 0) return;
    constexpr uint64_t V_LO = 0x00000000FFFFFFFFULL;
    constexpr uint64_t V_HI = 0x0000000100000000ULL;
    uint32_t torn = 0u;
    uint64_t obs = 0ULL;
    uint64_t t0 = as_globaltimer_ns();
    uint32_t iter = 0u;
    for (;;) {
        obs = as_ld_acq_sys_u64(flag_ptr);
        if (obs != V_LO && obs != V_HI) {
            ++torn;
        }
        if (as_ld_acq_sys_u32(done_ptr) != 0u) {
            obs = as_ld_acq_sys_u64(flag_ptr);
            if (obs != V_HI) ++torn;
            break;
        }
        if ((++iter & 255u) == 0u && (as_globaltimer_ns() - t0) > timeout_ns) {
            ++torn;
            break;
        }
    }
    *d_torn_count = torn;
    if (d_last_obs != nullptr) *d_last_obs = obs;
}

__global__ void k_selftest_dma_gen(
    __nv_bfloat16* __restrict__ out_buf,
    uint32_t layer,
    uint32_t rank,
    int32_t num_rows,
    int32_t H
) {
    int row = blockIdx.x;
    if (row >= num_rows) return;
    uint16_t* dst = reinterpret_cast<uint16_t*>(out_buf + (size_t)row * H);
    for (int c = threadIdx.x; c < H; c += blockDim.x) {
        dst[c] = as_selftest_bf16_bits(layer, rank, (uint32_t)row, (uint32_t)c);
    }
}

/* Bounded spin delay kernel: pass h_abort == nullptr for non-collective hang escalation test */
__global__ void k_spin_delay_ns(
    uint64_t delay_ns,
    volatile uint32_t* h_abort
) {
    if (blockIdx.x != 0 || threadIdx.x != 0 || delay_ns == 0ULL) return;
    uint64_t t0 = as_globaltimer_ns();
    uint32_t iter = 0u;
    while ((as_globaltimer_ns() - t0) < delay_ns) {
        if (h_abort != nullptr && ((++iter & 255u) == 0u)) {
            if (as_ld_rlx_sys_u32(h_abort) != 0u) break;
        }
    }
}

/* ----------------------------------------------------------------------------
 * AlienServe-Scale Exact Finite-Only 16-Step bf16_to_ord Sampler
 * - Filters strictly on finite BF16 logits (skipping NaN and +-Inf).
 * - Returns sentinel -1 if zero finite entries or zero positive mass.
 * - Canonicalizes -0.0 BF16 to +0.0 so ties share an order key.
 * - Fast 2-pass SMEM path (top_k <= 256 or total_finite <= 256) + general
 *   2-level radix histogram + exact 16-step integer binary search over
 *   bf16_to_ord_tp(bx) in [0, 65535] with shortest-nucleus tie truncation.
 * ---------------------------------------------------------------------------- */
static __device__ __forceinline__ uint32_t bf16_to_ord_tp(__nv_bfloat16 x) {
    uint16_t u = *reinterpret_cast<const uint16_t*>(&x);
    if (u == 0x8000u) u = 0x0000u;
    return (u & 0x8000u) ? (uint32_t)(~u & 0xFFFFu) : ((uint32_t)u | 0x8000u);
}

static __device__ __forceinline__ float ord_to_bf16_f32(uint32_t ord) {
    uint16_t u = (ord & 0x8000u) ? (uint16_t)(ord & 0x7FFFu) : (uint16_t)(~ord & 0xFFFFu);
    __nv_bfloat16 bx = *reinterpret_cast<const __nv_bfloat16*>(&u);
    return __bfloat162float(bx);
}

__global__ void k_sample_rows_tp_finite(
    int32_t* __restrict__ sampled_out,
    const __nv_bfloat16* __restrict__ logits,
    const AsStepDesc* __restrict__ desc,
    int32_t V
) {
    int lr = blockIdx.x;
    if (lr >= desc->num_logits_rows) return;
    const __nv_bfloat16* row = logits + (size_t)lr * V;
    float temp = desc->sample_temp[lr];
    int32_t top_k = desc->sample_top_k[lr];
    const bool aligned16 = ((reinterpret_cast<uintptr_t>(row) & 15u) == 0u);
    const int n_vec = aligned16 ? (V >> 3) : 0;
    const int tail_base = n_vec << 3;

    __shared__ uint32_t sm_hist[256];
    __shared__ float    sm_cand_v[256];
    __shared__ int32_t  sm_cand_id[256];
    __shared__ int32_t  sm_cand_cnt;
    __shared__ uint32_t sm_hi_byte;
    __shared__ int32_t  sm_strict_above_hi;
    __shared__ uint32_t sm_topk_ord;
    __shared__ int32_t  sm_topk_tie_budget;

    float best_val = -INFINITY;
    int32_t best_idx = 0x7fffffff;
    int32_t finite_cnt = 0;

    for (int vi = threadIdx.x; vi < n_vec; vi += blockDim.x) {
        uint4 v4 = __ldg(reinterpret_cast<const uint4*>(row) + vi);
        const __nv_bfloat16* bp = reinterpret_cast<const __nv_bfloat16*>(&v4);
        int base_i = vi << 3;
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            __nv_bfloat16 bx = bp[k];
            if (as_bf16_is_finite(bx)) {
                ++finite_cnt;
                float v = __bfloat162float(bx);
                int idx = base_i + k;
                if (v > best_val || (v == best_val && idx < best_idx)) {
                    best_val = v; best_idx = idx;
                }
            }
        }
    }
    for (int i = tail_base + threadIdx.x; i < V; i += blockDim.x) {
        __nv_bfloat16 bx = row[i];
        if (as_bf16_is_finite(bx)) {
            ++finite_cnt;
            float v = __bfloat162float(bx);
            if (v > best_val || (v == best_val && i < best_idx)) {
                best_val = v; best_idx = i;
            }
        }
    }
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        float ov = __shfl_xor_sync(0xffffffffu, best_val, off);
        int32_t oi = __shfl_xor_sync(0xffffffffu, best_idx, off);
        if (ov > best_val || (ov == best_val && oi < best_idx)) { best_val = ov; best_idx = oi; }
        finite_cnt += __shfl_xor_sync(0xffffffffu, finite_cnt, off);
    }
    __shared__ float sm_val[32];
    __shared__ int32_t sm_idx[32];
    __shared__ float sm_scalar;
    __shared__ int32_t sm_scalar_i;
    __shared__ int32_t sm_best_idx;
    __shared__ int32_t sm_cnt[32];
    int lane = threadIdx.x & 31;
    int warp = threadIdx.x >> 5;
    int nwarps = blockDim.x >> 5;
    if (lane == 0) { sm_val[warp] = best_val; sm_idx[warp] = best_idx; sm_cnt[warp] = finite_cnt; }
    __syncthreads();

    if (warp == 0) {
        float v = (lane < nwarps) ? sm_val[lane] : -INFINITY;
        int32_t idx = (lane < nwarps) ? sm_idx[lane] : 0x7fffffff;
        int32_t fc = (lane < nwarps) ? sm_cnt[lane] : 0;
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) {
            float ov = __shfl_xor_sync(0xffffffffu, v, off);
            int32_t oi = __shfl_xor_sync(0xffffffffu, idx, off);
            if (ov > v || (ov == v && oi < idx)) { v = ov; idx = oi; }
            fc += __shfl_xor_sync(0xffffffffu, fc, off);
        }
        if (lane == 0) { sm_scalar = v; sm_best_idx = idx; sm_scalar_i = fc; }
    }
    __syncthreads();

    int32_t total_finite = sm_scalar_i;
    if (total_finite <= 0 || sm_best_idx == 0x7fffffff) {
        if (threadIdx.x == 0) sampled_out[lr] = -1;
        return;
    }

    if (temp <= 1e-5f || top_k == 1) {
        if (threadIdx.x == 0) sampled_out[lr] = sm_best_idx;
        return;
    }

    float max_l = sm_scalar;
    float inv_t = 1.0f / temp;
    float top_p = desc->sample_top_p[lr];
    bool use_top_p = (top_p > 0.0f && top_p < 1.0f);
    uint32_t thresh_ord = 0u;
    int32_t topp_tie_budget = total_finite;

    bool apply_topk = (top_k > 1 && top_k < total_finite);
    int32_t topk_tie_budget = total_finite;
    uint32_t topk_ord = 0u;

    if ((apply_topk && top_k <= 256) || (!apply_topk && total_finite <= 256)) {
        if (threadIdx.x == 0) sm_cand_cnt = 0;
        __syncthreads();
        float cut_l = apply_topk ? (max_l - 8.0f * fmaxf(temp, 0.5f)) : -INFINITY;
        for (int vi = threadIdx.x; vi < n_vec; vi += blockDim.x) {
            uint4 v4 = __ldg(reinterpret_cast<const uint4*>(row) + vi);
            const __nv_bfloat16* bp = reinterpret_cast<const __nv_bfloat16*>(&v4);
            int base_i = vi << 3;
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                __nv_bfloat16 bx = bp[k];
                if (as_bf16_is_finite(bx)) {
                    float v = __bfloat162float(bx);
                    if (v >= cut_l) {
                        int p = atomicAdd(&sm_cand_cnt, 1);
                        if (p < 256) { sm_cand_v[p] = v; sm_cand_id[p] = base_i + k; }
                    }
                }
            }
        }
        for (int i = tail_base + threadIdx.x; i < V; i += blockDim.x) {
            __nv_bfloat16 bx = row[i];
            if (as_bf16_is_finite(bx)) {
                float v = __bfloat162float(bx);
                if (v >= cut_l) {
                    int p = atomicAdd(&sm_cand_cnt, 1);
                    if (p < 256) { sm_cand_v[p] = v; sm_cand_id[p] = i; }
                }
            }
        }
        __syncthreads();
        int nc_all = sm_cand_cnt;
        int need_min = apply_topk ? top_k : total_finite;
        if (nc_all >= need_min && nc_all <= 256) {
            if (threadIdx.x == 0) {
                const int gaps[5] = {121, 40, 13, 4, 1};
                for (int gi = 0; gi < 5; ++gi) {
                    int gap = gaps[gi];
                    for (int i = gap; i < nc_all; ++i) {
                        float kv = sm_cand_v[i];
                        int32_t kid = sm_cand_id[i];
                        int j = i;
                        while (j >= gap && (sm_cand_v[j - gap] < kv || (sm_cand_v[j - gap] == kv && sm_cand_id[j - gap] > kid))) {
                            sm_cand_v[j] = sm_cand_v[j - gap];
                            sm_cand_id[j] = sm_cand_id[j - gap];
                            j -= gap;
                        }
                        sm_cand_v[j] = kv;
                        sm_cand_id[j] = kid;
                    }
                }
                int nc = apply_topk ? top_k : nc_all;
                float total_z = 0.0f;
                for (int i = 0; i < nc; ++i) {
                    float w = expf((sm_cand_v[i] - max_l) * inv_t);
                    if (as_f32_is_finite(w) && w > 0.0f) total_z += w;
                }
                if (!as_f32_is_finite(total_z) || total_z <= 0.0f) {
                    sampled_out[lr] = -1;
                    return;
                }
                if (use_top_p) {
                    float target = top_p * total_z;
                    float cum_p = 0.0f;
                    int nuc_n = 0;
                    for (int i = 0; i < nc; ++i) {
                        float w = expf((sm_cand_v[i] - max_l) * inv_t);
                        if (as_f32_is_finite(w) && w > 0.0f) {
                            cum_p += w;
                            nuc_n = i + 1;
                            if (cum_p >= target) break;
                        }
                    }
                    if (nuc_n <= 0) {
                        sampled_out[lr] = -1;
                        return;
                    }
                    nc = nuc_n;
                }
                for (int gi = 0; gi < 5; ++gi) {
                    int gap = gaps[gi];
                    for (int i = gap; i < nc; ++i) {
                        int32_t kid = sm_cand_id[i];
                        float kv = sm_cand_v[i];
                        int j = i;
                        while (j >= gap && sm_cand_id[j - gap] > kid) {
                            sm_cand_id[j] = sm_cand_id[j - gap];
                            sm_cand_v[j] = sm_cand_v[j - gap];
                            j -= gap;
                        }
                        sm_cand_id[j] = kid;
                        sm_cand_v[j] = kv;
                    }
                }
                float kept_z = 0.0f;
                int32_t last_pos_tok = -1;
                for (int i = 0; i < nc; ++i) {
                    float w = expf((sm_cand_v[i] - max_l) * inv_t);
                    if (as_f32_is_finite(w) && w > 0.0f) {
                        kept_z += w;
                        last_pos_tok = sm_cand_id[i];
                    }
                }
                if (!as_f32_is_finite(kept_z) || kept_z <= 0.0f || last_pos_tok < 0) {
                    sampled_out[lr] = -1;
                    return;
                }
                float u = philox_uniform(desc->sample_seed[lr], desc->sample_abs_pos[lr]) * kept_z;
                float cum = 0.0f;
                int32_t out_tok = -1;
                for (int i = 0; i < nc; ++i) {
                    float w = expf((sm_cand_v[i] - max_l) * inv_t);
                    if (!(as_f32_is_finite(w) && w > 0.0f)) continue;
                    cum += w;
                    if (u < cum) { out_tok = sm_cand_id[i]; break; }
                }
                if (out_tok < 0) out_tok = last_pos_tok;
                sampled_out[lr] = out_tok;
            }
            return;
        }
    }

    if (apply_topk) {
        if (threadIdx.x < 256) sm_hist[threadIdx.x] = 0u;
        __syncthreads();
        for (int vi = threadIdx.x; vi < n_vec; vi += blockDim.x) {
            uint4 v4 = __ldg(reinterpret_cast<const uint4*>(row) + vi);
            const __nv_bfloat16* bp = reinterpret_cast<const __nv_bfloat16*>(&v4);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                __nv_bfloat16 bx = bp[k];
                if (as_bf16_is_finite(bx)) atomicAdd(&sm_hist[bf16_to_ord_tp(bx) >> 8], 1u);
            }
        }
        for (int i = tail_base + threadIdx.x; i < V; i += blockDim.x) {
            __nv_bfloat16 bx = row[i];
            if (as_bf16_is_finite(bx)) atomicAdd(&sm_hist[bf16_to_ord_tp(bx) >> 8], 1u);
        }
        __syncthreads();
        if (threadIdx.x == 0) {
            int32_t cum = 0;
            uint32_t hb = 0u;
            int32_t above = 0;
            for (int b = 255; b >= 0; --b) {
                int32_t c = (int32_t)sm_hist[b];
                if (cum + c >= top_k) { hb = (uint32_t)b; above = cum; break; }
                cum += c;
            }
            sm_hi_byte = hb;
            sm_strict_above_hi = above;
        }
        __syncthreads();
        if (threadIdx.x < 256) sm_hist[threadIdx.x] = 0u;
        __syncthreads();

        uint32_t hb = sm_hi_byte;
        for (int vi = threadIdx.x; vi < n_vec; vi += blockDim.x) {
            uint4 v4 = __ldg(reinterpret_cast<const uint4*>(row) + vi);
            const __nv_bfloat16* bp = reinterpret_cast<const __nv_bfloat16*>(&v4);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                __nv_bfloat16 bx = bp[k];
                if (as_bf16_is_finite(bx)) {
                    uint32_t o = bf16_to_ord_tp(bx);
                    if ((o >> 8) == hb) atomicAdd(&sm_hist[o & 0xFFu], 1u);
                }
            }
        }
        for (int i = tail_base + threadIdx.x; i < V; i += blockDim.x) {
            __nv_bfloat16 bx = row[i];
            if (as_bf16_is_finite(bx)) {
                uint32_t o = bf16_to_ord_tp(bx);
                if ((o >> 8) == hb) atomicAdd(&sm_hist[o & 0xFFu], 1u);
            }
        }
        __syncthreads();

        if (threadIdx.x == 0) {
            int32_t cum = sm_strict_above_hi;
            uint32_t lb = 0u;
            int32_t tie_b = 0;
            for (int b = 255; b >= 0; --b) {
                int32_t c = (int32_t)sm_hist[b];
                if (cum + c >= top_k) { lb = (uint32_t)b; tie_b = top_k - cum; break; }
                cum += c;
            }
            sm_topk_ord = (hb << 8) | lb;
            sm_topk_tie_budget = (tie_b > 0) ? tie_b : 0;
        }
        __syncthreads();
        topk_ord = sm_topk_ord;
        topk_tie_budget = sm_topk_tie_budget;
    }

    __shared__ int32_t sm_tie_prefix[512];
    __shared__ int32_t sm_topp_tie_prefix[512];
    int chunk = (V + blockDim.x - 1) / blockDim.x;
    int s0 = threadIdx.x * chunk;
    int s1 = s0 + chunk;
    if (s1 > V) s1 = V;
    int32_t my_ties = 0;
    if (apply_topk) {
        for (int i = s0; i < s1; ++i) {
            __nv_bfloat16 bx = row[i];
            if (as_bf16_is_finite(bx) && bf16_to_ord_tp(bx) == topk_ord) ++my_ties;
        }
    }
    sm_tie_prefix[threadIdx.x] = my_ties;
    __syncthreads();
    if (threadIdx.x == 0) {
        int32_t run = 0;
        for (int b = 0; b < blockDim.x; ++b) {
            int32_t t = sm_tie_prefix[b];
            sm_tie_prefix[b] = run;
            run += t;
        }
    }
    __syncthreads();
    int32_t tie_base = sm_tie_prefix[threadIdx.x];

    float sum_exp = 0.0f;
    {
        int32_t t_seen = tie_base;
        for (int i = s0; i < s1; ++i) {
            __nv_bfloat16 bx = row[i];
            if (!as_bf16_is_finite(bx)) continue;
            uint32_t o = bf16_to_ord_tp(bx);
            bool keep = !apply_topk || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget));
            if (keep) {
                float v = __bfloat162float(bx);
                float w = expf((v - max_l) * inv_t);
                if (as_f32_is_finite(w) && w > 0.0f) sum_exp += w;
            }
        }
    }
    sum_exp = warp_reduce_sum(sum_exp);
    __syncthreads();
    if (lane == 0) sm_val[warp] = sum_exp;
    __syncthreads();
    if (warp == 0) {
        float v = (lane < nwarps) ? sm_val[lane] : 0.0f;
        v = warp_reduce_sum(v);
        if (lane == 0) sm_scalar = v;
    }
    __syncthreads();
    float total_z = sm_scalar;

    if (!as_f32_is_finite(total_z) || total_z <= 0.0f) {
        if (threadIdx.x == 0) sampled_out[lr] = -1;
        return;
    }

    int32_t topp_tie_base = 0;
    if (use_top_p) {
        float target = top_p * total_z;
        uint32_t lo = 0u;
        uint32_t hi = 65535u;
        for (int it = 0; it < 16; ++it) {
            uint32_t mid = (lo + hi + 1u) >> 1;
            float mass = 0.0f;
            int32_t t_seen = tie_base;
            for (int i = s0; i < s1; ++i) {
                __nv_bfloat16 bx = row[i];
                if (!as_bf16_is_finite(bx)) continue;
                uint32_t o = bf16_to_ord_tp(bx);
                bool in_k = !apply_topk || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget));
                if (in_k && o >= mid) {
                    float v = __bfloat162float(bx);
                    float w = expf((v - max_l) * inv_t);
                    if (as_f32_is_finite(w) && w > 0.0f) mass += w;
                }
            }
            mass = warp_reduce_sum(mass);
            __syncthreads();
            if (lane == 0) sm_val[warp] = mass;
            __syncthreads();
            if (warp == 0) {
                float v = (lane < nwarps) ? sm_val[lane] : 0.0f;
                v = warp_reduce_sum(v);
                if (lane == 0) sm_scalar = v;
            }
            __syncthreads();
            if (sm_scalar >= target) lo = mid; else hi = mid - 1u;
        }
        thresh_ord = lo;

        float mass_strict = 0.0f;
        int32_t my_topp_ties = 0;
        {
            int32_t t_seen = tie_base;
            for (int i = s0; i < s1; ++i) {
                __nv_bfloat16 bx = row[i];
                if (!as_bf16_is_finite(bx)) continue;
                uint32_t o = bf16_to_ord_tp(bx);
                bool in_k = !apply_topk || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget));
                if (!in_k) continue;
                if (o > thresh_ord) {
                    float v = __bfloat162float(bx);
                    float w = expf((v - max_l) * inv_t);
                    if (as_f32_is_finite(w) && w > 0.0f) mass_strict += w;
                } else if (o == thresh_ord) {
                    ++my_topp_ties;
                }
            }
        }
        mass_strict = warp_reduce_sum(mass_strict);
        sm_topp_tie_prefix[threadIdx.x] = my_topp_ties;
        __syncthreads();
        if (lane == 0) sm_val[warp] = mass_strict;
        __syncthreads();
        if (warp == 0) {
            float v = (lane < nwarps) ? sm_val[lane] : 0.0f;
            v = warp_reduce_sum(v);
            if (lane == 0) sm_scalar = v;
        }
        if (threadIdx.x == 0) {
            int32_t run = 0;
            for (int b = 0; b < blockDim.x; ++b) {
                int32_t t = sm_topp_tie_prefix[b];
                sm_topp_tie_prefix[b] = run;
                run += t;
            }
        }
        __syncthreads();
        topp_tie_base = sm_topp_tie_prefix[threadIdx.x];
        float rem_mass = target - sm_scalar;
        float w_th = expf((ord_to_bf16_f32(thresh_ord) - max_l) * inv_t);
        if (rem_mass <= 0.0f) {
            topp_tie_budget = 0;
        } else if (as_f32_is_finite(w_th) && w_th > 0.0f) {
            float need_f = ceilf(rem_mass / w_th);
            topp_tie_budget = (need_f >= (float)total_finite) ? total_finite : ((need_f < 1.0f) ? 1 : (int32_t)need_f);
        } else {
            topp_tie_budget = total_finite;
        }
    }

    float my_sum = 0.0f;
    {
        int32_t t_seen = tie_base;
        int32_t tp_seen = topp_tie_base;
        for (int i = s0; i < s1; ++i) {
            __nv_bfloat16 bx = row[i];
            if (!as_bf16_is_finite(bx)) continue;
            uint32_t o = bf16_to_ord_tp(bx);
            bool in_k = !apply_topk || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget));
            if (!in_k) continue;
            if (use_top_p) {
                if (o < thresh_ord) continue;
                if (o == thresh_ord && (tp_seen++ >= topp_tie_budget)) continue;
            }
            float v = __bfloat162float(bx);
            float w = expf((v - max_l) * inv_t);
            if (as_f32_is_finite(w) && w > 0.0f) my_sum += w;
        }
    }
    __shared__ float sm_chunk[512];
    sm_chunk[threadIdx.x] = my_sum;
    __syncthreads();

    if (threadIdx.x == 0) {
        float kept_z = 0.0f;
        int last_pos_chunk = -1;
        for (int b = 0; b < blockDim.x; ++b) {
            float cb = sm_chunk[b];
            if (as_f32_is_finite(cb) && cb > 0.0f) {
                kept_z += cb;
                last_pos_chunk = b;
            }
        }
        if (!as_f32_is_finite(kept_z) || kept_z <= 0.0f || last_pos_chunk < 0) {
            sampled_out[lr] = -1;
            return;
        }

        float u = philox_uniform(desc->sample_seed[lr], desc->sample_abs_pos[lr]) * kept_z;
        float prev_cum = 0.0f;
        int chosen_t = last_pos_chunk;
        float chosen_prefix = 0.0f;
        float last_pos_prefix = 0.0f;
        bool picked_chunk = false;
        for (int b = 0; b < blockDim.x; ++b) {
            float cb = sm_chunk[b];
            if (!(as_f32_is_finite(cb) && cb > 0.0f)) continue;
            last_pos_prefix = prev_cum;
            float next_cum = prev_cum + cb;
            if (u < next_cum) {
                chosen_t = b;
                chosen_prefix = prev_cum;
                picked_chunk = true;
                break;
            }
            prev_cum = next_cum;
        }
        if (!picked_chunk) {
            chosen_t = last_pos_chunk;
            chosen_prefix = last_pos_prefix;
        }

        float u_local = u - chosen_prefix;
        if (u_local < 0.0f) u_local = 0.0f;

        int cs0 = chosen_t * chunk;
        int cs1 = cs0 + chunk;
        if (cs1 > V) cs1 = V;
        int32_t t_seen = sm_tie_prefix[chosen_t];
        int32_t tp_seen = use_top_p ? sm_topp_tie_prefix[chosen_t] : 0;
        float local_cum = 0.0f;
        int32_t out_tok = -1;
        int32_t last_pos_tok = -1;
        for (int i = cs0; i < cs1; ++i) {
            __nv_bfloat16 bx = row[i];
            if (!as_bf16_is_finite(bx)) continue;
            uint32_t o = bf16_to_ord_tp(bx);
            bool in_k = !apply_topk || (o > topk_ord) || (o == topk_ord && (t_seen++ < topk_tie_budget));
            if (!in_k) continue;
            if (use_top_p) {
                if (o < thresh_ord) continue;
                if (o == thresh_ord && (tp_seen++ >= topp_tie_budget)) continue;
            }
            float v = __bfloat162float(bx);
            float w = expf((v - max_l) * inv_t);
            if (!(as_f32_is_finite(w) && w > 0.0f)) continue;
            last_pos_tok = i;
            local_cum += w;
            if (u_local < local_cum) {
                out_tok = i;
                break;
            }
        }
        if (out_tok < 0) out_tok = last_pos_tok;
        sampled_out[lr] = out_tok;
    }
}

#endif /* AS_TP_KERNELS_CUH */
