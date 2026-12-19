/* ============================================================================
 * AlienServe Fused 4-Warp GQA FlashDecode Kernel (Occupancy-Gated, Non-Cascade)
 * - 128 threads (4 warps) split KV blocks within a single CTA and reduce in SMEM
 * - Zero-extra-SMEM ping-pong K/V pipeline: overlaps V[lb] load with QK^T+softmax
 *   and overlaps K[lb+1] load with PV MMA!
 * - Eliminates HBM partial_o/m/l traffic and k_gqa_flash_decode_reduce launch!
 * - 0 register spills, 0 stack frame, 0 floating-point atomics
 * ============================================================================ */
#ifndef ALIEN_SERVE_DECODE_ATTN_CUH
#define ALIEN_SERVE_DECODE_ATTN_CUH

__global__ void k_gqa_flash_decode_fused4w(
    __nv_bfloat16* __restrict__ out,
    __half* __restrict__ out_f16,
    const __nv_bfloat16* __restrict__ q_in,
    const __nv_bfloat16* __restrict__ kv_layer,
    const int32_t* __restrict__ block_table,
    const AsStepDesc* __restrict__ desc,
    int32_t n_q_heads,
    int32_t n_kv_heads,
    float sm_scale
) {
    int kvh = blockIdx.x, row = blockIdx.y;
    if (row >= desc->num_decode_rows) return;

    int warp = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int gid  = lane >> 2;
    int tid  = lane & 3;
    int gqa  = n_q_heads / n_kv_heads;
    int kv_len = desc->decode_kv_len[row];
    int num_blks = (kv_len + 15) >> 4;

    int seq_slot = desc->decode_seq_slot[row];
    const int32_t* seq_bt = block_table + (size_t)seq_slot * AS_MAX_BLOCKS_PER_SEQ;
    size_t kv_stride  = (size_t)n_kv_heads * AS_BLOCK_SIZE * AS_HEAD_DIM;
    size_t blk_stride = kv_stride * 2;
    size_t head_off   = (size_t)kvh * AS_BLOCK_SIZE * AS_HEAD_DIM;

    uint32_t q_a0[8], q_a2[8];
    const __nv_bfloat16* q_ptr = (gid < gqa)
        ? (q_in + ((size_t)row * n_q_heads + kvh * gqa + gid) * AS_HEAD_DIM) : nullptr;
    #pragma unroll
    for (int kt = 0; kt < 8; ++kt) {
        int c0 = kt * 16 + tid * 2;
        q_a0[kt] = q_ptr ? *reinterpret_cast<const uint32_t*>(q_ptr + c0) : 0u;
        q_a2[kt] = q_ptr ? *reinterpret_cast<const uint32_t*>(q_ptr + c0 + 8) : 0u;
    }

    __shared__ __align__(16) __nv_bfloat16 sm_k[4][16][136];
    __shared__ __align__(16) __nv_bfloat16 sm_v[4][16][136];

    float o0[16], o1[16];
    #pragma unroll
    for (int nt = 0; nt < 16; ++nt) { o0[nt] = 0.0f; o1[nt] = 0.0f; }
    float m0 = -INFINITY, l0 = 0.0f;

    int blks_per_w = (num_blks + 3) >> 2;
    int b_start = warp * blks_per_w;
    int b_end   = b_start + blks_per_w;
    if (b_end > num_blks) b_end = num_blks;

    int c = lane & 15;
    int r_base = lane >> 4;
    auto issue_k = [&](int lb) {
        int pb = seq_bt[lb];
        int k_base_lb = lb << 4;
        const uint4* ks = reinterpret_cast<const uint4*>(kv_layer + (size_t)pb * blk_stride + head_off);
        #pragma unroll
        for (int i = 0; i < 8; ++i) {
            int r = r_base + i * 2;
            cp_async_16_pred(&sm_k[warp][r][c * 8], ks + r * 16 + c, (k_base_lb + r < kv_len) ? 16 : 0);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };
    auto issue_v = [&](int lb) {
        int pb = seq_bt[lb];
        int k_base_lb = lb << 4;
        const uint4* vs = reinterpret_cast<const uint4*>(kv_layer + (size_t)pb * blk_stride + head_off + kv_stride);
        #pragma unroll
        for (int i = 0; i < 8; ++i) {
            int r = r_base + i * 2;
            cp_async_16_pred(&sm_v[warp][r][c * 8], vs + r * 16 + c, (k_base_lb + r < kv_len) ? 16 : 0);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    if (b_start < b_end) {
        issue_k(b_start);
        for (int lb = b_start; lb < b_end; ++lb) {
            /* Wait for K[lb] (only group in flight), then immediately launch V[lb] to overlap with QK^T+softmax! */
            asm volatile("cp.async.wait_group 0;\n" ::: "memory");
            __syncwarp();
            issue_v(lb);

            float s0_0 = 0, s0_1 = 0, d2 = 0, d3 = 0;
            float s1_0 = 0, s1_1 = 0, e2 = 0, e3 = 0;
            int k_row = ((lane >> 4) << 3) | (lane & 7);
            int k_sub = ((lane >> 3) & 1) << 3;
            #pragma unroll
            for (int kt = 0; kt < 8; ++kt) {
                uint32_t kb0, kb1, kc0, kc1;
                ldmatrix_x4(kb0, kb1, kc0, kc1, &sm_k[warp][k_row][kt * 16 + k_sub]);
                mma_m16n8k16_bf16(s0_0, s0_1, d2, d3, q_a0[kt], 0u, q_a2[kt], 0u, kb0, kb1);
                mma_m16n8k16_bf16(s1_0, s1_1, e2, e3, q_a0[kt], 0u, q_a2[kt], 0u, kc0, kc1);
            }

            /* Done reading sm_k[warp]! Launch K[lb+1] NOW to overlap with softmax + PV MMA! */
            __syncwarp();
            if (lb + 1 < b_end) {
                issue_k(lb + 1);
            }

            int k_base_lb = lb << 4;
            int k0 = k_base_lb + tid * 2;
            s0_0 = (k0     < kv_len) ? (s0_0 * sm_scale) : -INFINITY;
            s0_1 = (k0 + 1 < kv_len) ? (s0_1 * sm_scale) : -INFINITY;
            s1_0 = (k0 + 8 < kv_len) ? (s1_0 * sm_scale) : -INFINITY;
            s1_1 = (k0 + 9 < kv_len) ? (s1_1 * sm_scale) : -INFINITY;

            float rm = quad_reduce_max(fmaxf(fmaxf(s0_0, s0_1), fmaxf(s1_0, s1_1)));
            float nm = fmaxf(m0, rm);
            float alpha = (m0 == -INFINITY || nm == -INFINITY) ? 0.0f : __expf(m0 - nm);
            float p0 = (s0_0 > -INFINITY) ? __expf(s0_0 - nm) : 0.0f;
            float p1 = (s0_1 > -INFINITY) ? __expf(s0_1 - nm) : 0.0f;
            float p2 = (s1_0 > -INFINITY) ? __expf(s1_0 - nm) : 0.0f;
            float p3 = (s1_1 > -INFINITY) ? __expf(s1_1 - nm) : 0.0f;
            l0 = l0 * alpha + quad_reduce_sum((p0 + p1) + (p2 + p3));
            m0 = nm;

            /* Wait for V[lb] (leaving K[lb+1] in flight if lb+1 < b_end!) */
            if (lb + 1 < b_end) asm volatile("cp.async.wait_group 1;\n" ::: "memory");
            else                asm volatile("cp.async.wait_group 0;\n" ::: "memory");
            __syncwarp();

            uint32_t pa0 = pack_bf16x2(p0, p1), pa2 = pack_bf16x2(p2, p3);
            #pragma unroll
            for (int nt = 0; nt < 16; nt += 2) {
                o0[nt] *= alpha; o1[nt] *= alpha; o0[nt + 1] *= alpha; o1[nt + 1] *= alpha;
                int v_row = lane & 15, v_col = nt * 8 + ((lane >> 4) << 3);
                uint32_t vb0_0, vb1_0, vb0_1, vb1_1;
                ldmatrix_x4_trans(vb0_0, vb1_0, vb0_1, vb1_1, &sm_v[warp][v_row][v_col]);
                float z2 = 0, z3 = 0, z4 = 0, z5 = 0;
                mma_m16n8k16_bf16(o0[nt], o1[nt], z2, z3, pa0, 0u, pa2, 0u, vb0_0, vb1_0);
                mma_m16n8k16_bf16(o0[nt + 1], o1[nt + 1], z4, z5, pa0, 0u, pa2, 0u, vb0_1, vb1_1);
            }
            __syncwarp();
        }
    }

    __syncthreads();
    /* In-SMEM 4-warp reduction (reuses sm_k + sm_v: 4*8*128*4 = 16 KB <= 34.8 KB!) */
    float* sm_o = reinterpret_cast<float*>(&sm_k[0][0][0]);
    __shared__ float sm_m[4][8];
    __shared__ float sm_l[4][8];
    if (gid < gqa) {
        if (tid == 0) { sm_m[warp][gid] = m0; sm_l[warp][gid] = l0; }
        float* dst = sm_o + (warp * 8 + gid) * 128;
        #pragma unroll
        for (int nt = 0; nt < 16; ++nt) {
            dst[nt * 8 + tid * 2]     = o0[nt];
            dst[nt * 8 + tid * 2 + 1] = o1[nt];
        }
    }
    __syncthreads();
    for (int g = warp; g < gqa; g += 4) {
        float mg = fmaxf(fmaxf(sm_m[0][g], sm_m[1][g]), fmaxf(sm_m[2][g], sm_m[3][g]));
        float w0 = (sm_m[0][g] > -INFINITY) ? __expf(sm_m[0][g] - mg) : 0.0f;
        float w1 = (sm_m[1][g] > -INFINITY) ? __expf(sm_m[1][g] - mg) : 0.0f;
        float w2 = (sm_m[2][g] > -INFINITY) ? __expf(sm_m[2][g] - mg) : 0.0f;
        float w3 = (sm_m[3][g] > -INFINITY) ? __expf(sm_m[3][g] - mg) : 0.0f;
        float denom = w0 * sm_l[0][g] + w1 * sm_l[1][g] + w2 * sm_l[2][g] + w3 * sm_l[3][g];
        float inv_l = (denom > 0.0f) ? (1.0f / denom) : 0.0f;
        size_t out_off = ((size_t)row * n_q_heads + (kvh * gqa + g)) * 128;
        #pragma unroll
        for (int d = lane; d < 128; d += 32) {
            float v = (w0 * sm_o[(0 * 8 + g) * 128 + d] + w1 * sm_o[(1 * 8 + g) * 128 + d]
                     + w2 * sm_o[(2 * 8 + g) * 128 + d] + w3 * sm_o[(3 * 8 + g) * 128 + d]) * inv_l;
            if (out_f16) out_f16[out_off + d] = __float2half(v);
            else         out[out_off + d] = __float2bfloat16(v);
        }
    }
}

#endif /* ALIEN_SERVE_DECODE_ATTN_CUH */
