#ifndef AE_FLASH_VARLEN_CUH
#define AE_FLASH_VARLEN_CUH

#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <float.h>
#include <stdint.h>

/* -------------------------------------------------------------------------
 * Zero-Padding Variable-Length FlashAttention-2 Forward Engine (sm_80+)
 *
 * Uses mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 + cp.async
 * (4 warps = 128 threads, Br = 64, Bc = 64).
 * Supports DH_PAD in {64, 80, 128}, CAUSAL in {0, 1}, GQA (Hq % Hkv == 0).
 *
 * Safety invariants:
 * - Empty sequences (seq_end == seq_start) emit 0 work items in ae_flash_tile_sched.
 * - Every 16-byte cp.async clamps safe_row into [seq_start, seq_end - 1] and passes
 *   src_bytes = (in_bounds ? 16 : 0) so OOB lanes hardware-zero-fill shared memory
 *   with zero OOB memory access.
 * - Online softmax initializes m = -FLT_MAX, skips fully masked tiles cleanly,
 *   and accumulates O in IEEE FP32.
 * - O stores are strictly predicated on q_row < seq_end.
 * ------------------------------------------------------------------------- */

struct AeAttnWorkItem {
    uint32_t seq_idx;
    uint32_t q_tile;   /* 0, 1, ... */
    uint32_t seq_start;
    uint32_t seq_end;
};

/* 1-CTA worklist builder (counting-bucket heaviest-first ordering, 0 tiles for empty seqs) */
extern "C" __global__ void __launch_bounds__(256)
ae_flash_tile_sched(
    const int32_t *__restrict__ cu_seqlens,  /* [B_max + 1] */
    const uint32_t *__restrict__ d_num_seqs,
    AeAttnWorkItem *__restrict__ work_items, /* [max_tiles] */
    uint32_t *__restrict__ d_num_tiles,
    uint32_t max_tiles,
    uint32_t causal)
{
    if (threadIdx.x != 0u || blockIdx.x != 0u) return;

    __shared__ uint32_t bin_cnt[64];
    __shared__ uint32_t bin_off[64];
    for (uint32_t i = 0u; i < 64u; ++i) bin_cnt[i] = 0u;

    uint32_t B = *d_num_seqs;
    uint32_t total = 0u;

    /* Pass 1: count work items per cost bin (higher bin = heavier KV tile count) */
    for (uint32_t b = 0u; b < B; ++b) {
        uint32_t s0 = (uint32_t)cu_seqlens[b];
        uint32_t s1 = (uint32_t)cu_seqlens[b + 1u];
        if (s1 <= s0) continue; /* Empty sequence emits 0 tiles */
        uint32_t len = s1 - s0;
        uint32_t nq = (len + 63u) >> 6;
        for (uint32_t qt = 0u; qt < nq; ++qt) {
            if (total >= max_tiles) break;
            uint32_t kv_tiles = causal ? (qt + 1u) : nq;
            uint32_t bin = (kv_tiles > 0u) ? ((kv_tiles - 1u) >> 1) : 0u;
            if (bin > 63u) bin = 63u;
            bin_cnt[bin]++;
            total++;
        }
    }

    /* Prefix sum descending (bin 63 -> 0) for heaviest-first worklist order */
    uint32_t acc = 0u;
    for (int i = 63; i >= 0; --i) {
        bin_off[i] = acc;
        acc += bin_cnt[i];
    }

    /* Pass 2: scatter work items */
    uint32_t emitted = 0u;
    for (uint32_t b = 0u; b < B; ++b) {
        uint32_t s0 = (uint32_t)cu_seqlens[b];
        uint32_t s1 = (uint32_t)cu_seqlens[b + 1u];
        if (s1 <= s0) continue;
        uint32_t len = s1 - s0;
        uint32_t nq = (len + 63u) >> 6;
        for (uint32_t qt = 0u; qt < nq; ++qt) {
            if (emitted >= max_tiles) break;
            uint32_t kv_tiles = causal ? (qt + 1u) : nq;
            uint32_t bin = (kv_tiles > 0u) ? ((kv_tiles - 1u) >> 1) : 0u;
            if (bin > 63u) bin = 63u;
            uint32_t dst = bin_off[bin]++;
            work_items[dst].seq_idx = b;
            work_items[dst].q_tile = qt;
            work_items[dst].seq_start = s0;
            work_items[dst].seq_end = s1;
            emitted++;
        }
    }
    *d_num_tiles = emitted;
}

static __device__ __forceinline__ uint32_t ae_pack_bf162(float a, float b) {
    uint16_t ha, hb;
    asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(ha) : "f"(a));
    asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(hb) : "f"(b));
    return ((uint32_t)hb << 16) | (uint32_t)ha;
}

static __device__ __forceinline__ void ae_cp_async_16(void *smem_ptr, const void *gmem_ptr, int src_bytes) {
    uint32_t saddr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile(
        "cp.async.cg.shared.global [%0], [%1], 16, %2;\n"
        :: "r"(saddr), "l"(gmem_ptr), "r"(src_bytes));
}

static __device__ __forceinline__ void ae_ldmatrix_x4(
    uint32_t &r0, uint32_t &r1, uint32_t &r2, uint32_t &r3, const void *smem_ptr)
{
    uint32_t saddr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile(
        "ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0, %1, %2, %3}, [%4];\n"
        : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(saddr));
}

static __device__ __forceinline__ void ae_ldmatrix_x4_trans(
    uint32_t &r0, uint32_t &r1, uint32_t &r2, uint32_t &r3, const void *smem_ptr)
{
    uint32_t saddr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    asm volatile(
        "ldmatrix.sync.aligned.m8n8.x4.trans.shared.b16 {%0, %1, %2, %3}, [%4];\n"
        : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(saddr));
}

static __device__ __forceinline__ void ae_mma_m16n8k16_bf16(
    float &d0, float &d1, float &d2, float &d3,
    uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3,
    uint32_t b0, uint32_t b1)
{
    asm volatile(
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
        "{%0, %1, %2, %3}, {%4, %5, %6, %7}, {%8, %9}, {%0, %1, %2, %3};\n"
        : "+f"(d0), "+f"(d1), "+f"(d2), "+f"(d3)
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
}

template <int DH_PAD, int CAUSAL>
static __device__ __forceinline__ void
ae_flash_attn_varlen_fwd_bf16_impl(
    const uint16_t *__restrict__ Q,          /* [T, ..., DH_PAD] */
    const uint16_t *__restrict__ K,          /* [T, ..., DH_PAD] */
    const uint16_t *__restrict__ V,          /* [T, ..., DH_PAD] */
    const AeAttnWorkItem *__restrict__ work, /* [max_tiles] */
    const uint32_t *__restrict__ d_num_tiles,
    uint16_t *__restrict__ O,                /* [T, Hq, DH_PAD] */
    uint32_t Hq,
    uint32_t Hkv,
    uint32_t q_row_stride_elems,             /* Hq*DH_PAD (unpacked) or (Hq+2*Hkv)*DH_PAD (packed QKV) */
    uint32_t kv_row_stride_elems,            /* Hkv*DH_PAD (unpacked) or (Hq+2*Hkv)*DH_PAD (packed QKV) */
    float scale_log2e)
{
    uint32_t tile_id = blockIdx.x;
    if (tile_id >= *d_num_tiles) return;

    AeAttnWorkItem wi = work[tile_id];
    uint32_t hq = blockIdx.y;
    uint32_t hkv = hq / (Hq / Hkv);

    uint32_t s0 = wi.seq_start;
    uint32_t s1 = wi.seq_end;
    uint32_t q_base = s0 + wi.q_tile * 64u;
    if (q_base >= s1) return;

    constexpr int STRIDE = DH_PAD + 8; /* +8 BF16 (+16B) eliminates 32-bank smem conflicts */
    extern __shared__ uint16_t smem[];
    uint16_t *sQ = smem;                       /* [64, STRIDE] */
    uint16_t *sK = sQ + 64 * STRIDE;           /* [64, STRIDE] */
    uint16_t *sV = sK + 64 * STRIDE;           /* [64, STRIDE] */

    const uint32_t tid = threadIdx.x;          /* 0..127 */
    const uint32_t warp_id = tid >> 5;         /* 0..3 */
    const uint32_t lane = tid & 31u;           /* 0..31 */
    const uint32_t gid = lane >> 2;            /* 0..7 */
    const uint32_t t4 = lane & 3u;             /* 0..3 */

    const uint64_t q_row_stride = (uint64_t)q_row_stride_elems;
    const uint64_t kv_row_stride = (uint64_t)kv_row_stride_elems;
    const uint64_t o_row_stride = (uint64_t)Hq * DH_PAD;
    const uint16_t *Q_head = Q + (uint64_t)hq * DH_PAD;
    const uint16_t *K_head = K + (uint64_t)hkv * DH_PAD;
    const uint16_t *V_head = V + (uint64_t)hkv * DH_PAD;
    uint16_t *O_head = O + (uint64_t)hq * DH_PAD;

    /* Load Q tile [64, DH_PAD] via cp.async (8 BF16 = 16 bytes per transfer) */
    constexpr int VECS_PER_ROW = DH_PAD / 8;
    constexpr int TOTAL_VECS = 64 * VECS_PER_ROW;
    for (int idx = (int)tid; idx < TOTAL_VECS; idx += 128) {
        int r = idx / VECS_PER_ROW;
        int c8 = (idx % VECS_PER_ROW) * 8;
        uint32_t row = q_base + (uint32_t)r;
        uint32_t safe_row = (row < s1) ? row : (s1 - 1u);
        int nb = (row < s1) ? 16 : 0;
        ae_cp_async_16(&sQ[r * STRIDE + c8], Q_head + (uint64_t)safe_row * q_row_stride + c8, nb);
    }
    asm volatile("cp.async.commit_group;\n cp.async.wait_group 0;\n" ::: "memory");
    __syncthreads();

    /* Per-warp accumulators for 16 query rows:
     * Row 0 = warp_id * 16 + gid, Row 1 = warp_id * 16 + gid + 8 */
    constexpr int O_TILES = DH_PAD / 8; /* 8 for D=64, 10 for D=80, 16 for D=128 */
    float o_acc[O_TILES][4];
    #pragma unroll
    for (int j = 0; j < O_TILES; ++j) {
        o_acc[j][0] = 0.0f;
        o_acc[j][1] = 0.0f;
        o_acc[j][2] = 0.0f;
        o_acc[j][3] = 0.0f;
    }

    float m0 = -FLT_MAX, m1 = -FLT_MAX;
    float l0 = 0.0f, l1 = 0.0f;

    uint32_t q_row0 = q_base + warp_id * 16u + gid;
    uint32_t q_row1 = q_row0 + 8u;

    uint32_t kv_end = CAUSAL ? (q_base + 64u) : s1;
    if (kv_end > s1) kv_end = s1;
    uint32_t num_kv_tiles = (kv_end - s0 + 63u) >> 6;

    for (uint32_t kt = 0u; kt < num_kv_tiles; ++kt) {
        uint32_t kv_base = s0 + kt * 64u;

        /* Load K and V tiles [64, DH_PAD] via predicated cp.async */
        for (int idx = (int)tid; idx < TOTAL_VECS; idx += 128) {
            int r = idx / VECS_PER_ROW;
            int c8 = (idx % VECS_PER_ROW) * 8;
            uint32_t row = kv_base + (uint32_t)r;
            uint32_t safe_row = (row < s1) ? row : (s1 - 1u);
            int nb = (row < s1) ? 16 : 0;
            ae_cp_async_16(&sK[r * STRIDE + c8], K_head + (uint64_t)safe_row * kv_row_stride + c8, nb);
            ae_cp_async_16(&sV[r * STRIDE + c8], V_head + (uint64_t)safe_row * kv_row_stride + c8, nb);
        }
        asm volatile("cp.async.commit_group;\n cp.async.wait_group 0;\n" ::: "memory");
        __syncthreads();

        /* Compute S = Q_warp [16, DH_PAD] @ K_tile^T [DH_PAD, 64] -> [16, 64] via hardware ldmatrix.x4! */
        float s_acc[8][4];
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            s_acc[j][0] = 0.0f;
            s_acc[j][1] = 0.0f;
            s_acc[j][2] = 0.0f;
            s_acc[j][3] = 0.0f;
        }

        const uint32_t ldm_q_row = warp_id * 16u + (lane & 15u);
        const uint32_t ldm_q_col = (lane >> 4) * 8u;
        const uint32_t ldm_k_row = ((lane >> 4) * 8u) + (lane & 7u);
        const uint32_t ldm_k_col = ((lane >> 3) & 1u) * 8u;

        #pragma unroll
        for (int ks = 0; ks < DH_PAD; ks += 16) {
            uint32_t a0, a1, a2, a3;
            ae_ldmatrix_x4(a0, a1, a2, a3, &sQ[ldm_q_row * STRIDE + ks + ldm_q_col]);

            #pragma unroll
            for (int j2 = 0; j2 < 4; ++j2) {
                uint32_t b00, b01, b10, b11;
                ae_ldmatrix_x4(b00, b01, b10, b11, &sK[(j2 * 16u + ldm_k_row) * STRIDE + ks + ldm_k_col]);
                ae_mma_m16n8k16_bf16(
                    s_acc[2 * j2][0], s_acc[2 * j2][1], s_acc[2 * j2][2], s_acc[2 * j2][3],
                    a0, a1, a2, a3, b00, b01);
                ae_mma_m16n8k16_bf16(
                    s_acc[2 * j2 + 1][0], s_acc[2 * j2 + 1][1], s_acc[2 * j2 + 1][2], s_acc[2 * j2 + 1][3],
                    a0, a1, a2, a3, b10, b11);
            }
        }

        /* Apply scale_log2e + sequence/causal mask + row max */
        float mt0 = -FLT_MAX, mt1 = -FLT_MAX;
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            uint32_t k0 = kv_base + (uint32_t)j * 8u + t4 * 2u;
            uint32_t k1 = k0 + 1u;

            bool v00 = (k0 < s1) && (!CAUSAL || k0 <= q_row0);
            bool v01 = (k1 < s1) && (!CAUSAL || k1 <= q_row0);
            bool v10 = (k0 < s1) && (!CAUSAL || k0 <= q_row1);
            bool v11 = (k1 < s1) && (!CAUSAL || k1 <= q_row1);

            s_acc[j][0] = v00 ? (s_acc[j][0] * scale_log2e) : -FLT_MAX;
            s_acc[j][1] = v01 ? (s_acc[j][1] * scale_log2e) : -FLT_MAX;
            s_acc[j][2] = v10 ? (s_acc[j][2] * scale_log2e) : -FLT_MAX;
            s_acc[j][3] = v11 ? (s_acc[j][3] * scale_log2e) : -FLT_MAX;

            mt0 = fmaxf(mt0, fmaxf(s_acc[j][0], s_acc[j][1]));
            mt1 = fmaxf(mt1, fmaxf(s_acc[j][2], s_acc[j][3]));
        }

        /* 4-thread horizontal reduction across t4 in {0,1,2,3} */
        mt0 = fmaxf(mt0, __shfl_xor_sync(0xffffffffu, mt0, 1));
        mt0 = fmaxf(mt0, __shfl_xor_sync(0xffffffffu, mt0, 2));
        mt1 = fmaxf(mt1, __shfl_xor_sync(0xffffffffu, mt1, 1));
        mt1 = fmaxf(mt1, __shfl_xor_sync(0xffffffffu, mt1, 2));

        /* Online softmax update with safe empty-tile skip */
        float m0_new = (mt0 > -FLT_MAX * 0.5f) ? fmaxf(m0, mt0) : m0;
        float m1_new = (mt1 > -FLT_MAX * 0.5f) ? fmaxf(m1, mt1) : m1;

        float alpha0 = (l0 > 0.0f && mt0 > -FLT_MAX * 0.5f) ? exp2f(m0 - m0_new) : 1.0f;
        float alpha1 = (l1 > 0.0f && mt1 > -FLT_MAX * 0.5f) ? exp2f(m1 - m1_new) : 1.0f;

        if (l0 > 0.0f && alpha0 != 1.0f) {
            l0 *= alpha0;
            #pragma unroll
            for (int j = 0; j < O_TILES; ++j) {
                o_acc[j][0] *= alpha0;
                o_acc[j][1] *= alpha0;
            }
        }
        if (l1 > 0.0f && alpha1 != 1.0f) {
            l1 *= alpha1;
            #pragma unroll
            for (int j = 0; j < O_TILES; ++j) {
                o_acc[j][2] *= alpha1;
                o_acc[j][3] *= alpha1;
            }
        }

        float lt0 = 0.0f, lt1 = 0.0f;
        #pragma unroll
        for (int j = 0; j < 8; ++j) {
            float p00 = (s_acc[j][0] > -FLT_MAX * 0.5f) ? exp2f(s_acc[j][0] - m0_new) : 0.0f;
            float p01 = (s_acc[j][1] > -FLT_MAX * 0.5f) ? exp2f(s_acc[j][1] - m0_new) : 0.0f;
            float p10 = (s_acc[j][2] > -FLT_MAX * 0.5f) ? exp2f(s_acc[j][2] - m1_new) : 0.0f;
            float p11 = (s_acc[j][3] > -FLT_MAX * 0.5f) ? exp2f(s_acc[j][3] - m1_new) : 0.0f;
            s_acc[j][0] = p00;
            s_acc[j][1] = p01;
            s_acc[j][2] = p10;
            s_acc[j][3] = p11;
            lt0 += p00 + p01;
            lt1 += p10 + p11;
        }
        lt0 += __shfl_xor_sync(0xffffffffu, lt0, 1);
        lt0 += __shfl_xor_sync(0xffffffffu, lt0, 2);
        lt1 += __shfl_xor_sync(0xffffffffu, lt1, 1);
        lt1 += __shfl_xor_sync(0xffffffffu, lt1, 2);

        l0 += lt0;
        l1 += lt1;
        m0 = m0_new;
        m1 = m1_new;

        /* O_acc += P [16, 64] @ V [64, DH_PAD] via hardware ldmatrix.x4.trans!
         * Exact PTX ldmatrix.m8n8.x4.trans lane->submatrix mapping:
         *   lane  0.. 7 -> rows 0.. 7, cols 0.. 7 -> b00 (tile 2*j2, K=0..7)
         *   lane  8..15 -> rows 8..15, cols 0.. 7 -> b01 (tile 2*j2, K=8..15)
         *   lane 16..23 -> rows 0.. 7, cols 8..15 -> b10 (tile 2*j2+1, K=0..7)
         *   lane 24..31 -> rows 8..15, cols 8..15 -> b11 (tile 2*j2+1, K=8..15) */
        const uint32_t ldm_v_row = (lane & 15u);
        const uint32_t ldm_v_col = (lane >> 4) * 8u;
        #pragma unroll
        for (int ks = 0; ks < 4; ++ks) {
            uint32_t a0 = ae_pack_bf162(s_acc[2 * ks][0],     s_acc[2 * ks][1]);
            uint32_t a1 = ae_pack_bf162(s_acc[2 * ks][2],     s_acc[2 * ks][3]);
            uint32_t a2 = ae_pack_bf162(s_acc[2 * ks + 1][0], s_acc[2 * ks + 1][1]);
            uint32_t a3 = ae_pack_bf162(s_acc[2 * ks + 1][2], s_acc[2 * ks + 1][3]);

            #pragma unroll
            for (int j2 = 0; j2 < O_TILES / 2; ++j2) {
                uint32_t b00, b01, b10, b11;
                ae_ldmatrix_x4_trans(
                    b00, b01, b10, b11,
                    &sV[(ks * 16u + ldm_v_row) * STRIDE + j2 * 16u + ldm_v_col]);
                ae_mma_m16n8k16_bf16(
                    o_acc[2 * j2][0], o_acc[2 * j2][1], o_acc[2 * j2][2], o_acc[2 * j2][3],
                    a0, a1, a2, a3, b00, b01);
                ae_mma_m16n8k16_bf16(
                    o_acc[2 * j2 + 1][0], o_acc[2 * j2 + 1][1], o_acc[2 * j2 + 1][2], o_acc[2 * j2 + 1][3],
                    a0, a1, a2, a3, b10, b11);
            }
        }
        __syncthreads();
    }

    /* Predicated epilogue: always write every scheduled real row q_row < s1 (zeroing if l <= 0) */
    if (q_row0 < s1) {
        float inv0 = (l0 > 0.0f) ? (1.0f / l0) : 0.0f;
        uint16_t *dst0 = O_head + (uint64_t)q_row0 * o_row_stride;
        #pragma unroll
        for (int j = 0; j < O_TILES; ++j) {
            uint32_t c = (uint32_t)j * 8u + t4 * 2u;
            *(uint32_t *)(dst0 + c) = ae_pack_bf162(o_acc[j][0] * inv0, o_acc[j][1] * inv0);
        }
    }
    if (q_row1 < s1) {
        float inv1 = (l1 > 0.0f) ? (1.0f / l1) : 0.0f;
        uint16_t *dst1 = O_head + (uint64_t)q_row1 * o_row_stride;
        #pragma unroll
        for (int j = 0; j < O_TILES; ++j) {
            uint32_t c = (uint32_t)j * 8u + t4 * 2u;
            *(uint32_t *)(dst1 + c) = ae_pack_bf162(o_acc[j][2] * inv1, o_acc[j][3] * inv1);
        }
    }
}

/* Explicit extern "C" entry points for ptxas spill auditing & direct launch */
extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d64_bidir(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                        const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                        uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e);
extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d64_causal(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                         const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                         uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e);
extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d80_bidir(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                        const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                        uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e);
extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d128_bidir(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                         const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                         uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e);
extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d128_causal(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                          const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                          uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e);

static inline size_t ae_flash_smem_bytes(int dh_pad) {
    return (size_t)(3 * 64 * (dh_pad + 8)) * sizeof(uint16_t);
}

#endif /* AE_FLASH_VARLEN_CUH */
