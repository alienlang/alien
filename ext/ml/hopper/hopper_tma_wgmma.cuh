/* Hopper sm_90a Shared TMA, Mbarrier, Cluster & WGMMA Primitives (<= 350 lines).
 * All sm_90a-only PTX is guarded by __CUDA_ARCH_FEAT_SM90_ALL.
 * SCALE_D == 0 uses output-only "=f" constraints (never reads indeterminate inputs).
 */
#ifndef ALIEN_ML_HOPPER_TMA_WGMMA_CUH
#define ALIEN_ML_HOPPER_TMA_WGMMA_CUH

#include <cuda.h>
#include <cuda_bf16.h>
#include <stdint.h>

namespace alien_hopper {

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)

static constexpr uint64_t WGMMA_DESC_SWZ128 = 0x4000004000010000ULL;
static constexpr uint64_t WGMMA_DESC_SWZ64  = 0x8000002000010000ULL;

__device__ __forceinline__ uint64_t make_desc_sw128(uint32_t smem_addr) {
    return WGMMA_DESC_SWZ128 | (uint64_t)((smem_addr >> 4) & 0x3FFFU);
}

__device__ __forceinline__ uint64_t make_desc_sw64(uint32_t smem_addr) {
    return WGMMA_DESC_SWZ64 | (uint64_t)((smem_addr >> 4) & 0x3FFFU);
}

__device__ __forceinline__ uint32_t smem_u32(const void *p) {
    return (uint32_t)__cvta_generic_to_shared(p);
}

__device__ __forceinline__ void mbar_init(uint64_t *mbar, uint32_t count) {
    asm volatile("mbarrier.init.shared::cta.b64 [%0], %1;\n" :: "r"(smem_u32(mbar)), "r"(count) : "memory");
}

__device__ __forceinline__ void mbar_fence_init() {
    asm volatile("fence.mbarrier_init.release.cluster;\n" ::: "memory");
}

__device__ __forceinline__ void mbar_expect_tx(uint64_t *mbar, uint32_t bytes) {
    asm volatile("mbarrier.arrive.expect_tx.shared::cta.b64 _, [%0], %1;\n"
                 :: "r"(smem_u32(mbar)), "r"(bytes) : "memory");
}

__device__ __forceinline__ void mbar_arrive(uint64_t *mbar) {
    asm volatile("mbarrier.arrive.shared::cta.b64 _, [%0];\n" :: "r"(smem_u32(mbar)) : "memory");
}

__device__ __forceinline__ void mbar_wait(uint64_t *mbar, uint32_t parity) {
    uint32_t addr = smem_u32(mbar);
    asm volatile(
        "{\n"
        ".reg .pred p;\n"
        "L_MBW_%=:\n"
        "mbarrier.try_wait.parity.shared::cta.b64 p, [%0], %1, 10000000;\n"
        "@!p bra L_MBW_%=;\n"
        "}\n" :: "r"(addr), "r"(parity) : "memory");
}

__device__ __forceinline__ void fence_proxy_async() {
    asm volatile("fence.proxy.async.shared::cta;\n" ::: "memory");
}

template <int N>
__device__ __forceinline__ void setmaxnreg_inc() {
    asm volatile("setmaxnreg.inc.sync.aligned.u32 %0;\n" :: "n"(N));
}

template <int N>
__device__ __forceinline__ void setmaxnreg_dec() {
    asm volatile("setmaxnreg.dec.sync.aligned.u32 %0;\n" :: "n"(N));
}

__device__ __forceinline__ void bar_sync_id(uint32_t id, uint32_t count) {
    asm volatile("bar.sync %0, %1;\n" :: "r"(id), "r"(count) : "memory");
}

__device__ __forceinline__ void bar_arrive_id(uint32_t id, uint32_t count) {
    asm volatile("bar.arrive %0, %1;\n" :: "r"(id), "r"(count) : "memory");
}

__device__ __forceinline__ void tma_load_2d(const CUtensorMap *tmap, void *dst, uint64_t *mbar,
                                            int32_t c0, int32_t c1) {
    asm volatile(
        "cp.async.bulk.tensor.2d.shared::cluster.global.mbarrier::complete_tx::bytes"
        " [%0], [%1, {%2, %3}], [%4];\n"
        :: "r"(smem_u32(dst)), "l"(tmap), "r"(c0), "r"(c1), "r"(smem_u32(mbar)) : "memory");
}

__device__ __forceinline__ void tma_load_3d(const CUtensorMap *tmap, void *dst, uint64_t *mbar,
                                            int32_t c0, int32_t c1, int32_t c2) {
    asm volatile(
        "cp.async.bulk.tensor.3d.shared::cluster.global.mbarrier::complete_tx::bytes"
        " [%0], [%1, {%2, %3, %4}], [%5];\n"
        :: "r"(smem_u32(dst)), "l"(tmap), "r"(c0), "r"(c1), "r"(c2), "r"(smem_u32(mbar)) : "memory");
}

__device__ __forceinline__ void tma_store_2d(const CUtensorMap *tmap, const void *src,
                                             int32_t c0, int32_t c1) {
    asm volatile(
        "cp.async.bulk.tensor.2d.global.shared::cta.bulk_group"
        " [%0, {%1, %2}], [%3];\n"
        :: "l"(tmap), "r"(c0), "r"(c1), "r"(smem_u32(src)) : "memory");
}

__device__ __forceinline__ void tma_store_commit() {
    asm volatile("cp.async.bulk.commit_group;\n" ::: "memory");
}

template <int N>
__device__ __forceinline__ void tma_store_wait() {
    asm volatile("cp.async.bulk.wait_group.read %0;\n" :: "n"(N) : "memory");
}

__device__ __forceinline__ void wgmma_fence() {
    asm volatile("wgmma.fence.sync.aligned;\n" ::: "memory");
}

__device__ __forceinline__ void wgmma_commit() {
    asm volatile("wgmma.commit_group.sync.aligned;\n" ::: "memory");
}

template <int N>
__device__ __forceinline__ void wgmma_wait() {
    asm volatile("wgmma.wait_group.sync.aligned %0;\n" :: "n"(N) : "memory");
}

#define ALIEN_WGMMA_R64_STR \
    "%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15," \
    "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31," \
    "%32,%33,%34,%35,%36,%37,%38,%39,%40,%41,%42,%43,%44,%45,%46,%47," \
    "%48,%49,%50,%51,%52,%53,%54,%55,%56,%57,%58,%59,%60,%61,%62,%63"

#define ALIEN_WGMMA_R128_STR ALIEN_WGMMA_R64_STR "," \
    "%64,%65,%66,%67,%68,%69,%70,%71,%72,%73,%74,%75,%76,%77,%78,%79," \
    "%80,%81,%82,%83,%84,%85,%86,%87,%88,%89,%90,%91,%92,%93,%94,%95," \
    "%96,%97,%98,%99,%100,%101,%102,%103,%104,%105,%106,%107,%108,%109,%110,%111," \
    "%112,%113,%114,%115,%116,%117,%118,%119,%120,%121,%122,%123,%124,%125,%126,%127"

#define ALIEN_WGMMA_D16(C, d, b) \
    C(d[(b)+0]),C(d[(b)+1]),C(d[(b)+2]),C(d[(b)+3]),C(d[(b)+4]),C(d[(b)+5]),C(d[(b)+6]),C(d[(b)+7]), \
    C(d[(b)+8]),C(d[(b)+9]),C(d[(b)+10]),C(d[(b)+11]),C(d[(b)+12]),C(d[(b)+13]),C(d[(b)+14]),C(d[(b)+15])

#define ALIEN_WGMMA_D64(C, d) \
    ALIEN_WGMMA_D16(C, d, 0), ALIEN_WGMMA_D16(C, d, 16), ALIEN_WGMMA_D16(C, d, 32), ALIEN_WGMMA_D16(C, d, 48)

#define ALIEN_WGMMA_D128(C, d) \
    ALIEN_WGMMA_D64(C, d), ALIEN_WGMMA_D16(C, d, 64), ALIEN_WGMMA_D16(C, d, 80), ALIEN_WGMMA_D16(C, d, 96), ALIEN_WGMMA_D16(C, d, 112)

/* WGMMA m64n256k16 BF16 SS (128 FP32 accumulators) */
template <int SCALE_D>
__device__ __forceinline__ void wgmma_m64n256k16_bf16(float d[128], uint64_t desc_a, uint64_t desc_b) {
    if constexpr (SCALE_D == 0) {
        asm volatile("wgmma.mma_async.sync.aligned.m64n256k16.f32.bf16.bf16 {" ALIEN_WGMMA_R128_STR "}, %128, %129, 0, 1, 1, 0, 0;\n"
                     : ALIEN_WGMMA_D128("=f", d) : "l"(desc_a), "l"(desc_b));
    } else {
        asm volatile("wgmma.mma_async.sync.aligned.m64n256k16.f32.bf16.bf16 {" ALIEN_WGMMA_R128_STR "}, %128, %129, 1, 1, 1, 0, 0;\n"
                     : ALIEN_WGMMA_D128("+f", d) : "l"(desc_a), "l"(desc_b));
    }
}

/* WGMMA m64n256k32 FP8 E4M3 SS (128 FP32 accumulators) */
template <int SCALE_D>
__device__ __forceinline__ void wgmma_m64n256k32_e4m3(float d[128], uint64_t desc_a, uint64_t desc_b) {
    if constexpr (SCALE_D == 0) {
        asm volatile("wgmma.mma_async.sync.aligned.m64n256k32.f32.e4m3.e4m3 {" ALIEN_WGMMA_R128_STR "}, %128, %129, 0, 1, 1;\n"
                     : ALIEN_WGMMA_D128("=f", d) : "l"(desc_a), "l"(desc_b));
    } else {
        asm volatile("wgmma.mma_async.sync.aligned.m64n256k32.f32.e4m3.e4m3 {" ALIEN_WGMMA_R128_STR "}, %128, %129, 1, 1, 1;\n"
                     : ALIEN_WGMMA_D128("+f", d) : "l"(desc_a), "l"(desc_b));
    }
}

template <int SCALE_D>
__device__ __forceinline__ void wgmma_m64n128k16_bf16_ss(float d[64], uint64_t desc_a, uint64_t desc_b) {
    if constexpr (SCALE_D == 0) {
        asm volatile("wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 {" ALIEN_WGMMA_R64_STR "}, %64, %65, 0, 1, 1, 0, 0;\n"
                     : ALIEN_WGMMA_D64("=f", d) : "l"(desc_a), "l"(desc_b));
    } else {
        asm volatile("wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 {" ALIEN_WGMMA_R64_STR "}, %64, %65, 1, 1, 1, 0, 0;\n"
                     : ALIEN_WGMMA_D64("+f", d) : "l"(desc_a), "l"(desc_b));
    }
}

template <int SCALE_D>
__device__ __forceinline__ void wgmma_m64n128k32_e4m3_ss(float d[64], uint64_t desc_a, uint64_t desc_b) {
    if constexpr (SCALE_D == 0) {
        asm volatile("wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 {" ALIEN_WGMMA_R64_STR "}, %64, %65, 0, 1, 1;\n"
                     : ALIEN_WGMMA_D64("=f", d) : "l"(desc_a), "l"(desc_b));
    } else {
        asm volatile("wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 {" ALIEN_WGMMA_R64_STR "}, %64, %65, 1, 1, 1;\n"
                     : ALIEN_WGMMA_D64("+f", d) : "l"(desc_a), "l"(desc_b));
    }
}

#endif /* __CUDA_ARCH_FEAT_SM90_ALL */

} // namespace alien_hopper
#endif /* ALIEN_ML_HOPPER_TMA_WGMMA_CUH */
