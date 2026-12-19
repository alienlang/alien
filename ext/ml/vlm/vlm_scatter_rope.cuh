/* AlienVLM 2D/3D RoPE, Token Validation, Gather, & Visual Scatter (<= 350 lines). */
#ifndef ALIEN_VLM_SCATTER_ROPE_CUH
#define ALIEN_VLM_SCATTER_ROPE_CUH

/* Qwen2.5-VL ViT QKV split + 2D Vision RoPE:
 * qkv_in [N, 3 * H] (reshape [N, 3, 16, 80]) -> Q, K, V each [N, 16, 80].
 * pos_hw [N, 2] int32 holds (h, w) coordinates in window-permuted order. */
__global__ void k_vlm_vit_qkv_rope2d(const __nv_bfloat16 *__restrict__ qkv_in,
                                     const __nv_bfloat16 *__restrict__ qkv_bias,
                                     const int32_t *__restrict__ pos_hw,
                                     const float *__restrict__ rope2d_cs, /* [2, max_side, 20] */
                                     __nv_bfloat16 *__restrict__ Q_out,
                                     __nv_bfloat16 *__restrict__ K_out,
                                     __nv_bfloat16 *__restrict__ V_out,
                                     int N, int max_side) {
    int row = blockIdx.x;
    if (row >= N) return;
    int h_coord = pos_hw[row * 2 + 0];
    int w_coord = pos_hw[row * 2 + 1];
    const float *cos_h = rope2d_cs + (size_t)h_coord * 20u;
    const float *cos_w = rope2d_cs + (size_t)w_coord * 20u;
    const float *sin_h = rope2d_cs + (size_t)max_side * 20u + (size_t)h_coord * 20u;
    const float *sin_w = rope2d_cs + (size_t)max_side * 20u + (size_t)w_coord * 20u;
    const __nv_bfloat16 *r = qkv_in + (size_t)row * 3840u;
    __nv_bfloat16 *qo = Q_out + (size_t)row * 1280u;
    __nv_bfloat16 *ko = K_out + (size_t)row * 1280u;
    __nv_bfloat16 *vo = V_out + (size_t)row * 1280u;
    /* 16 heads x 40 half-dim = 640 pairs */
    for (int idx = threadIdx.x; idx < 640; idx += blockDim.x) {
        int head = idx / 40, d = idx % 40;
        float c = (d < 20) ? cos_h[d] : cos_w[d - 20];
        float s = (d < 20) ? sin_h[d] : sin_w[d - 20];
        int base = head * 80;
        float q0 = __bfloat162float(r[base + d]) + __bfloat162float(qkv_bias[base + d]);
        float q1 = __bfloat162float(r[base + d + 40]) + __bfloat162float(qkv_bias[base + d + 40]);
        qo[base + d]      = __float2bfloat16_rn(q0 * c - q1 * s);
        qo[base + d + 40] = __float2bfloat16_rn(q1 * c + q0 * s);
        float k0 = __bfloat162float(r[1280 + base + d]) + __bfloat162float(qkv_bias[1280 + base + d]);
        float k1 = __bfloat162float(r[1280 + base + d + 40]) + __bfloat162float(qkv_bias[1280 + base + d + 40]);
        ko[base + d]      = __float2bfloat16_rn(k0 * c - k1 * s);
        ko[base + d + 40] = __float2bfloat16_rn(k1 * c + k0 * s);
        vo[base + d]      = __float2bfloat16_rn(__bfloat162float(r[2560 + base + d]) + __bfloat162float(qkv_bias[2560 + base + d]));
        vo[base + d + 40] = __float2bfloat16_rn(__bfloat162float(r[2560 + base + d + 40]) + __bfloat162float(qkv_bias[2560 + base + d + 40]));
    }
}

/* Explicit reverse_index scatter to raster order + atomic precision-independent finiteness check! */
__global__ void k_vlm_unpermute_to_persist(const __nv_bfloat16 *__restrict__ v_win,
                                           const int32_t *__restrict__ reverse_index,
                                           __nv_bfloat16 *__restrict__ vis_persist,
                                           uint32_t *__restrict__ encode_nonfinite,
                                           int M_total, int H_llm) {
    int r = blockIdx.x;
    if (r >= M_total) return;
    int win_i = reverse_index[r];
    const __nv_bfloat16 *src = v_win + (size_t)win_i * H_llm;
    __nv_bfloat16 *dst = vis_persist + (size_t)r * H_llm;
    int bad = 0;
    for (int d = threadIdx.x; d < H_llm; d += blockDim.x) {
        __nv_bfloat16 v = src[d];
        float fv = __bfloat162float(v);
        if (!isfinite(fv)) bad = 1;
        dst[d] = v;
    }
    if (__syncthreads_or(bad) && threadIdx.x == 0) atomicMax(encode_nonfinite, 1u);
}

/* Single-snapshot token-ID range validation (0 <= id < V). */
__global__ void k_vlm_validate_token_ids(const int32_t *__restrict__ ids, int N, int V,
                                         uint32_t *__restrict__ bad_flag) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i < N && (ids[i] < 0 || ids[i] >= V)) atomicMax(bad_flag, 1u);
}

/* Bounds-safe embedding gather from engine-owned A_persist.prefill_tok_ids snapshot. */
__global__ void k_vlm_embed_gather(const int32_t *__restrict__ ids, const __nv_bfloat16 *__restrict__ table,
                                   __nv_bfloat16 *__restrict__ out, int N, int H, int V) {
    int row = blockIdx.x;
    if (row >= N) return;
    int tok = ids[row];
    if (tok < 0 || tok >= V) tok = 0; /* independent bounds guard */
    const __nv_bfloat16 *src = table + (size_t)tok * H;
    __nv_bfloat16 *dst = out + (size_t)row * H;
    for (int d = threadIdx.x; d < H; d += blockDim.x) dst[d] = src[d];
}

/* Scatter visual embeddings into concatenated prefill x using (dst_tok, src_vis) pairs. */
__global__ void k_vlm_vis_scatter(const __nv_bfloat16 *__restrict__ vis_src,
                                  const uint32_t *__restrict__ pairs,
                                  __nv_bfloat16 *__restrict__ x_dst,
                                  int num_pairs, int H_llm) {
    int p = blockIdx.x;
    if (p >= num_pairs) return;
    uint32_t dst_tok = pairs[p * 2 + 0];
    uint32_t src_vis = pairs[p * 2 + 1];
    const __nv_bfloat16 *s = vis_src + (size_t)src_vis * H_llm;
    __nv_bfloat16 *d = x_dst + (size_t)dst_tok * H_llm;
    for (int j = threadIdx.x; j < H_llm; j += blockDim.x) d[j] = s[j];
}

/* Prefill 3D M-RoPE + K/V finite-check/neutralization + dual write to contiguous & Paged KV-Cache. */
__global__ void k_vlm_prefill_rope3d_kv(const __nv_bfloat16 *__restrict__ qkv_in,
                                        const __nv_bfloat16 *__restrict__ qkv_bias,
                                        const int32_t *__restrict__ pos_3d, /* [3, S_total] */
                                        const float *__restrict__ rope3d_cs, /* [2, max_rope, 64] */
                                        const VlmDeviceCtrl *__restrict__ ctrl,
                                        const uint32_t *__restrict__ page_table, /* [B, max_pages] */
                                        __nv_bfloat16 *__restrict__ q_rot,
                                        __nv_bfloat16 *__restrict__ k_contig,
                                        __nv_bfloat16 *__restrict__ v_contig,
                                        __nv_bfloat16 *__restrict__ kv_cache,
                                        uint32_t *__restrict__ prefill_row_fault,
                                        int S_total, int layer, int n_h, int n_kv,
                                        int max_rope, int max_pages, int B) {
    int t = blockIdx.x;
    if (t >= S_total) return;
    /* 4-step binary search over ctrl->prefill_cu_seqlens[0..B] */
    int lo = 0, hi = B;
    while (lo + 1 < hi) {
        int mid = (lo + hi) >> 1;
        if (ctrl->prefill_cu_seqlens[mid] <= t) lo = mid; else hi = mid;
    }
    int b = lo;
    int local_pos = t - ctrl->prefill_cu_seqlens[b];
    int page = (int)page_table[(size_t)b * max_pages + (local_pos >> 4)];
    int slot = local_pos & 15;
    int pt = pos_3d[0 * S_total + t];
    int ph = pos_3d[1 * S_total + t];
    int pw = pos_3d[2 * S_total + t];
    int H = n_h * 128, Kv = n_kv * 128, QKV = H + 2 * Kv;
    const __nv_bfloat16 *r = qkv_in + (size_t)t * QKV;
    __nv_bfloat16 *qo = q_rot + (size_t)t * H;
    __nv_bfloat16 *ko = k_contig + (size_t)t * Kv;
    __nv_bfloat16 *vo = v_contig + (size_t)t * Kv;
    size_t kv_layer_stride = 2ULL * (size_t)max_pages * 16ULL * (size_t)Kv;
    __nv_bfloat16 *k_dst = kv_cache + (size_t)layer * kv_layer_stride + ((size_t)page * 16ULL + (size_t)slot) * (size_t)Kv;
    __nv_bfloat16 *v_dst = k_dst + (size_t)max_pages * 16ULL * (size_t)Kv;
    const float *cos_base = rope3d_cs;
    const float *sin_base = rope3d_cs + (size_t)max_rope * 64u;
    int bad = 0;
    for (int idx = threadIdx.x; idx < n_h * 64; idx += blockDim.x) {
        int h = idx >> 6, d = idx & 63;
        int p = (d < 16) ? pt : (d < 40) ? ph : pw;
        float c = cos_base[(size_t)p * 64u + d], s = sin_base[(size_t)p * 64u + d];
        int base = h * 128;
        float q0 = __bfloat162float(r[base + d]) + __bfloat162float(qkv_bias[base + d]);
        float q1 = __bfloat162float(r[base + d + 64]) + __bfloat162float(qkv_bias[base + d + 64]);
        __nv_bfloat16 bq0 = __float2bfloat16_rn(q0 * c - q1 * s);
        __nv_bfloat16 bq1 = __float2bfloat16_rn(q1 * c + q0 * s);
        if (!isfinite(__bfloat162float(bq0)) || !isfinite(__bfloat162float(bq1))) bad = 1;
        qo[base + d] = bq0; qo[base + d + 64] = bq1;
        if (h < n_kv) {
            float k0 = __bfloat162float(r[H + base + d]) + __bfloat162float(qkv_bias[H + base + d]);
            float k1 = __bfloat162float(r[H + base + d + 64]) + __bfloat162float(qkv_bias[H + base + d + 64]);
            float kr0 = k0 * c - k1 * s, kr1 = k1 * c + k0 * s;
            float v0 = __bfloat162float(r[H + Kv + base + d]) + __bfloat162float(qkv_bias[H + Kv + base + d]);
            float v1 = __bfloat162float(r[H + Kv + base + d + 64]) + __bfloat162float(qkv_bias[H + Kv + base + d + 64]);
            __nv_bfloat16 bk0 = __float2bfloat16_rn(kr0), bk1 = __float2bfloat16_rn(kr1);
            __nv_bfloat16 bv0 = __float2bfloat16_rn(v0),  bv1 = __float2bfloat16_rn(v1);
            if (!isfinite(__bfloat162float(bk0)) || !isfinite(__bfloat162float(bk1)) ||
                !isfinite(__bfloat162float(bv0)) || !isfinite(__bfloat162float(bv1))) {
                bad = 1;
                __nv_bfloat16 z = __float2bfloat16_rn(0.0f);
                bk0 = z; bk1 = z; bv0 = z; bv1 = z;
            }
            ko[base + d] = bk0; ko[base + d + 64] = bk1; k_dst[base + d] = bk0; k_dst[base + d + 64] = bk1;
            vo[base + d] = bv0; vo[base + d + 64] = bv1; v_dst[base + d] = bv0; v_dst[base + d + 64] = bv1;
        }
    }
    if (__syncthreads_or(bad) && threadIdx.x == 0) atomicMax(&prefill_row_fault[b], 1u);
}

#endif /* ALIEN_VLM_SCATTER_ROPE_CUH */
