/* -------------------------------------------------------------------------
 * Apple Silicon Metal GPU backend implementation for Alien-ML, wired into the
 * alien_ml_rt.c daemon through ext/ml/rt_metal_dispatch.h (`--device metal`).
 * RtMetalCtx is single-threaded and pooled buffers returned by rt_metal_alloc
 * are uninitialized. GEMM uses simdgroup_matrix kernels on Apple7+/Mac2 GPUs
 * and falls back to the exact 16x16 kernels for tiny shapes or older GPUs.
 *
 * Compiles cleanly on macOS arm64 with:
 *   clang -fobjc-arc -framework Metal -framework Foundation -Wall -Wextra -Werror
 * and also compiles cleanly without -fobjc-arc (MRC). Enforces 32-lane SIMD
 * width and >= 256 threads per threadgroup at init (failing closed on
 * non-32-lane GPUs). On non-Apple platforms, compiles cleanly as an
 * unavailable stub returning RT_METAL_ERR_UNAVAILABLE (-1).
 * ------------------------------------------------------------------------- */

#define RT_METAL_NO_INLINE_STUBS 1
#include "rt_metal_ops.h"

#if defined(__APPLE__) && RT_METAL_HAVE_GENERATED_MSL

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdio.h>
#include <stdlib.h>

#if defined(__has_feature) && __has_feature(objc_arc)
#define RT_MTL_IS_ARC 1
#define RT_MTL_RETAIN_PTR(obj) ((__bridge_retained void *)(obj))
#define RT_MTL_BORROW_ID(ptr) ((__bridge id)(ptr))
#define RT_MTL_BORROW_DEV(ptr) ((__bridge id<MTLDevice>)(ptr))
#define RT_MTL_BORROW_QUEUE(ptr) ((__bridge id<MTLCommandQueue>)(ptr))
#define RT_MTL_BORROW_LIB(ptr) ((__bridge id<MTLLibrary>)(ptr))
#define RT_MTL_BORROW_PSO(ptr) ((__bridge id<MTLComputePipelineState>)(ptr))
#define RT_MTL_BORROW_BUF(ptr) ((__bridge id<MTLBuffer>)(ptr))
#define RT_MTL_RELEASE_PTR(ptr) do { \
    if ((ptr) != NULL) { \
        id _rt_tmp = (__bridge_transfer id)(ptr); \
        (void)_rt_tmp; \
        (ptr) = NULL; \
    } \
} while (0)
#else
#define RT_MTL_IS_ARC 0
#define RT_MTL_RETAIN_PTR(obj) ((void *)[(obj) retain])
#define RT_MTL_BORROW_ID(ptr) ((id)(ptr))
#define RT_MTL_BORROW_DEV(ptr) ((id<MTLDevice>)(ptr))
#define RT_MTL_BORROW_QUEUE(ptr) ((id<MTLCommandQueue>)(ptr))
#define RT_MTL_BORROW_LIB(ptr) ((id<MTLLibrary>)(ptr))
#define RT_MTL_BORROW_PSO(ptr) ((id<MTLComputePipelineState>)(ptr))
#define RT_MTL_BORROW_BUF(ptr) ((id<MTLBuffer>)(ptr))
#define RT_MTL_RELEASE_PTR(ptr) do { \
    if ((ptr) != NULL) { \
        [(id)(ptr) release]; \
        (ptr) = NULL; \
    } \
} while (0)
#endif

enum {
    RT_METAL_K_GEMM_F32    = 0,
    RT_METAL_K_GEMM_F16    = 1,
    RT_METAL_K_GEMV_F32    = 2,
    RT_METAL_K_GEMV_F16    = 3,
    RT_METAL_K_Q8_0_GEMV   = 4,
    RT_METAL_K_Q4_G32_GEMV = 5,
    RT_METAL_K_RMSNORM_F32 = 6,
    RT_METAL_K_ROPE_F32    = 7,
    RT_METAL_K_SOFTMAX_F32 = 8,
    RT_METAL_K_SDPA_F32    = 9,
    RT_METAL_K_SWIGLU_F32  = 10,
    RT_METAL_K_ADD_F32     = 11,
    RT_METAL_K_EMBED_F32   = 12,
    RT_METAL_K_CAST_F32_F16 = 13,
    RT_METAL_K_CAST_F16_F32 = 14,
    RT_METAL_K_COPY_F32    = 15,
    RT_METAL_K_GEMM_F32_SG = 16,
    RT_METAL_K_GEMM_F16_SG = 17
};

_Static_assert(RT_METAL_K_GEMM_F32_SG == RT_METAL_BASE_KERNEL_COUNT,
               "simdgroup GEMM kernels must follow the base kernel table");
_Static_assert(RT_METAL_K_GEMM_F16_SG + 1 == RT_METAL_KERNEL_COUNT, "kernel table size mismatch");

#define RT_METAL_SLOT_BITS 12
#define RT_METAL_MAX_SLOTS (1u << RT_METAL_SLOT_BITS)
#define RT_METAL_SLOT_MASK (RT_METAL_MAX_SLOTS - 1u)
#define RT_METAL_GEN_MASK  ((UINT64_C(1) << (60 - RT_METAL_SLOT_BITS)) - 1u)
#define RT_METAL_POOL_MAX_ENTRIES 128
#define RT_METAL_POOL_MAX_BYTES   (256ULL * 1024ULL * 1024ULL)
#define RT_METAL_POOL_MAX_SINGLE  (64ULL * 1024ULL * 1024ULL)
#define RT_METAL_MIN_ALLOC_BYTES  16u

typedef struct {
    void *buf_cf;
    size_t logical_bytes;
    size_t alloc_bytes;
    uint64_t gen;
    bool in_use;
} RtMetalSlot;

typedef struct {
    void *buf_cf;
    size_t alloc_bytes;
} RtMetalPoolEntry;

/* Pure-C struct holding retained CF/void* pointers so ARC compiles cleanly. */
struct RtMetalCtx {
    void *device_cf;
    void *queue_cf;
    void *library_cf;
    void *dummy_buf_cf;
    void *pipelines_cf[RT_METAL_KERNEL_COUNT];
    char device_name[128];
    char last_err[256];
    uint64_t max_buffer_bytes;
    bool unified_memory;
    bool sg_available;
    bool sg_enabled;
    uint32_t sdpa_split;     /* 0 = rt_metal_sdpa_auto_split, else forced 1 / 2 / 4 */
    uint64_t active_handles;
    uint64_t live_bytes;
    uint64_t pool_cached_bytes;
    uint64_t pool_hits;
    uint64_t pool_misses;
    uint64_t dispatches;
    size_t pool_len;
    RtMetalPoolEntry pool[RT_METAL_POOL_MAX_ENTRIES];
    RtMetalSlot slots[RT_METAL_MAX_SLOTS];
};

typedef struct {
    uint32_t M;
    uint32_t N;
    uint32_t K;
    uint32_t trans_a;
    uint32_t trans_b;
} RtMetalGemmParams;

typedef struct {
    uint32_t N;
    uint32_t K;
    uint32_t trans_b;
    uint32_t group_size;
} RtMetalGemvParams;

typedef struct {
    uint32_t rows;
    uint32_t D;
    float eps;
    uint32_t has_weight;
} RtMetalRmsNormParams;

typedef struct {
    uint32_t rows;
    uint32_t S;
    uint32_t D;
    uint32_t bwd;
    uint32_t pos_off;
} RtMetalRopeParams;

typedef struct {
    uint32_t rows;
    uint32_t D;
} RtMetalSoftmaxParams;

typedef struct {
    uint32_t B;
    uint32_t H;
    uint32_t H_kv;
    uint32_t Sq;
    uint32_t Sk;
    uint32_t D;
    float scale;
    uint32_t causal;
    uint32_t Sk_cap;
    uint32_t split;
} RtMetalSdpaParams;

typedef struct {
    uint32_t n;
} RtMetalElemParams;

typedef struct {
    uint32_t T;
    uint32_t D;
    uint32_t V;
    uint32_t id_kind;
} RtMetalEmbedParams;

/* Mirrors MSL CopyParams: 4 x uint then 6 x ulong (8-byte aligned, 64 bytes). */
typedef struct {
    uint32_t n0, n1, n2, pad;
    uint64_t src_off, src_s0, src_s1;
    uint64_t dst_off, dst_s0, dst_s1;
} RtMetalCopyParams;

_Static_assert(sizeof(RtMetalCopyParams) == 64, "RtMetalCopyParams must match MSL CopyParams");
_Static_assert(sizeof(RtMetalSdpaParams) == 40, "RtMetalSdpaParams must match MSL SdpaParams");

static void rt_metal_set_err(RtMetalCtx *ctx, const char *msg) {
    if (!ctx) return;
    snprintf(ctx->last_err, sizeof(ctx->last_err), "%s", msg ? msg : "");
}

static size_t rt_metal_round_alloc(size_t nbytes) {
    if (nbytes <= RT_METAL_MIN_ALLOC_BYTES) return RT_METAL_MIN_ALLOC_BYTES;
    if (nbytes <= 4096u) {
        size_t p = RT_METAL_MIN_ALLOC_BYTES;
        while (p < nbytes) p <<= 1;
        return p;
    }
    /* Round up to 4 KiB page multiple without overflow. */
    if (nbytes > SIZE_MAX - 4095u) return nbytes;
    return (nbytes + 4095u) & ~(size_t)4095u;
}

static RtMetalSlot *rt_metal_resolve(RtMetalCtx *ctx, uint64_t handle) {
    /* Handles carry 60 meaningful bits; reject forged handles with any of the top 4 bits set so
     * they cannot alias a live (slot, generation) pair. */
    if (!ctx || handle == 0 || (handle >> 60) != 0u) return NULL;
    uint32_t idx = (uint32_t)(handle & RT_METAL_SLOT_MASK);
    uint64_t gen = (handle >> RT_METAL_SLOT_BITS) & RT_METAL_GEN_MASK;
    RtMetalSlot *s = &ctx->slots[idx];
    if (!s->in_use || s->gen != gen || s->buf_cf == NULL) return NULL;
    return s;
}

static bool rt_metal_mul_u64(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_metal_dims_ok(uint64_t a, uint64_t b, uint64_t c) {
    return a <= RT_METAL_MAX_DIM && b <= RT_METAL_MAX_DIM && c <= RT_METAL_MAX_DIM;
}

static RtMetalStatus rt_metal_commit_and_wait(RtMetalCtx *ctx, id<MTLCommandBuffer> cmd) {
    [cmd commit];
    [cmd waitUntilCompleted];
    if (cmd.status != MTLCommandBufferStatusCompleted || cmd.error != nil) {
        const char *desc = cmd.error ? cmd.error.localizedDescription.UTF8String : "command failed";
        rt_metal_set_err(ctx, desc ? desc : "Metal command buffer failed");
        return RT_METAL_ERR_EXEC;
    }
    ctx->dispatches++;
    return RT_METAL_OK;
}

/* Disables fast math so every kernel keeps strict IEEE-754 semantics. */
static void rt_metal_strict_math(MTLCompileOptions *opts) {
#if defined(__MAC_15_0) && __MAC_OS_X_VERSION_MAX_ALLOWED >= __MAC_15_0
    if (@available(macOS 15.0, *)) {
        opts.mathMode = MTLMathModeSafe;
    } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        opts.fastMathEnabled = NO;
#pragma clang diagnostic pop
    }
#else
    opts.fastMathEnabled = NO;
#endif
}

/* simdgroup_matrix (SIMD-scoped matrix multiply) needs an Apple7+ or Mac2 family GPU. */
static bool rt_metal_device_has_sg(id<MTLDevice> dev) {
    if (@available(macOS 11.0, *)) {
        return [dev supportsFamily:MTLGPUFamilyApple7] || [dev supportsFamily:MTLGPUFamilyMac2];
    }
    return false;
}

bool rt_metal_is_available(void) {
    @autoreleasepool {
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
        bool ok = (dev != nil);
#if !RT_MTL_IS_ARC
        [dev release];
#endif
        return ok;
    }
}

RtMetalStatus rt_metal_init(RtMetalCtx **out_ctx, char *errbuf, size_t errsz) {
    if (!out_ctx) return RT_METAL_ERR_INVALID_ARG;
    *out_ctx = NULL;

    @autoreleasepool {
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
        if (dev == nil) {
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "No Metal GPU device available");
            return RT_METAL_ERR_UNAVAILABLE;
        }
        id<MTLCommandQueue> queue = [dev newCommandQueue];
        if (queue == nil) {
#if !RT_MTL_IS_ARC
            [dev release];
#endif
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "Failed to create MTLCommandQueue");
            return RT_METAL_ERR_OOM;
        }

        /* Attempt 0 compiles the full library (with simdgroup_matrix GEMM) on Apple7+/Mac2 GPUs;
         * attempt 1 drops that section via ALIEN_NO_SIMDGROUP_MATRIX so older GPUs still work. */
        bool sg_compiled = false;
        NSError *err = nil;
        NSString *src = [NSString stringWithUTF8String:rt_metal_msl_source()];
        id<MTLLibrary> lib = nil;
        for (int attempt = rt_metal_device_has_sg(dev) ? 0 : 1; attempt < 2 && lib == nil; ++attempt) {
            MTLCompileOptions *opts = [[MTLCompileOptions alloc] init];
            rt_metal_strict_math(opts);
            if (attempt == 1) opts.preprocessorMacros = @{ @"ALIEN_NO_SIMDGROUP_MATRIX" : @"1" };
            err = nil;
            lib = [dev newLibraryWithSource:src options:opts error:&err];
#if !RT_MTL_IS_ARC
            [opts release];
#endif
            sg_compiled = (lib != nil && attempt == 0);
        }
        if (lib == nil) {
            const char *msg = err ? err.localizedDescription.UTF8String : "MSL compile failed";
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg ? msg : "MSL compile failed");
#if !RT_MTL_IS_ARC
            [queue release];
            [dev release];
#endif
            return RT_METAL_ERR_COMPILE;
        }

        RtMetalCtx *ctx = (RtMetalCtx *)calloc(1, sizeof(RtMetalCtx));
        if (!ctx) {
#if !RT_MTL_IS_ARC
            [lib release];
            [queue release];
            [dev release];
#endif
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "Out of host memory for RtMetalCtx");
            return RT_METAL_ERR_OOM;
        }

        ctx->device_cf  = RT_MTL_RETAIN_PTR(dev);
        ctx->queue_cf   = RT_MTL_RETAIN_PTR(queue);
        ctx->library_cf = RT_MTL_RETAIN_PTR(lib);
        /* Ownership transferred into ctx under MRC; release local references now so
         * every subsequent error path only needs rt_metal_destroy(ctx). */
#if !RT_MTL_IS_ARC
        [lib release];
        [queue release];
        [dev release];
#endif
        id<MTLDevice> cdev = RT_MTL_BORROW_DEV(ctx->device_cf);
        id<MTLLibrary> clib = RT_MTL_BORROW_LIB(ctx->library_cf);
        ctx->max_buffer_bytes = (uint64_t)cdev.maxBufferLength;
        ctx->unified_memory = cdev.hasUnifiedMemory ? true : false;
        const char *dname = cdev.name.UTF8String;
        snprintf(ctx->device_name, sizeof(ctx->device_name), "%s", dname ? dname : "Apple Metal GPU");

        id<MTLBuffer> dummy = [cdev newBufferWithLength:RT_METAL_MIN_ALLOC_BYTES
                                                options:MTLResourceStorageModeShared];
        if (dummy == nil) {
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "Failed to allocate Metal dummy buffer");
            rt_metal_destroy(ctx);
            return RT_METAL_ERR_OOM;
        }
        ctx->dummy_buf_cf = RT_MTL_RETAIN_PTR(dummy);
#if !RT_MTL_IS_ARC
        [dummy release];
#endif

        for (int i = 0; i < RT_METAL_KERNEL_COUNT; ++i) {
            /* simdgroup GEMM pipelines are optional: any failure there only disables that path. */
            bool optional = i >= RT_METAL_BASE_KERNEL_COUNT;
            if (optional && !sg_compiled) continue;
            const char *kname = rt_metal_kernel_name(i);
            NSString *ns_name = [NSString stringWithUTF8String:kname];
            id<MTLFunction> fn = [clib newFunctionWithName:ns_name];
            if (fn == nil && optional) {
                sg_compiled = false;
                continue;
            }
            if (fn == nil) {
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "Missing MSL function: %s", kname);
                rt_metal_destroy(ctx);
                return RT_METAL_ERR_COMPILE;
            }
            NSError *perr = nil;
            id<MTLComputePipelineState> pso = [cdev newComputePipelineStateWithFunction:fn error:&perr];
#if !RT_MTL_IS_ARC
            [fn release];
#endif
            if (pso == nil && optional) {
                sg_compiled = false;
                continue;
            }
            if (pso == nil) {
                const char *pmsg = perr ? perr.localizedDescription.UTF8String : "pipeline failed";
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s: %s", kname, pmsg ? pmsg : "");
                rt_metal_destroy(ctx);
                return RT_METAL_ERR_COMPILE;
            }
            /* Shaders assume 32-lane simdgroups and up to 256-thread threadgroups (128 for the
             * simdgroup GEMM). Fail closed on non-32-lane or narrow-TG GPUs instead of silently
             * corrupting reductions; an unsuitable optional pipeline only disables its path. */
            NSUInteger need_tg = optional ? 128u : 256u;
            if (optional && (pso.threadExecutionWidth != 32u || pso.maxTotalThreadsPerThreadgroup < need_tg)) {
#if !RT_MTL_IS_ARC
                [pso release];
#endif
                sg_compiled = false;
                continue;
            }
            if (pso.threadExecutionWidth != 32u || pso.maxTotalThreadsPerThreadgroup < need_tg) {
                if (errbuf && errsz > 0) {
                    snprintf(errbuf, errsz,
                             "Metal GPU unsupported for %s (simdWidth=%lu maxTG=%lu, require 32 and >=256)",
                             kname, (unsigned long)pso.threadExecutionWidth,
                             (unsigned long)pso.maxTotalThreadsPerThreadgroup);
                }
#if !RT_MTL_IS_ARC
                [pso release];
#endif
                rt_metal_destroy(ctx);
                return RT_METAL_ERR_UNAVAILABLE;
            }
            ctx->pipelines_cf[i] = RT_MTL_RETAIN_PTR(pso);
#if !RT_MTL_IS_ARC
            [pso release];
#endif
        }

        if (!sg_compiled) {
            RT_MTL_RELEASE_PTR(ctx->pipelines_cf[RT_METAL_K_GEMM_F32_SG]);
            RT_MTL_RELEASE_PTR(ctx->pipelines_cf[RT_METAL_K_GEMM_F16_SG]);
        }
        const char *no_sg = getenv("ALIEN_METAL_NO_SIMDGROUP");
        ctx->sg_available = sg_compiled;
        ctx->sg_enabled = sg_compiled && !(no_sg && strcmp(no_sg, "1") == 0);
        *out_ctx = ctx;
        return RT_METAL_OK;
    }
}

RtMetalStatus rt_metal_pool_trim(RtMetalCtx *ctx) {
    if (!ctx) return RT_METAL_ERR_INVALID_ARG;
    @autoreleasepool {
        for (size_t i = 0; i < ctx->pool_len; ++i) {
            RT_MTL_RELEASE_PTR(ctx->pool[i].buf_cf);
            ctx->pool[i].alloc_bytes = 0;
        }
        ctx->pool_len = 0;
        ctx->pool_cached_bytes = 0;
    }
    return RT_METAL_OK;
}

void rt_metal_destroy(RtMetalCtx *ctx) {
    if (!ctx) return;
    @autoreleasepool {
        for (uint32_t i = 0; i < RT_METAL_MAX_SLOTS; ++i) {
            if (ctx->slots[i].in_use) {
                RT_MTL_RELEASE_PTR(ctx->slots[i].buf_cf);
                ctx->slots[i].in_use = false;
                ctx->slots[i].logical_bytes = 0;
                ctx->slots[i].alloc_bytes = 0;
            }
        }
        ctx->active_handles = 0;
        ctx->live_bytes = 0;
        rt_metal_pool_trim(ctx);
        for (int i = 0; i < RT_METAL_KERNEL_COUNT; ++i) {
            RT_MTL_RELEASE_PTR(ctx->pipelines_cf[i]);
        }
        RT_MTL_RELEASE_PTR(ctx->dummy_buf_cf);
        RT_MTL_RELEASE_PTR(ctx->library_cf);
        RT_MTL_RELEASE_PTR(ctx->queue_cf);
        RT_MTL_RELEASE_PTR(ctx->device_cf);
    }
    free(ctx);
}

RtMetalStatus rt_metal_info(const RtMetalCtx *ctx, RtMetalInfo *out_info) {
    if (!ctx || !out_info) return RT_METAL_ERR_INVALID_ARG;
    memset(out_info, 0, sizeof(*out_info));
    snprintf(out_info->device_name, sizeof(out_info->device_name), "%s", ctx->device_name);
    out_info->max_buffer_bytes    = ctx->max_buffer_bytes;
    out_info->unified_memory      = ctx->unified_memory;
    out_info->available           = (ctx->device_cf != NULL);
    out_info->active_handles      = ctx->active_handles;
    out_info->live_bytes          = ctx->live_bytes;
    out_info->pool_cached_buffers = (uint64_t)ctx->pool_len;
    out_info->pool_cached_bytes   = ctx->pool_cached_bytes;
    out_info->pool_hits           = ctx->pool_hits;
    out_info->pool_misses         = ctx->pool_misses;
    out_info->dispatches          = ctx->dispatches;
    out_info->simdgroup_matrix    = ctx->sg_available;
    out_info->simdgroup_enabled   = ctx->sg_enabled;
    return RT_METAL_OK;
}

RtMetalStatus rt_metal_sync(RtMetalCtx *ctx) {
    if (!ctx) return RT_METAL_ERR_INVALID_ARG;
    /* All ops currently waitUntilCompleted; fence on queue to be explicit. */
    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        if (cmd == nil) return RT_METAL_ERR_EXEC;
        [cmd commit];
        [cmd waitUntilCompleted];
        return (cmd.status == MTLCommandBufferStatusCompleted) ? RT_METAL_OK : RT_METAL_ERR_EXEC;
    }
}

const char *rt_metal_last_error(const RtMetalCtx *ctx) {
    return ctx ? ctx->last_err : "NULL Metal context";
}

uint64_t rt_metal_active_handles(const RtMetalCtx *ctx) {
    return ctx ? ctx->active_handles : 0;
}

RtMetalStatus rt_metal_alloc(RtMetalCtx *ctx, size_t nbytes, uint64_t *out_handle) {
    if (!ctx || !out_handle) return RT_METAL_ERR_INVALID_ARG;
    *out_handle = 0;

    size_t alloc_bytes = rt_metal_round_alloc(nbytes);
    if ((uint64_t)alloc_bytes > ctx->max_buffer_bytes) {
        rt_metal_set_err(ctx, "Requested Metal buffer exceeds device maxBufferLength");
        return RT_METAL_ERR_OOM;
    }

    int free_idx = -1;
    for (uint32_t i = 0; i < RT_METAL_MAX_SLOTS; ++i) {
        if (!ctx->slots[i].in_use) {
            free_idx = (int)i;
            break;
        }
    }
    if (free_idx < 0) {
        rt_metal_set_err(ctx, "Metal handle table exhausted");
        return RT_METAL_ERR_OOM;
    }

    void *buf_cf = NULL;
    /* Check pool for an exact size-class match first. */
    for (size_t i = 0; i < ctx->pool_len; ++i) {
        if (ctx->pool[i].alloc_bytes == alloc_bytes) {
            buf_cf = ctx->pool[i].buf_cf;
            ctx->pool_cached_bytes -= alloc_bytes;
            ctx->pool[i] = ctx->pool[ctx->pool_len - 1];
            ctx->pool_len--;
            ctx->pool_hits++;
            break;
        }
    }

    if (buf_cf == NULL) {
        @autoreleasepool {
            id<MTLDevice> dev = RT_MTL_BORROW_DEV(ctx->device_cf);
            id<MTLBuffer> buf = [dev newBufferWithLength:alloc_bytes
                                                 options:MTLResourceStorageModeShared];
            if (buf == nil) {
                rt_metal_set_err(ctx, "MTLDevice newBufferWithLength failed");
                return RT_METAL_ERR_OOM;
            }
            buf_cf = RT_MTL_RETAIN_PTR(buf);
#if !RT_MTL_IS_ARC
            [buf release];
#endif
        }
        ctx->pool_misses++;
    }

    RtMetalSlot *s = &ctx->slots[free_idx];
    s->gen = (s->gen + 1u) & RT_METAL_GEN_MASK;
    if (s->gen == 0) s->gen = 1u;
    s->buf_cf = buf_cf;
    s->logical_bytes = nbytes;
    s->alloc_bytes = alloc_bytes;
    s->in_use = true;
    ctx->active_handles++;
    ctx->live_bytes += (uint64_t)alloc_bytes;
    *out_handle = (s->gen << RT_METAL_SLOT_BITS) | (uint64_t)(uint32_t)free_idx;
    return RT_METAL_OK;
}

RtMetalStatus rt_metal_free(RtMetalCtx *ctx, uint64_t handle) {
    RtMetalSlot *s = rt_metal_resolve(ctx, handle);
    if (!s) return RT_METAL_ERR_BAD_HANDLE;

    void *buf_cf = s->buf_cf;
    size_t alloc_bytes = s->alloc_bytes;
    s->buf_cf = NULL;
    s->logical_bytes = 0;
    s->alloc_bytes = 0;
    s->in_use = false;
    ctx->active_handles--;
    ctx->live_bytes -= (uint64_t)alloc_bytes;

    if (alloc_bytes <= RT_METAL_POOL_MAX_SINGLE &&
        ctx->pool_len < RT_METAL_POOL_MAX_ENTRIES &&
        ctx->pool_cached_bytes + (uint64_t)alloc_bytes <= RT_METAL_POOL_MAX_BYTES) {
        ctx->pool[ctx->pool_len].buf_cf = buf_cf;
        ctx->pool[ctx->pool_len].alloc_bytes = alloc_bytes;
        ctx->pool_len++;
        ctx->pool_cached_bytes += (uint64_t)alloc_bytes;
    } else {
        @autoreleasepool {
            RT_MTL_RELEASE_PTR(buf_cf);
        }
    }
    return RT_METAL_OK;
}

RtMetalStatus rt_metal_upload(RtMetalCtx *ctx, uint64_t handle, const void *src, size_t nbytes) {
    RtMetalSlot *s = rt_metal_resolve(ctx, handle);
    if (!s) return RT_METAL_ERR_BAD_HANDLE;
    if (nbytes > s->logical_bytes) return RT_METAL_ERR_INVALID_ARG;
    if (nbytes == 0) return RT_METAL_OK;
    if (!src) return RT_METAL_ERR_INVALID_ARG;
    id<MTLBuffer> buf = RT_MTL_BORROW_BUF(s->buf_cf);
    memcpy([buf contents], src, nbytes);
    return RT_METAL_OK;
}

RtMetalStatus rt_metal_download(RtMetalCtx *ctx, uint64_t handle, void *dst, size_t nbytes) {
    RtMetalSlot *s = rt_metal_resolve(ctx, handle);
    if (!s) return RT_METAL_ERR_BAD_HANDLE;
    if (nbytes > s->logical_bytes) return RT_METAL_ERR_INVALID_ARG;
    if (nbytes == 0) return RT_METAL_OK;
    if (!dst) return RT_METAL_ERR_INVALID_ARG;
    id<MTLBuffer> buf = RT_MTL_BORROW_BUF(s->buf_cf);
    memcpy(dst, [buf contents], nbytes);
    return RT_METAL_OK;
}

static RtMetalStatus rt_metal_gemm_impl(RtMetalCtx *ctx, int kidx, int sg_kidx, size_t elem_bytes,
                                        uint64_t h_a, uint64_t h_b, uint64_t h_c,
                                        uint32_t M, uint32_t N, uint32_t K,
                                        bool trans_a, bool trans_b) {
    RtMetalSlot *sa = rt_metal_resolve(ctx, h_a);
    RtMetalSlot *sb = rt_metal_resolve(ctx, h_b);
    RtMetalSlot *sc = rt_metal_resolve(ctx, h_c);
    if (!sa || !sb || !sc) return RT_METAL_ERR_BAD_HANDLE;
    if (M == 0 || N == 0) return RT_METAL_OK;
    if (!rt_metal_dims_ok(M, N, K)) return RT_METAL_ERR_OVERFLOW;
    uint64_t mk = 0, kn = 0, mn = 0, a_bytes = 0, b_bytes = 0, c_bytes = 0;
    if (!rt_metal_mul_u64(M, K, &mk) || !rt_metal_mul_u64(K, N, &kn) ||
        !rt_metal_mul_u64(M, N, &mn) ||
        !rt_metal_mul_u64(mk, elem_bytes, &a_bytes) ||
        !rt_metal_mul_u64(kn, elem_bytes, &b_bytes) ||
        !rt_metal_mul_u64(mn, elem_bytes, &c_bytes)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    if (sa->logical_bytes < a_bytes || sb->logical_bytes < b_bytes || sc->logical_bytes < c_bytes) {
        return RT_METAL_ERR_INVALID_ARG;
    }
    if (K == 0) {
        id<MTLBuffer> bc = RT_MTL_BORROW_BUF(sc->buf_cf);
        memset([bc contents], 0, (size_t)c_bytes);
        return RT_METAL_OK;
    }

    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[kidx]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;

        /* simdgroup_matrix path: 64x64 tiles, 4 simdgroups (128 threads) per threadgroup. */
        bool use_sg = ctx->sg_enabled && M >= 16u && N >= 16u && K >= 16u &&
                      ctx->pipelines_cf[sg_kidx] != NULL;
        if (use_sg) pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[sg_kidx]);
        RtMetalGemmParams p = { M, N, K, trans_a ? 1u : 0u, trans_b ? 1u : 0u };
        [enc setComputePipelineState:pso];
        [enc setBuffer:RT_MTL_BORROW_BUF(sa->buf_cf) offset:0 atIndex:0];
        [enc setBuffer:RT_MTL_BORROW_BUF(sb->buf_cf) offset:0 atIndex:1];
        [enc setBuffer:RT_MTL_BORROW_BUF(sc->buf_cf) offset:0 atIndex:2];
        [enc setBytes:&p length:sizeof(p) atIndex:3];
        uint32_t tile = use_sg ? 64u : 16u;
        MTLSize tg = use_sg ? MTLSizeMake(128, 1, 1) : MTLSizeMake(16, 16, 1);
        MTLSize grid = MTLSizeMake((NSUInteger)((N - 1u) / tile + 1u),
                                   (NSUInteger)((M - 1u) / tile + 1u), 1);
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

RtMetalStatus rt_metal_gemm_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_c,
                                uint32_t M, uint32_t N, uint32_t K, bool trans_a, bool trans_b) {
    return rt_metal_gemm_impl(ctx, RT_METAL_K_GEMM_F32, RT_METAL_K_GEMM_F32_SG, sizeof(float), h_a, h_b, h_c,
                              M, N, K, trans_a, trans_b);
}

RtMetalStatus rt_metal_gemm_f16(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_c,
                                uint32_t M, uint32_t N, uint32_t K, bool trans_a, bool trans_b) {
    return rt_metal_gemm_impl(ctx, RT_METAL_K_GEMM_F16, RT_METAL_K_GEMM_F16_SG, sizeof(uint16_t), h_a, h_b, h_c,
                              M, N, K, trans_a, trans_b);
}

static RtMetalStatus rt_metal_gemv_impl(RtMetalCtx *ctx, int kidx, size_t elem_bytes,
                                        uint64_t h_a, uint64_t h_b, uint64_t h_y,
                                        uint32_t N, uint32_t K, bool trans_b) {
    RtMetalSlot *sa = rt_metal_resolve(ctx, h_a);
    RtMetalSlot *sb = rt_metal_resolve(ctx, h_b);
    RtMetalSlot *sy = rt_metal_resolve(ctx, h_y);
    if (!sa || !sb || !sy) return RT_METAL_ERR_BAD_HANDLE;
    if (N == 0) return RT_METAL_OK;
    if (!rt_metal_dims_ok(N, K, 0)) return RT_METAL_ERR_OVERFLOW;
    uint64_t nk = 0, a_bytes = 0, b_bytes = 0, y_bytes = 0;
    if (!rt_metal_mul_u64(N, K, &nk) ||
        !rt_metal_mul_u64(K, elem_bytes, &a_bytes) ||
        !rt_metal_mul_u64(nk, elem_bytes, &b_bytes) ||
        !rt_metal_mul_u64(N, elem_bytes, &y_bytes)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    if (sa->logical_bytes < a_bytes || sb->logical_bytes < b_bytes || sy->logical_bytes < y_bytes) {
        return RT_METAL_ERR_INVALID_ARG;
    }
    if (K == 0) {
        memset([RT_MTL_BORROW_BUF(sy->buf_cf) contents], 0, (size_t)y_bytes);
        return RT_METAL_OK;
    }

    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[kidx]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;

        RtMetalGemvParams p = { N, K, trans_b ? 1u : 0u, 0u };
        [enc setComputePipelineState:pso];
        [enc setBuffer:RT_MTL_BORROW_BUF(sa->buf_cf) offset:0 atIndex:0];
        [enc setBuffer:RT_MTL_BORROW_BUF(sb->buf_cf) offset:0 atIndex:1];
        [enc setBuffer:RT_MTL_BORROW_BUF(sy->buf_cf) offset:0 atIndex:2];
        [enc setBytes:&p length:sizeof(p) atIndex:3];
        /* 4 simdgroups (128 threads) per threadgroup -> 4 output rows per TG. */
        MTLSize tg = MTLSizeMake(128, 1, 1);
        MTLSize grid = MTLSizeMake((NSUInteger)((N - 1u) / 4u + 1u), 1, 1);
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

RtMetalStatus rt_metal_gemv_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_y,
                                uint32_t N, uint32_t K, bool trans_b) {
    return rt_metal_gemv_impl(ctx, RT_METAL_K_GEMV_F32, sizeof(float), h_a, h_b, h_y, N, K, trans_b);
}

RtMetalStatus rt_metal_gemv_f16(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_y,
                                uint32_t N, uint32_t K, bool trans_b) {
    return rt_metal_gemv_impl(ctx, RT_METAL_K_GEMV_F16, sizeof(uint16_t), h_a, h_b, h_y, N, K, trans_b);
}

RtMetalStatus rt_metal_q8_0_gemv(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_w, uint64_t h_s,
                                 uint64_t h_y, uint32_t N, uint32_t K) {
    RtMetalSlot *sa = rt_metal_resolve(ctx, h_a);
    RtMetalSlot *sw = rt_metal_resolve(ctx, h_w);
    RtMetalSlot *ss = rt_metal_resolve(ctx, h_s);
    RtMetalSlot *sy = rt_metal_resolve(ctx, h_y);
    if (!sa || !sw || !ss || !sy) return RT_METAL_ERR_BAD_HANDLE;
    if (N == 0) return RT_METAL_OK;
    if (!rt_metal_dims_ok(N, K, 0)) return RT_METAL_ERR_OVERFLOW;
    uint64_t nk = 0, a_bytes = 0, s_bytes = 0, y_bytes = 0;
    if (!rt_metal_mul_u64(N, K, &nk) ||
        !rt_metal_mul_u64(K, sizeof(float), &a_bytes) ||
        !rt_metal_mul_u64(N, sizeof(float), &s_bytes) ||
        !rt_metal_mul_u64(N, sizeof(float), &y_bytes)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    if (sa->logical_bytes < a_bytes || sw->logical_bytes < nk ||
        ss->logical_bytes < s_bytes || sy->logical_bytes < y_bytes) {
        return RT_METAL_ERR_INVALID_ARG;
    }
    if (K == 0) {
        memset([RT_MTL_BORROW_BUF(sy->buf_cf) contents], 0, (size_t)y_bytes);
        return RT_METAL_OK;
    }

    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[RT_METAL_K_Q8_0_GEMV]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;

        RtMetalGemvParams p = { N, K, 1u, 0u };
        [enc setComputePipelineState:pso];
        [enc setBuffer:RT_MTL_BORROW_BUF(sa->buf_cf) offset:0 atIndex:0];
        [enc setBuffer:RT_MTL_BORROW_BUF(sw->buf_cf) offset:0 atIndex:1];
        [enc setBuffer:RT_MTL_BORROW_BUF(ss->buf_cf) offset:0 atIndex:2];
        [enc setBuffer:RT_MTL_BORROW_BUF(sy->buf_cf) offset:0 atIndex:3];
        [enc setBytes:&p length:sizeof(p) atIndex:4];
        /* 4 simdgroups x 2 rows (ALIEN_QV_ROWS) = 8 output rows per 128-thread TG. */
        MTLSize tg = MTLSizeMake(128, 1, 1);
        MTLSize grid = MTLSizeMake((NSUInteger)((N - 1u) / 8u + 1u), 1, 1);
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

RtMetalStatus rt_metal_q4_g32_gemv(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_w, uint64_t h_s,
                                   uint64_t h_y, uint32_t N, uint32_t K, uint32_t group_size) {
    RtMetalSlot *sa = rt_metal_resolve(ctx, h_a);
    RtMetalSlot *sw = rt_metal_resolve(ctx, h_w);
    RtMetalSlot *ss = rt_metal_resolve(ctx, h_s);
    RtMetalSlot *sy = rt_metal_resolve(ctx, h_y);
    if (!sa || !sw || !ss || !sy) return RT_METAL_ERR_BAD_HANDLE;
    if (N == 0) return RT_METAL_OK;
    if (group_size == 0 || (group_size & 1u) != 0u || (K % group_size) != 0u) {
        return RT_METAL_ERR_INVALID_ARG;
    }
    if (!rt_metal_dims_ok(N, K, group_size)) return RT_METAL_ERR_OVERFLOW;
    uint64_t a_bytes = 0, w_bytes = 0, ng = K / group_size, n_ng = 0, s_bytes = 0, y_bytes = 0;
    if (!rt_metal_mul_u64(K, sizeof(float), &a_bytes) ||
        !rt_metal_mul_u64(N, K / 2u, &w_bytes) ||
        !rt_metal_mul_u64(N, ng, &n_ng) ||
        !rt_metal_mul_u64(n_ng, sizeof(float), &s_bytes) ||
        !rt_metal_mul_u64(N, sizeof(float), &y_bytes)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    if (sa->logical_bytes < a_bytes || sw->logical_bytes < w_bytes ||
        ss->logical_bytes < s_bytes || sy->logical_bytes < y_bytes) {
        return RT_METAL_ERR_INVALID_ARG;
    }
    if (K == 0) {
        memset([RT_MTL_BORROW_BUF(sy->buf_cf) contents], 0, (size_t)y_bytes);
        return RT_METAL_OK;
    }

    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[RT_METAL_K_Q4_G32_GEMV]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;

        RtMetalGemvParams p = { N, K, 1u, group_size };
        [enc setComputePipelineState:pso];
        [enc setBuffer:RT_MTL_BORROW_BUF(sa->buf_cf) offset:0 atIndex:0];
        [enc setBuffer:RT_MTL_BORROW_BUF(sw->buf_cf) offset:0 atIndex:1];
        [enc setBuffer:RT_MTL_BORROW_BUF(ss->buf_cf) offset:0 atIndex:2];
        [enc setBuffer:RT_MTL_BORROW_BUF(sy->buf_cf) offset:0 atIndex:3];
        [enc setBytes:&p length:sizeof(p) atIndex:4];
        /* 4 simdgroups x 2 rows (ALIEN_QV_ROWS) = 8 output rows per 128-thread TG. */
        MTLSize tg = MTLSizeMake(128, 1, 1);
        MTLSize grid = MTLSizeMake((NSUInteger)((N - 1u) / 8u + 1u), 1, 1);
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

RtMetalStatus rt_metal_rmsnorm_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_w, uint64_t h_y,
                                   uint32_t rows, uint32_t D, float eps) {
    RtMetalSlot *sx = rt_metal_resolve(ctx, h_x);
    RtMetalSlot *sy = rt_metal_resolve(ctx, h_y);
    RtMetalSlot *sw = (h_w != 0) ? rt_metal_resolve(ctx, h_w) : NULL;
    if (!sx || !sy || (h_w != 0 && !sw)) return RT_METAL_ERR_BAD_HANDLE;
    if (rows == 0 || D == 0) return RT_METAL_OK;
    if (!rt_metal_dims_ok(rows, D, 0)) return RT_METAL_ERR_OVERFLOW;
    uint64_t rd = 0, xy_bytes = 0, w_bytes = 0;
    if (!rt_metal_mul_u64(rows, D, &rd) ||
        !rt_metal_mul_u64(rd, sizeof(float), &xy_bytes) ||
        !rt_metal_mul_u64(D, sizeof(float), &w_bytes)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    if (sx->logical_bytes < xy_bytes || sy->logical_bytes < xy_bytes ||
        (sw && sw->logical_bytes < w_bytes)) {
        return RT_METAL_ERR_INVALID_ARG;
    }

    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[RT_METAL_K_RMSNORM_F32]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;

        RtMetalRmsNormParams p = { rows, D, eps, sw ? 1u : 0u };
        [enc setComputePipelineState:pso];
        [enc setBuffer:RT_MTL_BORROW_BUF(sx->buf_cf) offset:0 atIndex:0];
        [enc setBuffer:RT_MTL_BORROW_BUF(sw ? sw->buf_cf : ctx->dummy_buf_cf) offset:0 atIndex:1];
        [enc setBuffer:RT_MTL_BORROW_BUF(sy->buf_cf) offset:0 atIndex:2];
        [enc setBytes:&p length:sizeof(p) atIndex:3];
        MTLSize tg = MTLSizeMake(256, 1, 1);
        MTLSize grid = MTLSizeMake(rows, 1, 1);
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

RtMetalStatus rt_metal_rope_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_cos, uint64_t h_sin,
                                uint64_t h_y, uint32_t rows, uint32_t S, uint32_t D, bool bwd) {
    return rt_metal_rope_ex_f32(ctx, h_x, h_cos, h_sin, h_y, rows, S, D, 0u, bwd);
}

RtMetalStatus rt_metal_rope_ex_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_cos, uint64_t h_sin,
                                   uint64_t h_y, uint32_t rows, uint32_t S, uint32_t D,
                                   uint32_t pos_off, bool bwd) {
    RtMetalSlot *sx = rt_metal_resolve(ctx, h_x);
    RtMetalSlot *sc = rt_metal_resolve(ctx, h_cos);
    RtMetalSlot *ss = rt_metal_resolve(ctx, h_sin);
    RtMetalSlot *sy = rt_metal_resolve(ctx, h_y);
    if (!sx || !sc || !ss || !sy) return RT_METAL_ERR_BAD_HANDLE;
    if (rows == 0 || D <= 1) return RT_METAL_OK;
    if (S == 0 || (D & 1u) != 0u) return RT_METAL_ERR_INVALID_ARG;
    if (!rt_metal_dims_ok(rows, D, (uint64_t)pos_off + (uint64_t)S)) return RT_METAL_ERR_OVERFLOW;
    uint32_t half_d = D >> 1;
    uint64_t rd = 0, xy_bytes = 0, sh = 0, cs_bytes = 0, total = 0;
    if (!rt_metal_mul_u64(rows, D, &rd) ||
        !rt_metal_mul_u64(rd, sizeof(float), &xy_bytes) ||
        !rt_metal_mul_u64((uint64_t)pos_off + (uint64_t)S, half_d, &sh) ||
        !rt_metal_mul_u64(sh, sizeof(float), &cs_bytes) ||
        !rt_metal_mul_u64(rows, half_d, &total)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    /* One thread per (row, k) pair indexed by a 32-bit thread_position_in_grid. */
    if (total > (uint64_t)RT_METAL_MAX_DIM) return RT_METAL_ERR_OVERFLOW;
    if (sx->logical_bytes < xy_bytes || sy->logical_bytes < xy_bytes ||
        sc->logical_bytes < cs_bytes || ss->logical_bytes < cs_bytes) {
        return RT_METAL_ERR_INVALID_ARG;
    }

    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[RT_METAL_K_ROPE_F32]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;

        RtMetalRopeParams p = { rows, S, D, bwd ? 1u : 0u, pos_off };
        [enc setComputePipelineState:pso];
        [enc setBuffer:RT_MTL_BORROW_BUF(sx->buf_cf) offset:0 atIndex:0];
        [enc setBuffer:RT_MTL_BORROW_BUF(sc->buf_cf) offset:0 atIndex:1];
        [enc setBuffer:RT_MTL_BORROW_BUF(ss->buf_cf) offset:0 atIndex:2];
        [enc setBuffer:RT_MTL_BORROW_BUF(sy->buf_cf) offset:0 atIndex:3];
        [enc setBytes:&p length:sizeof(p) atIndex:4];
        MTLSize tg = MTLSizeMake(256, 1, 1);
        MTLSize grid = MTLSizeMake((NSUInteger)((total - 1u) / 256u + 1u), 1, 1);
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

RtMetalStatus rt_metal_softmax_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y,
                                   uint32_t rows, uint32_t D) {
    RtMetalSlot *sx = rt_metal_resolve(ctx, h_x);
    RtMetalSlot *sy = rt_metal_resolve(ctx, h_y);
    if (!sx || !sy) return RT_METAL_ERR_BAD_HANDLE;
    if (rows == 0 || D == 0) return RT_METAL_OK;
    if (!rt_metal_dims_ok(rows, D, 0)) return RT_METAL_ERR_OVERFLOW;
    uint64_t rd = 0, xy_bytes = 0;
    if (!rt_metal_mul_u64(rows, D, &rd) || !rt_metal_mul_u64(rd, sizeof(float), &xy_bytes)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    if (sx->logical_bytes < xy_bytes || sy->logical_bytes < xy_bytes) {
        return RT_METAL_ERR_INVALID_ARG;
    }

    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[RT_METAL_K_SOFTMAX_F32]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;

        RtMetalSoftmaxParams p = { rows, D };
        [enc setComputePipelineState:pso];
        [enc setBuffer:RT_MTL_BORROW_BUF(sx->buf_cf) offset:0 atIndex:0];
        [enc setBuffer:RT_MTL_BORROW_BUF(sy->buf_cf) offset:0 atIndex:1];
        [enc setBytes:&p length:sizeof(p) atIndex:2];
        MTLSize tg = MTLSizeMake(256, 1, 1);
        MTLSize grid = MTLSizeMake(rows, 1, 1);
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

RtMetalStatus rt_metal_causal_sdpa_f32(RtMetalCtx *ctx, uint64_t h_q, uint64_t h_k, uint64_t h_v,
                                       uint64_t h_o, uint32_t B, uint32_t H, uint32_t H_kv,
                                       uint32_t Sq, uint32_t Sk, uint32_t D,
                                       float scale, bool causal) {
    return rt_metal_sdpa_strided_f32(ctx, h_q, h_k, h_v, h_o, B, H, H_kv, Sq, Sk, Sk, D, scale, causal);
}

RtMetalStatus rt_metal_sdpa_strided_f32(RtMetalCtx *ctx, uint64_t h_q, uint64_t h_k, uint64_t h_v,
                                        uint64_t h_o, uint32_t B, uint32_t H, uint32_t H_kv,
                                        uint32_t Sq, uint32_t Sk, uint32_t Sk_cap, uint32_t D,
                                        float scale, bool causal) {
    RtMetalSlot *sq = rt_metal_resolve(ctx, h_q);
    RtMetalSlot *sk = rt_metal_resolve(ctx, h_k);
    RtMetalSlot *sv = rt_metal_resolve(ctx, h_v);
    RtMetalSlot *so = rt_metal_resolve(ctx, h_o);
    if (!sq || !sk || !sv || !so) return RT_METAL_ERR_BAD_HANDLE;
    if (B == 0 || H == 0 || Sq == 0 || D == 0) return RT_METAL_OK;
    if (H_kv == 0 || (H % H_kv) != 0u || Sk > Sk_cap) return RT_METAL_ERR_INVALID_ARG;
    if (!rt_metal_dims_ok(Sk_cap, 0, 0)) return RT_METAL_ERR_OVERFLOW;
    uint64_t bh = 0, bh_kv = 0, q_elems = 0, kv_elems = 0, q_bytes = 0, kv_bytes = 0;
    if (!rt_metal_mul_u64(B, H, &bh) ||
        !rt_metal_mul_u64(B, H_kv, &bh_kv) ||
        !rt_metal_mul_u64(bh, Sq, &q_elems) || !rt_metal_mul_u64(q_elems, D, &q_elems) ||
        !rt_metal_mul_u64(bh_kv, Sk_cap, &kv_elems) || !rt_metal_mul_u64(kv_elems, D, &kv_elems) ||
        !rt_metal_mul_u64(q_elems, sizeof(float), &q_bytes) ||
        !rt_metal_mul_u64(kv_elems, sizeof(float), &kv_bytes)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    /* The shader indexes (b, h) and Sq/Sk/D with 32-bit counters (bh < B * H in uint). */
    if (bh > (uint64_t)RT_METAL_MAX_DIM || !rt_metal_dims_ok(Sq, Sk, D)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    /* Query rows per (batch, kv head): (H / H_kv) * Sq, indexed by a 32-bit row counter. */
    uint64_t nrows = (uint64_t)(H / H_kv) * (uint64_t)Sq;
    if (nrows > (uint64_t)RT_METAL_MAX_DIM) return RT_METAL_ERR_OVERFLOW;
    if (sq->logical_bytes < q_bytes || so->logical_bytes < q_bytes ||
        sk->logical_bytes < kv_bytes || sv->logical_bytes < kv_bytes) {
        return RT_METAL_ERR_INVALID_ARG;
    }
    if (Sk == 0) {
        memset([RT_MTL_BORROW_BUF(so->buf_cf) contents], 0, (size_t)q_bytes);
        return RT_METAL_OK;
    }

    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[RT_METAL_K_SDPA_F32]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;

        uint32_t split = ctx->sdpa_split ? ctx->sdpa_split : rt_metal_sdpa_auto_split(nrows, bh_kv);
        uint32_t rows_per_tg = 4u / split;
        RtMetalSdpaParams p = { B, H, H_kv, Sq, Sk, D, scale, causal ? 1u : 0u, Sk_cap, split };
        [enc setComputePipelineState:pso];
        [enc setBuffer:RT_MTL_BORROW_BUF(sq->buf_cf) offset:0 atIndex:0];
        [enc setBuffer:RT_MTL_BORROW_BUF(sk->buf_cf) offset:0 atIndex:1];
        [enc setBuffer:RT_MTL_BORROW_BUF(sv->buf_cf) offset:0 atIndex:2];
        [enc setBuffer:RT_MTL_BORROW_BUF(so->buf_cf) offset:0 atIndex:3];
        [enc setBytes:&p length:sizeof(p) atIndex:4];
        /* 4 simdgroups per TG: 4 / split query rows of one (batch, kv head), split simdgroups each. */
        MTLSize tg = MTLSizeMake(128, 1, 1);
        MTLSize grid = MTLSizeMake((NSUInteger)((nrows - 1u) / rows_per_tg + 1u), (NSUInteger)bh_kv, 1);
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

RtMetalStatus rt_metal_swiglu_f32(RtMetalCtx *ctx, uint64_t h_gate, uint64_t h_up,
                                  uint64_t h_out, uint32_t n) {
    RtMetalSlot *sg = rt_metal_resolve(ctx, h_gate);
    RtMetalSlot *su = rt_metal_resolve(ctx, h_up);
    RtMetalSlot *so = rt_metal_resolve(ctx, h_out);
    if (!sg || !su || !so) return RT_METAL_ERR_BAD_HANDLE;
    if (n == 0) return RT_METAL_OK;
    if (!rt_metal_dims_ok(n, 0, 0)) return RT_METAL_ERR_OVERFLOW;
    uint64_t bytes = 0;
    if (!rt_metal_mul_u64(n, sizeof(float), &bytes)) return RT_METAL_ERR_OVERFLOW;
    if (sg->logical_bytes < bytes || su->logical_bytes < bytes || so->logical_bytes < bytes) {
        return RT_METAL_ERR_INVALID_ARG;
    }

    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[RT_METAL_K_SWIGLU_F32]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;

        RtMetalElemParams p = { n };
        [enc setComputePipelineState:pso];
        [enc setBuffer:RT_MTL_BORROW_BUF(sg->buf_cf) offset:0 atIndex:0];
        [enc setBuffer:RT_MTL_BORROW_BUF(su->buf_cf) offset:0 atIndex:1];
        [enc setBuffer:RT_MTL_BORROW_BUF(so->buf_cf) offset:0 atIndex:2];
        [enc setBytes:&p length:sizeof(p) atIndex:3];
        MTLSize tg = MTLSizeMake(256, 1, 1);
        MTLSize grid = MTLSizeMake((NSUInteger)((n - 1u) / 256u + 1u), 1, 1);
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

/* Encodes one compute dispatch binding bufs[0..nbufs) then params at index nbufs, and waits. */
static RtMetalStatus rt_metal_encode(RtMetalCtx *ctx, int kidx, RtMetalSlot *const *bufs, int nbufs,
                                     const void *params, size_t psz, MTLSize grid, MTLSize tg) {
    @autoreleasepool {
        id<MTLCommandQueue> queue = RT_MTL_BORROW_QUEUE(ctx->queue_cf);
        id<MTLComputePipelineState> pso = RT_MTL_BORROW_PSO(ctx->pipelines_cf[kidx]);
        id<MTLCommandBuffer> cmd = [queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = [cmd computeCommandEncoder];
        if (!cmd || !enc) return RT_METAL_ERR_EXEC;
        [enc setComputePipelineState:pso];
        for (int i = 0; i < nbufs; ++i) {
            [enc setBuffer:RT_MTL_BORROW_BUF(bufs[i]->buf_cf) offset:0 atIndex:(NSUInteger)i];
        }
        [enc setBytes:params length:psz atIndex:(NSUInteger)nbufs];
        [enc dispatchThreadgroups:grid threadsPerThreadgroup:tg];
        [enc endEncoding];
        return rt_metal_commit_and_wait(ctx, cmd);
    }
}

/* One 256-thread threadgroup per 256 elements of a 1D range (n >= 1). */
static MTLSize rt_metal_grid_1d(uint64_t n) {
    return MTLSizeMake((NSUInteger)((n - 1u) / 256u + 1u), 1, 1);
}

/* Resolves an elementwise op's handles and checks each holds n elements of the given sizes. */
static RtMetalStatus rt_metal_elem_check(RtMetalCtx *ctx, RtMetalSlot **out, const uint64_t *hs,
                                         const size_t *es, int nh, uint32_t n) {
    for (int i = 0; i < nh; ++i) {
        out[i] = rt_metal_resolve(ctx, hs[i]);
        if (!out[i]) return RT_METAL_ERR_BAD_HANDLE;
    }
    if (!rt_metal_dims_ok(n, 0, 0)) return RT_METAL_ERR_OVERFLOW;
    for (int i = 0; i < nh; ++i) {
        uint64_t need = 0;
        if (!rt_metal_mul_u64(n, es[i], &need)) return RT_METAL_ERR_OVERFLOW;
        if (out[i]->logical_bytes < need) return RT_METAL_ERR_INVALID_ARG;
    }
    return RT_METAL_OK;
}

RtMetalStatus rt_metal_add_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_out, uint32_t n) {
    RtMetalSlot *sl[3];
    const uint64_t hs[3] = { h_a, h_b, h_out };
    const size_t es[3] = { 4u, 4u, 4u };
    RtMetalStatus st = rt_metal_elem_check(ctx, sl, hs, es, 3, n);
    if (st != RT_METAL_OK || n == 0) return st;
    RtMetalElemParams p = { n };
    return rt_metal_encode(ctx, RT_METAL_K_ADD_F32, sl, 3, &p, sizeof(p), rt_metal_grid_1d(n),
                           MTLSizeMake(256, 1, 1));
}

/* Shared body of the two cast directions (src/dst element sizes differ). */
static RtMetalStatus rt_metal_cast_impl(RtMetalCtx *ctx, int kidx, uint64_t h_x, uint64_t h_y,
                                        size_t es_x, size_t es_y, uint32_t n) {
    RtMetalSlot *sl[2];
    const uint64_t hs[2] = { h_x, h_y };
    const size_t es[2] = { es_x, es_y };
    RtMetalStatus st = rt_metal_elem_check(ctx, sl, hs, es, 2, n);
    if (st != RT_METAL_OK || n == 0) return st;
    if (sl[0] == sl[1]) return RT_METAL_ERR_INVALID_ARG;
    RtMetalElemParams p = { n };
    return rt_metal_encode(ctx, kidx, sl, 2, &p, sizeof(p), rt_metal_grid_1d(n), MTLSizeMake(256, 1, 1));
}

RtMetalStatus rt_metal_cast_f32_to_f16(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y, uint32_t n) {
    return rt_metal_cast_impl(ctx, RT_METAL_K_CAST_F32_F16, h_x, h_y, 4u, 2u, n);
}

RtMetalStatus rt_metal_cast_f16_to_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y, uint32_t n) {
    return rt_metal_cast_impl(ctx, RT_METAL_K_CAST_F16_F32, h_x, h_y, 2u, 4u, n);
}

RtMetalStatus rt_metal_embed_f32(RtMetalCtx *ctx, uint64_t h_table, uint64_t h_ids, uint64_t h_out,
                                 uint32_t T, uint32_t D, uint32_t V, RtMetalIdKind id_kind) {
    RtMetalSlot *st_ = rt_metal_resolve(ctx, h_table);
    RtMetalSlot *si = rt_metal_resolve(ctx, h_ids);
    RtMetalSlot *so = rt_metal_resolve(ctx, h_out);
    if (!st_ || !si || !so) return RT_METAL_ERR_BAD_HANDLE;
    if (id_kind != RT_METAL_ID_U32 && id_kind != RT_METAL_ID_I32 && id_kind != RT_METAL_ID_I64) {
        return RT_METAL_ERR_INVALID_ARG;
    }
    if (T == 0 || D == 0) return RT_METAL_OK;
    if (!rt_metal_dims_ok(T, D, V)) return RT_METAL_ERR_OVERFLOW;
    uint64_t td = 0, vd = 0, ids_bytes = 0, out_bytes = 0, table_bytes = 0;
    size_t id_bytes = (id_kind == RT_METAL_ID_I64) ? 8u : 4u;
    /* V * D can reach 2^62, so every byte size is overflow-checked (V = D = 2^31: vd * 4 wraps to 0). */
    if (!rt_metal_mul_u64(T, D, &td) || !rt_metal_mul_u64(V, D, &vd) ||
        !rt_metal_mul_u64(T, id_bytes, &ids_bytes) || !rt_metal_mul_u64(td, sizeof(float), &out_bytes) ||
        !rt_metal_mul_u64(vd, sizeof(float), &table_bytes)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    if (td > (uint64_t)RT_METAL_MAX_DIM) return RT_METAL_ERR_OVERFLOW;
    if (si->logical_bytes < ids_bytes || so->logical_bytes < out_bytes ||
        st_->logical_bytes < table_bytes || so == st_ || so == si) {
        return RT_METAL_ERR_INVALID_ARG;
    }
    /* Shared storage: validate the ids on the host so a bad token fails deterministically. */
    if (!rt_metal_embed_ids_ok([RT_MTL_BORROW_BUF(si->buf_cf) contents], T, V, id_kind)) {
        rt_metal_set_err(ctx, "embed token id out of range [0, V)");
        return RT_METAL_ERR_INVALID_ARG;
    }
    RtMetalSlot *sl[3] = { st_, si, so };
    RtMetalEmbedParams p = { T, D, V, (uint32_t)id_kind };
    return rt_metal_encode(ctx, RT_METAL_K_EMBED_F32, sl, 3, &p, sizeof(p), rt_metal_grid_1d(td),
                           MTLSizeMake(256, 1, 1));
}

RtMetalStatus rt_metal_copy_strided_f32(RtMetalCtx *ctx, uint64_t h_src, uint64_t h_dst,
                                        const RtMetalCopy3D *c) {
    RtMetalSlot *ss = rt_metal_resolve(ctx, h_src);
    RtMetalSlot *sd = rt_metal_resolve(ctx, h_dst);
    if (!ss || !sd) return RT_METAL_ERR_BAD_HANDLE;
    if (!c || ss == sd) return RT_METAL_ERR_INVALID_ARG;
    RtMetalStatus st = rt_metal_copy3d_check(c, (uint64_t)(ss->logical_bytes / 4u),
                                             (uint64_t)(sd->logical_bytes / 4u));
    if (st != RT_METAL_OK || c->n0 == 0u || c->n1 == 0u || c->n2 == 0u) return st;
    RtMetalSlot *sl[2] = { ss, sd };
    RtMetalCopyParams p = { c->n0, c->n1, c->n2, 0u, c->src_off, c->src_s0, c->src_s1,
                            c->dst_off, c->dst_s0, c->dst_s1 };
    MTLSize grid = MTLSizeMake((NSUInteger)((c->n2 - 1u) / 32u + 1u), (NSUInteger)((c->n1 - 1u) / 4u + 1u),
                               (NSUInteger)c->n0);
    return rt_metal_encode(ctx, RT_METAL_K_COPY_F32, sl, 2, &p, sizeof(p), grid, MTLSizeMake(32, 4, 1));
}

RtMetalStatus rt_metal_set_simdgroup(RtMetalCtx *ctx, bool enable) {
    if (!ctx) return RT_METAL_ERR_INVALID_ARG;
    if (enable && !ctx->sg_available) return RT_METAL_ERR_UNAVAILABLE;
    ctx->sg_enabled = enable;
    return RT_METAL_OK;
}

bool rt_metal_simdgroup_active(const RtMetalCtx *ctx) {
    return ctx ? ctx->sg_enabled : false;
}

RtMetalStatus rt_metal_set_sdpa_split(RtMetalCtx *ctx, uint32_t split) {
    if (!ctx) return RT_METAL_ERR_INVALID_ARG;
    if (split != 0u && split != 1u && split != 2u && split != 4u) return RT_METAL_ERR_INVALID_ARG;
    ctx->sdpa_split = split;
    return RT_METAL_OK;
}

void *rt_metal_buffer_contents(RtMetalCtx *ctx, uint64_t handle, size_t *out_logical_bytes) {
    RtMetalSlot *s = rt_metal_resolve(ctx, handle);
    if (out_logical_bytes) *out_logical_bytes = s ? s->logical_bytes : 0u;
    if (!s) return NULL;
    return [RT_MTL_BORROW_BUF(s->buf_cf) contents];
}

#else /* !defined(__APPLE__) || !RT_METAL_HAVE_GENERATED_MSL: clean C11 unavailable stubs */

bool rt_metal_is_available(void) { return false; }

RtMetalStatus rt_metal_init(RtMetalCtx **out_ctx, char *errbuf, size_t errsz) {
    if (out_ctx) *out_ctx = NULL;
    if (errbuf && errsz > 0) {
#if defined(__APPLE__)
        const char *msg = "Metal backend built without generated MSL (ALIEN_ML_HAVE_GENERATED_MSL)";
#else
        const char *msg = "Metal backend requires Apple Silicon / macOS (__APPLE__)";
#endif
        size_t len = strlen(msg);
        if (len >= errsz) len = errsz - 1;
        memcpy(errbuf, msg, len);
        errbuf[len] = '\0';
    }
    return RT_METAL_ERR_UNAVAILABLE;
}

void rt_metal_destroy(RtMetalCtx *ctx) { (void)ctx; }

RtMetalStatus rt_metal_info(const RtMetalCtx *ctx, RtMetalInfo *out_info) {
    (void)ctx;
    if (out_info) memset(out_info, 0, sizeof(*out_info));
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_sync(RtMetalCtx *ctx) { (void)ctx; return RT_METAL_ERR_UNAVAILABLE; }
const char *rt_metal_last_error(const RtMetalCtx *ctx) { (void)ctx; return "Metal unavailable"; }
uint64_t rt_metal_active_handles(const RtMetalCtx *ctx) { (void)ctx; return 0; }

RtMetalStatus rt_metal_alloc(RtMetalCtx *ctx, size_t nbytes, uint64_t *out_handle) {
    (void)ctx; (void)nbytes;
    if (out_handle) *out_handle = 0;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_free(RtMetalCtx *ctx, uint64_t handle) {
    (void)ctx; (void)handle;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_upload(RtMetalCtx *ctx, uint64_t handle, const void *src, size_t nbytes) {
    (void)ctx; (void)handle; (void)src; (void)nbytes;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_download(RtMetalCtx *ctx, uint64_t handle, void *dst, size_t nbytes) {
    (void)ctx; (void)handle; (void)dst; (void)nbytes;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_pool_trim(RtMetalCtx *ctx) { (void)ctx; return RT_METAL_ERR_UNAVAILABLE; }

RtMetalStatus rt_metal_gemm_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_c,
                                uint32_t M, uint32_t N, uint32_t K, bool trans_a, bool trans_b) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_c; (void)M; (void)N; (void)K;
    (void)trans_a; (void)trans_b;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_gemm_f16(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_c,
                                uint32_t M, uint32_t N, uint32_t K, bool trans_a, bool trans_b) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_c; (void)M; (void)N; (void)K;
    (void)trans_a; (void)trans_b;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_gemv_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_y,
                                uint32_t N, uint32_t K, bool trans_b) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_y; (void)N; (void)K; (void)trans_b;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_gemv_f16(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_y,
                                uint32_t N, uint32_t K, bool trans_b) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_y; (void)N; (void)K; (void)trans_b;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_q8_0_gemv(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_w, uint64_t h_s,
                                 uint64_t h_y, uint32_t N, uint32_t K) {
    (void)ctx; (void)h_a; (void)h_w; (void)h_s; (void)h_y; (void)N; (void)K;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_q4_g32_gemv(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_w, uint64_t h_s,
                                   uint64_t h_y, uint32_t N, uint32_t K, uint32_t group_size) {
    (void)ctx; (void)h_a; (void)h_w; (void)h_s; (void)h_y; (void)N; (void)K; (void)group_size;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_rmsnorm_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_w, uint64_t h_y,
                                   uint32_t rows, uint32_t D, float eps) {
    (void)ctx; (void)h_x; (void)h_w; (void)h_y; (void)rows; (void)D; (void)eps;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_rope_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_cos, uint64_t h_sin,
                                uint64_t h_y, uint32_t rows, uint32_t S, uint32_t D, bool bwd) {
    (void)ctx; (void)h_x; (void)h_cos; (void)h_sin; (void)h_y; (void)rows; (void)S; (void)D; (void)bwd;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_softmax_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y,
                                   uint32_t rows, uint32_t D) {
    (void)ctx; (void)h_x; (void)h_y; (void)rows; (void)D;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_causal_sdpa_f32(RtMetalCtx *ctx, uint64_t h_q, uint64_t h_k, uint64_t h_v,
                                       uint64_t h_o, uint32_t B, uint32_t H, uint32_t H_kv,
                                       uint32_t Sq, uint32_t Sk, uint32_t D,
                                       float scale, bool causal) {
    (void)ctx; (void)h_q; (void)h_k; (void)h_v; (void)h_o; (void)B; (void)H; (void)H_kv;
    (void)Sq; (void)Sk; (void)D; (void)scale; (void)causal;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_swiglu_f32(RtMetalCtx *ctx, uint64_t h_gate, uint64_t h_up,
                                  uint64_t h_out, uint32_t n) {
    (void)ctx; (void)h_gate; (void)h_up; (void)h_out; (void)n;
    return RT_METAL_ERR_UNAVAILABLE;
}


RtMetalStatus rt_metal_rope_ex_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_cos, uint64_t h_sin,
                                   uint64_t h_y, uint32_t rows, uint32_t S, uint32_t D,
                                   uint32_t pos_off, bool bwd) {
    (void)ctx; (void)h_x; (void)h_cos; (void)h_sin; (void)h_y; (void)rows; (void)S; (void)D;
    (void)pos_off; (void)bwd;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_sdpa_strided_f32(RtMetalCtx *ctx, uint64_t h_q, uint64_t h_k, uint64_t h_v,
                                        uint64_t h_o, uint32_t B, uint32_t H, uint32_t H_kv,
                                        uint32_t Sq, uint32_t Sk, uint32_t Sk_cap, uint32_t D,
                                        float scale, bool causal) {
    (void)ctx; (void)h_q; (void)h_k; (void)h_v; (void)h_o; (void)B; (void)H; (void)H_kv;
    (void)Sq; (void)Sk; (void)Sk_cap; (void)D; (void)scale; (void)causal;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_add_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_out, uint32_t n) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_out; (void)n;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_embed_f32(RtMetalCtx *ctx, uint64_t h_table, uint64_t h_ids, uint64_t h_out,
                                 uint32_t T, uint32_t D, uint32_t V, RtMetalIdKind id_kind) {
    (void)ctx; (void)h_table; (void)h_ids; (void)h_out; (void)T; (void)D; (void)V; (void)id_kind;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_cast_f32_to_f16(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y, uint32_t n) {
    (void)ctx; (void)h_x; (void)h_y; (void)n;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_cast_f16_to_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y, uint32_t n) {
    (void)ctx; (void)h_x; (void)h_y; (void)n;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_copy_strided_f32(RtMetalCtx *ctx, uint64_t h_src, uint64_t h_dst,
                                        const RtMetalCopy3D *c) {
    (void)ctx; (void)h_src; (void)h_dst; (void)c;
    return RT_METAL_ERR_UNAVAILABLE;
}

RtMetalStatus rt_metal_set_simdgroup(RtMetalCtx *ctx, bool enable) {
    (void)ctx; (void)enable;
    return RT_METAL_ERR_UNAVAILABLE;
}

bool rt_metal_simdgroup_active(const RtMetalCtx *ctx) { (void)ctx; return false; }

RtMetalStatus rt_metal_set_sdpa_split(RtMetalCtx *ctx, uint32_t split) {
    (void)ctx; (void)split;
    return RT_METAL_ERR_UNAVAILABLE;
}

void *rt_metal_buffer_contents(RtMetalCtx *ctx, uint64_t handle, size_t *out_logical_bytes) {
    (void)ctx; (void)handle;
    if (out_logical_bytes) *out_logical_bytes = 0;
    return NULL;
}

#endif /* defined(__APPLE__) */
