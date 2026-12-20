/* AlienMoE -- Ampere (sm_80) inline PTX primitives (cp.async.cg, ldmatrix.x4,
 * mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32, XOR bank-free swizzle,
 * and branchless vectorized W4T & FP8-E4M3FN -> BF16 decoders).
 */
#ifndef AMOE_SM80_PTX_CUH
#define AMOE_SM80_PTX_CUH

#include "amoe_common.cuh"

__device__ __forceinline__ uint32_t amoe_smem_u32(const void *p) {
    return static_cast<uint32_t>(__cvta_generic_to_shared(p));
}

__device__ __forceinline__ void amoe_cp_async_16(void *smem_ptr, const void *gmem_ptr) {
    uint32_t sm = amoe_smem_u32(smem_ptr);
    asm volatile("cp.async.cg.shared.global [%0], [%1], 16;\n" :: "r"(sm), "l"(gmem_ptr));
}

__device__ __forceinline__ void amoe_cp_async_16_l2_256(void *smem_ptr, const void *gmem_ptr) {
    uint32_t sm = amoe_smem_u32(smem_ptr);
    asm volatile("cp.async.cg.shared.global.L2::256B [%0], [%1], 16;\n" :: "r"(sm), "l"(gmem_ptr));
}

__device__ __forceinline__ void amoe_cp_async_16_ca(void *smem_ptr, const void *gmem_ptr) {
    uint32_t sm = amoe_smem_u32(smem_ptr);
    asm volatile("cp.async.ca.shared.global [%0], [%1], 16;\n" :: "r"(sm), "l"(gmem_ptr));
}

__device__ __forceinline__ void amoe_cp_async_16_ca_zfill(void *smem_ptr, const void *gmem_ptr, int src_bytes) {
    uint32_t sm = amoe_smem_u32(smem_ptr);
    asm volatile("cp.async.ca.shared.global [%0], [%1], 16, %2;\n" :: "r"(sm), "l"(gmem_ptr), "r"(src_bytes));
}

__device__ __forceinline__ void amoe_cp_async_16_zfill(void *smem_ptr, const void *gmem_ptr, int src_bytes) {
    uint32_t sm = amoe_smem_u32(smem_ptr);
    asm volatile("cp.async.cg.shared.global [%0], [%1], 16, %2;\n" :: "r"(sm), "l"(gmem_ptr), "r"(src_bytes));
}

__device__ __forceinline__ void amoe_cp_async_commit() {
    asm volatile("cp.async.commit_group;\n" ::: "memory");
}

template <int N>
__device__ __forceinline__ void amoe_cp_async_wait() {
    asm volatile("cp.async.wait_group %0;\n" :: "n"(N) : "memory");
}

__device__ __forceinline__ void amoe_ldmatrix_x4(
    uint32_t &r0, uint32_t &r1, uint32_t &r2, uint32_t &r3, const void *smem_ptr) {
    uint32_t sm = amoe_smem_u32(smem_ptr);
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0,%1,%2,%3}, [%4];\n"
                 : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(sm));
}

__device__ __forceinline__ void amoe_mma_bf16_16x8x16(
    float &d0, float &d1, float &d2, float &d3,
    uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3,
    uint32_t b0, uint32_t b1) {
    asm volatile(
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
        "{%0,%1,%2,%3}, {%4,%5,%6,%7}, {%8,%9}, {%0,%1,%2,%3};\n"
        : "+f"(d0), "+f"(d1), "+f"(d2), "+f"(d3)
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
}

/* XOR swizzle index for 32-bf16 (4 x 16B) row stride: zero bank conflicts. */
__device__ __forceinline__ int amoe_swz4(int row, int col8) {
    return (col8 ^ (row & 3)) << 3;
}

/* 3-bit XOR swizzle over 64-bf16 (8 x 16B = 128B): zero bank conflicts. */
__device__ __forceinline__ int amoe_swz8(int row, int col8) {
    return (col8 ^ (row & 7)) << 3;
}

/* Bit-exact branchless E4M3FN -> BF16 (verified across all 256 byte values 0..255). */
__device__ __forceinline__ uint16_t amoe_e4m3_to_bf16_fast(uint8_t b) {
    uint32_t sign = (uint32_t)(b & 0x80u) << 8;
    uint32_t mag  = (uint32_t)(b & 0x7Fu);
    if (mag == 0x7Fu) return 0x7FC0u;
    if (mag >= 0x08u) return (uint16_t)(sign | ((mag << 4) + 0x3C00u));
    /* Subnormals 0..7: exact (2^-6 + mag*2^-9) - 2^-6 = mag*2^-9 in BF16. */
    uint16_t a_bits = (uint16_t)(0x3C80u + (mag << 4));
    uint16_t b_bits = 0x3C80u;
    __nv_bfloat16 d = __hsub(*reinterpret_cast<const __nv_bfloat16 *>(&a_bits),
                             *reinterpret_cast<const __nv_bfloat16 *>(&b_bits));
    uint16_t d_bits = *reinterpret_cast<const uint16_t *>(&d);
    return (uint16_t)(sign | d_bits);
}

/* Decode 8 E4M3 bytes packed in uint2 into 8 BF16 elements (one 64-bit load). */
__device__ __forceinline__ void amoe_decode_e4m3_u2_to_bf16x8(uint2 v, uint16_t dst[8]) {
    uint32_t lo = v.x, hi = v.y;
    dst[0] = amoe_e4m3_to_bf16_fast((uint8_t)(lo));
    dst[1] = amoe_e4m3_to_bf16_fast((uint8_t)(lo >> 8));
    dst[2] = amoe_e4m3_to_bf16_fast((uint8_t)(lo >> 16));
    dst[3] = amoe_e4m3_to_bf16_fast((uint8_t)(lo >> 24));
    dst[4] = amoe_e4m3_to_bf16_fast((uint8_t)(hi));
    dst[5] = amoe_e4m3_to_bf16_fast((uint8_t)(hi >> 8));
    dst[6] = amoe_e4m3_to_bf16_fast((uint8_t)(hi >> 16));
    dst[7] = amoe_e4m3_to_bf16_fast((uint8_t)(hi >> 24));
}

/* Branchless W4T 8-nibble uint32 -> 8 exact BF16 (q - 8) via 4 hsub2 instructions.
 * W4T packs even nibbles (q0,q2,q4,q6) in bits 0..15 and odd (q1,q3,q5,q7) in 16..31.
 */
__device__ __forceinline__ void amoe_decode_w4t_u32_to_bf16x8(uint32_t word, uint16_t dst[8]) {
    uint32_t bias_u32 = 0x43084308u; /* bf16x2(136.0f, 136.0f) */
    const __nv_bfloat162 bias = *reinterpret_cast<const __nv_bfloat162 *>(&bias_u32);
    #pragma unroll
    for (int p = 0; p < 4; ++p) {
        uint32_t qe = (word >> (p * 4)) & 0xFu;
        uint32_t qo = (word >> (16 + p * 4)) & 0xFu;
        uint32_t pair = (0x4300u | qe) | ((0x4300u | qo) << 16);
        __nv_bfloat162 r = __hsub2(*reinterpret_cast<const __nv_bfloat162 *>(&pair), bias);
        *reinterpret_cast<uint32_t *>(&dst[p * 2]) = *reinterpret_cast<const uint32_t *>(&r);
    }
}

__device__ __forceinline__ void amoe_init_lut_128(uint16_t lut[256], int32_t tid) {
    lut[tid] = amoe_e4m3_to_bf16_fast((uint8_t)tid);
    lut[tid + 128] = amoe_e4m3_to_bf16_fast((uint8_t)(tid + 128));
}

__device__ __forceinline__ void amoe_decode_u2_lut(uint2 v, const uint16_t lut[256], uint16_t dst[8]) {
    uint32_t lo = v.x, hi = v.y;
    dst[0] = lut[lo & 0xFFu]; dst[1] = lut[(lo >> 8) & 0xFFu];
    dst[2] = lut[(lo >> 16) & 0xFFu]; dst[3] = lut[lo >> 24];
    dst[4] = lut[hi & 0xFFu]; dst[5] = lut[(hi >> 8) & 0xFFu];
    dst[6] = lut[(hi >> 16) & 0xFFu]; dst[7] = lut[hi >> 24];
}

__device__ __forceinline__ void amoe_prefetch_w_raw_64x32(
    uint8_t sraw[64][32], const uint8_t *w_e, int32_t K_dim, int32_t g, int32_t sub_k,
    int32_t dtype, int32_t tid) {
    if (dtype == 3 /* AMOE_DTYPE_W4A16 */) {
        if (tid < 64) {
            amoe_cp_async_16(&sraw[tid][0], w_e + (size_t)tid * (K_dim >> 1) + (size_t)g * 64u + (size_t)sub_k * 16u);
        }
    } else {
        int row = tid >> 1, half = tid & 1;
        int32_t k_base = (g << 7) + (sub_k << 5) + (half << 4);
        amoe_cp_async_16(&sraw[row][half << 4], w_e + (size_t)row * K_dim + k_base);
    }
}

__device__ __forceinline__ void amoe_decode_w_raw_64x32(
    uint16_t smem[64][32], const uint8_t sraw[64][32], const uint16_t lut[256],
    int32_t dtype, int32_t tid) {
    if (dtype == 3 /* AMOE_DTYPE_W4A16 */) {
        #pragma unroll
        for (int it = 0; it < 2; ++it) {
            int idx = tid + it * 128;
            int row = idx >> 2, c8 = idx & 3;
            uint32_t w = reinterpret_cast<const uint32_t *>(&sraw[row][0])[c8];
            amoe_decode_w4t_u32_to_bf16x8(w, &smem[row][amoe_swz4(row, c8)]);
        }
    } else {
        #pragma unroll
        for (int it = 0; it < 2; ++it) {
            int idx = tid + it * 128;
            int row = idx >> 2, c8 = idx & 3;
            uint2 v = *reinterpret_cast<const uint2 *>(&sraw[row][c8 << 3]);
            amoe_decode_u2_lut(v, lut, &smem[row][amoe_swz4(row, c8)]);
        }
    }
}

__device__ __forceinline__ void amoe_stage_w_quant_64x32(
    uint16_t smem[64][32], const void *w_e, int32_t K_dim, int32_t g, int32_t sub_k,
    int32_t dtype, int32_t tid) {
    int32_t k_base = (g << 7) + (sub_k << 5);
    if (dtype == 3 /* AMOE_DTYPE_W4A16 */) {
        #pragma unroll
        for (int it = 0; it < 2; ++it) {
            int idx = tid + it * 128;
            int row = idx >> 2, c8 = idx & 3;
            const uint8_t *w_row = static_cast<const uint8_t *>(w_e) + (size_t)row * (K_dim >> 1) + (size_t)g * 64u + (size_t)sub_k * 16u;
            uint32_t w = reinterpret_cast<const uint32_t *>(w_row)[c8];
            amoe_decode_w4t_u32_to_bf16x8(w, &smem[row][amoe_swz4(row, c8)]);
        }
    } else {
        int row = tid >> 1, half = tid & 1;
        const uint8_t *src = static_cast<const uint8_t *>(w_e) + (size_t)row * K_dim + k_base + (half << 4);
        uint4 v = *reinterpret_cast<const uint4 *>(src);
        amoe_decode_e4m3_u2_to_bf16x8(make_uint2(v.x, v.y), &smem[row][amoe_swz4(row, half * 2)]);
        amoe_decode_e4m3_u2_to_bf16x8(make_uint2(v.z, v.w), &smem[row][amoe_swz4(row, half * 2 + 1)]);
    }
}

/* Register-direct B-fragment loader from raw compressed smem [64][32]:
 * Eliminates sBg/sBu decoded smem buffers AND halves barrier count!
 * Returns (b0, b1) for mma.m16n8k16: row = n_row, cols k = [kk*16 + 2*tg (+1), kk*16 + 2*tg + 8 (+9)].
 */
__device__ __forceinline__ void amoe_load_b_frag_reg(
    uint32_t &b0, uint32_t &b1, const uint8_t sraw[64][32], const uint16_t lut[256],
    int32_t n_row, int32_t kk, int32_t tg, int32_t dtype) {
    if (dtype == 3 /* AMOE_DTYPE_W4A16 */) {
        uint32_t bias_u32 = 0x43084308u;
        const __nv_bfloat162 bias = *reinterpret_cast<const __nv_bfloat162 *>(&bias_u32);
        const uint32_t *w32 = reinterpret_cast<const uint32_t *>(&sraw[n_row][0]);
        uint32_t w0 = w32[kk * 2 + 0];
        uint32_t w1 = w32[kk * 2 + 1];
        uint32_t sh = (uint32_t)(tg * 4);
        uint32_t p0 = (0x4300u | ((w0 >> sh) & 0xFu)) | ((0x4300u | ((w0 >> (16u + sh)) & 0xFu)) << 16);
        uint32_t p1 = (0x4300u | ((w1 >> sh) & 0xFu)) | ((0x4300u | ((w1 >> (16u + sh)) & 0xFu)) << 16);
        __nv_bfloat162 r0 = __hsub2(*reinterpret_cast<const __nv_bfloat162 *>(&p0), bias);
        __nv_bfloat162 r1 = __hsub2(*reinterpret_cast<const __nv_bfloat162 *>(&p1), bias);
        b0 = *reinterpret_cast<const uint32_t *>(&r0);
        b1 = *reinterpret_cast<const uint32_t *>(&r1);
    } else {
        const uint16_t *u16 = reinterpret_cast<const uint16_t *>(&sraw[n_row][kk << 4]);
        uint16_t p0 = u16[tg];
        uint16_t p1 = u16[tg + 4];
        b0 = (uint32_t)lut[p0 & 0xFFu] | ((uint32_t)lut[p0 >> 8] << 16);
        b1 = (uint32_t)lut[p1 & 0xFFu] | ((uint32_t)lut[p1 >> 8] << 16);
    }
}

template <int DTYPE>
__device__ __forceinline__ void amoe_load_b_frag_reg_t(
    uint32_t &b0, uint32_t &b1, const uint8_t sraw[64][32], const uint16_t lut[256],
    int32_t n_row, int32_t kk, int32_t tg) {
    if constexpr (DTYPE == 3 /* AMOE_DTYPE_W4A16 */) {
        uint32_t bias_u32 = 0x43084308u;
        const __nv_bfloat162 bias = *reinterpret_cast<const __nv_bfloat162 *>(&bias_u32);
        const uint32_t *w32 = reinterpret_cast<const uint32_t *>(&sraw[n_row][0]);
        uint32_t w0 = w32[kk * 2 + 0], w1 = w32[kk * 2 + 1];
        uint32_t sh = (uint32_t)(tg * 4);
        uint32_t p0 = (0x4300u | ((w0 >> sh) & 0xFu)) | ((0x4300u | ((w0 >> (16u + sh)) & 0xFu)) << 16);
        uint32_t p1 = (0x4300u | ((w1 >> sh) & 0xFu)) | ((0x4300u | ((w1 >> (16u + sh)) & 0xFu)) << 16);
        __nv_bfloat162 r0 = __hsub2(*reinterpret_cast<const __nv_bfloat162 *>(&p0), bias);
        __nv_bfloat162 r1 = __hsub2(*reinterpret_cast<const __nv_bfloat162 *>(&p1), bias);
        b0 = *reinterpret_cast<const uint32_t *>(&r0);
        b1 = *reinterpret_cast<const uint32_t *>(&r1);
    } else {
        const uint16_t *u16 = reinterpret_cast<const uint16_t *>(&sraw[n_row][kk << 4]);
        uint16_t p0 = u16[tg], p1 = u16[tg + 4];
        b0 = (uint32_t)lut[p0 & 0xFFu] | ((uint32_t)lut[p0 >> 8] << 16);
        b1 = (uint32_t)lut[p1 & 0xFFu] | ((uint32_t)lut[p1 >> 8] << 16);
    }
}

template <int DTYPE>
__device__ __forceinline__ void amoe_prefetch_w_raw_t(
    uint8_t sraw[64][32], const uint8_t *w_e, int32_t K_dim, int32_t g, int32_t sub_k, int32_t tid) {
    if constexpr (DTYPE == 3 /* AMOE_DTYPE_W4A16 */) {
        if (tid < 64) {
            amoe_cp_async_16(&sraw[tid][0], w_e + (size_t)tid * (K_dim >> 1) + (size_t)g * 64u + (size_t)sub_k * 16u);
        }
    } else {
        int row = tid >> 1, half = tid & 1;
        amoe_cp_async_16(&sraw[row][half << 4], w_e + (size_t)row * K_dim + (g << 7) + (sub_k << 5) + (half << 4));
    }
}

#endif /* AMOE_SM80_PTX_CUH */
