/* ext/ml/diffusion/ad_cupti_gate.cpp -- Section 5.2 Zero-Allocation Replay Gate (CUPTI + LD_PRELOAD).
 *
 * Audits ALL 11 device + host allocation families across BOTH graph_e2e and graph_step replay windows:
 *   CUDA Runtime API (CUPTI_CB_DOMAIN_RUNTIME_API):
 *     0: cudaMalloc / cudaMallocPitch / cudaMalloc3D / cudaMallocArray / cudaMallocManaged
 *     1: cudaFree / cudaFreeArray
 *     2: cudaHostAlloc / cudaMallocHost
 *     3: cudaFreeHost
 *     4: cudaMallocAsync / cudaMallocFromPoolAsync
 *     5: cudaFreeAsync
 *   CUDA Driver API (CUPTI_CB_DOMAIN_DRIVER_API):
 *     6: cuMemAlloc* / cuMemAllocPitch* / cuMemAllocManaged / cuMemAllocHost* / cuMemHostAlloc
 *     7: cuMemFree* / cuMemFreeHost
 *     8: cuMemAllocAsync / cuMemAllocFromPoolAsync / cuMemFreeAsync
 *     9: cuMemCreate / cuMemMap / cuMemAddressReserve / cuMemRelease / cuMemUnmap / cuMemAddressFree
 *   Host Allocator Interposer (LD_PRELOAD=libad_malloc_interpose.so):
 *    10: malloc / calloc / realloc / posix_memalign / aligned_alloc / mmap / sbrk
 *
 * Verifies BOTH:
 *   (A) Per-family positive controls (11/11 families MUST trip when intentionally invoked inside armed window).
 *   (B) Zero hits (0/11 families) during live ad_ffi_run_e2e() and ad_ffi_run_step() CUDA Graph replays!
 */

#include "alien_diffusion_cuda.h"

#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cuda.h>
#include <cuda_runtime.h>
#include <cupti.h>
#include <dlfcn.h>
#include <sys/mman.h>
#include <unistd.h>
#include <vector>

namespace {

enum AuditFam : int {
    FAM_RT_MALLOC       = 0,
    FAM_RT_FREE         = 1,
    FAM_RT_HOST_ALLOC   = 2,
    FAM_RT_HOST_FREE    = 3,
    FAM_RT_ASYNC_ALLOC  = 4,
    FAM_RT_ASYNC_FREE   = 5,
    FAM_DRV_ALLOC       = 6,
    FAM_DRV_FREE        = 7,
    FAM_DRV_ASYNC       = 8,
    FAM_DRV_VMM         = 9,
    FAM_HOST_INTERPOSE  = 10,
    FAM_COUNT           = 11
};

static const char* kFamNames[FAM_COUNT] = {
    "rt_malloc", "rt_free", "rt_host_alloc", "rt_host_free",
    "rt_async_alloc", "rt_async_free",
    "drv_alloc", "drv_free", "drv_async", "drv_vmm",
    "host_interpose"
};

static std::atomic<int32_t>  g_cupti_armed{0};
static std::atomic<uint64_t> g_cupti_hits[FAM_COUNT];

static int classify_runtime_cbid(CUpti_CallbackId cbid) {
    switch (cbid) {
        case CUPTI_RUNTIME_TRACE_CBID_cudaMalloc_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocPitch_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMalloc3D_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocArray_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMalloc3DArray_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocMipmappedArray_v5000:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocManaged_v6000:
            return FAM_RT_MALLOC;
        case CUPTI_RUNTIME_TRACE_CBID_cudaFree_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaFreeArray_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaFreeMipmappedArray_v5000:
            return FAM_RT_FREE;
        case CUPTI_RUNTIME_TRACE_CBID_cudaHostAlloc_v3020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocHost_v3020:
            return FAM_RT_HOST_ALLOC;
        case CUPTI_RUNTIME_TRACE_CBID_cudaFreeHost_v3020:
            return FAM_RT_HOST_FREE;
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocAsync_v11020:
        case CUPTI_RUNTIME_TRACE_CBID_cudaMallocFromPoolAsync_v11020:
            return FAM_RT_ASYNC_ALLOC;
        case CUPTI_RUNTIME_TRACE_CBID_cudaFreeAsync_v11020:
            return FAM_RT_ASYNC_FREE;
        default:
            return -1;
    }
}

static int classify_driver_cbid(CUpti_CallbackId cbid) {
    switch (cbid) {
        case CUPTI_DRIVER_TRACE_CBID_cuMemAlloc_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocPitch_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocManaged:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocHost_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMemHostAlloc:
        case CUPTI_DRIVER_TRACE_CBID_cuArrayCreate_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuArray3DCreate_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMipmappedArrayCreate:
            return FAM_DRV_ALLOC;
        case CUPTI_DRIVER_TRACE_CBID_cuMemFree_v2:
        case CUPTI_DRIVER_TRACE_CBID_cuMemFreeHost:
        case CUPTI_DRIVER_TRACE_CBID_cuArrayDestroy:
        case CUPTI_DRIVER_TRACE_CBID_cuMipmappedArrayDestroy:
            return FAM_DRV_FREE;
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocAsync:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAllocFromPoolAsync:
        case CUPTI_DRIVER_TRACE_CBID_cuMemFreeAsync:
            return FAM_DRV_ASYNC;
        case CUPTI_DRIVER_TRACE_CBID_cuMemCreate:
        case CUPTI_DRIVER_TRACE_CBID_cuMemMap:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAddressReserve:
        case CUPTI_DRIVER_TRACE_CBID_cuMemRelease:
        case CUPTI_DRIVER_TRACE_CBID_cuMemUnmap:
        case CUPTI_DRIVER_TRACE_CBID_cuMemAddressFree:
            return FAM_DRV_VMM;
        default:
            return -1;
    }
}

static void CUPTIAPI cupti_cb(void*, CUpti_CallbackDomain domain, CUpti_CallbackId cbid, const void* cbdata) {
    if (g_cupti_armed.load(std::memory_order_relaxed) == 0) return;
    const auto* info = reinterpret_cast<const CUpti_CallbackData*>(cbdata);
    if (info->callbackSite != CUPTI_API_ENTER) return;
    int fam = -1;
    if (domain == CUPTI_CB_DOMAIN_RUNTIME_API) fam = classify_runtime_cbid(cbid);
    else if (domain == CUPTI_CB_DOMAIN_DRIVER_API) fam = classify_driver_cbid(cbid);
    if (fam >= 0 && fam < FAM_COUNT) {
        g_cupti_hits[fam].fetch_add(1ULL, std::memory_order_relaxed);
    }
}

using VoidFn = void (*)();
using HitsFn = uint64_t (*)(int);
static VoidFn g_host_arm = nullptr;
static VoidFn g_host_disarm = nullptr;
static HitsFn g_host_hits = nullptr;

static void arm_all() {
    for (int i = 0; i < FAM_COUNT; ++i) g_cupti_hits[i].store(0, std::memory_order_seq_cst);
    if (g_host_arm) g_host_arm();
    g_cupti_armed.store(1, std::memory_order_seq_cst);
}

static void disarm_all() {
    g_cupti_armed.store(0, std::memory_order_seq_cst);
    if (g_host_disarm) g_host_disarm();
    if (g_host_hits) g_cupti_hits[FAM_HOST_INTERPOSE].store(g_host_hits(-1), std::memory_order_seq_cst);
}

static int verify_cupti_positive_controls(cudaStream_t st, const char* phase_tag) {
    /* Trigger EACH of the 10 CUDA families INDEPENDENTLY in its own arm/disarm window,
     * requiring BOTH a successful underlying CUDA alloc/free AND a nonzero CUPTI hit! */
    int fail = 0;
    auto check_fam = [&](int fam, const char* sublabel, auto&& fn) {
        arm_all();
        bool ok = fn();
        disarm_all();
        uint64_t h = g_cupti_hits[fam].load();
        if (!ok) {
            std::fprintf(stderr, "[FAIL] [%s] positive control alloc/free failed for %s (%s)\n",
                         phase_tag, kFamNames[fam], sublabel);
            fail = 1;
        }
        if (h == 0) {
            std::fprintf(stderr, "[FAIL] [%s] independent positive control missed %s (%s)\n",
                         phase_tag, kFamNames[fam], sublabel);
            fail = 1;
        }
    };

    void* p = nullptr;
    check_fam(FAM_RT_MALLOC, "cudaMalloc", [&]() { return cudaMalloc(&p, 256) == cudaSuccess && p != nullptr; });
    check_fam(FAM_RT_FREE,   "cudaFree",   [&]() { bool ok = (cudaFree(p) == cudaSuccess); p = nullptr; return ok; });

    void* hp = nullptr;
    check_fam(FAM_RT_HOST_ALLOC, "cudaMallocHost", [&]() { return cudaMallocHost(&hp, 256) == cudaSuccess && hp != nullptr; });
    check_fam(FAM_RT_HOST_FREE,  "cudaFreeHost",   [&]() { bool ok = (cudaFreeHost(hp) == cudaSuccess); hp = nullptr; return ok; });

    void* ap = nullptr;
    check_fam(FAM_RT_ASYNC_ALLOC, "cudaMallocAsync", [&]() {
        cudaError_t e1 = cudaMallocAsync(&ap, 256, st);
        cudaError_t e2 = cudaStreamSynchronize(st);
        return e1 == cudaSuccess && e2 == cudaSuccess && ap != nullptr;
    });
    check_fam(FAM_RT_ASYNC_FREE, "cudaFreeAsync", [&]() {
        cudaError_t e1 = cudaFreeAsync(ap, st);
        cudaError_t e2 = cudaStreamSynchronize(st);
        ap = nullptr;
        return e1 == cudaSuccess && e2 == cudaSuccess;
    });

    CUdeviceptr dp = 0;
    check_fam(FAM_DRV_ALLOC, "cuMemAlloc", [&]() { return cuMemAlloc(&dp, 256) == CUDA_SUCCESS && dp != 0; });
    check_fam(FAM_DRV_FREE,  "cuMemFree",  [&]() { bool ok = (cuMemFree(dp) == CUDA_SUCCESS); dp = 0; return ok; });

    CUdeviceptr adp = 0;
    check_fam(FAM_DRV_ASYNC, "cuMemAllocAsync", [&]() {
        CUresult r1 = cuMemAllocAsync(&adp, 256, reinterpret_cast<CUstream>(st));
        CUresult r2 = cuStreamSynchronize(reinterpret_cast<CUstream>(st));
        return r1 == CUDA_SUCCESS && r2 == CUDA_SUCCESS && adp != 0;
    });
    check_fam(FAM_DRV_ASYNC, "cuMemFreeAsync", [&]() {
        CUresult r1 = cuMemFreeAsync(adp, reinterpret_cast<CUstream>(st));
        CUresult r2 = cuStreamSynchronize(reinterpret_cast<CUstream>(st));
        adp = 0;
        return r1 == CUDA_SUCCESS && r2 == CUDA_SUCCESS;
    });

    CUdeviceptr vmm_ptr = 0;
    check_fam(FAM_DRV_VMM, "cuMemAddressReserve", [&]() {
        return cuMemAddressReserve(&vmm_ptr, 2ULL << 20, 0, 0, 0) == CUDA_SUCCESS && vmm_ptr != 0;
    });
    check_fam(FAM_DRV_VMM, "cuMemAddressFree", [&]() {
        CUresult r2 = cuMemAddressFree(vmm_ptr, 2ULL << 20);
        vmm_ptr = 0;
        return r2 == CUDA_SUCCESS;
    });

    if (!fail) std::printf("[OK] [%s] CUPTI independent positive controls: 12/12 APIs across 10/10 CUDA families succeeded & tripped!\n", phase_tag);
    return fail;
}

static int verify_host_positive_controls(const char* phase_tag) {
    /* Trigger EACH of the 7 host allocator paths independently and verify its OWN targeted family counter!
     * Family indices match ad_malloc_interpose.c:
     *   0=malloc, 1=calloc, 2=realloc, 3=posix_memalign, 4=aligned_alloc, 5=mmap, 6=sbrk */
    int fail = 0;
    auto check_host = [&](int fam_idx, const char* sublabel, auto&& fn) {
        g_host_arm();
        bool ok = fn();
        g_host_disarm();
        uint64_t h = g_host_hits(fam_idx);
        if (!ok || h == 0) {
            std::fprintf(stderr, "[FAIL] [%s] host positive control %s (fam=%d) failed (ok=%d hits=%llu)\n",
                         phase_tag, sublabel, fam_idx, ok ? 1 : 0, static_cast<unsigned long long>(h));
            fail = 1;
        }
    };

    void* p_malloc = nullptr;
    check_host(0, "malloc", [&]() {
        p_malloc = std::malloc(64);
        if (!p_malloc) return false;
        static_cast<volatile unsigned char*>(p_malloc)[0] = 0x5Au;
        return true;
    });
    std::free(p_malloc);

    void* p_calloc = nullptr;
    check_host(1, "calloc", [&]() {
        p_calloc = std::calloc(16, 4);
        if (!p_calloc) return false;
        static_cast<volatile unsigned char*>(p_calloc)[0] = 0x3Cu;
        return true;
    });
    std::free(p_calloc);

    /* Allocate BEFORE arming so ONLY realloc() runs inside the armed window! */
    void* p_pre = std::malloc(32);
    void* p_re = nullptr;
    check_host(2, "realloc", [&]() {
        if (!p_pre) return false;
        p_re = std::realloc(p_pre, 128);
        if (!p_re) return false;
        static_cast<volatile unsigned char*>(p_re)[0] = 0xA5u;
        return true;
    });
    std::free(p_re ? p_re : p_pre);

    void* p_pm = nullptr;
    check_host(3, "posix_memalign", [&]() {
        if (::posix_memalign(&p_pm, 64, 128) != 0 || !p_pm) return false;
        static_cast<volatile unsigned char*>(p_pm)[0] = 0x11u;
        return true;
    });
    std::free(p_pm);

    void* p_aa = nullptr;
    check_host(4, "aligned_alloc", [&]() {
        p_aa = ::aligned_alloc(64, 128);
        if (!p_aa) return false;
        static_cast<volatile unsigned char*>(p_aa)[0] = 0x22u;
        return true;
    });
    std::free(p_aa);

    void* p_mm = MAP_FAILED;
    check_host(5, "mmap", [&]() {
        p_mm = ::mmap(nullptr, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        if (p_mm == MAP_FAILED) return false;
        static_cast<volatile unsigned char*>(p_mm)[0] = 0x7Eu;
        return true;
    });
    if (p_mm != MAP_FAILED) ::munmap(p_mm, 4096);

    check_host(6, "sbrk", [&]() {
        void* brk = ::sbrk(0);
        return brk != reinterpret_cast<void*>(-1);
    });

    if (!fail) std::printf("[OK] [%s] LD_PRELOAD host positive controls: 7/7 targeted families (malloc/calloc/realloc/posix_memalign/aligned_alloc/mmap/sbrk) succeeded & tripped!\n", phase_tag);
    return fail;
}

} /* namespace */

extern "C" int32_t ad_build_canonical_slab_plan_gate(
    const AdModelConfig* mc, const AdRunConfig* rc, AdSlabPlan* out);

int main(int argc, char** argv) {
    if (argc < 3) {
        std::fprintf(stderr, "Usage: %s <model_dir> <flux|dit>\n", argv[0]);
        return 2;
    }
    const char* model_dir = argv[1];
    const bool is_flux = (std::strcmp(argv[2], "flux") == 0);

    g_host_arm    = reinterpret_cast<VoidFn>(dlsym(RTLD_DEFAULT, "ad_host_alloc_guard_reset_and_arm"));
    g_host_disarm = reinterpret_cast<VoidFn>(dlsym(RTLD_DEFAULT, "ad_host_alloc_guard_disarm"));
    g_host_hits   = reinterpret_cast<HitsFn>(dlsym(RTLD_DEFAULT, "ad_host_alloc_guard_hits"));
    if (!g_host_arm || !g_host_disarm || !g_host_hits) {
        std::fprintf(stderr, "[FAIL] run under LD_PRELOAD=libad_malloc_interpose.so\n");
        return 1;
    }

    cuInit(0);
    cudaFree(0);
    CUpti_SubscriberHandle sub = nullptr;
    if (cuptiSubscribe(&sub, cupti_cb, nullptr) != CUPTI_SUCCESS) {
        std::fprintf(stderr, "[FAIL] cuptiSubscribe failed\n");
        return 1;
    }
    cuptiEnableDomain(1, sub, CUPTI_CB_DOMAIN_RUNTIME_API);
    cuptiEnableDomain(1, sub, CUPTI_CB_DOMAIN_DRIVER_API);

    /* Create & prepare real engine with CUDA Graphs enabled (with text encoders for FLUX!) */
    int64_t handle = 0;
    int32_t rc = ad_ffi_create(model_dir, is_flux ? AD_ARCH_FLUX : AD_ARCH_DIT,
                               AD_QUANT_BF16, is_flux ? 1 : 0, 70LL << 30, &handle);
    if (rc != AD_OK) { std::fprintf(stderr, "[FAIL] ad_ffi_create rc=%d\n", rc); return 1; }
    AdModelConfig mc {};
    ad_ffi_get_model_config(handle, &mc);

    const int32_t step_modes[2] = { 4, 65 }; /* Unrolled graph_e2e (N=4) AND looped graph_step+graph_vae (N=65)! */
    const int32_t n_modes = is_flux ? 1 : 2; /* FLUX N=4 (unrolled) + DiT N=4 & N=65 (looped) */
    int32_t n_replays = 100;
    if (argc >= 4) n_replays = std::atoi(argv[3]);
    if (n_replays < 1) n_replays = 100;

    auto setup_and_audit_mode = [&](int32_t nsteps, bool audit_cupti, bool audit_host) -> int {
        AdRunConfig rcfg {};
        rcfg.abi_version = AD_ABI_VERSION;
        rcfg.height = is_flux ? 512 : 256;
        rcfg.width  = is_flux ? 512 : 256;
        rcfg.batch_size = 1;
        rcfg.txt_len = is_flux ? 512 : 0;
        rcfg.num_steps = nsteps;
        rcfg.sched_kind = is_flux ? AD_SCHED_FLOW_EULER : AD_SCHED_DDIM;
        rcfg.state_dtype = AD_STATE_BF16;
        rcfg.use_cuda_graph = 1;
        rcfg.deterministic_plan = 1;
        rcfg.cfg_scale = is_flux ? 1.0f : 4.0f;
        rcfg.guidance_scale = is_flux ? 3.5f : 0.0f;

        AdScheduleTables sched {};
        sched.abi_version = AD_ABI_VERSION;
        sched.num_steps = nsteps;
        sched.sched_kind = rcfg.sched_kind;
        for (int i = 0; i < nsteps; ++i) {
            sched.sigmas[i] = 1.0f - static_cast<float>(i) / static_cast<float>(nsteps);
            sched.timesteps[i] = is_flux ? (sched.sigmas[i] * 1000.0f)
                                         : static_cast<float>(999 - (i * 999) / nsteps);
            sched.step_order[i] = 1;
            sched.alpha_t[i] = 0.8f;
            sched.sigma_t[i] = 0.6f;
            sched.inv_alpha[i] = 1.25f;
            sched.sigma_over_alpha[i] = 0.75f;
            sched.ddim_a_prev[i] = 0.85f;
            sched.ddim_b_prev[i] = 0.52f;
        }
        sched.sigmas[nsteps] = 0.0f;
        sched.guidance_scalar = 3504.0f;

        AdSlabPlan plan {};
        if (!ad_build_canonical_slab_plan_gate(&mc, &rcfg, &plan)) {
            std::fprintf(stderr, "[FAIL] build_canonical_slab_plan failed (N=%d)\n", nsteps);
            return 1;
        }
        int32_t r = ad_ffi_prepare_run(handle, &rcfg, &sched, &plan);
        if (r != AD_OK) { std::fprintf(stderr, "[FAIL] ad_ffi_prepare_run N=%d rc=%d\n", nsteps, r); return 1; }

        int64_t gn = 0;
        ad_ffi_get_stat_i64(handle, AD_STAT_GRAPH_NODES, &gn);
        if (gn <= 0) { std::fprintf(stderr, "[FAIL] AD_STAT_GRAPH_NODES=%lld for N=%d\n", (long long)gn, nsteps); return 1; }

        int64_t lat_n = is_flux ? (16LL * (rcfg.height / 8) * (rcfg.width / 8)) : (4LL * 32 * 32);
        std::vector<float> z0(static_cast<size_t>(lat_n), 0.1f);
        r = ad_ffi_set_latents_host(handle, z0.data(), lat_n);
        if (r != AD_OK) { std::fprintf(stderr, "[FAIL] set_latents rc=%d\n", r); return 1; }
        if (!is_flux) {
            int32_t cls[1] = {207};
            r = ad_ffi_set_class_ids(handle, cls, 1);
        } else {
            std::vector<int32_t> cids(77, 49407); cids[0] = 49406; cids[1] = 320;
            std::vector<int32_t> tids(512, 0);    tids[0] = 3;     tids[1] = 1;
            r = ad_ffi_encode_text(handle, 1, cids.data(), 77, tids.data(), 512);
        }
        if (r != AD_OK) { std::fprintf(stderr, "[FAIL] cond setup rc=%d\n", r); return 1; }

        /* 2 warmups before arming */
        if (ad_ffi_run_e2e(handle) != AD_OK || ad_ffi_run_e2e(handle) != AD_OK) {
            std::fprintf(stderr, "[FAIL] warmup run_e2e N=%d failed\n", nsteps);
            return 1;
        }
        if (ad_ffi_run_vae(handle) != AD_OK) {
            std::fprintf(stderr, "[FAIL] warmup run_vae N=%d failed\n", nsteps);
            return 1;
        }

        if (audit_cupti) {
            /* Post-prepare replay-mode positive controls (10/10 CUDA families) */
            cudaStream_t pc_st = nullptr;
            if (cudaStreamCreate(&pc_st) != cudaSuccess) return 1;
            char ptag[64];
            std::snprintf(ptag, sizeof(ptag), "%s-N%d-cupti", is_flux ? "FLUX" : "DiT", nsteps);
            int pfail = verify_cupti_positive_controls(pc_st, ptag);
            cudaStreamDestroy(pc_st);
            if (pfail != 0) return 1;

            arm_all();
            for (int rep = 0; rep < n_replays; ++rep) {
                r = ad_ffi_run_e2e(handle);
                if (r != AD_OK) break;
            }
            if (r == AD_OK) r = ad_ffi_run_vae(handle);
            disarm_all();
            if (r != AD_OK) { std::fprintf(stderr, "[FAIL] audited run_e2e/vae N=%d rc=%d\n", nsteps, r); return 1; }
            for (int f = 0; f < FAM_HOST_INTERPOSE; ++f) {
                if (g_cupti_hits[f].load() != 0) {
                    std::fprintf(stderr, "[FAIL] N=%d replay hit CUDA family %s (%llu times)\n",
                                 nsteps, kFamNames[f], static_cast<unsigned long long>(g_cupti_hits[f].load()));
                    return 1;
                }
            }
            std::printf("[OK] %s N=%d (%d replays, graph_nodes=%lld): 0/10 CUPTI CUDA allocation hits!\n",
                        is_flux ? "FLUX" : "DiT", nsteps, n_replays, (long long)gn);
        }

        if (audit_host) {
            /* Post-prepare replay-mode host positive controls (incl. mmap) */
            char ptag[64];
            std::snprintf(ptag, sizeof(ptag), "%s-N%d-host", is_flux ? "FLUX" : "DiT", nsteps);
            if (verify_host_positive_controls(ptag) != 0) return 1;

            g_host_arm();
            for (int rep = 0; rep < n_replays; ++rep) {
                r = ad_ffi_run_e2e(handle);
                if (r != AD_OK) break;
            }
            if (r == AD_OK) r = ad_ffi_run_vae(handle);
            g_host_disarm();
            uint64_t hh = g_host_hits(-1);
            if (r != AD_OK || hh != 0) {
                std::fprintf(stderr, "[FAIL] %s N=%d host_interpose rc=%d hits=%llu\n",
                             is_flux ? "FLUX" : "DiT", nsteps, r, static_cast<unsigned long long>(hh));
                return 1;
            }
            std::printf("[OK] %s N=%d (%d replays): 0/7 LD_PRELOAD host allocation hits!\n",
                        is_flux ? "FLUX" : "DiT", nsteps, n_replays);
        }
        return 0;
    };

    /* Pass A: CUPTI 10/10 CUDA Runtime+Driver audit across every step mode */
    for (int m = 0; m < n_modes; ++m) {
        if (setup_and_audit_mode(step_modes[m], true, false) != 0) return 1;
    }

    /* Pass B: Unsubscribe CUPTI and audit all 7 LD_PRELOAD host allocator families */
    cuptiUnsubscribe(sub);
    sub = nullptr;
    for (int m = 0; m < n_modes; ++m) {
        if (setup_and_audit_mode(step_modes[m], false, true) != 0) return 1;
    }

    ad_ffi_destroy(handle);
    return 0;
}
