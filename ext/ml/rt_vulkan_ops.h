#ifndef ALIEN_ML_RT_VULKAN_OPS_H
#define ALIEN_ML_RT_VULKAN_OPS_H

/* -------------------------------------------------------------------------
 * Standalone zero-dependency Vulkan 1.1 compute backend C11 interface for
 * Alien-ML (FP32 add, SwiGLU, RMSNorm, Softmax, RoPE, tiled GEMM, GEMV,
 * Q8_0 / Q4_G32 dequant-GEMV, token embedding gather and causal SDPA) targeting Android GPUs (Adreno / Mali) and Linux
 * non-CUDA GPUs (AMD / Intel / Lavapipe).
 *
 * Zero external dependencies: no Vulkan SDK headers, no glslang / shaderc,
 * no link-time -lvulkan. The loader is resolved at runtime with
 *   dlopen("libvulkan.so.1") -> dlopen("libvulkan.so") -> dlopen("libMoltenVK.dylib")
 * plus dlsym("vkGetInstanceProcAddr"); shaders are SPIR-V 1.0 modules emitted
 * in memory by ext/ml/rt_vulkan_spirv.h and checked by its verifier before
 * vkCreateShaderModule. With no loader, no Vulkan 1.1 device or no compute
 * queue, rt_vulkan_init returns RT_VULKAN_ERR_UNAVAILABLE with nothing leaked.
 *
 * Contracts (same discipline as rt_metal_ops.h):
 *   - RtVulkanCtx is single-threaded; callers synchronize externally.
 *   - Every op is synchronous (submit + fence wait) and validates handles
 *     (generation-tagged, forged / stale handles -> RT_VULKAN_ERR_BAD_HANDLE),
 *     64-bit overflow-checked byte extents (RT_VULKAN_ERR_OVERFLOW), and
 *     buffer sizes (RT_VULKAN_ERR_INVALID_ARG). Every buffer extent must be
 *     <= 2^31 - 1 elements so shader-side 32-bit indices never wrap.
 *   - Buffers returned by rt_vulkan_alloc have uninitialized contents.
 *   - active_handles returns to 0 once every allocation is freed.
 *
 * Build: cc -std=c11 ext/ml/rt_vulkan_ops.c -ldl (glibc >= 2.34 / Android: -ldl optional).
 * ------------------------------------------------------------------------- */

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct RtVulkanCtx RtVulkanCtx;

typedef enum {
    RT_VULKAN_OK              =  0,
    RT_VULKAN_ERR_UNAVAILABLE = -1,
    RT_VULKAN_ERR_INVALID_ARG = -2,
    RT_VULKAN_ERR_OOM         = -3,
    RT_VULKAN_ERR_COMPILE     = -4,
    RT_VULKAN_ERR_EXEC        = -5,
    RT_VULKAN_ERR_BAD_HANDLE  = -6,
    RT_VULKAN_ERR_OVERFLOW    = -7
} RtVulkanStatus;

typedef struct {
    char device_name[256];
    char loader_path[128];
    uint32_t api_version;
    uint32_t vendor_id;
    uint32_t device_id;
    uint32_t device_type; /* VkPhysicalDeviceType: 1 integrated, 2 discrete, 3 virtual, 4 cpu */
    uint64_t max_storage_buffer_range;
    bool available;
    uint64_t active_handles;
    uint64_t live_bytes;
    uint64_t dispatches;
} RtVulkanInfo;

#define RT_VULKAN_KERNEL_COUNT 15
#define RT_VULKAN_MAX_ELEMS 0x7FFFFFFFu

/* Lifecycle & diagnostics. rt_vulkan_init_ex loads `loader_path` (NULL = default probe order). */
bool rt_vulkan_is_available(void);
RtVulkanStatus rt_vulkan_init(RtVulkanCtx **out_ctx, char *errbuf, size_t errsz);
RtVulkanStatus rt_vulkan_init_ex(RtVulkanCtx **out_ctx, const char *loader_path, char *errbuf, size_t errsz);
void rt_vulkan_destroy(RtVulkanCtx *ctx);
RtVulkanStatus rt_vulkan_info(const RtVulkanCtx *ctx, RtVulkanInfo *out_info);
const char *rt_vulkan_last_error(const RtVulkanCtx *ctx);
uint64_t rt_vulkan_active_handles(const RtVulkanCtx *ctx);
const char *rt_vulkan_kernel_name(int idx);

/* Buffers: host-visible coherent device memory behind opaque generation-tagged handles. */
RtVulkanStatus rt_vulkan_alloc(RtVulkanCtx *ctx, size_t nbytes, uint64_t *out_handle);
RtVulkanStatus rt_vulkan_free(RtVulkanCtx *ctx, uint64_t handle);
RtVulkanStatus rt_vulkan_upload(RtVulkanCtx *ctx, uint64_t handle, const void *src, size_t nbytes);
RtVulkanStatus rt_vulkan_download(RtVulkanCtx *ctx, uint64_t handle, void *dst, size_t nbytes);

/* Compute ops (row-major, synchronous; layouts match rt_metal_ops.h / rt_neon_ops.h):
 *   add:     c[i] = a[i] + b[i]                       (any aliasing allowed)
 *   swiglu:  out[i] = silu(gate[i]) * up[i]           (any aliasing allowed)
 *   rmsnorm: y = x / sqrt(mean(x^2) + eps) [* w]      (h_w = 0: no weight; y may alias x)
 *   softmax: max-shifted row softmax; NaN / +Inf / all -Inf rows -> NaN (y may alias x)
 *   rope:    NeoX half-split, cos/sin [S, D/2], position = row % S, bwd = inverse (y may alias x)
 *   gemm:    C[M,N] = op(A) op(B); A [M,K] ([K,M] if trans_a), B [K,N] ([N,K] if trans_b)
 *   gemv:    y[n] = sum_k a[k] * B[k,n] (B [K,N]) or B[n,k] (trans_b, B [N,K])
 *   q8_0:    y[n] = scales[n] * sum_k a[k] * W[n,k] (W int8 [N,K], scales f32 [N])
 *   embed:   out[t, :] = table[ids[t], :]; table f32 [V, D], ids u32 / i32 / i64 [T], out f32 [T, D]
 *   q4_g32:  y[n] = sum_g scales[n,g] * sum_{k in g} a[k] * (nib(W[n,k/2]) - 8), low nibble even k;
 *            W u8 [N, K/2], scales f32 [N, K/group_size]; even group_size dividing K (K == 0: y = 0)
 *   sdpa:    Q/O [B,H,Sq,D], K/V [B,H_kv,Sk_cap,D] (rows < Sk live), head h reads kv head h / (H/H_kv),
 *            scores = (q . k) * scale, bottom-right causal mask (query i sees keys [0, i + Sk - Sq + 1))
 * gemm / gemv / q8_0 / q4_g32 / embed / sdpa outputs must not alias an input (RT_VULKAN_ERR_INVALID_ARG).
 *
 * Exact parity with rt_metal_ops.h (same layouts, argument order and status order):
 *   - embed: RtVulkanIdKind values equal RtMetalIdKind; the bad-kind check precedes the T == 0 / D == 0
 *     no-op; every id is validated on the host against [0, V) before dispatch (INVALID_ARG, nothing
 *     written); the shader re-checks and writes a zero row for a bad id, so no table read is ever OOB.
 *   - q4_g32: N == 0 is a no-op before the group_size check (0, odd or not dividing K -> INVALID_ARG);
 *     the per-group dot uses the rt_neon_ops.h fmaf order. Non-finite rows keep the FP32 result (the
 *     NEON path's double-precision rescue for an overflowing FP32 accumulator is CPU-only).
 *   - sdpa: B, H, Sq or D == 0 is a no-op; H_kv == 0, H % H_kv != 0 or Sk > Sk_cap -> INVALID_ARG;
 *     a query with no visible key yields 0, a NaN / +Inf score or an all -Inf row yields NaN; scores
 *     use an FP32 FMA dot and an online FP32 softmax (Metal and CPU agree to ~1e-6 on finite data).
 *   - Vulkan additionally caps every shader-indexed extent at RT_VULKAN_MAX_ELEMS (RT_VULKAN_ERR_OVERFLOW)
 *     where Metal caps at RT_METAL_MAX_DIM; both reject the same 64-bit-overflowing shapes. */
RtVulkanStatus rt_vulkan_add_f32(RtVulkanCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_c, uint32_t n);
RtVulkanStatus rt_vulkan_swiglu_f32(RtVulkanCtx *ctx, uint64_t h_gate, uint64_t h_up, uint64_t h_out,
                                    uint32_t n);
RtVulkanStatus rt_vulkan_rmsnorm_f32(RtVulkanCtx *ctx, uint64_t h_x, uint64_t h_w, uint64_t h_y,
                                     uint32_t rows, uint32_t D, float eps);
RtVulkanStatus rt_vulkan_softmax_f32(RtVulkanCtx *ctx, uint64_t h_x, uint64_t h_y, uint32_t rows, uint32_t D);
RtVulkanStatus rt_vulkan_rope_f32(RtVulkanCtx *ctx, uint64_t h_x, uint64_t h_cos, uint64_t h_sin,
                                  uint64_t h_y, uint32_t rows, uint32_t S, uint32_t D, bool bwd);
RtVulkanStatus rt_vulkan_gemm_f32(RtVulkanCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_c,
                                  uint32_t M, uint32_t N, uint32_t K, bool trans_a, bool trans_b);
RtVulkanStatus rt_vulkan_gemv_f32(RtVulkanCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_y,
                                  uint32_t N, uint32_t K, bool trans_b);
RtVulkanStatus rt_vulkan_q8_0_gemv(RtVulkanCtx *ctx, uint64_t h_a, uint64_t h_w, uint64_t h_s,
                                   uint64_t h_y, uint32_t N, uint32_t K);

/* Token id element type for rt_vulkan_embed_f32 (little-endian; values match RtMetalIdKind). */
typedef enum {
    RT_VULKAN_ID_U32 = 0,
    RT_VULKAN_ID_I32 = 1,
    RT_VULKAN_ID_I64 = 2
} RtVulkanIdKind;

/* 3D strided f32 copy, in elements (exact parity with RtMetalCopy3D):
 *   dst[dst_off + i0*dst_s0 + i1*dst_s1 + i2] = src[src_off + i0*src_s0 + i1*src_s1 + i2]
 * for i0 < n0, i1 < n1, i2 < n2. Destination addresses must be distinct (checked). */
typedef struct {
    uint32_t n0, n1, n2;
    uint64_t src_off, src_s0, src_s1;
    uint64_t dst_off, dst_s0, dst_s1;
} RtVulkanCopy3D;

RtVulkanStatus rt_vulkan_embed_f32(RtVulkanCtx *ctx, uint64_t h_table, uint64_t h_ids, uint64_t h_out,
                                   uint32_t T, uint32_t D, uint32_t V, RtVulkanIdKind id_kind);
RtVulkanStatus rt_vulkan_q4_g32_gemv(RtVulkanCtx *ctx, uint64_t h_a, uint64_t h_w, uint64_t h_s,
                                     uint64_t h_y, uint32_t N, uint32_t K, uint32_t group_size);
RtVulkanStatus rt_vulkan_sdpa_f32(RtVulkanCtx *ctx, uint64_t h_q, uint64_t h_k, uint64_t h_v,
                                  uint64_t h_o, uint32_t B, uint32_t H, uint32_t H_kv,
                                  uint32_t Sq, uint32_t Sk, uint32_t Sk_cap, uint32_t D,
                                  float scale, bool causal);
RtVulkanStatus rt_vulkan_cast_f32_to_f16(RtVulkanCtx *ctx, uint64_t h_x, uint64_t h_y, uint32_t n);
RtVulkanStatus rt_vulkan_cast_f16_to_f32(RtVulkanCtx *ctx, uint64_t h_x, uint64_t h_y, uint32_t n);
RtVulkanStatus rt_vulkan_copy_strided_f32(RtVulkanCtx *ctx, uint64_t h_src, uint64_t h_dst,
                                          const RtVulkanCopy3D *c);
RtVulkanStatus rt_vulkan_q4_g32_gemm(RtVulkanCtx *ctx, uint64_t h_a, uint64_t h_w, uint64_t h_s,
                                     uint64_t h_c, uint32_t M, uint32_t N, uint32_t K, uint32_t group_size);

/* Returns true iff every one of the T little-endian token ids at `ids` is in [0, V) (host-side guard). */
bool rt_vulkan_embed_ids_ok(const void *ids, uint32_t T, uint32_t V, RtVulkanIdKind kind);

/* -------------------------------------------------------------------------
 * Minimal Vulkan 1.1 compute ABI subset (only what rt_vulkan_ops.c uses).
 * Names and layouts mirror the Khronos registry so the real vulkan_core.h,
 * when included first, takes precedence with identical ABI.
 * ------------------------------------------------------------------------- */
#if defined(RT_VULKAN_WANT_ABI) && !defined(VULKAN_CORE_H_)

#if defined(_WIN32)
#define RT_VKAPI_CALL __stdcall
#define RT_VKAPI_ATTR
#elif defined(__ANDROID__) && defined(__ARM_ARCH) && __ARM_ARCH >= 7 && defined(__ARM_32BIT_STATE)
#define RT_VKAPI_CALL
#define RT_VKAPI_ATTR __attribute__((pcs("aapcs-vfp")))
#else
#define RT_VKAPI_CALL
#define RT_VKAPI_ATTR
#endif
#define RT_VKAPI_PTR RT_VKAPI_ATTR RT_VKAPI_CALL

typedef uint32_t VkFlags;
typedef uint32_t VkBool32;
typedef uint64_t VkDeviceSize;
typedef int32_t VkResult;
typedef int32_t VkStructureType;

typedef struct VkInstance_T *VkInstance;
typedef struct VkPhysicalDevice_T *VkPhysicalDevice;
typedef struct VkDevice_T *VkDevice;
typedef struct VkQueue_T *VkQueue;
typedef struct VkCommandBuffer_T *VkCommandBuffer;
typedef uint64_t VkCommandPool;
typedef uint64_t VkFence;
typedef uint64_t VkBuffer;
typedef uint64_t VkDeviceMemory;
typedef uint64_t VkShaderModule;
typedef uint64_t VkDescriptorSetLayout;
typedef uint64_t VkPipelineLayout;
typedef uint64_t VkPipeline;
typedef uint64_t VkPipelineCache;
typedef uint64_t VkDescriptorPool;
typedef uint64_t VkDescriptorSet;
typedef uint64_t VkSemaphore;

#define VK_SUCCESS 0
#define VK_TIMEOUT 2
#define VK_INCOMPLETE 5
#define VK_ERROR_DEVICE_LOST (-4)
#define VK_NULL_HANDLE 0
#define VK_WHOLE_SIZE (~0ULL)
#define VK_MAKE_API_VERSION(variant, major, minor, patch) \
    ((((uint32_t)(variant)) << 29) | (((uint32_t)(major)) << 22) | (((uint32_t)(minor)) << 12) | ((uint32_t)(patch)))
#define VK_API_VERSION_1_1 VK_MAKE_API_VERSION(0, 1, 1, 0)
#define VK_MAX_PHYSICAL_DEVICE_NAME_SIZE 256
#define VK_MAX_EXTENSION_NAME_SIZE 256
#define VK_UUID_SIZE 16
#define VK_MAX_MEMORY_TYPES 32
#define VK_MAX_MEMORY_HEAPS 16

#define VK_STRUCTURE_TYPE_APPLICATION_INFO 0
#define VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO 1
#define VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO 2
#define VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO 3
#define VK_STRUCTURE_TYPE_SUBMIT_INFO 4
#define VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO 5
#define VK_STRUCTURE_TYPE_FENCE_CREATE_INFO 8
#define VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO 12
#define VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO 16
#define VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO 18
#define VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO 29
#define VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO 30
#define VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO 32
#define VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO 33
#define VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO 34
#define VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET 35
#define VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO 39
#define VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO 40
#define VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO 42
#define VK_STRUCTURE_TYPE_MEMORY_BARRIER 46

#define VK_QUEUE_COMPUTE_BIT 0x00000002u
#define VK_BUFFER_USAGE_STORAGE_BUFFER_BIT 0x00000020u
#define VK_SHARING_MODE_EXCLUSIVE 0
#define VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT 0x00000002u
#define VK_MEMORY_PROPERTY_HOST_COHERENT_BIT 0x00000004u
#define VK_MEMORY_PROPERTY_HOST_CACHED_BIT 0x00000008u
#define VK_DESCRIPTOR_TYPE_STORAGE_BUFFER 7
#define VK_SHADER_STAGE_COMPUTE_BIT 0x00000020u
#define VK_PIPELINE_BIND_POINT_COMPUTE 1
#define VK_COMMAND_BUFFER_LEVEL_PRIMARY 0
#define VK_COMMAND_POOL_CREATE_RESET_COMMAND_BUFFER_BIT 0x00000002u
#define VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT 0x00000001u
#define VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT 0x00000800u
#define VK_PIPELINE_STAGE_HOST_BIT 0x00004000u
#define VK_ACCESS_SHADER_READ_BIT 0x00000020u
#define VK_ACCESS_SHADER_WRITE_BIT 0x00000040u
#define VK_ACCESS_HOST_READ_BIT 0x00002000u
#define VK_ACCESS_HOST_WRITE_BIT 0x00004000u
#define VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR 0x00000001u

typedef struct VkApplicationInfo {
    VkStructureType sType;
    const void *pNext;
    const char *pApplicationName;
    uint32_t applicationVersion;
    const char *pEngineName;
    uint32_t engineVersion;
    uint32_t apiVersion;
} VkApplicationInfo;

typedef struct VkInstanceCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    const VkApplicationInfo *pApplicationInfo;
    uint32_t enabledLayerCount;
    const char *const *ppEnabledLayerNames;
    uint32_t enabledExtensionCount;
    const char *const *ppEnabledExtensionNames;
} VkInstanceCreateInfo;

typedef struct VkExtensionProperties {
    char extensionName[VK_MAX_EXTENSION_NAME_SIZE];
    uint32_t specVersion;
} VkExtensionProperties;

typedef struct VkPhysicalDeviceLimits {
    uint32_t maxImageDimension1D, maxImageDimension2D, maxImageDimension3D, maxImageDimensionCube;
    uint32_t maxImageArrayLayers, maxTexelBufferElements, maxUniformBufferRange, maxStorageBufferRange;
    uint32_t maxPushConstantsSize, maxMemoryAllocationCount, maxSamplerAllocationCount;
    VkDeviceSize bufferImageGranularity, sparseAddressSpaceSize;
    uint32_t maxBoundDescriptorSets, maxPerStageDescriptorSamplers, maxPerStageDescriptorUniformBuffers;
    uint32_t maxPerStageDescriptorStorageBuffers, maxPerStageDescriptorSampledImages;
    uint32_t maxPerStageDescriptorStorageImages, maxPerStageDescriptorInputAttachments, maxPerStageResources;
    uint32_t maxDescriptorSetSamplers, maxDescriptorSetUniformBuffers, maxDescriptorSetUniformBuffersDynamic;
    uint32_t maxDescriptorSetStorageBuffers, maxDescriptorSetStorageBuffersDynamic;
    uint32_t maxDescriptorSetSampledImages, maxDescriptorSetStorageImages, maxDescriptorSetInputAttachments;
    uint32_t maxVertexInputAttributes, maxVertexInputBindings, maxVertexInputAttributeOffset;
    uint32_t maxVertexInputBindingStride, maxVertexOutputComponents, maxTessellationGenerationLevel;
    uint32_t maxTessellationPatchSize, maxTessellationControlPerVertexInputComponents;
    uint32_t maxTessellationControlPerVertexOutputComponents, maxTessellationControlPerPatchOutputComponents;
    uint32_t maxTessellationControlTotalOutputComponents, maxTessellationEvaluationInputComponents;
    uint32_t maxTessellationEvaluationOutputComponents, maxGeometryShaderInvocations;
    uint32_t maxGeometryInputComponents, maxGeometryOutputComponents, maxGeometryOutputVertices;
    uint32_t maxGeometryTotalOutputComponents, maxFragmentInputComponents, maxFragmentOutputAttachments;
    uint32_t maxFragmentDualSrcAttachments, maxFragmentCombinedOutputResources, maxComputeSharedMemorySize;
    uint32_t maxComputeWorkGroupCount[3];
    uint32_t maxComputeWorkGroupInvocations;
    uint32_t maxComputeWorkGroupSize[3];
    uint32_t subPixelPrecisionBits, subTexelPrecisionBits, mipmapPrecisionBits;
    uint32_t maxDrawIndexedIndexValue, maxDrawIndirectCount;
    float maxSamplerLodBias, maxSamplerAnisotropy;
    uint32_t maxViewports;
    uint32_t maxViewportDimensions[2];
    float viewportBoundsRange[2];
    uint32_t viewportSubPixelBits;
    size_t minMemoryMapAlignment;
    VkDeviceSize minTexelBufferOffsetAlignment, minUniformBufferOffsetAlignment, minStorageBufferOffsetAlignment;
    int32_t minTexelOffset;
    uint32_t maxTexelOffset;
    int32_t minTexelGatherOffset;
    uint32_t maxTexelGatherOffset;
    float minInterpolationOffset, maxInterpolationOffset;
    uint32_t subPixelInterpolationOffsetBits, maxFramebufferWidth, maxFramebufferHeight, maxFramebufferLayers;
    VkFlags framebufferColorSampleCounts, framebufferDepthSampleCounts, framebufferStencilSampleCounts;
    VkFlags framebufferNoAttachmentsSampleCounts;
    uint32_t maxColorAttachments;
    VkFlags sampledImageColorSampleCounts, sampledImageIntegerSampleCounts, sampledImageDepthSampleCounts;
    VkFlags sampledImageStencilSampleCounts, storageImageSampleCounts;
    uint32_t maxSampleMaskWords;
    VkBool32 timestampComputeAndGraphics;
    float timestampPeriod;
    uint32_t maxClipDistances, maxCullDistances, maxCombinedClipAndCullDistances, discreteQueuePriorities;
    float pointSizeRange[2], lineWidthRange[2];
    float pointSizeGranularity, lineWidthGranularity;
    VkBool32 strictLines, standardSampleLocations;
    VkDeviceSize optimalBufferCopyOffsetAlignment, optimalBufferCopyRowPitchAlignment, nonCoherentAtomSize;
} VkPhysicalDeviceLimits;

typedef struct VkPhysicalDeviceSparseProperties {
    VkBool32 residencyStandard2DBlockShape, residencyStandard2DMultisampleBlockShape;
    VkBool32 residencyStandard3DBlockShape, residencyAlignedMipSize, residencyNonResidentStrict;
} VkPhysicalDeviceSparseProperties;

typedef struct VkPhysicalDeviceProperties {
    uint32_t apiVersion;
    uint32_t driverVersion;
    uint32_t vendorID;
    uint32_t deviceID;
    int32_t deviceType;
    char deviceName[VK_MAX_PHYSICAL_DEVICE_NAME_SIZE];
    uint8_t pipelineCacheUUID[VK_UUID_SIZE];
    VkPhysicalDeviceLimits limits;
    VkPhysicalDeviceSparseProperties sparseProperties;
} VkPhysicalDeviceProperties;

typedef struct VkExtent3D {
    uint32_t width, height, depth;
} VkExtent3D;

typedef struct VkQueueFamilyProperties {
    VkFlags queueFlags;
    uint32_t queueCount;
    uint32_t timestampValidBits;
    VkExtent3D minImageTransferGranularity;
} VkQueueFamilyProperties;

typedef struct VkMemoryType {
    VkFlags propertyFlags;
    uint32_t heapIndex;
} VkMemoryType;

typedef struct VkMemoryHeap {
    VkDeviceSize size;
    VkFlags flags;
} VkMemoryHeap;

typedef struct VkPhysicalDeviceMemoryProperties {
    uint32_t memoryTypeCount;
    VkMemoryType memoryTypes[VK_MAX_MEMORY_TYPES];
    uint32_t memoryHeapCount;
    VkMemoryHeap memoryHeaps[VK_MAX_MEMORY_HEAPS];
} VkPhysicalDeviceMemoryProperties;

typedef struct VkDeviceQueueCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    uint32_t queueFamilyIndex;
    uint32_t queueCount;
    const float *pQueuePriorities;
} VkDeviceQueueCreateInfo;

typedef struct VkDeviceCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    uint32_t queueCreateInfoCount;
    const VkDeviceQueueCreateInfo *pQueueCreateInfos;
    uint32_t enabledLayerCount;
    const char *const *ppEnabledLayerNames;
    uint32_t enabledExtensionCount;
    const char *const *ppEnabledExtensionNames;
    const void *pEnabledFeatures;
} VkDeviceCreateInfo;

typedef struct VkBufferCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    VkDeviceSize size;
    VkFlags usage;
    int32_t sharingMode;
    uint32_t queueFamilyIndexCount;
    const uint32_t *pQueueFamilyIndices;
} VkBufferCreateInfo;

typedef struct VkMemoryRequirements {
    VkDeviceSize size;
    VkDeviceSize alignment;
    uint32_t memoryTypeBits;
} VkMemoryRequirements;

typedef struct VkMemoryAllocateInfo {
    VkStructureType sType;
    const void *pNext;
    VkDeviceSize allocationSize;
    uint32_t memoryTypeIndex;
} VkMemoryAllocateInfo;

typedef struct VkShaderModuleCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    size_t codeSize;
    const uint32_t *pCode;
} VkShaderModuleCreateInfo;

typedef struct VkDescriptorSetLayoutBinding {
    uint32_t binding;
    int32_t descriptorType;
    uint32_t descriptorCount;
    VkFlags stageFlags;
    const void *pImmutableSamplers;
} VkDescriptorSetLayoutBinding;

typedef struct VkDescriptorSetLayoutCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    uint32_t bindingCount;
    const VkDescriptorSetLayoutBinding *pBindings;
} VkDescriptorSetLayoutCreateInfo;

typedef struct VkPushConstantRange {
    VkFlags stageFlags;
    uint32_t offset;
    uint32_t size;
} VkPushConstantRange;

typedef struct VkPipelineLayoutCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    uint32_t setLayoutCount;
    const VkDescriptorSetLayout *pSetLayouts;
    uint32_t pushConstantRangeCount;
    const VkPushConstantRange *pPushConstantRanges;
} VkPipelineLayoutCreateInfo;

typedef struct VkPipelineShaderStageCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    VkFlags stage;
    VkShaderModule module;
    const char *pName;
    const void *pSpecializationInfo;
} VkPipelineShaderStageCreateInfo;

typedef struct VkComputePipelineCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    VkPipelineShaderStageCreateInfo stage;
    VkPipelineLayout layout;
    VkPipeline basePipelineHandle;
    int32_t basePipelineIndex;
} VkComputePipelineCreateInfo;

typedef struct VkDescriptorPoolSize {
    int32_t type;
    uint32_t descriptorCount;
} VkDescriptorPoolSize;

typedef struct VkDescriptorPoolCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    uint32_t maxSets;
    uint32_t poolSizeCount;
    const VkDescriptorPoolSize *pPoolSizes;
} VkDescriptorPoolCreateInfo;

typedef struct VkDescriptorSetAllocateInfo {
    VkStructureType sType;
    const void *pNext;
    VkDescriptorPool descriptorPool;
    uint32_t descriptorSetCount;
    const VkDescriptorSetLayout *pSetLayouts;
} VkDescriptorSetAllocateInfo;

typedef struct VkDescriptorBufferInfo {
    VkBuffer buffer;
    VkDeviceSize offset;
    VkDeviceSize range;
} VkDescriptorBufferInfo;

typedef struct VkWriteDescriptorSet {
    VkStructureType sType;
    const void *pNext;
    VkDescriptorSet dstSet;
    uint32_t dstBinding;
    uint32_t dstArrayElement;
    uint32_t descriptorCount;
    int32_t descriptorType;
    const void *pImageInfo;
    const VkDescriptorBufferInfo *pBufferInfo;
    const void *pTexelBufferView;
} VkWriteDescriptorSet;

typedef struct VkCommandPoolCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    uint32_t queueFamilyIndex;
} VkCommandPoolCreateInfo;

typedef struct VkCommandBufferAllocateInfo {
    VkStructureType sType;
    const void *pNext;
    VkCommandPool commandPool;
    int32_t level;
    uint32_t commandBufferCount;
} VkCommandBufferAllocateInfo;

typedef struct VkCommandBufferBeginInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
    const void *pInheritanceInfo;
} VkCommandBufferBeginInfo;

typedef struct VkMemoryBarrier {
    VkStructureType sType;
    const void *pNext;
    VkFlags srcAccessMask;
    VkFlags dstAccessMask;
} VkMemoryBarrier;

typedef struct VkSubmitInfo {
    VkStructureType sType;
    const void *pNext;
    uint32_t waitSemaphoreCount;
    const VkSemaphore *pWaitSemaphores;
    const VkFlags *pWaitDstStageMask;
    uint32_t commandBufferCount;
    const VkCommandBuffer *pCommandBuffers;
    uint32_t signalSemaphoreCount;
    const VkSemaphore *pSignalSemaphores;
} VkSubmitInfo;

typedef struct VkFenceCreateInfo {
    VkStructureType sType;
    const void *pNext;
    VkFlags flags;
} VkFenceCreateInfo;

/* Layout pins for 64-bit targets (Khronos registry ABI: x86-64 / AArch64 Linux, Android, macOS). */
#define RT_VK_LP64_PIN(cond, msg) _Static_assert(sizeof(void *) != 8 || (cond), msg)
RT_VK_LP64_PIN(offsetof(VkPhysicalDeviceProperties, limits) == 296, "VkPhysicalDeviceProperties.limits offset");
RT_VK_LP64_PIN(offsetof(VkPhysicalDeviceLimits, maxComputeWorkGroupCount) == 220, "maxComputeWorkGroupCount offset");
RT_VK_LP64_PIN(sizeof(VkPhysicalDeviceLimits) == 504, "VkPhysicalDeviceLimits size");
RT_VK_LP64_PIN(sizeof(VkPhysicalDeviceProperties) == 824, "VkPhysicalDeviceProperties size");
RT_VK_LP64_PIN(sizeof(VkPhysicalDeviceMemoryProperties) == 520, "VkPhysicalDeviceMemoryProperties size");
RT_VK_LP64_PIN(sizeof(VkComputePipelineCreateInfo) == 96, "VkComputePipelineCreateInfo size");
RT_VK_LP64_PIN(sizeof(VkWriteDescriptorSet) == 64, "VkWriteDescriptorSet size");
_Static_assert(sizeof(VkQueueFamilyProperties) == 24, "VkQueueFamilyProperties size");
_Static_assert(sizeof(VkExtensionProperties) == 260, "VkExtensionProperties size");

typedef void (RT_VKAPI_PTR *PFN_vkVoidFunction)(void);
typedef PFN_vkVoidFunction (RT_VKAPI_PTR *PFN_vkGetInstanceProcAddr)(VkInstance, const char *);
typedef PFN_vkVoidFunction (RT_VKAPI_PTR *PFN_vkGetDeviceProcAddr)(VkDevice, const char *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkEnumerateInstanceVersion)(uint32_t *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkEnumerateInstanceExtensionProperties)(const char *, uint32_t *, VkExtensionProperties *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreateInstance)(const VkInstanceCreateInfo *, const void *, VkInstance *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyInstance)(VkInstance, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkEnumeratePhysicalDevices)(VkInstance, uint32_t *, VkPhysicalDevice *);
typedef void (RT_VKAPI_PTR *PFN_vkGetPhysicalDeviceProperties)(VkPhysicalDevice, VkPhysicalDeviceProperties *);
typedef void (RT_VKAPI_PTR *PFN_vkGetPhysicalDeviceQueueFamilyProperties)(VkPhysicalDevice, uint32_t *, VkQueueFamilyProperties *);
typedef void (RT_VKAPI_PTR *PFN_vkGetPhysicalDeviceMemoryProperties)(VkPhysicalDevice, VkPhysicalDeviceMemoryProperties *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkEnumerateDeviceExtensionProperties)(VkPhysicalDevice, const char *, uint32_t *, VkExtensionProperties *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreateDevice)(VkPhysicalDevice, const VkDeviceCreateInfo *, const void *, VkDevice *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyDevice)(VkDevice, const void *);
typedef void (RT_VKAPI_PTR *PFN_vkGetDeviceQueue)(VkDevice, uint32_t, uint32_t, VkQueue *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkDeviceWaitIdle)(VkDevice);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreateBuffer)(VkDevice, const VkBufferCreateInfo *, const void *, VkBuffer *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyBuffer)(VkDevice, VkBuffer, const void *);
typedef void (RT_VKAPI_PTR *PFN_vkGetBufferMemoryRequirements)(VkDevice, VkBuffer, VkMemoryRequirements *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkAllocateMemory)(VkDevice, const VkMemoryAllocateInfo *, const void *, VkDeviceMemory *);
typedef void (RT_VKAPI_PTR *PFN_vkFreeMemory)(VkDevice, VkDeviceMemory, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkBindBufferMemory)(VkDevice, VkBuffer, VkDeviceMemory, VkDeviceSize);
typedef VkResult (RT_VKAPI_PTR *PFN_vkMapMemory)(VkDevice, VkDeviceMemory, VkDeviceSize, VkDeviceSize, VkFlags, void **);
typedef void (RT_VKAPI_PTR *PFN_vkUnmapMemory)(VkDevice, VkDeviceMemory);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreateShaderModule)(VkDevice, const VkShaderModuleCreateInfo *, const void *, VkShaderModule *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyShaderModule)(VkDevice, VkShaderModule, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreateDescriptorSetLayout)(VkDevice, const VkDescriptorSetLayoutCreateInfo *, const void *, VkDescriptorSetLayout *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyDescriptorSetLayout)(VkDevice, VkDescriptorSetLayout, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreatePipelineLayout)(VkDevice, const VkPipelineLayoutCreateInfo *, const void *, VkPipelineLayout *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyPipelineLayout)(VkDevice, VkPipelineLayout, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreateComputePipelines)(VkDevice, VkPipelineCache, uint32_t, const VkComputePipelineCreateInfo *, const void *, VkPipeline *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyPipeline)(VkDevice, VkPipeline, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreateDescriptorPool)(VkDevice, const VkDescriptorPoolCreateInfo *, const void *, VkDescriptorPool *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyDescriptorPool)(VkDevice, VkDescriptorPool, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkResetDescriptorPool)(VkDevice, VkDescriptorPool, VkFlags);
typedef VkResult (RT_VKAPI_PTR *PFN_vkAllocateDescriptorSets)(VkDevice, const VkDescriptorSetAllocateInfo *, VkDescriptorSet *);
typedef void (RT_VKAPI_PTR *PFN_vkUpdateDescriptorSets)(VkDevice, uint32_t, const VkWriteDescriptorSet *, uint32_t, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreateCommandPool)(VkDevice, const VkCommandPoolCreateInfo *, const void *, VkCommandPool *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyCommandPool)(VkDevice, VkCommandPool, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkAllocateCommandBuffers)(VkDevice, const VkCommandBufferAllocateInfo *, VkCommandBuffer *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkBeginCommandBuffer)(VkCommandBuffer, const VkCommandBufferBeginInfo *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkEndCommandBuffer)(VkCommandBuffer);
typedef VkResult (RT_VKAPI_PTR *PFN_vkResetCommandBuffer)(VkCommandBuffer, VkFlags);
typedef void (RT_VKAPI_PTR *PFN_vkCmdBindPipeline)(VkCommandBuffer, int32_t, VkPipeline);
typedef void (RT_VKAPI_PTR *PFN_vkCmdBindDescriptorSets)(VkCommandBuffer, int32_t, VkPipelineLayout, uint32_t, uint32_t, const VkDescriptorSet *, uint32_t, const uint32_t *);
typedef void (RT_VKAPI_PTR *PFN_vkCmdPushConstants)(VkCommandBuffer, VkPipelineLayout, VkFlags, uint32_t, uint32_t, const void *);
typedef void (RT_VKAPI_PTR *PFN_vkCmdDispatch)(VkCommandBuffer, uint32_t, uint32_t, uint32_t);
typedef void (RT_VKAPI_PTR *PFN_vkCmdPipelineBarrier)(VkCommandBuffer, VkFlags, VkFlags, VkFlags, uint32_t, const VkMemoryBarrier *, uint32_t, const void *, uint32_t, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkQueueSubmit)(VkQueue, uint32_t, const VkSubmitInfo *, VkFence);
typedef VkResult (RT_VKAPI_PTR *PFN_vkCreateFence)(VkDevice, const VkFenceCreateInfo *, const void *, VkFence *);
typedef void (RT_VKAPI_PTR *PFN_vkDestroyFence)(VkDevice, VkFence, const void *);
typedef VkResult (RT_VKAPI_PTR *PFN_vkWaitForFences)(VkDevice, uint32_t, const VkFence *, VkBool32, uint64_t);
typedef VkResult (RT_VKAPI_PTR *PFN_vkResetFences)(VkDevice, uint32_t, const VkFence *);

#endif /* RT_VULKAN_WANT_ABI && !VULKAN_CORE_H_ */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_ML_RT_VULKAN_OPS_H */
