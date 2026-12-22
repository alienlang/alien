/* Thin CUPTI/LD_PRELOAD shim for the Pure-Alien zero-allocation replay gate (ad_cupti_gate.aln). CUPTI callback ids
 * are header-defined enums and the subscriber callback runs on CUDA driver threads, so classification + counters stay
 * C++; all audit orchestration (11 families, positive controls, replays) lives in ad_cupti_gate.aln. CUDA families:
 * 0 rt_malloc 1 rt_free 2 rt_host_alloc 3 rt_host_free 4 rt_async_alloc 5 rt_async_free
 * 6 drv_alloc 7 drv_free 8 drv_async 9 drv_vmm. */
#include <atomic>
#include <cstdint>
#include <cupti.h>
#include <dlfcn.h>

namespace {

std::atomic<int32_t> g_armed{0};
std::atomic<uint64_t> g_hits[10];
CUpti_SubscriberHandle g_sub = nullptr;
void (*g_host_arm)() = nullptr;
void (*g_host_disarm)() = nullptr;
uint64_t (*g_host_hits)(int) = nullptr;

int rt_fam(CUpti_CallbackId id) {
    switch (id) {
        case CUPTI_RUNTIME_TRACE_CBID_cudaMalloc_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocPitch_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMalloc3D_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocArray_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMalloc3DArray_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocMipmappedArray_v5000:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocManaged_v6000:
            return 0;
        case CUPTI_RUNTIME_TRACE_CBID_cudaFree_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaFreeArray_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaFreeMipmappedArray_v5000:
            return 1;
        case CUPTI_RUNTIME_TRACE_CBID_cudaHostAlloc_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocHost_v3020:
            return 2;
        case CUPTI_RUNTIME_TRACE_CBID_cudaFreeHost_v3020:
            return 3;
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocAsync_v11020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocFromPoolAsync_v11020:
            return 4;
        case CUPTI_RUNTIME_TRACE_CBID_cudaFreeAsync_v11020:
            return 5;
        default:
            return -1;
    }
}

int drv_fam(CUpti_CallbackId id) {
    switch (id) {
        case CUPTI_DRIVER_TRACE_CBID_cuMemAlloc_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocPitch_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocManaged:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocHost_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMemHostAlloc:
        case CUPTI_DRIVER_TRACE_CBID_cuArrayCreate_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuArray3DCreate_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMipmappedArrayCreate:
            return 6;
        case CUPTI_DRIVER_TRACE_CBID_cuMemFree_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMemFreeHost:
        case CUPTI_DRIVER_TRACE_CBID_cuArrayDestroy:
        case CUPTI_DRIVER_TRACE_CBID_cuMipmappedArrayDestroy:
            return 7;
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocAsync:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocFromPoolAsync:
        case CUPTI_DRIVER_TRACE_CBID_cuMemFreeAsync:
            return 8;
        case CUPTI_DRIVER_TRACE_CBID_cuMemCreate:
        case CUPTI_DRIVER_TRACE_CBID_cuMemMap:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAddressReserve:
        case CUPTI_DRIVER_TRACE_CBID_cuMemRelease:
        case CUPTI_DRIVER_TRACE_CBID_cuMemUnmap:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAddressFree:
            return 9;
        default:
            return -1;
    }
}

void CUPTIAPI cupti_cb(void *, CUpti_CallbackDomain dom, CUpti_CallbackId id, const void *data) {
    if (g_armed.load(std::memory_order_relaxed) == 0)
        return;
    if (static_cast<const CUpti_CallbackData *>(data)->callbackSite != CUPTI_API_ENTER)
        return;
    int f = -1;
    if (dom == CUPTI_CB_DOMAIN_RUNTIME_API)
        f = rt_fam(id);
    else if (dom == CUPTI_CB_DOMAIN_DRIVER_API)
        f = drv_fam(id);
    if (f >= 0)
        g_hits[f].fetch_add(1ULL, std::memory_order_relaxed);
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

void ad_cg_arm(void) {
    for (auto &h : g_hits)
        h.store(0, std::memory_order_seq_cst);
    g_armed.store(1, std::memory_order_seq_cst);
}

void ad_cg_disarm(void) { g_armed.store(0, std::memory_order_seq_cst); }

uint64_t ad_cg_hits(int fam) { return fam >= 0 && fam < 10 ? g_hits[fam].load() : 0; }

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
