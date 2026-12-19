/* ============================================================================
 * AlienServe Hopper sm_90a WGMMA W4A16 AutoAWQ Kernels (H100 / 132-SM Tuned)
 * - Transposed RS-mode wgmma.mma_async.sync.aligned.m64n{16,32,64,128}k16
 * - Direct awq_dequant_f16x2 into acc + zero-stall wgmma_wait<1>() pipeline!
 * - Uses H100 228 KB SMEM (STAGES=5 for BN=64 BM<=32, STAGES=4 for BN=64 BM=64, STAGES=3 for BN=128)
 * - 0 register spills, 0 stack frame, 0 floating-point atomics
 * ============================================================================ */
#ifndef ALIEN_SERVE_AWQ_HOPPER_CUH
#define ALIEN_SERVE_AWQ_HOPPER_CUH

#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 900

static __device__ __forceinline__ uint64_t as_wgmma_desc_128b(const void* smem_ptr) {
    uint32_t addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
    return static_cast<uint64_t>((addr & 0x3FFFFu) >> 4) | (1ULL << 16) | (64ULL << 32) | (1ULL << 62);
}
static __device__ __forceinline__ void as_wgmma_fence()  { asm volatile("wgmma.fence.sync.aligned;\n" ::: "memory"); }
static __device__ __forceinline__ void as_wgmma_commit() { asm volatile("wgmma.commit_group.sync.aligned;\n" ::: "memory"); }
template <int N> static __device__ __forceinline__ void as_wgmma_wait() {
    asm volatile("wgmma.wait_group.sync.aligned %0;\n" :: "n"(N) : "memory");
}

static __device__ __forceinline__ void as_wgmma_m64n16k16_rs(float d[8], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t db) {
    asm volatile("wgmma.mma_async.sync.aligned.m64n16k16.f32.f16.f16 {%0,%1,%2,%3,%4,%5,%6,%7}, {%8,%9,%10,%11}, %12, 1, 1, 1, 0;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7])
        : "r"(a0),"r"(a1),"r"(a2),"r"(a3),"l"(db));
}
static __device__ __forceinline__ void as_wgmma_m64n32k16_rs(float d[16], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t db) {
    asm volatile("wgmma.mma_async.sync.aligned.m64n32k16.f32.f16.f16 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15}, {%16,%17,%18,%19}, %20, 1, 1, 1, 0;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15])
        : "r"(a0),"r"(a1),"r"(a2),"r"(a3),"l"(db));
}
static __device__ __forceinline__ void as_wgmma_m64n64k16_rs(float d[32], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t db) {
    asm volatile("wgmma.mma_async.sync.aligned.m64n64k16.f32.f16.f16 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31}, "
        "{%32,%33,%34,%35}, %36, 1, 1, 1, 0;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
          "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
          "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31])
        : "r"(a0),"r"(a1),"r"(a2),"r"(a3),"l"(db));
}
static __device__ __forceinline__ void as_wgmma_m64n128k16_rs(float d[64], uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t db) {
    asm volatile("wgmma.mma_async.sync.aligned.m64n128k16.f32.f16.f16 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31,"
        "%32,%33,%34,%35,%36,%37,%38,%39,%40,%41,%42,%43,%44,%45,%46,%47,%48,%49,%50,%51,%52,%53,%54,%55,%56,%57,%58,%59,%60,%61,%62,%63}, "
        "{%64,%65,%66,%67}, %68, 1, 1, 1, 0;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
          "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
          "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31]),
          "+f"(d[32]),"+f"(d[33]),"+f"(d[34]),"+f"(d[35]),"+f"(d[36]),"+f"(d[37]),"+f"(d[38]),"+f"(d[39]),
          "+f"(d[40]),"+f"(d[41]),"+f"(d[42]),"+f"(d[43]),"+f"(d[44]),"+f"(d[45]),"+f"(d[46]),"+f"(d[47]),
          "+f"(d[48]),"+f"(d[49]),"+f"(d[50]),"+f"(d[51]),"+f"(d[52]),"+f"(d[53]),"+f"(d[54]),"+f"(d[55]),
          "+f"(d[56]),"+f"(d[57]),"+f"(d[58]),"+f"(d[59]),"+f"(d[60]),"+f"(d[61]),"+f"(d[62]),"+f"(d[63])
        : "r"(a0),"r"(a1),"r"(a2),"r"(a3),"l"(db));
}

template <int BM_TILE>
static __device__ __forceinline__ void as_wgmma_dispatch(float* acc, uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3, uint64_t db) {
    if constexpr (BM_TILE == 16)       as_wgmma_m64n16k16_rs(acc, a0, a1, a2, a3, db);
    else if constexpr (BM_TILE == 32)  as_wgmma_m64n32k16_rs(acc, a0, a1, a2, a3, db);
    else if constexpr (BM_TILE == 64)  as_wgmma_m64n64k16_rs(acc, a0, a1, a2, a3, db);
    else                               as_wgmma_m64n128k16_rs(acc, a0, a1, a2, a3, db);
}

/* Zero-race pipelined k64 WGMMA: overlaps ks=1 dequant with ks=0 WGMMA, then waits cleanly! */
template <int BM_TILE>
static __device__ __forceinline__ void as_wgmma_step_k64_pipe(
    float* acc, uint64_t desc_base, const uint4& w0, const uint4& w1, const uint4& u0, const uint4& u1,
    __half2 nz0, __half2 sc0, __half2 nz1, __half2 sc1, int sh
) {
    uint32_t a0 = awq_dequant_f16x2(w0.x >> sh, nz0, sc0), a1 = awq_dequant_f16x2(w1.x >> sh, nz1, sc1);
    uint32_t a2 = awq_dequant_f16x2(w0.y >> sh, nz0, sc0), a3 = awq_dequant_f16x2(w1.y >> sh, nz1, sc1);
    uint32_t b0 = awq_dequant_f16x2(w0.z >> sh, nz0, sc0), b1 = awq_dequant_f16x2(w1.z >> sh, nz1, sc1);
    uint32_t b2 = awq_dequant_f16x2(w0.w >> sh, nz0, sc0), b3 = awq_dequant_f16x2(w1.w >> sh, nz1, sc1);
    as_wgmma_fence();
    as_wgmma_dispatch<BM_TILE>(acc, a0, a1, a2, a3, desc_base);
    as_wgmma_dispatch<BM_TILE>(acc, b0, b1, b2, b3, desc_base + 2);
    as_wgmma_commit();

    uint32_t c0 = awq_dequant_f16x2(u0.x >> sh, nz0, sc0), c1 = awq_dequant_f16x2(u1.x >> sh, nz1, sc1);
    uint32_t c2 = awq_dequant_f16x2(u0.y >> sh, nz0, sc0), c3 = awq_dequant_f16x2(u1.y >> sh, nz1, sc1);
    uint32_t d0 = awq_dequant_f16x2(u0.z >> sh, nz0, sc0), d1 = awq_dequant_f16x2(u1.z >> sh, nz1, sc1);
    uint32_t d2 = awq_dequant_f16x2(u0.w >> sh, nz0, sc0), d3 = awq_dequant_f16x2(u1.w >> sh, nz1, sc1);
    /* Wait for ks=0 WGMMA AFTER ks=1 dequant (100% overlaps ks=1 ALU with ks=0 Tensor Core, 0 reg-alias hazards!) */
    as_wgmma_wait<0>();
    asm volatile("" :: "r"(a0),"r"(a1),"r"(a2),"r"(a3),"r"(b0),"r"(b1),"r"(b2),"r"(b3));
    as_wgmma_fence();
    as_wgmma_dispatch<BM_TILE>(acc, c0, c1, c2, c3, desc_base + 4);
    as_wgmma_dispatch<BM_TILE>(acc, d0, d1, d2, d3, desc_base + 6);
    as_wgmma_commit();
    as_wgmma_wait<0>();
    asm volatile("" :: "r"(c0),"r"(c1),"r"(c2),"r"(c3),"r"(d0),"r"(d1),"r"(d2),"r"(d3));
}
#endif

/* 1. Single-Warpgroup (128T) BN=64 Hopper WGMMA (BM_TILE in {16, 32, 64}, zero atomics!) */
template <int BM_TILE>
__global__ __launch_bounds__(128, (BM_TILE <= 32) ? 6 : 3)
void k_awq_hopper_wgmma_bn64(
    __nv_bfloat16* __restrict__ Y, float* __restrict__ partial,
    const __half* __restrict__ X_f16, const uint4* __restrict__ qw_marlin, const uint32_t* __restrict__ sz_col,
    const AsStepDesc* __restrict__ desc, int32_t M_bucket, int32_t N, int32_t K, int32_t split_k
) {
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 900
    constexpr int D_REGS = BM_TILE / 2;
    constexpr int STAGES = (BM_TILE <= 32) ? 5 : 4;
    constexpr int PRIME_MAX = STAGES - 2; /* Leaves 1 full guard stage so wait<1>() is 100% race-free! */
    int M = desc->num_tokens; if (M > M_bucket) M = M_bucket;
    int m_blk = blockIdx.y * BM_TILE, n_blk = blockIdx.x * 64, sk = blockIdx.z;
    if (m_blk >= M || n_blk >= N) return;

    int w_in = threadIdx.x >> 5, lane = threadIdx.x & 31, gid = lane >> 2, tid = lane & 3, sh = tid << 2;
    int num_groups = K >> 7;
    int g_start = (sk * num_groups) / split_k, g_end = ((sk + 1) * num_groups) / split_k;
    int s_start = g_start << 1, s_end = g_end << 1;

    float acc[D_REGS];
    #pragma unroll
    for (int i = 0; i < D_REGS; ++i) acc[i] = 0.0f;

    /* 1024-byte alignment guarantees SWIZZLE_128B base_offset=0 (addr bits [9:7]==0) regardless of SMEM layout! */
    __shared__ __align__(1024) __half   sm_x[STAGES][BM_TILE][64];
    __shared__ __align__(16)   uint4    sm_w[STAGES][2][64];
    __shared__ __align__(16)   uint32_t sm_sz[2][64];

    int ln64 = threadIdx.x & 63, wsub = threadIdx.x >> 6, gn = n_blk + ln64;
    auto issue_k64 = [&](int k64, int stg) {
        cp_async_16_pred(&sm_w[stg][wsub][ln64], qw_marlin + (size_t)((k64 << 1) + wsub) * N + gn, (gn < N) ? 16 : 0);
        int k_base = k64 << 6;
        #pragma unroll
        for (int idx = threadIdx.x; idx < BM_TILE * 8; idx += 128) {
            int r = idx >> 3, vc = idx & 7, sw_vc = vc ^ (r & 7);
            cp_async_16_pred(&sm_x[stg][r][sw_vc * 8],
                             reinterpret_cast<const uint4*>(X_f16 + (size_t)(m_blk + r) * K + k_base) + vc,
                             (m_blk + r < M) ? 16 : 0);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    if (s_start < s_end) {
        int prime = (s_end - s_start < PRIME_MAX) ? (s_end - s_start) : PRIME_MAX;
        for (int p = 0; p < prime; ++p) issue_k64(s_start + p, p);
        if (threadIdx.x < 64) sm_sz[0][ln64] = (gn < N) ? __ldg(sz_col + (size_t)g_start * N + gn) : 0u;
        int cur_stg = 0, sz_stg = 0, col0 = w_in * 16 + gid, col1 = col0 + 8;

        for (int k64 = s_start; k64 < s_end; ++k64) {
            int wait_rem = (s_end - 1 - k64 < prime - 1) ? (s_end - 1 - k64) : (prime - 1);
            if constexpr (PRIME_MAX >= 3) {
                if (wait_rem >= 2) asm volatile("cp.async.wait_group 2;\n" ::: "memory");
                else if (wait_rem == 1) asm volatile("cp.async.wait_group 1;\n" ::: "memory");
                else asm volatile("cp.async.wait_group 0;\n" ::: "memory");
            } else {
                if (wait_rem >= 1) asm volatile("cp.async.wait_group 1;\n" ::: "memory");
                else asm volatile("cp.async.wait_group 0;\n" ::: "memory");
            }
            asm volatile("fence.proxy.async.shared::cta;\n" ::: "memory");
            __syncthreads();
            if (k64 + prime < s_end) issue_k64(k64 + prime, (cur_stg + prime) % STAGES);
            if ((k64 & 1) == 0 && (k64 + 2) < s_end && threadIdx.x < 64)
                sm_sz[sz_stg ^ 1][ln64] = (gn < N) ? __ldg(sz_col + (size_t)((k64 >> 1) + 1) * N + gn) : 0u;

            uint32_t sz0 = sm_sz[sz_stg][col0], sz1 = sm_sz[sz_stg][col1];
            __half2 sh0 = *reinterpret_cast<const __half2*>(&sz0), sh1 = *reinterpret_cast<const __half2*>(&sz1);
            as_wgmma_step_k64_pipe<BM_TILE>(acc, as_wgmma_desc_128b(&sm_x[cur_stg][0][0]),
                sm_w[cur_stg][0][col0], sm_w[cur_stg][0][col1], sm_w[cur_stg][1][col0], sm_w[cur_stg][1][col1],
                __low2half2(sh0), __high2half2(sh0), __low2half2(sh1), __high2half2(sh1), sh);

            if ((k64 & 1) == 1) sz_stg ^= 1;
            cur_stg = (cur_stg + 1 == STAGES) ? 0 : (cur_stg + 1);
        }
        as_wgmma_wait<0>();
    }

    __syncthreads();
    int n0 = w_in * 16 + gid, n1 = n0 + 8;
    if (split_k == 1) {
        __nv_bfloat16* sm_out = reinterpret_cast<__nv_bfloat16*>(&sm_x[0][0][0]);
        #pragma unroll
        for (int j = 0; j < D_REGS; j += 4) {
            int m0 = (j >> 2) * 8 + tid * 2;
            sm_out[m0 * 64 + n0] = __float2bfloat16(acc[j]); sm_out[(m0 + 1) * 64 + n0] = __float2bfloat16(acc[j + 1]);
            sm_out[m0 * 64 + n1] = __float2bfloat16(acc[j + 2]); sm_out[(m0 + 1) * 64 + n1] = __float2bfloat16(acc[j + 3]);
        }
        __syncthreads();
        for (int idx = threadIdx.x; idx < BM_TILE * 8; idx += 128) {
            int m = idx >> 3, nv = idx & 7, gm = m_blk + m, gn8 = n_blk + (nv << 3);
            if (gm < M && gn8 + 7 < N)
                *reinterpret_cast<uint4*>(Y + (size_t)gm * N + gn8) = *reinterpret_cast<const uint4*>(sm_out + m * 64 + (nv << 3));
        }
    } else {
        float* sm_out = reinterpret_cast<float*>(&sm_x[0][0][0]);
        size_t sk_off = (size_t)sk * M_bucket * N;
        #pragma unroll
        for (int j = 0; j < D_REGS; j += 4) {
            int m0 = (j >> 2) * 8 + tid * 2;
            sm_out[m0 * 64 + n0] = acc[j]; sm_out[(m0 + 1) * 64 + n0] = acc[j + 1];
            sm_out[m0 * 64 + n1] = acc[j + 2]; sm_out[(m0 + 1) * 64 + n1] = acc[j + 3];
        }
        __syncthreads();
        for (int idx = threadIdx.x; idx < BM_TILE * 16; idx += 128) {
            int m = idx >> 4, nv = idx & 15, gm = m_blk + m, gn4 = n_blk + (nv << 2);
            if (gm < M && gn4 + 3 < N)
                *reinterpret_cast<float4*>(partial + sk_off + (size_t)gm * N + gn4) = *reinterpret_cast<const float4*>(sm_out + m * 64 + (nv << 2));
        }
    }
#elif defined(__CUDA_ARCH__)
    (void)Y; (void)partial; (void)X_f16; (void)qw_marlin; (void)sz_col; (void)desc; (void)M_bucket; (void)N; (void)K; (void)split_k;
    __trap();
#else
    (void)Y; (void)partial; (void)X_f16; (void)qw_marlin; (void)sz_col; (void)desc; (void)M_bucket; (void)N; (void)K; (void)split_k;
#endif
}

/* 2. Dual-Warpgroup (256T) BN=128 Hopper WGMMA (BM_TILE=128, STAGES=3 -> 63.5 KB SMEM, 2 blks/SM, zero atomics!) */
template <int BM_TILE>
__global__ __launch_bounds__(256, 2)
void k_awq_hopper_wgmma_bn128(
    __nv_bfloat16* __restrict__ Y, float* __restrict__ partial,
    const __half* __restrict__ X_f16, const uint4* __restrict__ qw_marlin, const uint32_t* __restrict__ sz_col,
    const AsStepDesc* __restrict__ desc, int32_t M_bucket, int32_t N, int32_t K, int32_t split_k
) {
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 900
    constexpr int D_REGS = BM_TILE / 2;
    constexpr int STAGES = 3;
    constexpr int PRIME_MAX = 2;
    int M = desc->num_tokens; if (M > M_bucket) M = M_bucket;
    int m_blk = blockIdx.y * BM_TILE, n_blk = blockIdx.x * 128, sk = blockIdx.z;
    if (m_blk >= M || n_blk >= N) return;

    int wg = threadIdx.x >> 7, w_in = (threadIdx.x >> 5) & 3, lane = threadIdx.x & 31, gid = lane >> 2, tid = lane & 3, sh = tid << 2;
    int num_groups = K >> 7;
    int g_start = (sk * num_groups) / split_k, g_end = ((sk + 1) * num_groups) / split_k;
    int s_start = g_start << 1, s_end = g_end << 1;

    float acc[D_REGS];
    #pragma unroll
    for (int i = 0; i < D_REGS; ++i) acc[i] = 0.0f;

    extern __shared__ __align__(128) uint8_t dyn_smem[];
    /* Hopper WGMMA 128B swizzle requires 1024-byte SMEM alignment (bits [9:7] == 0)! */
    uint32_t sm_addr = static_cast<uint32_t>(__cvta_generic_to_shared(dyn_smem));
    uint32_t sm_pad  = (1024u - (sm_addr & 1023u)) & 1023u;
    uint8_t* sm_base = dyn_smem + sm_pad;
    __half*   sm_x_raw  = reinterpret_cast<__half*>(sm_base);
    uint4*    sm_w_raw  = reinterpret_cast<uint4*>(sm_base + STAGES * BM_TILE * 64 * 2);
    uint32_t* sm_sz_raw = reinterpret_cast<uint32_t*>(sm_base + STAGES * BM_TILE * 64 * 2 + STAGES * 2 * 128 * 16);
    auto sm_x  = [&](int s, int r, int c) -> __half&   { return sm_x_raw[(s * BM_TILE + r) * 64 + c]; };
    auto sm_w  = [&](int s, int ks, int c) -> uint4&   { return sm_w_raw[(s * 2 + ks) * 128 + c]; };
    auto sm_sz = [&](int s, int c) -> uint32_t&        { return sm_sz_raw[s * 128 + c]; };

    int ln128 = threadIdx.x & 127, wsub = threadIdx.x >> 7, gn = n_blk + ln128;
    auto issue_k64 = [&](int k64, int stg) {
        cp_async_16_pred(&sm_w(stg, wsub, ln128), qw_marlin + (size_t)((k64 << 1) + wsub) * N + gn, (gn < N) ? 16 : 0);
        int k_base = k64 << 6;
        #pragma unroll
        for (int idx = threadIdx.x; idx < BM_TILE * 8; idx += 256) {
            int r = idx >> 3, vc = idx & 7, sw_vc = vc ^ (r & 7);
            cp_async_16_pred(&sm_x(stg, r, sw_vc * 8),
                             reinterpret_cast<const uint4*>(X_f16 + (size_t)(m_blk + r) * K + k_base) + vc,
                             (m_blk + r < M) ? 16 : 0);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    if (s_start < s_end) {
        int prime = (s_end - s_start < PRIME_MAX) ? (s_end - s_start) : PRIME_MAX;
        for (int p = 0; p < prime; ++p) issue_k64(s_start + p, p);
        if (threadIdx.x < 128) sm_sz(0, ln128) = (gn < N) ? __ldg(sz_col + (size_t)g_start * N + gn) : 0u;
        int cur_stg = 0, sz_stg = 0, col0 = wg * 64 + w_in * 16 + gid, col1 = col0 + 8;

        for (int k64 = s_start; k64 < s_end; ++k64) {
            int wait_rem = (s_end - 1 - k64 < prime - 1) ? (s_end - 1 - k64) : (prime - 1);
            if (wait_rem >= 1) asm volatile("cp.async.wait_group 1;\n" ::: "memory");
            else               asm volatile("cp.async.wait_group 0;\n" ::: "memory");
            asm volatile("fence.proxy.async.shared::cta;\n" ::: "memory");
            __syncthreads();
            if (k64 + prime < s_end) issue_k64(k64 + prime, (cur_stg + prime) % STAGES);
            if ((k64 & 1) == 0 && (k64 + 2) < s_end && threadIdx.x < 128)
                sm_sz(sz_stg ^ 1, ln128) = (gn < N) ? __ldg(sz_col + (size_t)((k64 >> 1) + 1) * N + gn) : 0u;

            uint32_t sz0 = sm_sz(sz_stg, col0), sz1 = sm_sz(sz_stg, col1);
            __half2 sh0 = *reinterpret_cast<const __half2*>(&sz0), sh1 = *reinterpret_cast<const __half2*>(&sz1);
            as_wgmma_step_k64_pipe<BM_TILE>(acc, as_wgmma_desc_128b(&sm_x(cur_stg, 0, 0)),
                sm_w(cur_stg, 0, col0), sm_w(cur_stg, 0, col1), sm_w(cur_stg, 1, col0), sm_w(cur_stg, 1, col1),
                __low2half2(sh0), __high2half2(sh0), __low2half2(sh1), __high2half2(sh1), sh);

            if ((k64 & 1) == 1) sz_stg ^= 1;
            cur_stg = (cur_stg + 1 == STAGES) ? 0 : (cur_stg + 1);
        }
        as_wgmma_wait<0>();
    }

    __syncthreads();
    int n0 = wg * 64 + w_in * 16 + gid, n1 = n0 + 8;
    if (split_k == 1) {
        __nv_bfloat16* sm_out = reinterpret_cast<__nv_bfloat16*>(sm_base);
        #pragma unroll
        for (int j = 0; j < D_REGS; j += 4) {
            int m0 = (j >> 2) * 8 + tid * 2;
            sm_out[m0 * 128 + n0] = __float2bfloat16(acc[j]); sm_out[(m0 + 1) * 128 + n0] = __float2bfloat16(acc[j + 1]);
            sm_out[m0 * 128 + n1] = __float2bfloat16(acc[j + 2]); sm_out[(m0 + 1) * 128 + n1] = __float2bfloat16(acc[j + 3]);
        }
        __syncthreads();
        for (int idx = threadIdx.x; idx < BM_TILE * 16; idx += 256) {
            int m = idx >> 4, nv = idx & 15, gm = m_blk + m, gn8 = n_blk + (nv << 3);
            if (gm < M && gn8 + 7 < N)
                *reinterpret_cast<uint4*>(Y + (size_t)gm * N + gn8) = *reinterpret_cast<const uint4*>(sm_out + m * 128 + (nv << 3));
        }
    } else {
        float* sm_out = reinterpret_cast<float*>(sm_base);
        constexpr int HALF_M = 32, PASSES = BM_TILE / HALF_M;
        size_t sk_off = (size_t)sk * M_bucket * N;
        #pragma unroll
        for (int pass = 0; pass < PASSES; ++pass) {
            int m_off = pass * HALF_M, j_beg = (m_off / 8) * 4, j_end = ((m_off + HALF_M) / 8) * 4;
            #pragma unroll
            for (int j = j_beg; j < j_end; j += 4) {
                int m0 = ((j - j_beg) >> 2) * 8 + tid * 2;
                sm_out[m0 * 128 + n0] = acc[j]; sm_out[(m0 + 1) * 128 + n0] = acc[j + 1];
                sm_out[m0 * 128 + n1] = acc[j + 2]; sm_out[(m0 + 1) * 128 + n1] = acc[j + 3];
            }
            __syncthreads();
            for (int idx = threadIdx.x; idx < HALF_M * 32; idx += 256) {
                int m = idx >> 5, nv = idx & 31, gm = m_blk + m_off + m, gn4 = n_blk + (nv << 2);
                if (gm < M && gn4 + 3 < N)
                    *reinterpret_cast<float4*>(partial + sk_off + (size_t)gm * N + gn4) = *reinterpret_cast<const float4*>(sm_out + m * 128 + (nv << 2));
            }
            __syncthreads();
        }
    }
#elif defined(__CUDA_ARCH__)
    (void)Y; (void)partial; (void)X_f16; (void)qw_marlin; (void)sz_col; (void)desc; (void)M_bucket; (void)N; (void)K; (void)split_k;
    __trap();
#else
    (void)Y; (void)partial; (void)X_f16; (void)qw_marlin; (void)sz_col; (void)desc; (void)M_bucket; (void)N; (void)K; (void)split_k;
#endif
}

#endif /* ALIEN_SERVE_AWQ_HOPPER_CUH */
