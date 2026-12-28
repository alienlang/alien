/* CUPTI subscribe surface for the Pure-Alien zero-allocation replay gate. The subscriber callback runs on
 * CUDA driver threads and its signature, domains, and enum values come from the installed CUPTI header, so
 * this file builds the callback-id table from those enums and hands every callback to the Typed Alien-S
 * kernel ext/ml/rt_aln/engines/engine_diffusion_cupti.als, which owns classification and the ten family counters. Audit orchestration
 * (11 families, positive controls, replays) lives in ad_cupti_gate.aln. CUDA families: 0 rt_malloc 1 rt_free
 * 2 rt_host_alloc 3 rt_host_free 4 rt_async_alloc 5 rt_async_free 6 drv_alloc 7 drv_free 8 drv_async
 * 9 drv_vmm. */
#include <cstdint>
#include <cupti.h>
#include <dlfcn.h>

#define HIDDEN __attribute__((visibility("hidden")))
extern "C" {
extern HIDDEN int64_t ad_cgl_arm(void *, int64_t);
extern HIDDEN int64_t ad_cgl_armed(void *, int64_t);
extern HIDDEN int64_t ad_cgl_disarm(void *, int64_t);
extern HIDDEN int64_t ad_cgl_hits(void *, int64_t, int64_t);
extern HIDDEN int64_t ad_cgl_record(void *, int64_t, const void *, int64_t, int64_t, int64_t);
}

namespace {

alignas(8) uint64_t g_st[11];
CUpti_SubscriberHandle g_sub = nullptr;
void (*g_host_arm)() = nullptr;
void (*g_host_disarm)() = nullptr;
uint64_t (*g_host_hits)(int) = nullptr;

#define RT(id, fam) 0, CUPTI_RUNTIME_TRACE_CBID_##id, fam
#define DR(id, fam) 1, CUPTI_DRIVER_TRACE_CBID_##id, fam
/* Entries are (domain class, header-defined callback id, family); ad_cgl_record reads them as u32 words. */
const uint32_t k_tab[] = {
    RT(cudaMalloc_v3020, 0), RT(cudaMallocPitch_v3020, 0), RT(cudaMalloc3D_v3020, 0),
    RT(cudaMallocArray_v3020, 0), RT(cudaMalloc3DArray_v3020, 0), RT(cudaMallocMipmappedArray_v5000, 0),
    RT(cudaMallocManaged_v6000, 0), RT(cudaFree_v3020, 1), RT(cudaFreeArray_v3020, 1),
    RT(cudaFreeMipmappedArray_v5000, 1), RT(cudaHostAlloc_v3020, 2), RT(cudaMallocHost_v3020, 2),
    RT(cudaFreeHost_v3020, 3), RT(cudaMallocAsync_v11020, 4), RT(cudaMallocFromPoolAsync_v11020, 4),
    RT(cudaFreeAsync_v11020, 5), DR(cuMemAlloc_v2, 6), DR(cuMemAllocPitch_v2, 6),
    DR(cuMemAllocManaged, 6), DR(cuMemAllocHost_v2, 6), DR(cuMemHostAlloc, 6),
    DR(cuArrayCreate_v2, 6), DR(cuArray3DCreate_v2, 6), DR(cuMipmappedArrayCreate, 6),
    DR(cuMemFree_v2, 7), DR(cuMemFreeHost, 7), DR(cuArrayDestroy, 7),
    DR(cuMipmappedArrayDestroy, 7), DR(cuMemAllocAsync, 8), DR(cuMemAllocFromPoolAsync, 8),
    DR(cuMemFreeAsync, 8), DR(cuMemCreate, 9), DR(cuMemMap, 9),
    DR(cuMemAddressReserve, 9), DR(cuMemRelease, 9), DR(cuMemUnmap, 9),
    DR(cuMemAddressFree, 9),
};
#undef RT
#undef DR

void CUPTIAPI cupti_cb(void *, CUpti_CallbackDomain dom, CUpti_CallbackId id, const void *data) {
    if (!ad_cgl_armed(g_st, sizeof g_st))
        return;
    if (static_cast<const CUpti_CallbackData *>(data)->callbackSite != CUPTI_API_ENTER)
        return;
    int64_t cls = dom == CUPTI_CB_DOMAIN_RUNTIME_API ? 0 : dom == CUPTI_CB_DOMAIN_DRIVER_API ? 1 : -1;
    if (cls >= 0)
        ad_cgl_record(g_st, sizeof g_st, k_tab, sizeof k_tab, cls, id);
}

}  // namespace

extern "C" {

/* Subscribes the runtime + driver API domains; 0 on success. A partial failure unsubscribes and clears g_sub. */
int32_t ad_cg_subscribe(void) {
    if (cuptiSubscribe(&g_sub, cupti_cb, nullptr) != CUPTI_SUCCESS) {
        g_sub = nullptr;
        return -1;
    }
    if (cuptiEnableDomain(1, g_sub, CUPTI_CB_DOMAIN_RUNTIME_API) == CUPTI_SUCCESS &&
        cuptiEnableDomain(1, g_sub, CUPTI_CB_DOMAIN_DRIVER_API) == CUPTI_SUCCESS)
        return 0;
    cuptiUnsubscribe(g_sub);
    g_sub = nullptr;
    return -1;
}

void ad_cg_unsubscribe(void) {
    if (g_sub)
        cuptiUnsubscribe(g_sub);
    g_sub = nullptr;
}

void ad_cg_arm(void) { ad_cgl_arm(g_st, sizeof g_st); }

void ad_cg_disarm(void) { ad_cgl_disarm(g_st, sizeof g_st); }

uint64_t ad_cg_hits(int fam) { return (uint64_t)ad_cgl_hits(g_st, sizeof g_st, fam); }

/* Resolves the LD_PRELOAD interposer API; 0 iff all three entry points are present. */
int32_t ad_cg_host_init(void) {
    g_host_arm = reinterpret_cast<void (*)()>(dlsym(RTLD_DEFAULT, "ad_host_alloc_guard_reset_and_arm"));
    g_host_disarm = reinterpret_cast<void (*)()>(dlsym(RTLD_DEFAULT, "ad_host_alloc_guard_disarm"));
    g_host_hits = reinterpret_cast<uint64_t (*)(int)>(dlsym(RTLD_DEFAULT, "ad_host_alloc_guard_hits"));
    return g_host_arm && g_host_disarm && g_host_hits ? 0 : -1;
}

void ad_cg_host_arm(void) { g_host_arm(); }

void ad_cg_host_disarm(void) { g_host_disarm(); }

uint64_t ad_cg_host_hits(int fam) { return g_host_hits(fam); }

}  // extern "C"
