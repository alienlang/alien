/* Alien-ML Hopper sm_90a Shared Primitives: TMA, Mbarrier, WGMMA, HW FP8 & MUFU (<= 350 lines).
 * Pure OSS, zero external dependencies beyond CUDA 12.x headers.
 * All sm_90a-specific instructions are guarded by __CUDA_ARCH_FEAT_SM90_ALL / __CUDA_ARCH__ >= 900.
 */
#ifndef ALIEN_ML_H100_TMA_COMMON_CUH
#define ALIEN_ML_H100_TMA_COMMON_CUH

#include <cuda.h>
#include <cuda_bf16.h>
#include <cuda_fp16.h>
#include <cuda_fp8.h>
#include <cuda_runtime.h>
#include <math.h>
#include <stdint.h>
#include <string.h>

#define ALIEN_H100_SM_COUNT 132

/* NaN-propagating FP32 max (CUDA fmaxf implements IEEE maxNum which drops NaN). */
__device__ __forceinline__ float h100_fmax_nan(float a, float b) {
    return (isnan(a) || isnan(b)) ? (a + b) : fmaxf(a, b);
}

static inline bool h100_is_aligned(const void *p, size_t align) {
    return p != nullptr && (((uintptr_t)p & (align - 1u)) == 0u);
}

static inline cudaError_t h100_check_sm90a_device(int *out_dev = nullptr) {
    int dev = 0;
    cudaError_t err = cudaGetDevice(&dev);
    if (err != cudaSuccess) return err;
    int maj = 0, min = 0;
    err = cudaDeviceGetAttribute(&maj, cudaDevAttrComputeCapabilityMajor, dev);
    if (err != cudaSuccess) return err;
    err = cudaDeviceGetAttribute(&min, cudaDevAttrComputeCapabilityMinor, dev);
    if (err != cudaSuccess) return err;
    if (maj != 9 || min != 0) return cudaErrorNotSupported;
    if (out_dev) *out_dev = dev;
    (void)cudaGetLastError();
    return cudaSuccess;
}

/* Streaming 128-bit and 64-bit global stores (evict-first / cache-streaming) to protect H100 50MB L2. */
__device__ __forceinline__ void h100_st_cs_v4(void *dst, uint4 v) {
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    asm volatile("st.global.cs.v4.u32 [%0], {%1, %2, %3, %4};"
                 :: "l"(dst), "r"(v.x), "r"(v.y), "r"(v.z), "r"(v.w) : "memory");
#else
    memcpy(dst, &v, sizeof(v));
#endif
}

__device__ __forceinline__ void h100_st_cs_v2(void *dst, uint2 v) {
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    asm volatile("st.global.cs.v2.u32 [%0], {%1, %2};"
                 :: "l"(dst), "r"(v.x), "r"(v.y) : "memory");
#else
    memcpy(dst, &v, sizeof(v));
#endif
}

__device__ __forceinline__ uint4 h100_ld_nc_v4(const void *src) {
    uint4 v;
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    asm volatile("ld.global.nc.v4.u32 {%0, %1, %2, %3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w) : "l"(src) : "memory");
#else
    memcpy(&v, src, sizeof(v));
#endif
    return v;
}

__device__ __forceinline__ uint4 h100_ld_ca_v4(const void *src) {
    uint4 v;
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    asm volatile("ld.global.ca.v4.u32 {%0, %1, %2, %3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w) : "l"(src) : "memory");
#else
    memcpy(&v, src, sizeof(v));
#endif
    return v;
}

__device__ __forceinline__ uint2 h100_ld_nc_v2(const void *src) {
    uint2 v;
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    asm volatile("ld.global.nc.v2.u32 {%0, %1}, [%2];"
                 : "=r"(v.x), "=r"(v.y) : "l"(src) : "memory");
#else
    memcpy(&v, src, sizeof(v));
#endif
    return v;
}

/* Native Hopper hardware tanh.approx.f32 (sm_90 MUFU instruction). */
__device__ __forceinline__ float h100_tanh_approx(float x) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)
    float y;
    asm("tanh.approx.f32 %0, %1;" : "=f"(y) : "f"(x));
    return y;
#else
    return tanhf(x);
#endif
}

/* Fast base-2 exp approximation for softmax / SiLU. */
__device__ __forceinline__ float h100_exp2_approx(float x) {
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    float y;
    asm("ex2.approx.ftz.f32 %0, %1;" : "=f"(y) : "f"(x));
    return y;
#else
    return exp2f(x);
#endif
}

__device__ __forceinline__ float h100_rcp_approx(float x) {
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    float y;
    asm("rcp.approx.ftz.f32 %0, %1;" : "=f"(y) : "f"(x));
    return y;
#else
    return 1.0f / x;
#endif
}

#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
/* Shared-memory ldmatrix helpers with explicit memory dependency clobbers. */
__device__ __forceinline__ void h100_ldmatrix_x4_sm(
    uint32_t &r0, uint32_t &r1, uint32_t &r2, uint32_t &r3, uint32_t addr) {
    asm volatile("ldmatrix.sync.aligned.x4.m8n8.shared.b16 {%0,%1,%2,%3}, [%4];"
                 : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(addr) : "memory");
}

__device__ __forceinline__ void h100_ldmatrix_x2_trans_sm(
    uint32_t &r0, uint32_t &r1, uint32_t addr) {
    asm volatile("ldmatrix.sync.aligned.x2.trans.m8n8.shared.b16 {%0,%1}, [%2];"
                 : "=r"(r0), "=r"(r1) : "r"(addr) : "memory");
}

__device__ __forceinline__ void h100_mma_m16n8k16_bf16_sm(
    float &d0, float &d1, float &d2, float &d3,
    uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3,
    uint32_t b0, uint32_t b1,
    float c0, float c1, float c2, float c3) {
    asm volatile(
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
        "{%0,%1,%2,%3}, {%4,%5,%6,%7}, {%8,%9}, {%10,%11,%12,%13};"
        : "=f"(d0), "=f"(d1), "=f"(d2), "=f"(d3)
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1),
          "f"(c0), "f"(c1), "f"(c2), "f"(c3));
}
#endif

/* Native Hopper hardware FP8 E4M3FN conversion: 2x f32 -> 2x e4m3 packed in uint16_t. */
__device__ __forceinline__ uint16_t h100_cvt_f32x2_to_e4m3x2(float f0, float f1) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 890)
    uint16_t out;
    asm("cvt.rn.satfinite.e4m3x2.f32 %0, %1, %2;" : "=h"(out) : "f"(f1), "f"(f0));
    return out;
#else
    __nv_fp8_e4m3 a(f0), b(f1);
    return (uint16_t)a.__x | ((uint16_t)b.__x << 8);
#endif
}

/* Native Hopper hardware FP8 E4M3FN -> FP16x2 (packed uint32_t): 1 hardware instruction! */
__device__ __forceinline__ uint32_t h100_cvt_e4m3x2_to_f16x2(uint16_t e) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 890)
    uint32_t out;
    asm("cvt.rn.f16x2.e4m3x2 %0, %1;" : "=r"(out) : "h"(e));
    return out;
#else
    __nv_fp8_e4m3 a, b;
    a.__x = (uint8_t)(e & 0xFFu);
    b.__x = (uint8_t)(e >> 8);
    __half2 h = __floats2half2_rn((float)a, (float)b);
    return *(const uint32_t *)&h;
#endif
}

#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
/* Bit-exact 5-instruction signed INT8x4 (packed uint32_t) -> 2x FP16x2 (lo, hi) using IEEE magic bias 0x6400. */
__device__ __forceinline__ void h100_cvt_i8x4_to_f16x4(uint32_t w, uint32_t &h01, uint32_t &h23) {
    uint32_t u = w ^ 0x80808080u;
    uint32_t lo = __byte_perm(u, 0x64646464u, 0x5140u);
    uint32_t hi = __byte_perm(u, 0x64646464u, 0x7362u);
    const __half2 bias = __halves2half2(__ushort_as_half(0x6480u), __ushort_as_half(0x6480u));
    __half2 r0 = __hsub2(*reinterpret_cast<const __half2 *>(&lo), bias);
    __half2 r1 = __hsub2(*reinterpret_cast<const __half2 *>(&hi), bias);
    h01 = *reinterpret_cast<const uint32_t *>(&r0);
    h23 = *reinterpret_cast<const uint32_t *>(&r1);
}

/* cp.async 16-byte global -> shared copy (cg = L2 cache only, bypass L1). */
__device__ __forceinline__ void h100_cp_async_cg_16(void *smem_dst, const void *gmem_src) {
    uint32_t saddr = (uint32_t)__cvta_generic_to_shared(smem_dst);
    asm volatile("cp.async.cg.shared.global [%0], [%1], 16;\n" :: "r"(saddr), "l"(gmem_src) : "memory");
}
__device__ __forceinline__ void h100_cp_async_commit() {
    asm volatile("cp.async.commit_group;\n" ::: "memory");
}
template <int N>
__device__ __forceinline__ void h100_cp_async_wait() {
    asm volatile("cp.async.wait_group %0;\n" :: "n"(N) : "memory");
}
#endif

/* Hopper sm_90a Mbarrier + 1D/2D TMA + WGMMA helpers. */
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
__device__ __forceinline__ void h100_mbar_init(uint64_t *mbar, uint32_t cnt) {
    uint32_t a = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile("mbarrier.init.shared::cta.b64 [%0], %1;\n" :: "r"(a), "r"(cnt) : "memory");
}
__device__ __forceinline__ void h100_mbar_arrive_expect_tx(uint64_t *mbar, uint32_t bytes) {
    uint32_t a = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile("mbarrier.arrive.expect_tx.shared::cta.b64 _, [%0], %1;\n" :: "r"(a), "r"(bytes) : "memory");
}
__device__ __forceinline__ void h100_mbar_arrive(uint64_t *mbar) {
    uint32_t a = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile("mbarrier.arrive.shared::cta.b64 _, [%0];\n" :: "r"(a) : "memory");
}
__device__ __forceinline__ void h100_mbar_wait(uint64_t *mbar, uint32_t parity) {
    uint32_t a = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile(
        "{\n.reg .pred P1;\nL_MW:\nmbarrier.try_wait.parity.shared::cta.b64 P1, [%0], %1;\n@!P1 bra L_MW;\n}\n"
        :: "r"(a), "r"(parity) : "memory");
}
__device__ __forceinline__ void h100_fence_mbar_init() {
    asm volatile("fence.mbarrier_init.release.cluster;\n" ::: "memory");
}
__device__ __forceinline__ void h100_fence_proxy_async() {
    asm volatile("fence.proxy.async.shared::cta;\n" ::: "memory");
}
__device__ __forceinline__ void h100_tma_bulk_1d(void *smem_dst, const void *gmem_src,
                                                 uint32_t bytes, uint64_t *mbar) {
    uint32_t sa = (uint32_t)__cvta_generic_to_shared(smem_dst);
    uint32_t ma = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile(
        "cp.async.bulk.shared::cluster.global.mbarrier::complete_tx::bytes [%0], [%1], %2, [%3];\n"
        :: "r"(sa), "l"(gmem_src), "r"(bytes), "r"(ma) : "memory");
}
__device__ __forceinline__ void h100_tma_load_2d(const CUtensorMap *tmap, void *smem_dst,
                                                 uint64_t *mbar, int32_t c0, int32_t c1) {
    uint32_t sa = (uint32_t)__cvta_generic_to_shared(smem_dst);
    uint32_t ma = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile(
        "cp.async.bulk.tensor.2d.shared::cluster.global.mbarrier::complete_tx::bytes"
        " [%0], [%1, {%2, %3}], [%4];\n"
        :: "r"(sa), "l"(tmap), "r"(c0), "r"(c1), "r"(ma) : "memory");
}
__device__ __forceinline__ void h100_wgmma_fence() {
    asm volatile("wgmma.fence.sync.aligned;\n" ::: "memory");
}
__device__ __forceinline__ void h100_wgmma_commit() {
    asm volatile("wgmma.commit_group.sync.aligned;\n" ::: "memory");
}
template <int N>
__device__ __forceinline__ void h100_wgmma_wait() {
    asm volatile("wgmma.wait_group.sync.aligned %0;\n" :: "n"(N) : "memory");
}
__device__ __forceinline__ uint64_t h100_wgmma_desc_sw128(const void *smem_ptr, uint64_t sbo_bytes) {
    uint32_t addr = (uint32_t)__cvta_generic_to_shared(smem_ptr);
    /* Start addr [13:0] (>>4), LBO=0, SBO [45:32] (>>4), matrix_base_offset [51:49] ((addr>>7)&7), swizzle=1 (128B) [63:62]. */
    return (uint64_t)((addr >> 4) & 0x3FFFU)
         | (((sbo_bytes >> 4) & 0x3FFFULL) << 32)
         | ((uint64_t)((addr >> 7) & 7U) << 49)
         | (1ULL << 62);
}
#endif

/* Helper to construct 2D TMA tensor map for uint8 (FP8 E4M3) with 128B swizzle. */
static inline int h100_make_tma_2d_u8(CUtensorMap *tmap, void *base_ptr,
                                      uint64_t rows, uint64_t cols,
                                      uint32_t box_rows, uint32_t box_cols) {
    uint64_t gdim[2] = { cols, rows };
    uint64_t gstr[1] = { cols };
    uint32_t bdim[2] = { box_cols, box_rows };
    uint32_t estr[2] = { 1u, 1u };
    CUresult r = cuTensorMapEncodeTiled(
        tmap, CU_TENSOR_MAP_DATA_TYPE_UINT8, 2u, base_ptr,
        gdim, gstr, bdim, estr,
        CU_TENSOR_MAP_INTERLEAVE_NONE, CU_TENSOR_MAP_SWIZZLE_128B,
        CU_TENSOR_MAP_L2_PROMOTION_L2_128B, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE);
    return (r == CUDA_SUCCESS) ? 1 : 0;
}

#endif /* ALIEN_ML_H100_TMA_COMMON_CUH */
