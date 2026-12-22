/* -------------------------------------------------------------------------
 * Zero-dependency Vulkan 1.1 compute backend implementation for Alien-ML
 * (see rt_vulkan_ops.h). Pure handle-table, extension/queue/memory/limit,
 * buffer-sizing, transfer-validation, info-packing, and 15-kernel dispatch
 * planning live in freestanding Typed Alien-S (ext/ml/kernels/vulkan_spirv_leaves.aln).
 * Builds cleanly with: cc -std=c11 -O2 -Wall -Wextra -Werror -c rt_vulkan_ops.c
 * ------------------------------------------------------------------------- */
#if !defined(_WIN32) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#define RT_VULKAN_WANT_ABI 1
#include "rt_vulkan_ops.h"
#include "rt_vulkan_spirv.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define RT_VK_SLOT_BITS 12
#define RT_VK_MAX_SLOTS (1u << RT_VK_SLOT_BITS)
#define RT_VK_GEN_MASK  ((UINT64_C(1) << (60 - RT_VK_SLOT_BITS)) - 1u)
#define RT_VK_MIN_ALLOC 16u
#define RT_VK_MAX_PHYS 16u
#define RT_VK_MAX_QFAM 64u
#define RT_VK_MAX_EXTS 512u
#define RT_VK_FENCE_TIMEOUT_NS (UINT64_C(120) * UINT64_C(1000000000))

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
#define RT_VK_SA(cond, tag) _Static_assert((cond), #tag)
#else
#define RT_VK_SA(cond, tag) typedef char rt_vk_sa_##tag[(cond) ? 1 : -1]
#endif

typedef struct {
    VkBuffer buf; VkDeviceMemory mem;               /* +0, +8 */
    uint64_t logical_bytes, alloc_bytes, gen;       /* +16, +24, +32 */
    uint32_t flags, pad_;                           /* +40: bit0=in_use, bit1=retired */
    void *map; uint64_t pad2_;                      /* +48, +56 */
} RtVkSlot;

typedef struct {
    char loader_path[128];                           /* +0 */
    uint64_t active_handles, live_bytes, dispatches; /* +128..+144 */
    uint32_t lost, wait_failed;                      /* +152..+156 */
} RtVkMeta;

/* Compile-time ABI pins shared with ext/ml/kernels/vulkan_spirv_leaves.aln. */
RT_VK_SA(RT_VK_MIN_ALLOC == 16u && RT_VK_MAX_SLOTS == 4096u && RT_VK_GEN_MASK == UINT64_C(0xFFFFFFFFFFFF) && VK_API_VERSION_1_1 == 4198400u &&
         RT_SPV_MAX_PC_WORDS == 10u && RT_SPV_TILE == 16u && sizeof(bool) == 1u && RT_VULKAN_ERR_INVALID_ARG == -2 &&
         RT_VULKAN_ERR_OOM == -3 && RT_VULKAN_ERR_BAD_HANDLE == -6 && RT_VULKAN_ERR_OVERFLOW == -7, vk_consts);
RT_VK_SA(sizeof(RtVkSlot) == 64u && offsetof(RtVkSlot, buf) == 0u && offsetof(RtVkSlot, logical_bytes) == 16u &&
         offsetof(RtVkSlot, alloc_bytes) == 24u && offsetof(RtVkSlot, gen) == 32u && offsetof(RtVkSlot, flags) == 40u &&
         sizeof(RtVkMeta) == 160u && offsetof(RtVkMeta, active_handles) == 128u && offsetof(RtVkMeta, live_bytes) == 136u &&
         offsetof(RtVkMeta, dispatches) == 144u && offsetof(RtVkMeta, lost) == 152u, vk_ctx_layouts);
RT_VK_SA(sizeof(VkExtensionProperties) == 260u && offsetof(VkExtensionProperties, extensionName) == 0u &&
         VK_MAX_EXTENSION_NAME_SIZE == 256u && sizeof(VkQueueFamilyProperties) == 24u &&
         offsetof(VkQueueFamilyProperties, queueFlags) == 0u && offsetof(VkQueueFamilyProperties, queueCount) == 4u &&
         VK_QUEUE_COMPUTE_BIT == 2u && offsetof(VkPhysicalDeviceMemoryProperties, memoryTypeCount) == 0u &&
         offsetof(VkPhysicalDeviceMemoryProperties, memoryTypes) == 4u && sizeof(VkMemoryType) == 8u &&
         offsetof(VkMemoryType, propertyFlags) == 0u && VK_MAX_MEMORY_TYPES == 32u &&
         VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT == 2u && VK_MEMORY_PROPERTY_HOST_COHERENT_BIT == 4u &&
         VK_MEMORY_PROPERTY_HOST_CACHED_BIT == 8u, vk_enum_layouts);
RT_VK_SA(offsetof(VkPhysicalDeviceLimits, maxPushConstantsSize) == 32u &&
         offsetof(VkPhysicalDeviceLimits, maxMemoryAllocationCount) == 36u &&
         offsetof(VkPhysicalDeviceLimits, maxComputeSharedMemorySize) == 216u &&
         offsetof(VkPhysicalDeviceLimits, maxComputeWorkGroupCount) == 220u &&
         offsetof(VkPhysicalDeviceLimits, maxComputeWorkGroupInvocations) == 232u &&
         offsetof(VkPhysicalDeviceLimits, maxComputeWorkGroupSize) == 236u &&
         offsetof(VkPhysicalDeviceProperties, apiVersion) == 0u && offsetof(VkPhysicalDeviceProperties, vendorID) == 8u &&
         offsetof(VkPhysicalDeviceProperties, deviceID) == 12u && offsetof(VkPhysicalDeviceProperties, deviceType) == 16u &&
         offsetof(VkPhysicalDeviceProperties, deviceName) == 20u &&
         offsetof(VkPhysicalDeviceProperties, limits) + offsetof(VkPhysicalDeviceLimits, maxStorageBufferRange) == 324u &&
         sizeof(RtVulkanInfo) == 440u && offsetof(RtVulkanInfo, loader_path) == 256u &&
         offsetof(RtVulkanInfo, api_version) == 384u && offsetof(RtVulkanInfo, max_storage_buffer_range) == 400u &&
         offsetof(RtVulkanInfo, available) == 408u && offsetof(RtVulkanInfo, active_handles) == 416u &&
         offsetof(RtVulkanInfo, live_bytes) == 424u && offsetof(RtVulkanInfo, dispatches) == 432u, vk_info_layouts);

#ifdef RT_SPV_HAVE_GENERATED
/* Local freestanding Typed Alien-S leaf prototypes (ext/ml/kernels/vulkan_spirv_leaves.aln). */
extern int64_t spv_as_vk_dev_score(int64_t api_ver, int64_t dt, int64_t qf, int64_t mt);
extern int64_t spv_as_vk_has_ext(const uint8_t *exts, int64_t elen, int64_t n, const uint8_t *name, int64_t nlen);
extern int64_t spv_as_vk_compute_family(const uint8_t *qprops, int64_t qlen, int64_t nq);
extern int64_t spv_as_vk_pick_memory(const uint8_t *mp, int64_t mlen);
extern int64_t spv_as_vk_check_limits(const uint8_t *lim, int64_t llen, uint8_t *out_caps, int64_t olen);
extern int64_t spv_as_vk_buf_size(int64_t nbytes, int64_t max_range);
extern int64_t spv_as_vk_resolve(const uint8_t *slots, int64_t slen, int64_t handle);
extern int64_t spv_as_vk_alloc_slot_find(const uint8_t *bmp, int64_t blen, int64_t active, int64_t max_allocs);
extern int64_t spv_as_vk_alloc_commit(uint8_t *slots, int64_t slen, uint8_t *bmp, int64_t blen, int64_t idx);
extern int64_t spv_as_vk_free_slot(uint8_t *slots, int64_t slen, uint8_t *bmp, int64_t blen, int64_t handle, int64_t wait_failed);
extern int64_t spv_as_vk_pop_occupied(uint8_t *bmp, int64_t blen);
extern int64_t spv_as_vk_validate_xfer(const uint8_t *slots, int64_t slen, int64_t handle, int64_t nbytes, int64_t has_ptr);
extern int64_t spv_as_vk_resolve_bufs(const uint8_t *slots, int64_t slen, uint8_t *req, int64_t rlen, int64_t nbufs_opt);
extern int64_t spv_as_vk_pack_info(uint8_t *out, int64_t olen, const uint8_t *props, int64_t plen, const uint8_t *meta, int64_t mlen);
#endif

/* Dynamically resolved Vulkan entry points (X-macro: one row per function). */
#define RT_VK_INSTANCE_FNS(X) \
    X(vkDestroyInstance) X(vkEnumeratePhysicalDevices) X(vkGetPhysicalDeviceProperties) \
    X(vkGetPhysicalDeviceQueueFamilyProperties) X(vkGetPhysicalDeviceMemoryProperties) \
    X(vkEnumerateDeviceExtensionProperties) X(vkCreateDevice) X(vkGetDeviceProcAddr)
#define RT_VK_DEVICE_FNS(X) \
    X(vkDestroyDevice) X(vkGetDeviceQueue) X(vkDeviceWaitIdle) X(vkCreateBuffer) X(vkDestroyBuffer) \
    X(vkGetBufferMemoryRequirements) X(vkAllocateMemory) X(vkFreeMemory) X(vkBindBufferMemory) \
    X(vkMapMemory) X(vkUnmapMemory) X(vkCreateShaderModule) X(vkDestroyShaderModule) \
    X(vkCreateDescriptorSetLayout) X(vkDestroyDescriptorSetLayout) X(vkCreatePipelineLayout) \
    X(vkDestroyPipelineLayout) X(vkCreateComputePipelines) X(vkDestroyPipeline) \
    X(vkCreateDescriptorPool) X(vkDestroyDescriptorPool) X(vkResetDescriptorPool) \
    X(vkAllocateDescriptorSets) X(vkUpdateDescriptorSets) X(vkCreateCommandPool) \
    X(vkDestroyCommandPool) X(vkAllocateCommandBuffers) X(vkBeginCommandBuffer) \
    X(vkEndCommandBuffer) X(vkResetCommandBuffer) X(vkCmdBindPipeline) X(vkCmdBindDescriptorSets) \
    X(vkCmdPushConstants) X(vkCmdDispatch) X(vkCmdPipelineBarrier) X(vkQueueSubmit) \
    X(vkCreateFence) X(vkDestroyFence) X(vkWaitForFences) X(vkResetFences)

typedef struct {
    PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr;
    PFN_vkEnumerateInstanceVersion vkEnumerateInstanceVersion;
    PFN_vkEnumerateInstanceExtensionProperties vkEnumerateInstanceExtensionProperties;
    PFN_vkCreateInstance vkCreateInstance;
#define RT_VK_DECL(name) PFN_##name name;
    RT_VK_INSTANCE_FNS(RT_VK_DECL)
    RT_VK_DEVICE_FNS(RT_VK_DECL)
#undef RT_VK_DECL
} RtVkFns;

struct RtVulkanCtx {
    void *dl; RtVkFns fn;
    VkInstance instance; VkPhysicalDevice phys; VkDevice device; VkQueue queue;
    uint32_t qfam, mem_type, max_allocs, group_cap[2];
    VkCommandPool cmd_pool; VkCommandBuffer cmd; VkFence fence; VkDescriptorPool desc_pool;
    VkDescriptorSetLayout dsl[RT_VULKAN_KERNEL_COUNT];
    VkPipelineLayout layout[RT_VULKAN_KERNEL_COUNT];
    VkPipeline pipe[RT_VULKAN_KERNEL_COUNT];
    RtVkSlot dummy; VkPhysicalDeviceProperties props; RtVkMeta meta; char last_err[256];
    RtVkSlot slots[RT_VK_MAX_SLOTS]; uint64_t slot_bmp[66];
};

static void rt_vk_copy_err(char *errbuf, size_t errsz, const char *msg) {
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg ? msg : "");
}
const char *rt_vulkan_kernel_name(int idx) { const RtSpvKernelInfo *ki = rt_spv_kernel_info(idx); return ki ? ki->name : NULL; }
RtVulkanStatus rt_vulkan_init(RtVulkanCtx **out_ctx, char *errbuf, size_t errsz) { return rt_vulkan_init_ex(out_ctx, NULL, errbuf, errsz); }
const char *rt_vulkan_last_error(const RtVulkanCtx *ctx) { return ctx ? ctx->last_err : "NULL Vulkan context"; }
uint64_t rt_vulkan_active_handles(const RtVulkanCtx *ctx) { return ctx ? ctx->meta.active_handles : 0; }

bool rt_vulkan_embed_ids_ok(const void *ids, uint32_t T, uint32_t V, RtVulkanIdKind kind) {
    if (T == 0u) return true;
    if (!ids) return false;
#ifdef RT_SPV_HAVE_GENERATED
    size_t es = (kind == RT_VULKAN_ID_I64) ? 8u : 4u, ib = 0u;
    if (__builtin_mul_overflow((size_t)T, es, &ib)) return false;
    return spv_as_vk_embed_ids_ok((const uint8_t *)ids, (int64_t)ib, (int64_t)T, (int64_t)V, (int64_t)kind) != 0;
#else
    const uint8_t *p = (const uint8_t *)ids;
    for (uint32_t i = 0; i < T; ++i) {
        if (kind == RT_VULKAN_ID_I64) { int64_t v = 0; memcpy(&v, p + (size_t)i * 8u, 8u); if (v < 0 || v >= (int64_t)V) return false; }
        else if (kind == RT_VULKAN_ID_I32) { int32_t v = 0; memcpy(&v, p + (size_t)i * 4u, 4u); if (v < 0 || (uint32_t)v >= V) return false; }
        else { uint32_t v = 0; memcpy(&v, p + (size_t)i * 4u, 4u); if (v >= V) return false; }
    }
    return true;
#endif
}

#ifdef RT_SPV_HAVE_GENERATED

static RtVulkanStatus rt_vk_fail(RtVulkanCtx *ctx, const char *msg, VkResult vr, RtVulkanStatus st) {
    if (ctx) {
        if (vr != VK_SUCCESS) snprintf(ctx->last_err, sizeof(ctx->last_err), "%s (VkResult %d)", msg ? msg : "", (int)vr);
        else snprintf(ctx->last_err, sizeof(ctx->last_err), "%s", msg ? msg : "");
    }
    return st;
}

#define RT_VK_LOAD_DLSYM(dst, ptr) do { void *rt_vk_p_ = (ptr); memcpy(&(dst), &rt_vk_p_, sizeof(dst)); } while (0)
#define RT_VK_LOAD_SYM(dst, fnptr) ((dst) = (__typeof__(dst))(fnptr))
#define RT_VK_CHK(vr, dst, nv, msg, st) do { VkResult rt_vk_r_ = (vr); if (rt_vk_r_ != VK_SUCCESS) { (dst) = (nv); return rt_vk_fail(ctx, (msg), rt_vk_r_, (st)); } } while (0)

/* ------------------------------------------------------------------------- */
/* Thin Vulkan loader, instance, device, and pipeline host wrappers          */
/* ------------------------------------------------------------------------- */

static RtVulkanStatus rt_vk_open_loader(RtVulkanCtx *ctx, const char *path) {
#if defined(__ANDROID__)
    static const char *const probe[] = { "libvulkan.so" };
    static const char *const miss = "Vulkan loader not found (libvulkan.so)";
#elif defined(__APPLE__)
    static const char *const probe[] = { "libvulkan.1.dylib", "libMoltenVK.dylib" };
    static const char *const miss = "Vulkan loader not found (libvulkan.1.dylib / libMoltenVK.dylib)";
#else
    static const char *const probe[] = { "libvulkan.so.1", "libvulkan.so", "libMoltenVK.dylib" };
    static const char *const miss = "Vulkan loader not found (libvulkan.so.1 / libvulkan.so / libMoltenVK.dylib)";
#endif
    size_t n = path ? 1u : sizeof(probe) / sizeof(probe[0]);
    for (size_t i = 0; i < n && !ctx->dl; ++i) {
        const char *p = path ? path : probe[i];
        ctx->dl = dlopen(p, RTLD_NOW | RTLD_LOCAL);
        if (ctx->dl) snprintf(ctx->meta.loader_path, sizeof(ctx->meta.loader_path), "%s", p);
    }
    if (!ctx->dl) return rt_vk_fail(ctx, miss, VK_SUCCESS, RT_VULKAN_ERR_UNAVAILABLE);
    RT_VK_LOAD_DLSYM(ctx->fn.vkGetInstanceProcAddr, dlsym(ctx->dl, "vkGetInstanceProcAddr"));
    if (!ctx->fn.vkGetInstanceProcAddr)
        return rt_vk_fail(ctx, "vkGetInstanceProcAddr missing from Vulkan loader", VK_SUCCESS, RT_VULKAN_ERR_UNAVAILABLE);
    RT_VK_LOAD_SYM(ctx->fn.vkCreateInstance, ctx->fn.vkGetInstanceProcAddr(NULL, "vkCreateInstance"));
    RT_VK_LOAD_SYM(ctx->fn.vkEnumerateInstanceVersion, ctx->fn.vkGetInstanceProcAddr(NULL, "vkEnumerateInstanceVersion"));
    RT_VK_LOAD_SYM(ctx->fn.vkEnumerateInstanceExtensionProperties,
                   ctx->fn.vkGetInstanceProcAddr(NULL, "vkEnumerateInstanceExtensionProperties"));
    uint32_t ver = 0;
    if (!ctx->fn.vkCreateInstance || !ctx->fn.vkEnumerateInstanceVersion ||
        ctx->fn.vkEnumerateInstanceVersion(&ver) != VK_SUCCESS || ver < VK_API_VERSION_1_1)
        return rt_vk_fail(ctx, "Vulkan 1.1 loader required", VK_SUCCESS, RT_VULKAN_ERR_UNAVAILABLE);
    return RT_VULKAN_OK;
}

static RtVulkanStatus rt_vk_probe_ext(RtVulkanCtx *ctx, VkPhysicalDevice pd, const char *name, bool *out_found) {
    *out_found = false;
    VkExtensionProperties *ext = (VkExtensionProperties *)calloc(RT_VK_MAX_EXTS, sizeof(VkExtensionProperties));
    if (!ext) return RT_VULKAN_ERR_OOM;
    uint32_t n_ext = RT_VK_MAX_EXTS;
    VkResult er = pd ? ctx->fn.vkEnumerateDeviceExtensionProperties(pd, NULL, &n_ext, ext)
                     : (ctx->fn.vkEnumerateInstanceExtensionProperties
                            ? ctx->fn.vkEnumerateInstanceExtensionProperties(NULL, &n_ext, ext) : VK_ERROR_DEVICE_LOST);
    if (n_ext > RT_VK_MAX_EXTS) n_ext = RT_VK_MAX_EXTS;
    if (er == VK_SUCCESS || er == VK_INCOMPLETE)
        *out_found = spv_as_vk_has_ext((const uint8_t *)ext, (int64_t)(RT_VK_MAX_EXTS * sizeof(*ext)),
                                       (int64_t)n_ext, (const uint8_t *)name, (int64_t)strlen(name)) != 0;
    free(ext);
    return RT_VULKAN_OK;
}

static RtVulkanStatus rt_vk_create_instance(RtVulkanCtx *ctx) {
    static const char *const portability = "VK_KHR_portability_enumeration";
    bool port = false;
    RtVulkanStatus st = rt_vk_probe_ext(ctx, NULL, portability, &port);
    if (st != RT_VULKAN_OK) return st;
    VkApplicationInfo app = { .sType = VK_STRUCTURE_TYPE_APPLICATION_INFO, .pApplicationName = "alien-ml",
                              .pEngineName = "alien-ml-vulkan", .apiVersion = VK_API_VERSION_1_1 };
    VkInstanceCreateInfo ci = { .sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO, .pApplicationInfo = &app,
                                .flags = port ? VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR : 0u,
                                .enabledExtensionCount = port ? 1u : 0u, .ppEnabledExtensionNames = port ? &portability : NULL };
    RT_VK_CHK(ctx->fn.vkCreateInstance(&ci, NULL, &ctx->instance), ctx->instance, NULL, "vkCreateInstance failed", RT_VULKAN_ERR_UNAVAILABLE);
#define RT_VK_LOAD_INST(name) RT_VK_LOAD_SYM(ctx->fn.name, ctx->fn.vkGetInstanceProcAddr(ctx->instance, #name)); \
    if (!ctx->fn.name) return rt_vk_fail(ctx, "missing instance entry point " #name, VK_SUCCESS, RT_VULKAN_ERR_UNAVAILABLE);
    RT_VK_INSTANCE_FNS(RT_VK_LOAD_INST)
#undef RT_VK_LOAD_INST
    return RT_VULKAN_OK;
}

static RtVulkanStatus rt_vk_pick_device(RtVulkanCtx *ctx) {
    VkPhysicalDevice pds[RT_VK_MAX_PHYS];
    uint32_t n = RT_VK_MAX_PHYS;
    VkResult vr = ctx->fn.vkEnumeratePhysicalDevices(ctx->instance, &n, pds);
    if ((vr != VK_SUCCESS && vr != VK_INCOMPLETE) || n == 0)
        return rt_vk_fail(ctx, "no Vulkan physical device", vr, RT_VULKAN_ERR_UNAVAILABLE);
    int64_t best_rank = 0;
    for (uint32_t i = 0; i < n && i < RT_VK_MAX_PHYS; ++i) {
        VkPhysicalDeviceProperties pr = {0}; VkQueueFamilyProperties q[RT_VK_MAX_QFAM];
        VkPhysicalDeviceMemoryProperties mp = {0}; uint32_t nq = 0;
        ctx->fn.vkGetPhysicalDeviceProperties(pds[i], &pr);
        ctx->fn.vkGetPhysicalDeviceQueueFamilyProperties(pds[i], &nq, NULL);
        if (nq > RT_VK_MAX_QFAM) nq = RT_VK_MAX_QFAM;
        ctx->fn.vkGetPhysicalDeviceQueueFamilyProperties(pds[i], &nq, q);
        if (nq > RT_VK_MAX_QFAM) nq = RT_VK_MAX_QFAM;
        ctx->fn.vkGetPhysicalDeviceMemoryProperties(pds[i], &mp);
        uint32_t qf = (uint32_t)spv_as_vk_compute_family((const uint8_t *)q, (int64_t)sizeof(q), (int64_t)nq);
        uint32_t mt = (uint32_t)spv_as_vk_pick_memory((const uint8_t *)&mp, (int64_t)sizeof(mp));
        int64_t rank = spv_as_vk_dev_score((int64_t)pr.apiVersion, (int64_t)pr.deviceType, (int64_t)qf, (int64_t)mt);
        if (rank > best_rank) { best_rank = rank; ctx->phys = pds[i]; ctx->qfam = qf; ctx->mem_type = mt; ctx->props = pr; }
    }
    if (!ctx->phys)
        return rt_vk_fail(ctx, "no Vulkan 1.1 device with a compute queue and host-coherent memory", VK_SUCCESS, RT_VULKAN_ERR_UNAVAILABLE);
    ctx->props.deviceName[VK_MAX_PHYSICAL_DEVICE_NAME_SIZE - 1] = '\0';
    uint32_t caps[3] = {0};
    int64_t ok = spv_as_vk_check_limits((const uint8_t *)&ctx->props.limits, (int64_t)sizeof(ctx->props.limits),
                                        (uint8_t *)caps, (int64_t)sizeof(caps));
    ctx->max_allocs = caps[0]; ctx->group_cap[0] = caps[1]; ctx->group_cap[1] = caps[2];
    return ok ? RT_VULKAN_OK
              : rt_vk_fail(ctx, "Vulkan device compute limits below the 256-invocation / 2 KiB shared minimum", VK_SUCCESS, RT_VULKAN_ERR_UNAVAILABLE);
}

static RtVulkanStatus rt_vk_create_device(RtVulkanCtx *ctx) {
    static const char *const subset = "VK_KHR_portability_subset";
    bool need_subset = false;
    RtVulkanStatus st = rt_vk_probe_ext(ctx, ctx->phys, subset, &need_subset);
    if (st != RT_VULKAN_OK) return st;
    float prio = 1.0f;
    VkDeviceQueueCreateInfo qi = { .sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO, .queueFamilyIndex = ctx->qfam,
                                   .queueCount = 1u, .pQueuePriorities = &prio };
    VkDeviceCreateInfo di = { .sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO, .queueCreateInfoCount = 1u, .pQueueCreateInfos = &qi,
                              .enabledExtensionCount = need_subset ? 1u : 0u, .ppEnabledExtensionNames = need_subset ? &subset : NULL };
    RT_VK_CHK(ctx->fn.vkCreateDevice(ctx->phys, &di, NULL, &ctx->device), ctx->device, NULL, "vkCreateDevice failed", RT_VULKAN_ERR_UNAVAILABLE);
#define RT_VK_LOAD_DEV(name) RT_VK_LOAD_SYM(ctx->fn.name, ctx->fn.vkGetDeviceProcAddr(ctx->device, #name)); \
    if (!ctx->fn.name) return rt_vk_fail(ctx, "missing device entry point " #name, VK_SUCCESS, RT_VULKAN_ERR_UNAVAILABLE);
    RT_VK_DEVICE_FNS(RT_VK_LOAD_DEV)
#undef RT_VK_LOAD_DEV
    ctx->fn.vkGetDeviceQueue(ctx->device, ctx->qfam, 0, &ctx->queue);
    if (!ctx->queue) return RT_VULKAN_ERR_UNAVAILABLE;
    VkCommandPoolCreateInfo pci = { .sType = VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO,
                                    .flags = VK_COMMAND_POOL_CREATE_RESET_COMMAND_BUFFER_BIT, .queueFamilyIndex = ctx->qfam };
    RT_VK_CHK(ctx->fn.vkCreateCommandPool(ctx->device, &pci, NULL, &ctx->cmd_pool), ctx->cmd_pool, VK_NULL_HANDLE, "vkCreateCommandPool failed", RT_VULKAN_ERR_OOM);
    VkCommandBufferAllocateInfo cai = { .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO, .commandPool = ctx->cmd_pool,
                                        .level = VK_COMMAND_BUFFER_LEVEL_PRIMARY, .commandBufferCount = 1u };
    RT_VK_CHK(ctx->fn.vkAllocateCommandBuffers(ctx->device, &cai, &ctx->cmd), ctx->cmd, NULL, "vkAllocateCommandBuffers failed", RT_VULKAN_ERR_OOM);
    VkFenceCreateInfo fci = { .sType = VK_STRUCTURE_TYPE_FENCE_CREATE_INFO };
    RT_VK_CHK(ctx->fn.vkCreateFence(ctx->device, &fci, NULL, &ctx->fence), ctx->fence, VK_NULL_HANDLE, "vkCreateFence failed", RT_VULKAN_ERR_OOM);
    VkDescriptorPoolSize ps = { VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 4u };
    VkDescriptorPoolCreateInfo dpi = { .sType = VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO, .maxSets = 1u, .poolSizeCount = 1u, .pPoolSizes = &ps };
    RT_VK_CHK(ctx->fn.vkCreateDescriptorPool(ctx->device, &dpi, NULL, &ctx->desc_pool), ctx->desc_pool, VK_NULL_HANDLE, "vkCreateDescriptorPool failed", RT_VULKAN_ERR_OOM);
    return RT_VULKAN_OK;
}

static RtVulkanStatus rt_vk_build_kernel(RtVulkanCtx *ctx, int k) {
    const RtSpvKernelInfo *ki = rt_spv_kernel_info(k);
    VkDescriptorSetLayoutBinding binds[4] = {0};
    for (uint32_t i = 0; i < ki->nbind; ++i)
        binds[i] = (VkDescriptorSetLayoutBinding){ .binding = i, .descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER,
                                                   .descriptorCount = 1u, .stageFlags = VK_SHADER_STAGE_COMPUTE_BIT };
    VkDescriptorSetLayoutCreateInfo li = { .sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO, .bindingCount = ki->nbind, .pBindings = binds };
    RT_VK_CHK(ctx->fn.vkCreateDescriptorSetLayout(ctx->device, &li, NULL, &ctx->dsl[k]), ctx->dsl[k], VK_NULL_HANDLE, "vkCreateDescriptorSetLayout failed", RT_VULKAN_ERR_COMPILE);
    VkPushConstantRange pcr = { VK_SHADER_STAGE_COMPUTE_BIT, 0u, ki->pc_words * 4u };
    VkPipelineLayoutCreateInfo pli = { .sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO, .setLayoutCount = 1u,
                                       .pSetLayouts = &ctx->dsl[k], .pushConstantRangeCount = 1u, .pPushConstantRanges = &pcr };
    RT_VK_CHK(ctx->fn.vkCreatePipelineLayout(ctx->device, &pli, NULL, &ctx->layout[k]), ctx->layout[k], VK_NULL_HANDLE, "vkCreatePipelineLayout failed", RT_VULKAN_ERR_COMPILE);
    RtSpvModule m; char verr[160];
    if (!rt_spv_emit_kernel(k, &m)) return rt_vk_fail(ctx, "SPIR-V emission out of memory", VK_SUCCESS, RT_VULKAN_ERR_OOM);
    if (rt_spv_verify(m.words, m.nwords, verr, sizeof(verr)) != 0) { rt_spv_module_free(&m); return rt_vk_fail(ctx, verr, VK_SUCCESS, RT_VULKAN_ERR_COMPILE); }
    VkShaderModuleCreateInfo smi = { .sType = VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO, .codeSize = m.nwords * sizeof(uint32_t), .pCode = m.words };
    VkShaderModule sm = VK_NULL_HANDLE;
    VkResult vr = ctx->fn.vkCreateShaderModule(ctx->device, &smi, NULL, &sm);
    rt_spv_module_free(&m);
    if (vr != VK_SUCCESS) return rt_vk_fail(ctx, "vkCreateShaderModule failed", vr, RT_VULKAN_ERR_COMPILE);
    VkComputePipelineCreateInfo cpi = {
        .sType = VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO,
        .stage = { .sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_COMPUTE_BIT, .module = sm, .pName = "main" },
        .layout = ctx->layout[k], .basePipelineIndex = -1
    };
    vr = ctx->fn.vkCreateComputePipelines(ctx->device, VK_NULL_HANDLE, 1u, &cpi, NULL, &ctx->pipe[k]);
    ctx->fn.vkDestroyShaderModule(ctx->device, sm, NULL);
    RT_VK_CHK(vr, ctx->pipe[k], VK_NULL_HANDLE, "vkCreateComputePipelines failed", RT_VULKAN_ERR_COMPILE);
    return RT_VULKAN_OK;
}

/* ------------------------------------------------------------------------- */
/* Buffers and lifecycle                                                     */
/* ------------------------------------------------------------------------- */

static void rt_vk_release_slot(RtVulkanCtx *ctx, RtVkSlot *s) {
    if (s->map && ctx->device) ctx->fn.vkUnmapMemory(ctx->device, s->mem);
    if (s->buf && ctx->device) ctx->fn.vkDestroyBuffer(ctx->device, s->buf, NULL);
    if (s->mem && ctx->device) ctx->fn.vkFreeMemory(ctx->device, s->mem, NULL);
    s->map = NULL; s->buf = VK_NULL_HANDLE; s->mem = VK_NULL_HANDLE; s->logical_bytes = s->alloc_bytes = 0; s->flags = 0;
}

static RtVulkanStatus rt_vk_make_buffer(RtVulkanCtx *ctx, size_t nbytes, RtVkSlot *s) {
    int64_t sz = spv_as_vk_buf_size((int64_t)nbytes, (int64_t)ctx->props.limits.maxStorageBufferRange);
    if (sz < 0)
        return (sz == RT_VULKAN_ERR_OOM) ? rt_vk_fail(ctx, "requested Vulkan buffer exceeds maxStorageBufferRange", VK_SUCCESS, RT_VULKAN_ERR_OOM) : (RtVulkanStatus)sz;
    VkBufferCreateInfo bi = { .sType = VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO, .size = (uint64_t)sz,
                              .usage = VK_BUFFER_USAGE_STORAGE_BUFFER_BIT, .sharingMode = VK_SHARING_MODE_EXCLUSIVE };
    RT_VK_CHK(ctx->fn.vkCreateBuffer(ctx->device, &bi, NULL, &s->buf), s->buf, VK_NULL_HANDLE, "vkCreateBuffer failed", RT_VULKAN_ERR_OOM);
    VkMemoryRequirements req = {0};
    ctx->fn.vkGetBufferMemoryRequirements(ctx->device, s->buf, &req);
    if (!(req.memoryTypeBits & (1u << ctx->mem_type))) {
        rt_vk_release_slot(ctx, s); return rt_vk_fail(ctx, "host-coherent memory type not allowed for storage buffers", VK_SUCCESS, RT_VULKAN_ERR_OOM);
    }
    VkMemoryAllocateInfo mi = { .sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO, .allocationSize = req.size, .memoryTypeIndex = ctx->mem_type };
    VkResult vr = ctx->fn.vkAllocateMemory(ctx->device, &mi, NULL, &s->mem);
    if (vr != VK_SUCCESS) { s->mem = VK_NULL_HANDLE; rt_vk_release_slot(ctx, s); return rt_vk_fail(ctx, "vkAllocateMemory failed", vr, RT_VULKAN_ERR_OOM); }
    vr = ctx->fn.vkBindBufferMemory(ctx->device, s->buf, s->mem, 0);
    if (vr == VK_SUCCESS) vr = ctx->fn.vkMapMemory(ctx->device, s->mem, 0, VK_WHOLE_SIZE, 0, &s->map);
    if (vr != VK_SUCCESS || !s->map) { s->map = NULL; rt_vk_release_slot(ctx, s); return rt_vk_fail(ctx, "vkBindBufferMemory / vkMapMemory failed", vr, RT_VULKAN_ERR_OOM); }
    s->logical_bytes = (uint64_t)nbytes; s->alloc_bytes = req.size;
    return RT_VULKAN_OK;
}

RtVulkanStatus rt_vulkan_alloc(RtVulkanCtx *ctx, size_t nbytes, uint64_t *out_handle) {
    if (!ctx || !out_handle) return RT_VULKAN_ERR_INVALID_ARG;
    *out_handle = 0;
    if (ctx->meta.lost) return RT_VULKAN_ERR_EXEC;
    int64_t idx = spv_as_vk_alloc_slot_find((const uint8_t *)ctx->slot_bmp, (int64_t)sizeof(ctx->slot_bmp),
                                            (int64_t)ctx->meta.active_handles, (int64_t)ctx->max_allocs);
    if (idx < 0) return rt_vk_fail(ctx, idx == -1 ? "maxMemoryAllocationCount reached" : "Vulkan handle table exhausted", VK_SUCCESS, RT_VULKAN_ERR_OOM);
    RtVulkanStatus st = rt_vk_make_buffer(ctx, nbytes, &ctx->slots[idx]);
    if (st != RT_VULKAN_OK) return st;
    *out_handle = (uint64_t)spv_as_vk_alloc_commit((uint8_t *)ctx->slots, (int64_t)sizeof(ctx->slots), (uint8_t *)ctx->slot_bmp, (int64_t)sizeof(ctx->slot_bmp), idx);
    ctx->meta.active_handles++; ctx->meta.live_bytes += ctx->slots[idx].alloc_bytes;
    return RT_VULKAN_OK;
}

RtVulkanStatus rt_vulkan_free(RtVulkanCtx *ctx, uint64_t handle) {
    if (!ctx) return RT_VULKAN_ERR_BAD_HANDLE;
    int64_t r = spv_as_vk_free_slot((uint8_t *)ctx->slots, (int64_t)sizeof(ctx->slots), (uint8_t *)ctx->slot_bmp, (int64_t)sizeof(ctx->slot_bmp), (int64_t)handle, (int64_t)ctx->meta.wait_failed);
    if (r < 0) return (RtVulkanStatus)r;
    ctx->meta.active_handles--;
    if (r < (int64_t)RT_VK_MAX_SLOTS) { ctx->meta.live_bytes -= ctx->slots[r].alloc_bytes; rt_vk_release_slot(ctx, &ctx->slots[r]); }
    return RT_VULKAN_OK;
}

static RtVulkanStatus rt_vk_xfer(RtVulkanCtx *ctx, uint64_t handle, void *ptr, size_t nbytes, bool up) {
    if (!ctx) return RT_VULKAN_ERR_BAD_HANDLE;
    int64_t r = spv_as_vk_validate_xfer((const uint8_t *)ctx->slots, (int64_t)sizeof(ctx->slots),
                                        (int64_t)handle, (int64_t)nbytes, ptr != NULL ? 1 : 0);
    if (r < 0) return (RtVulkanStatus)r;
    if (r < (int64_t)RT_VK_MAX_SLOTS) memcpy(up ? ctx->slots[r].map : ptr, up ? ptr : ctx->slots[r].map, nbytes);
    return RT_VULKAN_OK;
}
RtVulkanStatus rt_vulkan_upload(RtVulkanCtx *ctx, uint64_t h, const void *src, size_t n) { return rt_vk_xfer(ctx, h, (void *)(uintptr_t)src, n, true); }
RtVulkanStatus rt_vulkan_download(RtVulkanCtx *ctx, uint64_t h, void *dst, size_t n) { return rt_vk_xfer(ctx, h, dst, n, false); }

static void rt_vk_teardown(RtVulkanCtx *ctx) {
    if (!ctx) return;
    if (ctx->device) {
        if (ctx->fn.vkDeviceWaitIdle) ctx->fn.vkDeviceWaitIdle(ctx->device);
        if (ctx->fn.vkDestroyBuffer) {
            for (int64_t i; (i = spv_as_vk_pop_occupied((uint8_t *)ctx->slot_bmp, (int64_t)sizeof(ctx->slot_bmp))) >= 0; ) if (ctx->slots[i].flags & 1u) rt_vk_release_slot(ctx, &ctx->slots[i]);
            rt_vk_release_slot(ctx, &ctx->dummy);
        }
        for (int k = 0; k < RT_VULKAN_KERNEL_COUNT; ++k) {
            if (ctx->pipe[k]) ctx->fn.vkDestroyPipeline(ctx->device, ctx->pipe[k], NULL);
            if (ctx->layout[k]) ctx->fn.vkDestroyPipelineLayout(ctx->device, ctx->layout[k], NULL);
            if (ctx->dsl[k]) ctx->fn.vkDestroyDescriptorSetLayout(ctx->device, ctx->dsl[k], NULL);
        }
        if (ctx->desc_pool) ctx->fn.vkDestroyDescriptorPool(ctx->device, ctx->desc_pool, NULL);
        if (ctx->fence) ctx->fn.vkDestroyFence(ctx->device, ctx->fence, NULL);
        if (ctx->cmd_pool) ctx->fn.vkDestroyCommandPool(ctx->device, ctx->cmd_pool, NULL);
        if (ctx->fn.vkDestroyDevice) ctx->fn.vkDestroyDevice(ctx->device, NULL);
    }
    if (ctx->instance && ctx->fn.vkDestroyInstance) ctx->fn.vkDestroyInstance(ctx->instance, NULL);
    if (ctx->dl) dlclose(ctx->dl);
    free(ctx);
}

RtVulkanStatus rt_vulkan_init_ex(RtVulkanCtx **out_ctx, const char *loader_path, char *errbuf, size_t errsz) {
    if (!out_ctx) return RT_VULKAN_ERR_INVALID_ARG;
    *out_ctx = NULL;
    RtVulkanCtx *ctx = (RtVulkanCtx *)calloc(1, sizeof(RtVulkanCtx));
    if (!ctx) { rt_vk_copy_err(errbuf, errsz, "out of memory allocating RtVulkanCtx"); return RT_VULKAN_ERR_OOM; }
    RtVulkanStatus st = rt_vk_open_loader(ctx, loader_path);
    if (st == RT_VULKAN_OK) st = rt_vk_create_instance(ctx);
    if (st == RT_VULKAN_OK) st = rt_vk_pick_device(ctx);
    if (st == RT_VULKAN_OK) st = rt_vk_create_device(ctx);
    for (int k = 0; k < RT_VULKAN_KERNEL_COUNT && st == RT_VULKAN_OK; ++k) st = rt_vk_build_kernel(ctx, k);
    if (st == RT_VULKAN_OK) st = rt_vk_make_buffer(ctx, RT_VK_MIN_ALLOC, &ctx->dummy);
    if (st == RT_VULKAN_OK) memset(ctx->dummy.map, 0, RT_VK_MIN_ALLOC);
    if (st != RT_VULKAN_OK) { rt_vk_copy_err(errbuf, errsz, ctx->last_err[0] ? ctx->last_err : "Vulkan init failed"); rt_vk_teardown(ctx); return st; }
    rt_vk_copy_err(errbuf, errsz, ""); *out_ctx = ctx; return RT_VULKAN_OK;
}
void rt_vulkan_destroy(RtVulkanCtx *ctx) { rt_vk_teardown(ctx); }
bool rt_vulkan_is_available(void) { RtVulkanCtx *c = NULL; if (rt_vulkan_init(&c, NULL, 0) != RT_VULKAN_OK) return false; rt_vulkan_destroy(c); return true; }
RtVulkanStatus rt_vulkan_info(const RtVulkanCtx *ctx, RtVulkanInfo *out) {
    if (!ctx || !out) return RT_VULKAN_ERR_INVALID_ARG;
    return (RtVulkanStatus)spv_as_vk_pack_info((uint8_t *)out, (int64_t)sizeof(*out), (const uint8_t *)&ctx->props,
                                               (int64_t)sizeof(ctx->props), (const uint8_t *)&ctx->meta, (int64_t)sizeof(ctx->meta));
}

/* ------------------------------------------------------------------------- */
/* Dispatch                                                                  */
/* ------------------------------------------------------------------------- */

static RtVulkanStatus rt_vk_dispatch(RtVulkanCtx *ctx, int k, RtVkSlot *const *bufs, const uint32_t *pc, uint32_t gx, uint32_t gy) {
    const RtSpvKernelInfo *ki = rt_spv_kernel_info(k);
    VkDevice dev = ctx->device;
    if (ctx->meta.lost) return RT_VULKAN_ERR_EXEC;
    VkDescriptorSet set = VK_NULL_HANDLE;
    VkDescriptorSetAllocateInfo ai = { .sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO,
                                       .descriptorPool = ctx->desc_pool, .descriptorSetCount = 1u, .pSetLayouts = &ctx->dsl[k] };
    VkResult vr = ctx->fn.vkResetDescriptorPool(dev, ctx->desc_pool, 0);
    if (vr == VK_SUCCESS) vr = ctx->fn.vkAllocateDescriptorSets(dev, &ai, &set);
    if (vr != VK_SUCCESS) return rt_vk_fail(ctx, "vkAllocateDescriptorSets failed", vr, RT_VULKAN_ERR_EXEC);
    VkDescriptorBufferInfo bi[4]; VkWriteDescriptorSet wr[4] = {0};
    for (uint32_t i = 0; i < ki->nbind; ++i) {
        bi[i] = (VkDescriptorBufferInfo){ .buffer = bufs[i]->buf, .offset = 0, .range = VK_WHOLE_SIZE };
        wr[i] = (VkWriteDescriptorSet){ .sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = set, .dstBinding = i,
                                        .descriptorCount = 1u, .descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, .pBufferInfo = &bi[i] };
    }
    ctx->fn.vkUpdateDescriptorSets(dev, ki->nbind, wr, 0, NULL);
    VkCommandBuffer cb = ctx->cmd;
    VkCommandBufferBeginInfo cbi = { .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO, .flags = VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT };
    vr = ctx->fn.vkResetCommandBuffer(cb, 0);
    if (vr == VK_SUCCESS) vr = ctx->fn.vkBeginCommandBuffer(cb, &cbi);
    if (vr != VK_SUCCESS) return rt_vk_fail(ctx, "vkBeginCommandBuffer failed", vr, RT_VULKAN_ERR_EXEC);
    VkMemoryBarrier pre = { VK_STRUCTURE_TYPE_MEMORY_BARRIER, NULL, VK_ACCESS_HOST_WRITE_BIT | VK_ACCESS_SHADER_WRITE_BIT,
                            VK_ACCESS_SHADER_READ_BIT | VK_ACCESS_SHADER_WRITE_BIT };
    VkMemoryBarrier post = { VK_STRUCTURE_TYPE_MEMORY_BARRIER, NULL, VK_ACCESS_SHADER_WRITE_BIT, VK_ACCESS_HOST_READ_BIT };
    ctx->fn.vkCmdPipelineBarrier(cb, VK_PIPELINE_STAGE_HOST_BIT | VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, 0, 1u, &pre, 0, NULL, 0, NULL);
    ctx->fn.vkCmdBindPipeline(cb, VK_PIPELINE_BIND_POINT_COMPUTE, ctx->pipe[k]);
    ctx->fn.vkCmdBindDescriptorSets(cb, VK_PIPELINE_BIND_POINT_COMPUTE, ctx->layout[k], 0, 1u, &set, 0, NULL);
    ctx->fn.vkCmdPushConstants(cb, ctx->layout[k], VK_SHADER_STAGE_COMPUTE_BIT, 0, ki->pc_words * 4u, pc);
    ctx->fn.vkCmdDispatch(cb, gx, gy, 1u);
    ctx->fn.vkCmdPipelineBarrier(cb, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, VK_PIPELINE_STAGE_HOST_BIT, 0, 1u, &post, 0, NULL, 0, NULL);
    if ((vr = ctx->fn.vkEndCommandBuffer(cb)) != VK_SUCCESS) return rt_vk_fail(ctx, "vkEndCommandBuffer failed", vr, RT_VULKAN_ERR_EXEC);
    VkSubmitInfo si = { .sType = VK_STRUCTURE_TYPE_SUBMIT_INFO, .commandBufferCount = 1u, .pCommandBuffers = &cb };
    if ((vr = ctx->fn.vkQueueSubmit(ctx->queue, 1u, &si, ctx->fence)) != VK_SUCCESS) {
        if (vr == VK_ERROR_DEVICE_LOST) ctx->meta.lost = ctx->meta.wait_failed = 1u;
        return rt_vk_fail(ctx, "vkQueueSubmit failed", vr, RT_VULKAN_ERR_EXEC);
    }
    if ((vr = ctx->fn.vkWaitForFences(dev, 1u, &ctx->fence, 1u, RT_VK_FENCE_TIMEOUT_NS)) != VK_SUCCESS) {
        ctx->meta.lost = ctx->meta.wait_failed = 1u;
        return rt_vk_fail(ctx, "vkWaitForFences failed; Vulkan context marked lost", vr, RT_VULKAN_ERR_EXEC);
    }
    if ((vr = ctx->fn.vkResetFences(dev, 1u, &ctx->fence)) != VK_SUCCESS) { ctx->meta.lost = 1u; return rt_vk_fail(ctx, "vkResetFences failed", vr, RT_VULKAN_ERR_EXEC); }
    ctx->meta.dispatches++;
    return RT_VULKAN_OK;
}

static RtVulkanStatus rt_vk_run_op(RtVulkanCtx *ctx, int k, uint32_t nbufs, const uint64_t hs[4], int opt_dummy, const uint64_t ps[9]) {
    if (!ctx) return RT_VULKAN_ERR_BAD_HANDLE;
    uint64_t req[24] = { (uint64_t)k, hs[0], hs[1], hs[2], hs[3] };
    req[13] = ctx->group_cap[0]; req[14] = ctx->group_cap[1];
    memcpy(&req[15], ps, 9u * sizeof(uint64_t));
    int64_t pk = spv_as_vk_resolve_bufs((const uint8_t *)ctx->slots, (int64_t)sizeof(ctx->slots), (uint8_t *)req,
                                        (int64_t)sizeof(req), (int64_t)(nbufs | ((uint32_t)(opt_dummy + 1) << 8)));
    if (pk < 0) return (RtVulkanStatus)pk;
    RtVkSlot *bufs[4] = { NULL, NULL, NULL, NULL };
    for (uint32_t i = 0; i < nbufs; ++i) {
        uint32_t sidx = (uint32_t)(((uint64_t)pk >> (i * 13u)) & 0x1FFFu);
        bufs[i] = (sidx == RT_VK_MAX_SLOTS) ? &ctx->dummy : &ctx->slots[sidx];
    }
    uint32_t out[RT_SPV_MAX_PC_WORDS + 2] = {0};
    int64_t rc = spv_as_vk_plan_op((const uint8_t *)req, (int64_t)sizeof(req), (uint8_t *)out, (int64_t)sizeof(out));
    if (rc != 0) return (rc < 0) ? (RtVulkanStatus)rc : RT_VULKAN_OK;
    if (k == RT_SPV_K_EMBED) {
        RtVkSlot *si = bufs[1];
        if (!rt_vulkan_embed_ids_ok(si->map, (uint32_t)ps[0], (uint32_t)ps[2], (RtVulkanIdKind)ps[3]))
            return rt_vk_fail(ctx, "embed token id out of range [0, V)", VK_SUCCESS, RT_VULKAN_ERR_INVALID_ARG);
    }
    return rt_vk_dispatch(ctx, k, bufs, out, out[RT_SPV_MAX_PC_WORDS], out[RT_SPV_MAX_PC_WORDS + 1]);
}

#else /* PTX-only build without generated SPIR-V overlay: fail closed cleanly with 0 leaf deps */

RtVulkanStatus rt_vulkan_init_ex(RtVulkanCtx **o, const char *p, char *e, size_t n) {
    (void)p; if (!o) return RT_VULKAN_ERR_INVALID_ARG; *o = NULL;
    rt_vk_copy_err(e, n, "Vulkan runtime built without generated SPIR-V overlay"); return RT_VULKAN_ERR_UNAVAILABLE;
}
void rt_vulkan_destroy(RtVulkanCtx *c) { (void)c; }
bool rt_vulkan_is_available(void) { return false; }
RtVulkanStatus rt_vulkan_info(const RtVulkanCtx *c, RtVulkanInfo *o) { return (!c || !o) ? RT_VULKAN_ERR_INVALID_ARG : RT_VULKAN_ERR_UNAVAILABLE; }
RtVulkanStatus rt_vulkan_alloc(RtVulkanCtx *c, size_t n, uint64_t *o) { (void)n; if (!c || !o) return RT_VULKAN_ERR_INVALID_ARG; *o = 0; return RT_VULKAN_ERR_UNAVAILABLE; }
RtVulkanStatus rt_vulkan_free(RtVulkanCtx *c, uint64_t h) { (void)h; return c ? RT_VULKAN_ERR_UNAVAILABLE : RT_VULKAN_ERR_BAD_HANDLE; }
RtVulkanStatus rt_vulkan_upload(RtVulkanCtx *c, uint64_t h, const void *s, size_t n) { (void)h; (void)s; (void)n; return c ? RT_VULKAN_ERR_UNAVAILABLE : RT_VULKAN_ERR_BAD_HANDLE; }
RtVulkanStatus rt_vulkan_download(RtVulkanCtx *c, uint64_t h, void *d, size_t n) { (void)h; (void)d; (void)n; return c ? RT_VULKAN_ERR_UNAVAILABLE : RT_VULKAN_ERR_BAD_HANDLE; }
static RtVulkanStatus rt_vk_run_op(RtVulkanCtx *c, int k, uint32_t nb, const uint64_t hs[4], int od, const uint64_t ps[9]) {
    (void)k; (void)nb; (void)hs; (void)od; (void)ps; return c ? RT_VULKAN_ERR_UNAVAILABLE : RT_VULKAN_ERR_BAD_HANDLE;
}
#endif

static inline uint32_t rt_vk_f32_bits(float v) { uint32_t u = 0; memcpy(&u, &v, sizeof(u)); return u; }
#define RT_VK_OP(ctx, k, nb, od, h0, h1, h2, h3, ...) do { \
    uint64_t hs_[4] = { (h0), (h1), (h2), (h3) }, ps_[9] = { __VA_ARGS__ }; \
    return rt_vk_run_op((ctx), (k), (nb), hs_, (od), ps_); \
} while (0)

RtVulkanStatus rt_vulkan_add_f32(RtVulkanCtx *c, uint64_t a, uint64_t b, uint64_t o, uint32_t n) { RT_VK_OP(c, RT_SPV_K_ADD, 3u, -1, a, b, o, 0u, n); }
RtVulkanStatus rt_vulkan_swiglu_f32(RtVulkanCtx *c, uint64_t g, uint64_t u, uint64_t o, uint32_t n) { RT_VK_OP(c, RT_SPV_K_SWIGLU, 3u, -1, g, u, o, 0u, n); }
RtVulkanStatus rt_vulkan_rmsnorm_f32(RtVulkanCtx *c, uint64_t x, uint64_t w, uint64_t y, uint32_t r, uint32_t d, float e) {
    RT_VK_OP(c, RT_SPV_K_RMSNORM, 3u, 1, x, w, y, 0u, r, d, rt_vk_f32_bits(e));
}
RtVulkanStatus rt_vulkan_softmax_f32(RtVulkanCtx *c, uint64_t x, uint64_t y, uint32_t r, uint32_t d) { RT_VK_OP(c, RT_SPV_K_SOFTMAX, 2u, -1, x, y, 0u, 0u, r, d); }
RtVulkanStatus rt_vulkan_rope_f32(RtVulkanCtx *c, uint64_t x, uint64_t cs, uint64_t sn, uint64_t y, uint32_t r, uint32_t s, uint32_t d, bool bwd) {
    RT_VK_OP(c, RT_SPV_K_ROPE, 4u, -1, x, cs, sn, y, r, s, d, bwd ? 1u : 0u);
}
RtVulkanStatus rt_vulkan_gemm_f32(RtVulkanCtx *c, uint64_t a, uint64_t b, uint64_t o, uint32_t m, uint32_t n, uint32_t k, bool ta, bool tb) {
    RT_VK_OP(c, RT_SPV_K_GEMM, 3u, -1, a, b, o, 0u, m, n, k, ta ? 1u : 0u, tb ? 1u : 0u);
}
RtVulkanStatus rt_vulkan_gemv_f32(RtVulkanCtx *c, uint64_t a, uint64_t b, uint64_t y, uint32_t n, uint32_t k, bool tb) {
    RT_VK_OP(c, RT_SPV_K_GEMV, 3u, -1, a, b, y, 0u, n, k, tb ? 1u : 0u);
}
RtVulkanStatus rt_vulkan_q8_0_gemv(RtVulkanCtx *c, uint64_t a, uint64_t w, uint64_t s, uint64_t y, uint32_t n, uint32_t k) {
    RT_VK_OP(c, RT_SPV_K_Q8_0_GEMV, 4u, -1, a, w, s, y, n, k);
}
RtVulkanStatus rt_vulkan_embed_f32(RtVulkanCtx *c, uint64_t tb, uint64_t id, uint64_t o, uint32_t t, uint32_t d, uint32_t v, RtVulkanIdKind ik) {
    RT_VK_OP(c, RT_SPV_K_EMBED, 3u, -1, tb, id, o, 0u, t, d, v, (uint64_t)ik);
}
RtVulkanStatus rt_vulkan_q4_g32_gemv(RtVulkanCtx *c, uint64_t a, uint64_t w, uint64_t s, uint64_t y, uint32_t n, uint32_t k, uint32_t g) {
    RT_VK_OP(c, RT_SPV_K_Q4_G32_GEMV, 4u, -1, a, w, s, y, n, k, g);
}
RtVulkanStatus rt_vulkan_sdpa_f32(RtVulkanCtx *c, uint64_t q, uint64_t k, uint64_t v, uint64_t o, uint32_t b, uint32_t h,
                                  uint32_t hkv, uint32_t sq, uint32_t sk, uint32_t skc, uint32_t d, float sc, bool causal) {
    RT_VK_OP(c, RT_SPV_K_SDPA, 4u, -1, q, k, v, o, b, h, hkv, sq, sk, skc, d, rt_vk_f32_bits(sc), causal ? 1u : 0u);
}
RtVulkanStatus rt_vulkan_cast_f32_to_f16(RtVulkanCtx *c, uint64_t x, uint64_t y, uint32_t n) { RT_VK_OP(c, RT_SPV_K_CAST_F32_F16, 2u, -1, x, y, 0u, 0u, n); }
RtVulkanStatus rt_vulkan_cast_f16_to_f32(RtVulkanCtx *c, uint64_t x, uint64_t y, uint32_t n) { RT_VK_OP(c, RT_SPV_K_CAST_F16_F32, 2u, -1, x, y, 0u, 0u, n); }
RtVulkanStatus rt_vulkan_q4_g32_gemm(RtVulkanCtx *c, uint64_t a, uint64_t w, uint64_t s, uint64_t o, uint32_t m, uint32_t n, uint32_t k, uint32_t g) {
    RT_VK_OP(c, RT_SPV_K_Q4_G32_GEMM, 4u, -1, a, w, s, o, m, n, k, g);
}
RtVulkanStatus rt_vulkan_copy_strided_f32(RtVulkanCtx *ctx, uint64_t h_src, uint64_t h_dst, const RtVulkanCopy3D *c) {
    if (!c) {
#ifdef RT_SPV_HAVE_GENERATED
        if (!ctx || spv_as_vk_resolve((const uint8_t *)ctx->slots, (int64_t)sizeof(ctx->slots), (int64_t)h_src) < 0 ||
            spv_as_vk_resolve((const uint8_t *)ctx->slots, (int64_t)sizeof(ctx->slots), (int64_t)h_dst) < 0)
            return RT_VULKAN_ERR_BAD_HANDLE;
        return RT_VULKAN_ERR_INVALID_ARG;
#else
        return ctx ? RT_VULKAN_ERR_UNAVAILABLE : RT_VULKAN_ERR_BAD_HANDLE;
#endif
    }
    RT_VK_OP(ctx, RT_SPV_K_COPY_STRIDED, 2u, -1, h_src, h_dst, 0u, 0u,
             c->n0, c->n1, c->n2, c->src_off, c->src_s0, c->src_s1, c->dst_off, c->dst_s0, c->dst_s1);
}
