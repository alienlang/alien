#include "rt_common.h"
#include "rt_path_guard.h"
#include "rt_cublas.h"
#include "rt_cublaslt.h"
#include "rt_cuda_kernels.h"
/* CR1-W1 begin */
#include "rt_cpu_bf16.h"
/* CR1-W1 end */
#include "rt_neon_ops.h"
#include "rt_metal_ops.h"
#include "rt_vulkan_dispatch.h" /* public types only in legacy single-TU builds */
#include "rt_metal_dispatch.h"
#include "rt_qdecode.h"
#include "rt_ops.h"
#include "rt_gemm.h"
/* CR1-W3 begin */
#include "rt_cpu_fused_ops.h"
/* CR1-W3 end */
#include "rt_tbe_ops.h"
#include "rt_dyn_emb.h"
/* CR1-W2 begin */
#include "rt_interact_ops.h"
/* CR1-W2 end */
#include "rt_dist.h"
#include "rt_cuda_sm90a_wgmma.h"
#include "rt_cuda_flash_b128.h"
#include "rt_cuda_flash_bwd_v2.h"
#include "rt_cuda_flash_attn.h"
#include "rt_cuda_graph.h"
#include "rt_cuda_recsys.h"
#include "rt_cuda_plan_ops.h"
#include "rt_qgemm_fp8.h"
#include "rt_cuda_streams.h"
#include "rt_cuda_fsdp_overlap.h"
#include "rt_dist_shm_dma.h"
#include "rt_hybrid_tbe.h"
#include "rt_cuda_skinny_gemm.h"
#include "rt_cuda_xform_ops.h"
#include "rt_cuda_vit_fused.h"
#include "rt_cuda_recsys_v2.h"
#include "rt_cuda_optim.h"
#include "rt_cuda_optim_guard.h" /* CR11-W3 */
#include "rt_cuda_quant.h"
#include "rt_cuda_paged_attn.h"
#include "rt_cuda_kv_quant.h"
#include "rt_cuda_lora.h"
#include "rt_cuda_sampling.h"
#include "rt_cuda_quant_w4_turbo.h"
#include "rt_shm.h"
/* CR1-W4 begin */
#include "rt_ann_ops.h"
/* CR1-W4 end */

#define RT_VULKAN_EXIT_UNAVAILABLE 4

/* Automatic selection accepts only integrated or discrete GPUs.
 * Virtual GPUs and software ICDs require explicit Vulkan selection. */
static RtVulkanStatus rt_open_vulkan(RtState *st, bool automatic, char *err, size_t cap) {
#ifdef ALIEN_ML_WITH_VULKAN
    RtVulkanCtx *ctx = NULL;
    RtVulkanStatus rc = rt_vulkan_init(&ctx, err, cap);
    if (rc != RT_VULKAN_OK) return rc;
    RtVulkanInfo info;
    (void)rt_vulkan_info(ctx, &info);
    if (automatic && (info.device_type != 1u && info.device_type != 2u)) {
        rt_vulkan_destroy(ctx);
        return RT_VULKAN_ERR_UNAVAILABLE;
    }
    st->vulkan = ctx;
    st->vulkan_auto = automatic;
    st->device_id = 0;
    snprintf(st->device_name, sizeof(st->device_name), "%.*s", (int)sizeof(st->device_name) - 1, info.device_name);
    for (char *p = st->device_name; *p; ++p) {
        if (*p <= ' ' || *p > '~' || *p == '=') *p = '_';
    }
    return RT_VULKAN_OK;
#else
    (void)st;
    (void)automatic;
    snprintf(err, cap, "runtime was built without Vulkan support");
    return RT_VULKAN_ERR_UNAVAILABLE;
#endif
}

static void rt_close_vulkan(RtState *st) {
#ifdef ALIEN_ML_WITH_VULKAN
    if (st->vulkan) rt_vulkan_destroy(st->vulkan);
    st->vulkan = NULL;
#else
    (void)st;
#endif
}

#ifdef ALIEN_ML_WITH_VULKAN
/* Generic GEMM is shared by the single-command and BATCH paths. Unsupported
 * slots/shapes stay on the CPU; auto also falls back after a Vulkan failure. */
static int rt_vk_try_gemm(RtState *st, const RtSlot *a, const RtSlot *b, int64_t m, int64_t n, int64_t k,
                          bool ta, bool tb, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if ((st->vulkan_auto && st->deterministic) || !a || !b || a->dtype != DT_F32 ||
        b->dtype != DT_F32 || a->is_mmap || b->is_mmap || m <= 0 || n <= 0 || k <= 0 ||
        m > RT_VULKAN_MAX_ELEMS || n > RT_VULKAN_MAX_ELEMS || k > RT_VULKAN_MAX_ELEMS ||
        !a->host_ptr || !b->host_ptr || a->numel < m*k || b->numel < k*n) return 0;
    int slot = rt_alloc_slot_ex(st, DT_F32, m*n, false, out_h, errbuf, errsz);
    if (slot < 0) { strcpy(errcode, "ERR_OOM"); return -1; }
    RtMtlErr e = {errcode, errbuf, errsz};
    if (rt_vk_gemm(st, a, b, &st->slots[slot], (uint32_t)m, (uint32_t)n, (uint32_t)k, ta, tb, &e)) return 1;
    rt_free_slot_idx(st, slot);
    *out_h = 0;
    if (!st->vulkan_auto) return -1;
    errcode[0] = '\0';
    if (errsz) errbuf[0] = '\0';
    return 0;
}
#endif

/* Stream-ordered 64-bit fill. CUDA caps gridDim.x at 2^31 - 1, and rt_cuda_grid_1d_capped computes
 * ceil(work / 256) without overflow and clamps to 131072 (<= INT32_MAX); alien_fill_u64 grid-strides
 * in 64-bit with vectorized 16B stores when 16B-aligned (work = max(numel >> 1, 1)) and a scalar u64
 * tail loop when misaligned (work = numel), so a capped grid still writes all numel elements. */
static bool rt_cuda_fill_u64_async(RtState *st, CUdeviceptr dst, uint64_t val, uint64_t numel,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    if (numel == 0) return true;
    void *params[3] = { &dst, &val, &numel };
    bool aligned16 = (dst & (CUdeviceptr)15) == 0;
    uint64_t work = aligned16 ? ((numel >> 1) > 0 ? (numel >> 1) : 1ULL) : numel;
    unsigned int gx = rt_cuda_grid_1d_capped(work, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_fill_u64, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "alien_fill_u64 failed: %d", r);
    st->cuda_launches++;
    return true;
}

#define RT_IO_CHUNK_BYTES (16ULL * 1024ULL * 1024ULL)

static bool rt_read_fd_exact(int fd, void *buf, size_t len) {
    uint8_t *p = (uint8_t *)buf;
    size_t off = 0;
    while (off < len) {
        ssize_t n = read(fd, p + off, len - off);
        if (n < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (n == 0) return false;
        off += (size_t)n;
    }
    return true;
}

static void rt_bulk_cleanup(RtState *st);

static volatile sig_atomic_t g_stop = 0;

static void rt_sig_handler(int sig) {
    (void)sig;
    g_stop = 1;
}

/* -------------------------------------------------------------------------
 * File I/O and Slot / Blob Management
 * ------------------------------------------------------------------------- */

static bool rt_write_file_all(int fd, const void *buf, size_t len) {
    const uint8_t *p = (const uint8_t *)buf;
    size_t off = 0;
    while (off < len) {
        ssize_t n = write(fd, p + off, len - off);
        if (n < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (n == 0) return false;
        off += (size_t)n;
    }
    return true;
}

static bool rt_write_mmap_to_fd(int bfd, const void *src, size_t nbytes, bool *out_sigbus) {
    if (out_sigbus) *out_sigbus = false;
    if (nbytes == 0) return true;
    size_t chunk_sz = nbytes < (1024ULL * 1024ULL) ? nbytes : (1024ULL * 1024ULL);
    uint8_t *tmp = (uint8_t *)malloc(chunk_sz);
    if (!tmp) return false;
    size_t off = 0;
    bool ok = true;
    while (off < nbytes) {
        size_t take = nbytes - off;
        if (take > chunk_sz) take = chunk_sz;
        if (!rt_memcpy_sigbus_guarded(tmp, (const uint8_t *)src + off, take)) {
            if (out_sigbus) *out_sigbus = true;
            ok = false;
            break;
        }
        if (!rt_write_file_all(bfd, tmp, take)) {
            ok = false;
            break;
        }
        off += take;
    }
    free(tmp);
    return ok;
}

static bool rt_read_file_all(int dirfd, const char *name, uint8_t **out_buf, size_t *out_len) {
    /* O_NONBLOCK: a FIFO planted under the blob name must not wedge the
     * single-threaded daemon in open(); the S_ISREG check below rejects it. */
    int fd = (dirfd >= 0) ? openat(dirfd, name, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
                          : open(name, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return false;
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 0 ||
        (uint64_t)sb.st_size > RT_MAX_BLOB_READ_BYTES) {
        close(fd);
        return false;
    }
    size_t sz = (size_t)sb.st_size;
    uint8_t *buf = (uint8_t *)malloc(sz + 1);
    if (!buf) {
        close(fd);
        return false;
    }
    size_t off = 0;
    while (off < sz) {
        ssize_t n = read(fd, buf + off, sz - off);
        if (n < 0) {
            if (errno == EINTR) continue;
            free(buf);
            close(fd);
            return false;
        }
        if (n == 0) break;
        off += (size_t)n;
    }
    close(fd);
    if (off != sz) {
        free(buf);
        return false;
    }
    buf[sz] = '\0';
    *out_buf = buf;
    *out_len = sz;
    return true;
}

#if !defined(RT_HAS_ASAN)
/* O(1) size classes: 64, 128, then pairs (1.5 * 2^k, 2 * 2^k) for k = 7..23 (36 buckets).
 * Every class is 64-byte aligned and covers requests up to 16 MiB (RT_HOST_POOL_MAX_ALLOC). */
static inline int rt_host_bucket_for(size_t req, size_t *out_class_sz) {
    if (req <= 64u) { *out_class_sz = 64u; return 0; }
    if (req <= 128u) { *out_class_sz = 128u; return 1; }
    if (req > RT_HOST_POOL_MAX_ALLOC) { *out_class_sz = (req + 63u) & ~(size_t)63u; return -1; }
    int msb = 63 - __builtin_clzll((unsigned long long)(req - 1u));
    size_t mid = (size_t)3u << (msb - 1);
    if (req <= mid) { *out_class_sz = mid; return (msb - 7) * 2 + 2; }
    *out_class_sz = (size_t)1u << (msb + 1);
    return (msb - 7) * 2 + 3;
}
#endif

static void *rt_host_alloc(RtState *st, size_t nbytes, bool zero_init, size_t *out_alloc) {
    size_t req = nbytes > 0 ? nbytes : 1;
#if !defined(RT_HAS_ASAN)
    size_t class_sz = 0;
    int b = rt_host_bucket_for(req, &class_sz);
    if (b >= 0 && st->host_bucket_len[b] > 0) {
        void *ptr = st->host_pool[b][--st->host_bucket_len[b]];
        st->host_pool_len--;
        st->host_pool_bytes -= class_sz;
        if (zero_init && nbytes > 0) memset(ptr, 0, nbytes);
        *out_alloc = class_sz;
        return ptr;
    }
    void *ptr = NULL;
    size_t align = 64u;
#if defined(__linux__) && defined(MADV_HUGEPAGE)
    if (class_sz >= ((size_t)2u << 20)) align = (size_t)2u << 20;
#endif
    if (posix_memalign(&ptr, align, class_sz) != 0) return NULL;
#if defined(__linux__) && defined(MADV_HUGEPAGE)
    if (class_sz >= ((size_t)2u << 20)) {
        static long cached_ps = 0;
        long ps = __atomic_load_n(&cached_ps, __ATOMIC_RELAXED);
        if (ps <= 0 && (ps = sysconf(_SC_PAGESIZE)) > 0) __atomic_store_n(&cached_ps, ps, __ATOMIC_RELAXED);
        if (ps > 0 && ((uintptr_t)ptr % (size_t)ps) == 0u && (class_sz & ~((size_t)ps - 1u)) > 0u)
            (void)madvise(ptr, class_sz & ~((size_t)ps - 1u), MADV_HUGEPAGE);
    }
#endif
    if (zero_init && nbytes > 0) memset(ptr, 0, nbytes);
    *out_alloc = class_sz;
    return ptr;
#else
    (void)st;
    void *ptr = zero_init ? calloc(req, 1) : malloc(req);
    *out_alloc = req;
    return ptr;
#endif
}

static void rt_host_free(RtState *st, void *ptr, size_t alloc_bytes) {
    if (!ptr) return;
#if !defined(RT_HAS_ASAN)
    size_t class_sz = 0;
    int b = rt_host_bucket_for(alloc_bytes, &class_sz);
    if (b >= 0 && class_sz == alloc_bytes &&
        st->host_bucket_len[b] < RT_HOST_BUCKET_CAP &&
        st->host_pool_len < RT_HOST_POOL_MAX &&
        st->host_pool_bytes + alloc_bytes <= RT_HOST_POOL_MAX_BYTES) {
        st->host_pool[b][st->host_bucket_len[b]++] = ptr;
        st->host_pool_len++;
        st->host_pool_bytes += alloc_bytes;
        return;
    }
#else
    (void)st;
    (void)alloc_bytes;
#endif
    free(ptr);
}

static void rt_host_pool_drain(RtState *st) {
    for (int b = 0; b < RT_HOST_POOL_BUCKETS; ++b) {
        while (st->host_bucket_len[b] > 0) {
            free(st->host_pool[b][--st->host_bucket_len[b]]);
        }
    }
    st->host_pool_len = 0;
    st->host_pool_bytes = 0;
}

static void rt_batch_scratch_free(RtState *st);

static int rt_alloc_slot_ex(RtState *st, RtDtype dt, int64_t numel, bool zero_init,
                            uint64_t *out_h, char *errbuf, size_t errsz) {
    size_t es = rt_dtype_size(dt);
    if (es == 0 || numel < 0) {
        snprintf(errbuf, errsz, "invalid dtype or negative numel");
        return -1;
    }
    size_t nbytes = 0;
    if (__builtin_mul_overflow((size_t)numel, es, &nbytes)) {
        snprintf(errbuf, errsz, "buffer byte size overflow");
        return -1;
    }
    if (nbytes > RT_MAX_SLOT_BYTES) {
        snprintf(errbuf, errsz, "buffer byte size exceeds limit");
        return -1;
    }
    /* Pick a recycled slot first; otherwise claim the next untouched one. */
    int slot = st->free_slot_head ? st->free_slot_head : st->last_new_slot + 1;
    if (slot >= RT_MAX_SLOTS) {
        snprintf(errbuf, errsz, "slot table full");
        return -1;
    }
    RtSlot *s = &st->slots[slot];
    void *host_ptr = NULL;
    CUdeviceptr dev_ptr = 0;
    uint64_t metal_h = 0;
    size_t alloc_bytes = nbytes > 0 ? nbytes : 1;
    /* CR1-W3 begin */
    bool from_arena = false;
    /* CR1-W3 end */
    bool from_ext_out = false;

    if (st->is_cuda) {
        st->cuda_slot_allocs++;
        bool odd_half = (dt == DT_BF16 || dt == DT_F16) && ((numel & 1) != 0);
        bool from_cuda_arena = rt_cuda_arena_take(st, dt, nbytes, &dev_ptr);
        if (from_cuda_arena) {
            alloc_bytes = 0; from_ext_out = true;
        } else if (st->dlpack_out_target_armed && nbytes > 0 && !odd_half &&
            dt == st->dlpack_out_target_dtype && nbytes == st->dlpack_out_target_bytes) {
            dev_ptr = st->dlpack_out_target_ptr;
            alloc_bytes = 0;
            st->dlpack_out_target_armed = false;
            from_ext_out = true;
        } else {
            st->dlpack_out_target_armed = false;
            if (!rt_cuda_alloc_dev(st, alloc_bytes, &dev_ptr, &alloc_bytes)) {
                snprintf(errbuf, errsz, "cuda device allocation failed");
                return -1;
            }
        }
        /* Zero +2B tail pad of odd-numel half slots (aligned alloc & CUDA arena reserve >= nbytes+2). */
        if ((!from_ext_out || from_cuda_arena) && odd_half && nbytes > 0) {
            CUresult mr = st->cu.cuMemsetD8Async(
                dev_ptr + (CUdeviceptr)nbytes, 0, 2, st->cu.stream);
            if (mr != CUDA_SUCCESS) {
                if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
                if (!from_cuda_arena) rt_cuda_free_dev(st, dev_ptr, alloc_bytes);
                snprintf(errbuf, errsz, "cuMemsetD8Async pad failed: %d", (int)mr);
                return -1;
            }
        }
    } else if (st->is_metal) {
        if (!rt_mtl_slot_alloc(st, nbytes, zero_init, &host_ptr, &metal_h, errbuf, errsz)) return -1;
    } else {
        /* CR1-W3 begin */
        if (st->arena_bind_ptr != NULL && nbytes > 0 && nbytes == st->arena_bind_nbytes) {
            host_ptr = st->arena_bind_ptr;
            alloc_bytes = nbytes;
            st->arena_bind_ptr = NULL;
            st->arena_bind_nbytes = 0;
            RT_ASAN_UNPOISON(host_ptr, nbytes);
            if (zero_init) memset(host_ptr, 0, nbytes);
            from_arena = true;
            st->arena_slot_reuses++;
        } else {
            st->arena_bind_ptr = NULL;
            st->arena_bind_nbytes = 0;
            host_ptr = rt_host_alloc(st, nbytes, zero_init, &alloc_bytes);
            if (!host_ptr) {
                snprintf(errbuf, errsz, "host allocation failed");
                return -1;
            }
            st->host_allocs++;
        }
        /* CR1-W3 end */
    }

    /* Do not consume the slot if the allocation above failed. */
    if (st->free_slot_head) st->free_slot_head = s->next_free;
    else st->last_new_slot = slot;
    s->gen = rt_advance_gen(s->gen == 0 ? st->handle_seed : s->gen);
    s->in_use = true;
    s->epoch = st->epoch_depth;
    s->dtype = dt;
    s->numel = numel;
    s->nbytes = nbytes;
    s->alloc_bytes = alloc_bytes;
    s->is_cuda = st->is_cuda;
    s->is_kv_pool = false;
    s->is_vocab = false;
    /* CR1-W3 begin */
    s->arena_owned = from_arena;
    if (from_arena) st->arena_live_slots++;
    /* CR1-W3 end */
    s->is_mmap = false;
    s->mmap_writable = false;
    s->is_readonly = false; s->is_optim_state = false;
    s->host_ptr = host_ptr;
    s->dev_ptr = dev_ptr;
    s->last_use_epoch = st->is_cuda ? (st->comp_epoch ? st->comp_epoch : 1u) : 0u;
    s->flash_delta_ready = 0;
    s->flash_delta_o_ptr = 0;
    s->flash_delta_do_ptr = 0;
    s->flash_delta_self_ptr = 0;
    s->is_metal = metal_h != 0;
    s->metal_handle = metal_h;
    s->is_external = from_ext_out;
    s->ext_free_fn = NULL;
    s->ext_free_ctx = NULL;
    st->active_handles++;
    st->active_bytes += nbytes;
    if (st->active_bytes > st->peak_bytes) st->peak_bytes = st->active_bytes;
    if (out_h) *out_h = rt_make_handle(slot, s->gen);
    return slot;
}

static int rt_alloc_slot(RtState *st, RtDtype dt, int64_t numel, uint64_t *out_h,
                         char *errbuf, size_t errsz) {
    return rt_alloc_slot_ex(st, dt, numel, true, out_h, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * DLPack Export Pins (in-process library)
 * ------------------------------------------------------------------------- */

/* How a detached buffer is finally released. */
typedef enum {
    RT_DLPIN_NONE = 0, /* nothing to release here (still owned by the runtime, or deliberately leaked) */
    RT_DLPIN_HOST = 1, /* rt_host_alloc memory: free() */
    RT_DLPIN_MMAP = 2, /* TBE_MMAP_OPEN mapping: msync when writable, then munmap */
    RT_DLPIN_CUDA = 3  /* device memory that outlived its session: cuMemFree_v2 through a keepalive */
} RtDlPinKind;

/* Driver entry points that free device buffers after their session was destroyed. The keepalive owns a
 * dlopen reference (the driver stays mapped after rt_cuda_shutdown's dlclose) and a primary-context
 * retain (the buffers stay valid); the last orphaned buffer drops both. */
typedef struct {
    _Atomic uint32_t refs;
    void *dl;
    CUresult (*mem_free)(CUdeviceptr);
    CUresult (*ctx_set)(CUcontext);
    CUresult (*ctx_get)(CUcontext *);
    CUresult (*ctx_release)(CUdevice);
    CUcontext ctx;
    CUdevice dev;
} RtDlCudaKeep;

/* Shared lifetime record of one exported slot buffer. refs counts the slot's live DLPack exports
 * (its dlpack_exports) plus one owner reference that the runtime holds while the buffer belongs to it:
 * the slot itself, or the session's dl_zombies list for a CUDA buffer whose slot was freed. Whoever
 * drops the last reference releases the buffer. The record never points back at RtState, so the last
 * DLPack deleter may run on any thread, even after alien_ml_ffi_destroy. */
typedef struct RtDlPin {
    _Atomic uint32_t refs;
    RtDlPinKind kind;
    bool mmap_writable;
    void *host_ptr;
    size_t alloc_bytes;
    CUdeviceptr dev_ptr;
    RtDlCudaKeep *keep;
    struct RtDlPin *next; /* dl_zombies link */
} RtDlPin;

/* Process-wide accounting of detached buffers (freed slots whose memory only DLPack exports keep alive)
 * and their bytes, reported by alien_ml_ffi_dlpack_stats. */
static _Atomic int64_t g_rt_dl_detached = 0;
static _Atomic int64_t g_rt_dl_detached_bytes = 0;

/* Drops one keepalive reference; the last one releases the context retain and the driver reference. */
static void rt_dl_cuda_keep_unref(RtDlCudaKeep *k) {
    if (atomic_fetch_sub_explicit(&k->refs, 1, memory_order_acq_rel) != 1) return;
    if (k->ctx_release) (void)k->ctx_release(k->dev);
    if (k->dl) dlclose(k->dl);
    free(k);
}

/* Frees one orphaned device buffer with its context bound on the calling thread, restores the caller's
 * own binding when the driver can report it, and drops the buffer's keepalive reference. */
static void rt_dl_cuda_free(RtDlCudaKeep *k, CUdeviceptr p) {
    if (!k) return;
    CUcontext prev = NULL;
    bool known = k->ctx_get && k->ctx_get(&prev) == CUDA_SUCCESS;
    bool bound = (known && prev == k->ctx) || (k->ctx_set && k->ctx_set(k->ctx) == CUDA_SUCCESS);
    if (bound) (void)k->mem_free(p); /* never free in a foreign context: leak instead */
    if (known && prev != k->ctx && k->ctx_set) (void)k->ctx_set(prev);
    rt_dl_cuda_keep_unref(k);
}

/* Releases a detached buffer once nothing references it any more, then the record itself. */
static void rt_dl_pin_release(RtDlPin *pin) {
    switch (pin->kind) {
        case RT_DLPIN_HOST:
            free(pin->host_ptr);
            break;
        case RT_DLPIN_MMAP:
            if (pin->host_ptr && pin->alloc_bytes > 0) {
                if (pin->mmap_writable) (void)msync(pin->host_ptr, pin->alloc_bytes, MS_SYNC);
                munmap(pin->host_ptr, pin->alloc_bytes);
            }
            break;
        case RT_DLPIN_CUDA:
            rt_dl_cuda_free(pin->keep, pin->dev_ptr);
            break;
        default:
            break;
    }
    atomic_fetch_sub(&g_rt_dl_detached, 1);
    atomic_fetch_sub(&g_rt_dl_detached_bytes, (int64_t)pin->alloc_bytes);
    free(pin);
}

/* Drops one reference (an export's deleter, or the runtime's owner reference). */
static void rt_dl_pin_unref(RtDlPin *pin) {
    if (atomic_fetch_sub_explicit(&pin->refs, 1, memory_order_acq_rel) == 1) rt_dl_pin_release(pin);
}

/* Called by rt_free_slot_idx (FREE, EPOCH_POP, BATCH/PLAN_RUN donation, destroy) for an exported slot.
 * Without a live export the buffer takes the normal free path. Otherwise it leaves the slot without being
 * recycled: a host buffer or mapping now belongs to its exports, and a device buffer waits on dl_zombies
 * until rt_dl_zombies_reap sees its last export gone. */
static void rt_dl_detach(RtState *st, RtSlot *s) {
    RtDlPin *pin = s->dl_pin;
    s->dl_pin = NULL;
    if (atomic_load_explicit(&pin->refs, memory_order_acquire) == 1) {
        free(pin); /* no export is alive and none can start: the slot is going away under the lock */
        return;
    }
    if (s->arena_owned) return; /* unreachable (arena slots are never exported); leak the record */
    atomic_fetch_add(&g_rt_dl_detached, 1);
    atomic_fetch_add(&g_rt_dl_detached_bytes, (int64_t)s->alloc_bytes);
    pin->alloc_bytes = s->alloc_bytes;
    if (s->is_cuda) {
        pin->dev_ptr = s->dev_ptr;
        s->dev_ptr = 0;
        pin->next = st->dl_zombies; /* the list keeps the owner reference */
        st->dl_zombies = pin;
        return;
    }
    pin->kind = s->is_mmap ? RT_DLPIN_MMAP : RT_DLPIN_HOST;
    pin->mmap_writable = s->mmap_writable;
    pin->host_ptr = s->host_ptr;
    s->host_ptr = NULL;
    rt_dl_pin_unref(pin); /* the last export may have gone meanwhile: then this frees it now */
}

/* Hands device buffers whose last export is gone back to the normal free path (device pool, CUDA Graph
 * parking). Runs on the dispatch thread under the session lock, with the session context bound. */
static void rt_dl_zombies_reap(RtState *st) {
    RtDlPin **pp = &st->dl_zombies;
    while (*pp) {
        RtDlPin *pin = *pp;
        if (atomic_load_explicit(&pin->refs, memory_order_acquire) != 1) {
            pp = &pin->next;
            continue;
        }
        *pp = pin->next;
        rt_cuda_free_dev(st, pin->dev_ptr, pin->alloc_bytes);
        atomic_fetch_sub(&g_rt_dl_detached, 1);
        atomic_fetch_sub(&g_rt_dl_detached_bytes, (int64_t)pin->alloc_bytes);
        free(pin);
    }
}

/* Builds the keepalive for device buffers that outlive this session, or NULL when the driver reference
 * or the context retain cannot be taken. */
static RtDlCudaKeep *rt_dl_cuda_keep_new(RtState *st) {
    if (!st->cu.loaded || !st->cu.ctx || !st->cu.cuDevicePrimaryCtxRetain || !st->cu.cuMemFree_v2 ||
        !st->cu.cuCtxSetCurrent) {
        return NULL;
    }
    void *sym = NULL;
    memcpy(&sym, &st->cu.cuMemFree_v2, sizeof(sym));
    Dl_info info;
    void *dl = (dladdr(sym, &info) != 0 && info.dli_fname) ? dlopen(info.dli_fname, RTLD_NOW | RTLD_NOLOAD) : NULL;
    if (!dl) return NULL;
    RtDlCudaKeep *k = (RtDlCudaKeep *)calloc(1, sizeof(RtDlCudaKeep));
    CUcontext ctx = NULL;
    if (!k || st->cu.cuDevicePrimaryCtxRetain(&ctx, st->cu.dev) != CUDA_SUCCESS) {
        free(k);
        dlclose(dl);
        return NULL;
    }
    atomic_init(&k->refs, 1); /* the creator's reference, dropped once every zombie is handed over */
    k->dl = dl;
    k->mem_free = st->cu.cuMemFree_v2;
    k->ctx_set = st->cu.cuCtxSetCurrent;
    k->ctx_get = st->cu.cuCtxGetCurrent;
    k->ctx_release = st->cu.cuDevicePrimaryCtxRelease;
    k->ctx = ctx;
    k->dev = st->cu.dev;
    return k;
}

/* Session teardown, before rt_cuda_shutdown: reaps what it can, then hands every device buffer that an
 * export still references to a keepalive so the export stays valid after destroy (without one, the
 * buffer is leaked rather than freed under a live export). */
static void rt_dl_zombies_finish(RtState *st) {
    rt_dl_zombies_reap(st);
    if (!st->dl_zombies) return;
    RtDlCudaKeep *k = rt_dl_cuda_keep_new(st);
    while (st->dl_zombies) {
        RtDlPin *pin = st->dl_zombies;
        st->dl_zombies = pin->next;
        pin->next = NULL;
        if (atomic_load_explicit(&pin->refs, memory_order_acquire) == 1) {
            /* Its last export went away after the reap above: free it while the session is up. */
            rt_cuda_free_dev(st, pin->dev_ptr, pin->alloc_bytes);
            atomic_fetch_sub(&g_rt_dl_detached, 1);
            atomic_fetch_sub(&g_rt_dl_detached_bytes, (int64_t)pin->alloc_bytes);
            free(pin);
            continue;
        }
        if (k) {
            atomic_fetch_add(&k->refs, 1);
            pin->keep = k;
            pin->kind = RT_DLPIN_CUDA;
        }
        rt_dl_pin_unref(pin); /* the runtime's owner reference */
    }
    if (k) rt_dl_cuda_keep_unref(k);
}

static void rt_free_slot_idx(RtState *st, int slot) {
    if (slot <= 0 || slot >= RT_MAX_SLOTS) return;
    RtSlot *s = &st->slots[slot];
    if (!s->in_use) return;
    if (s->is_cuda && st->cu.async_dma_pending) {
        int cap_st = rt_cuda_async_dma_capture_state(st);
        bool drained = !st->poisoned && (cap_st == 0) && rt_cuda_drain_async_dma(st);
        if (cap_st < 0) st->poisoned = true;
        if (!drained) {
            /* Quarantine device/external allocation when DMA completion cannot be confirmed
             * (never recycle to pool or run external deleter while DMA may still touch memory,
             * and never poison healthy capture when cap_st > 0). */
            if (s->dev_ptr != 0) (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)s->dev_ptr);
            s->dev_ptr = 0;
            s->ext_free_fn = NULL;
            s->ext_free_ctx = NULL;
        }
    }
    rt_emb_hist_reset_handle(st, rt_make_handle(slot, s->gen), true);
    if (s->dl_pin) rt_dl_detach(st, s);
    if (!s->is_view) { if (st->active_bytes >= s->nbytes) st->active_bytes -= s->nbytes; else st->active_bytes = 0; }
    /* CR1-W3 begin */
    if (s->is_external) {
        void (*ext_fn)(void *) = s->ext_free_fn;
        void *ext_ctx = s->ext_free_ctx;
        bool was_cuda = s->is_cuda;
        s->is_external = false; s->is_view = false;
        s->is_mmap = false;
        s->mmap_writable = false;
        s->is_readonly = false; s->is_optim_state = false;
        s->ext_free_fn = NULL;
        s->ext_free_ctx = NULL;
        s->host_ptr = NULL;
        s->dev_ptr = 0;
        if (ext_fn) {
            if (was_cuda && st->is_cuda && st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck &&
                st->cu.cuStreamSynchronize) {
                if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) st->poisoned = true;
            }
            if (st->is_inproc) {
                if (st->n_ext_defers >= st->cap_ext_defers) {
                    if (st->cap_ext_defers >= 0 && st->cap_ext_defers <= INT_MAX / 2) {
                        int ncap = st->cap_ext_defers ? st->cap_ext_defers * 2 : 8;
                        size_t dbytes = 0;
                        if (!__builtin_mul_overflow((size_t)ncap, sizeof(RtExtDefer), &dbytes)) {
                            RtExtDefer *nd = (RtExtDefer *)realloc(st->ext_defers, dbytes);
                            if (nd) {
                                st->ext_defers = nd;
                                st->cap_ext_defers = ncap;
                            }
                        }
                    }
                }
                if (st->n_ext_defers < st->cap_ext_defers) {
                    st->ext_defers[st->n_ext_defers].fn = ext_fn;
                    st->ext_defers[st->n_ext_defers].ctx = ext_ctx;
                    st->n_ext_defers++;
                } else {
                    ext_fn(ext_ctx);
                }
            } else {
                ext_fn(ext_ctx);
            }
        }
    } else if (s->is_mmap) {
        if (s->host_ptr && s->alloc_bytes > 0) {
            if (s->mmap_writable) {
                (void)msync(s->host_ptr, s->alloc_bytes, MS_SYNC);
            }
            munmap(s->host_ptr, s->alloc_bytes);
        }
        s->host_ptr = NULL;
        s->is_mmap = false;
        s->mmap_writable = false;
        if (st->active_mmap_handles > 0) st->active_mmap_handles--;
    } else if (s->arena_owned) {
        if (s->host_ptr && s->nbytes > 0) {
            RT_ASAN_POISON(s->host_ptr, s->nbytes);
        }
        s->host_ptr = NULL;
        s->arena_owned = false;
        if (st->arena_live_slots > 0) st->arena_live_slots--;
    } else if (s->is_metal) {
        rt_mtl_slot_free(st, s);
    } else if (s->host_ptr) {
        rt_host_free(st, s->host_ptr, s->alloc_bytes);
        s->host_ptr = NULL;
    }
    /* CR1-W3 end */
    if (s->is_cuda && s->dev_ptr != 0) {
        rt_cuda_free_dev(st, s->dev_ptr, s->alloc_bytes);
        s->dev_ptr = 0;
    }
    s->in_use = false;
    s->is_vocab = false;
    s->is_readonly = false; s->is_optim_state = false;
    s->flash_delta_ready = 0;
    s->flash_delta_o_ptr = 0;
    s->flash_delta_do_ptr = 0;
    s->flash_delta_self_ptr = 0;
    if (s->is_kv_pool) {
        s->is_kv_pool = false;
        memset(&s->kv_meta, 0, sizeof(s->kv_meta));
    }
    s->gen = rt_advance_gen(s->gen);
    s->next_free = st->free_slot_head;
    st->free_slot_head = slot;
    if (st->active_handles > 0) st->active_handles--;
}

static RtBlob *rt_blob_alloc(RtState *st, size_t nbytes, char *errbuf, size_t errsz) {
    int idx = -1;
    for (int i = 0; i < RT_MAX_BLOBS; ++i) {
        if (!st->blobs[i].in_use) {
            idx = i;
            break;
        }
    }
    if (idx < 0) {
        snprintf(errbuf, errsz, "blob table full");
        return NULL;
    }
    RtBlob *b = &st->blobs[idx];
    uint64_t id = ++st->next_blob_id;
    char bname[64];
    snprintf(bname, sizeof(bname), "b_%" PRIu64 ".bin", id);
    snprintf(b->name, sizeof(b->name), "%s", bname);
    if (snprintf(b->path, sizeof(b->path), "%s/%s", st->session_dir, bname) >= (int)sizeof(b->path)) {
        snprintf(errbuf, errsz, "blob path too long");
        return NULL;
    }
    int fd = openat(st->dir_fd, b->name, O_CREAT | O_EXCL | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) {
        snprintf(errbuf, errsz, "blob create failed: %s", strerror(errno));
        return NULL;
    }
    close(fd);
    b->in_use = true;
    b->id = id;
    b->nbytes = nbytes;
    st->active_blobs++;
    return b;
}

static RtBlob *rt_blob_find(RtState *st, uint64_t id) {
    for (int i = 0; i < RT_MAX_BLOBS; ++i) {
        if (st->blobs[i].in_use && st->blobs[i].id == id) return &st->blobs[i];
    }
    return NULL;
}

static void rt_blob_unlink(RtState *st, RtBlob *b) {
    if (!b || !b->in_use) return;
    unlinkat(st->dir_fd, b->name, 0);
    b->in_use = false;
    if (st->active_blobs > 0) st->active_blobs--;
}

/* -------------------------------------------------------------------------
 * Session Directory, Stale Sweep & Lifecycle
 * ------------------------------------------------------------------------- */

static void rt_sweep_stale_dirs(const char *base_dir) {
    int base_fd = open(base_dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (base_fd < 0) return;
    DIR *d = fdopendir(base_fd);
    if (!d) {
        close(base_fd);
        return;
    }
    uid_t uid = getuid();
    char prefix[64];
    snprintf(prefix, sizeof(prefix), "alien-ml-%u-", (unsigned)uid);
    size_t plen = strlen(prefix);

    struct dirent *de;
    while ((de = readdir(d)) != NULL) {
        if (strncmp(de->d_name, prefix, plen) != 0) continue;
        int dfd = openat(base_fd, de->d_name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        if (dfd < 0) continue;
        struct stat sb;
        if (fstat(dfd, &sb) != 0 || !S_ISDIR(sb.st_mode) ||
            sb.st_uid != uid || (sb.st_mode & 077) != 0) {
            close(dfd);
            continue;
        }
        int lfd = openat(dfd, ".lock", O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
        if (lfd < 0) {
            close(dfd);
            continue;
        }
        struct stat lsb;
        if (fstat(lfd, &lsb) != 0 || !S_ISREG(lsb.st_mode)) {
            close(lfd);
            close(dfd);
            continue;
        }
        if (flock(lfd, LOCK_EX | LOCK_NB) == 0) {
            int dup_dfd = fcntl(dfd, F_DUPFD_CLOEXEC, 0);
            if (dup_dfd >= 0) {
                DIR *sub = fdopendir(dup_dfd);
                if (sub) {
                    struct dirent *sde;
                    while ((sde = readdir(sub)) != NULL) {
                        if (strcmp(sde->d_name, ".") == 0 || strcmp(sde->d_name, "..") == 0) continue;
                        unlinkat(dfd, sde->d_name, 0);
                    }
                    closedir(sub);
                } else {
                    close(dup_dfd);
                }
            }
            close(lfd);
            close(dfd);
            unlinkat(base_fd, de->d_name, AT_REMOVEDIR);
        } else {
            close(lfd);
            close(dfd);
        }
    }
    closedir(d);
}

static bool rt_create_session_dir(RtState *st, char *errbuf, size_t errsz) {
    const char *base = "/tmp";
    struct statvfs sv;
    if (statvfs("/dev/shm", &sv) == 0) {
        uint64_t avail = (uint64_t)sv.f_bavail * (uint64_t)sv.f_frsize;
        if (avail >= 64ULL * 1024ULL * 1024ULL) {
            base = "/dev/shm";
        }
    }
    if (strcmp(base, "/tmp") == 0) {
        const char *tmp = getenv("TMPDIR");
        if (tmp && tmp[0] == '/') base = tmp;
    }

    rt_sweep_stale_dirs(base);

    uid_t uid = getuid();
    char tmpl[PATH_MAX];
    if (snprintf(tmpl, sizeof(tmpl), "%s/.alien-ml-init-%u-XXXXXX", base, (unsigned)uid) >= (int)sizeof(tmpl)) {
        snprintf(errbuf, errsz, "session template path too long");
        return false;
    }
    if (!mkdtemp(tmpl)) {
        snprintf(errbuf, errsz, "mkdtemp failed: %s", strerror(errno));
        return false;
    }
    if (chmod(tmpl, 0700) != 0) {
        rmdir(tmpl);
        snprintf(errbuf, errsz, "chmod 0700 failed: %s", strerror(errno));
        return false;
    }
    int dfd = open(tmpl, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (dfd < 0) {
        rmdir(tmpl);
        snprintf(errbuf, errsz, "open session dir failed: %s", strerror(errno));
        return false;
    }
    int lfd = openat(dfd, ".lock", O_CREAT | O_EXCL | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (lfd < 0 || flock(lfd, LOCK_EX | LOCK_NB) != 0) {
        if (lfd >= 0) close(lfd);
        unlinkat(dfd, ".lock", 0);
        close(dfd);
        rmdir(tmpl);
        snprintf(errbuf, errsz, "lock session dir failed");
        return false;
    }

    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    uint64_t nonce = ((uint64_t)ts.tv_nsec ^ ((uint64_t)getpid() << 16)) & 0xFFFFFFFFULL;
    char final_dir[PATH_MAX];
    if (snprintf(final_dir, sizeof(final_dir), "%s/alien-ml-%u-%u-%" PRIx64,
                 base, (unsigned)uid, (unsigned)getpid(), nonce) >= (int)sizeof(final_dir)) {
        close(lfd);
        unlinkat(dfd, ".lock", 0);
        close(dfd);
        rmdir(tmpl);
        snprintf(errbuf, errsz, "final session path too long");
        return false;
    }
    if (rename(tmpl, final_dir) != 0) {
        close(lfd);
        unlinkat(dfd, ".lock", 0);
        close(dfd);
        rmdir(tmpl);
        snprintf(errbuf, errsz, "rename session dir failed: %s", strerror(errno));
        return false;
    }

    snprintf(st->session_dir, sizeof(st->session_dir), "%s", final_dir);
    if (snprintf(st->sock_path, sizeof(st->sock_path), "%s/rt.sock", final_dir) >= (int)sizeof(st->sock_path)) {
        close(lfd);
        unlinkat(dfd, ".lock", 0);
        close(dfd);
        rmdir(final_dir);
        st->session_dir[0] = '\0';
        snprintf(errbuf, errsz, "socket path too long");
        return false;
    }
    st->dir_fd = dfd;
    st->lock_fd = lfd;
    return true;
}

static void rt_plans_free_all(RtState *st);

static void pq_cleanup(void);
static void pq_cleanup_owner(const void *owner);
static void rt_safetensors_teardown(RtState *st);
static void rt_llama3_close(RtState *st);
static void rt_llama3_close_all(RtState *st); /* W7: current + parked engines */

/* Native daemon-only serving engines (LLAMA3_*) remain gated to daemon mode;
 * PathGuard session file tracking is scoped per RtState owner so SAFETENSORS_* works in FFI. */
static bool rt_serving_daemon_paths(void) {
#ifdef ALIEN_ML_RT_LIBRARY
    return false;
#else
    return true;
#endif
}

/* Retire serving modules only after CUDA shutdown has drained and destroyed graphs. */
static void rt_serving_teardown(void *opaque) {
    RtState *st = opaque;
    st->cu.sampling_teardown = st->cu.serve_prior_teardown;
    st->cu.serve_prior_teardown = NULL;
    rt_safetensors_teardown(st);
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.sv_mod) {
        if (!st->poisoned && !cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(st->cu.sv_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->cu.sv_mod);
    }
    if (st->cu.l3_mod) {
        if (!st->poisoned && !cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(st->cu.l3_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->cu.l3_mod);
    }
    st->cu.sv_mod = st->cu.l3_mod = NULL;
    memset(st->cu.sv_fn, 0, sizeof(st->cu.sv_fn));
    st->cu.sv_tc_ok = false;
    if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
}

/* Chain the existing late PTX teardown hook, after the graph and stream drain. */
static void rt_cuda_kvq_lora_teardown(void *opaque) {
    RtState *st = opaque;
    st->cu.sampling_teardown = st->cu.kvq_lora_prior_teardown;
    st->cu.kvq_lora_prior_teardown = NULL;
    rt_cuda_kv_quant_teardown(st);
    rt_cuda_lora_teardown(st);
    if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
}

static void rt_cuda_mxfp4_shutdown(RtState *st);
static void rt_kvx_cleanup(RtState *st);
static void rt_mig_cleanup(RtState *st);
static void rt_q3ep_cleanup(RtState *st);
static void rt_q3vl_cleanup(RtState *st);
static void rt_ds_cleanup(RtState *st);
static void rt_km_cleanup(RtState *st);
static void rt_l4_cleanup(RtState *st);
static void rt_mx_cleanup(RtState *st);
static void rt_mw_cleanup(RtState *st);
static void rt_wh_shutdown(RtState *st);
static void rt_tts_shutdown(RtState *st);
static void rt_omni_shutdown(RtState *st);
static void rt_ot_shutdown(RtState *st);
static void rt_moe_shutdown(RtState *st);
static void rt_scale8_shutdown(RtState *st);
static void rt_etbe_shutdown(RtState *st);
static void rt_async_ckpt_shutdown(RtState *st);
static void rt_ep8t_shutdown(RtState *st);
static void rt_nccl_opt_shutdown(RtState *st);
static void rt_jba_shutdown(RtState *st);

static void rt_cleanup_all_ex(RtState *st, int srv_fd, int cli_fd, bool release_globals) {
    if (release_globals) pq_cleanup();
    else pq_cleanup_owner(st);
    rt_shm_cleanup(st);
    if (cli_fd >= 0) close(cli_fd);
    if (srv_fd >= 0) close(srv_fd);
    if (st->is_cuda && st->cu.loaded) {
        rt_cgraph_shutdown_all_prepare(st);
    } else if (st->cu.is_capturing) {
        (void)rt_cgraph_abort_capture(st);
    }
    /* Drain (or abort) async collectives before any slot is freed: a pool-full free would
     * otherwise wait out the comm timeout or release a block a hung NCCL kernel still uses.
     * Never synchronize streams while a CUDA Graph capture is active or stuck. */
    if (!st->cu.is_capturing && !st->cu.capture_stuck) {
        rt_cuda_streams_sync_comm(st);
    }
    if (st->is_cuda && st->cu.loaded) {
        if (st->cu.stream && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck) (void)rt_cuda_sync(st);
        /* Destroy live CUDA Graphs before releasing plans, slots, scratch, or unloading PTX
         * modules (rt_moe_shutdown, rt_cuda_mxfp4_shutdown, etc.) in both daemon and FFI paths. */
        rt_cgraph_shutdown_all(st);
    }
    rt_llama3_close_all(st);
    if (!st->cu.loaded) rt_safetensors_teardown(st);
    ht_shutdown(st);
    rt_plans_free_all(st);
    rt_wpack_release_state(st);
    for (int i = 1; i < RT_MAX_SLOTS; ++i) {
        if (st->slots[i].in_use) rt_free_slot_idx(st, i);
    }
    /* Device buffers that DLPack exports still reference must outlive the CUDA shutdown below. */
    rt_dl_zombies_finish(st);
    for (int i = 0; i < RT_MAX_BLOBS; ++i) {
        if (st->blobs[i].in_use) rt_blob_unlink(st, &st->blobs[i]);
    }
    if (release_globals) rt_dist_cleanup_all(st);
    else rt_dist_cleanup_owner(st); /* in-process context closing while others stay live */
    rt_fsdp_p2p_unload(st);
    rt_pool_destroy(&st->pool);
    /* CR1-W2 begin */
    rt_tbe_scratch_free(st);
    /* CR1-W2 end */
    rt_qgemm_scratch_free(st);
    rt_qd_scratch_free(st);
    rt_hstu_scratch_free(st);
    rt_bf16_ws_free(st);
    /* CR1-W4 begin */
    if (release_globals) rt_ann_release_all();
    else rt_ann_release_owner(st);
    /* CR1-W4 end */
    if (release_globals) rt_dyn_emb_release_all();
    else rt_dyn_emb_release_owner(st);
    rt_kernels_cleanup(st);
    if (release_globals) rt_bulk_cleanup(st);
    if (!st->cu.loaded) {
        /* An abandoned FFI context still owns host metadata, but no live driver calls. */
        if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
        rt_cuda_kv_quant_teardown(st);
        rt_cuda_lora_teardown(st);
    } else if (st->cu.kv_quant || st->cu.lora_mod[0] || st->cu.lora_scratch_done) {
        st->cu.kvq_lora_prior_teardown = st->cu.sampling_teardown;
        st->cu.sampling_teardown = rt_cuda_kvq_lora_teardown;
    }
    rt_vit_gemm_free(st); /* host-only cuBLASLt descriptors, released while cuBLASLt is alive */
    if (st->cu.loaded && st->cu.vit_mod) {
        st->cu.vit_prior_teardown = st->cu.sampling_teardown;
        st->cu.sampling_teardown = rt_cuda_vit_chain_teardown;
    }
    if (st->cu.loaded) {
        st->cu.serve_prior_teardown = st->cu.sampling_teardown;
        st->cu.sampling_teardown = rt_serving_teardown;
    }
    rt_sk_chain_teardown(st);
    rt_og_chain_teardown(st); /* CR11-W3 */
    rt_kvx_cleanup(st);
    rt_mig_cleanup(st);
    rt_q3ep_cleanup(st);
    rt_q3vl_cleanup(st);
    rt_ds_cleanup(st);
    rt_km_cleanup(st);
    rt_l4_cleanup(st);
    rt_mx_cleanup(st);
    rt_mw_cleanup(st);
    rt_wh_shutdown(st);
    rt_tts_shutdown(st);
    rt_omni_shutdown(st);
    rt_ot_shutdown(st);
    rt_moe_shutdown(st);
    rt_scale8_shutdown(st);
    rt_async_ckpt_shutdown(st);
    rt_ep8t_shutdown(st);
    rt_etbe_shutdown(st);
    rt_nccl_opt_shutdown(st);
    if (release_globals) rt_dma_cleanup_all(st);
    if (release_globals) rt_hr_cleanup_all(st);
    if (release_globals) rt_os_cleanup_all(st);
    rt_cuda_mxfp4_shutdown(st);
    rt_jba_shutdown(st);
    rt_cuda_shutdown(st);
    rt_pg_cleanup_session(st); /* sweep any session files registered during async_ckpt teardown */
    rt_mtl_shutdown(st);
    rt_close_vulkan(st);
    rt_host_pool_drain(st);
    rt_batch_scratch_free(st);
    rt_session_scratch_free(st);
    rt_cublas_pin_dso_if_stuck();
    if (st->dir_fd >= 0) {
        unlinkat(st->dir_fd, "rt.sock", 0);
        unlinkat(st->dir_fd, ".lock", 0);
    }
    if (st->lock_fd >= 0) {
        close(st->lock_fd);
        st->lock_fd = -1;
    }
    if (st->dir_fd >= 0) {
        close(st->dir_fd);
        st->dir_fd = -1;
    }
    if (st->session_dir[0] != '\0') {
        rmdir(st->session_dir);
        st->session_dir[0] = '\0';
    }
}

static void rt_cleanup_all(RtState *st, int srv_fd, int cli_fd) {
    rt_cleanup_all_ex(st, srv_fd, cli_fd, true);
}

/* -------------------------------------------------------------------------
 * Wire Protocol Helpers
 * ------------------------------------------------------------------------- */

/* Session whose CUDA stream poisoning the response helpers enforce. Thread-local so
 * concurrent multi-context in-process callers never race on wire state. */
static _Thread_local RtState *g_wire_st = NULL;

static bool rt_wire_poisoned(void) {
    return g_wire_st && g_wire_st->poisoned;
}

static bool send_all(int fd, const char *buf, size_t len) {
    if (g_wire_st && g_wire_st->shm_resp_capture) {
        if (g_wire_st->shm_resp_overflow) return false;
        if (len > (size_t)g_wire_st->shm_resp_cap - g_wire_st->shm_resp_pos) {
            g_wire_st->shm_resp_overflow = true;
            return false;
        }
        if (len > 0) {
            unsigned char *dst = (unsigned char *)g_wire_st->shm_base + g_wire_st->shm_resp_off;
            memcpy(dst + g_wire_st->shm_resp_pos, buf, len);
            g_wire_st->shm_resp_pos += len;
        }
        return true;
    }
    size_t off = 0;
    while (off < len) {
        ssize_t n = send(fd, buf + off, len - off, MSG_NOSIGNAL);
        if (n < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (n == 0) return false;
        off += (size_t)n;
    }
    return true;
}

/* Appends src at buf[*pos] (stopping before cap), mapping control bytes to '?'
 * so an embedded CR/LF can never split one response into two protocol lines. */
static void rt_wire_append_clean(char *buf, size_t cap, size_t *pos, const char *src) {
    for (const unsigned char *p = (const unsigned char *)src; *p && *pos + 1 < cap; ++p) {
        buf[(*pos)++] = (*p < 0x20 || *p == 0x7f) ? '?' : (char)*p;
    }
}

/* Sends one OK line; only SHUTDOWN calls this directly, since a poisoned
 * session must still be able to acknowledge its own shutdown. */
static void send_ok_raw(int fd, uint64_t req_id, const char *payload) {
    char hdr[64];
    hdr[0] = 'O';
    hdr[1] = 'K';
    hdr[2] = ' ';
    size_t n = 3u + rt_fmt_u64(hdr + 3, req_id);
    if (payload && payload[0] != '\0') {
        hdr[n++] = ' ';
        size_t plen = strlen(payload);
        bool clean = true;
        for (size_t i = 0; i < plen; ++i) {
            unsigned char c = (unsigned char)payload[i];
            if (c < 0x20 || c == 0x7f) {
                clean = false;
                break;
            }
        }
        if (clean) {
            if (n + plen + 1u <= 512u) {
                char small[512];
                memcpy(small, hdr, n);
                memcpy(small + n, payload, plen);
                small[n + plen] = '\n';
                (void)send_all(fd, small, n + plen + 1u);
                return;
            }
            if (send_all(fd, hdr, n) && send_all(fd, payload, plen)) {
                (void)send_all(fd, "\n", 1);
            }
            return;
        }
        /* Environment-derived paths (INFO) may carry control bytes. */
        char *line = (char *)malloc(plen + 2);
        if (!line) return;
        size_t pos = 0;
        rt_wire_append_clean(line, plen + 1, &pos, payload);
        line[pos++] = '\n';
        if (send_all(fd, hdr, n)) (void)send_all(fd, line, pos);
        free(line);
    } else {
        hdr[n++] = '\n';
        (void)send_all(fd, hdr, n);
    }
}

/* File-backed downloads and other helpers may report a generic CUDA error after a failed
 * join. Promote it here, so the request that poisoned the session already reports that state. */
static void send_err(int fd, uint64_t req_id, int op_idx, const char *code, const char *msg) {
    char buf[1024];
    bool cap_aborted = g_wire_st && rt_cgraph_abort_capture(g_wire_st);
    if (g_wire_st) rt_cu_aux_force_join(g_wire_st);
    if (rt_wire_poisoned()) code = "ERR_SESSION_POISONED";
    int n = snprintf(buf, sizeof(buf), "ERR %" PRIu64 " %d ", req_id, op_idx);
    if (n <= 0 || (size_t)n >= sizeof(buf)) return;
    /* Reserve the final byte for the newline so truncation keeps framing. */
    size_t cap = sizeof(buf) - 1;
    size_t pos = (size_t)n;
    rt_wire_append_clean(buf, cap, &pos, code ? code : "ERR_INTERNAL");
    if (pos + 1 < cap) buf[pos++] = ' ';
    rt_wire_append_clean(buf, cap, &pos, msg ? msg : "error");
    if (cap_aborted) rt_wire_append_clean(buf, cap, &pos, " (CUDA Graph capture aborted)");
    buf[pos++] = '\n';
    (void)send_all(fd, buf, pos);
}

/* Sends an OK line unless this request poisoned the session, in which case the
 * caller must learn the session is unusable rather than see a success. */
static void send_ok(int fd, uint64_t req_id, const char *payload) {
    if (rt_wire_poisoned()) {
        send_err(fd, req_id, 0, "ERR_SESSION_POISONED", "CUDA stream synchronization failed; session poisoned");
        return;
    }
    send_ok_raw(fd, req_id, payload);
}

/* Fast single-integer OK response ("OK <req_id> <val>\n") with zero snprintf overhead. */
static inline bool rt_ret_err(int fd, uint64_t req_id, const char *code, const char *msg) { send_err(fd, req_id, 0, code, msg); return true; }
static void send_ok_u64(int fd, uint64_t req_id, uint64_t val) {
    if (rt_wire_poisoned()) {
        send_err(fd, req_id, 0, "ERR_SESSION_POISONED", "CUDA stream synchronization failed; session poisoned");
        return;
    }
    char buf[64];
    buf[0] = 'O';
    buf[1] = 'K';
    buf[2] = ' ';
    size_t n = 3u + rt_fmt_u64(buf + 3, req_id);
    buf[n++] = ' ';
    n += rt_fmt_u64(buf + n, val);
    buf[n++] = '\n';
    (void)send_all(fd, buf, n);
}

#include "rt_safetensors.h"
#include "rt_cuda_llama3.h"
#include "rt_cuda_mamba2.h"
#include "rt_cuda_llama3_tp4.h"
#include "rt_cuda_kv_xfer.h"
#include "rt_cuda_cluster_migrate.h"
#include "rt_cuda_serve_ext.h"
#include "rt_cuda_w8a8.h"
#include "rt_quant_matmul.h"
#include "rt_cuda_sparse24.h"
#include "rt_cuda_qwen3_moe.h"
#include "rt_cuda_awq_gptq.h"
#include "rt_cuda_qwen3_tp8.h"
#include "rt_cuda_deepseek_mla.h"
#include "rt_cuda_deltanet.h"
#include "rt_cuda_mxfp4.h"
#include "rt_cublaslt_fp4.h"
#include "rt_cuda_nvfp4.h"
#include "rt_cuda_quant_suite.h"
#include "rt_cuda_recsys_quant.h"
#include "rt_cuda_grammar.h"
#include "rt_cuda_ann.h"
#include "rt_cuda_vision_vit.h"
#include "rt_cuda_hstu_prefix.h"
#include "rt_ffi_jagged.h"
#include "rt_cuda_jagged_attn.h"
#include "rt_cuda_llama4.h"
#include "rt_cuda_kimi_fp8.h"
#include "rt_cuda_mla_fp8.h"
#include "rt_cuda_moe_w4_tc.h"
#include "rt_cuda_vlm.h"
#include "rt_cuda_qwen3_vl_tp8.h"
#include "rt_cuda_flux.h"
#include "rt_cuda_whisper.h"
#include "rt_cuda_video_dit.h"
#include "rt_cuda_tts.h"
#include "rt_cuda_omni.h"
#include "rt_cuda_omni_talker.h"
#include "rt_cuda_conv1d_direct.h"
#include "rt_cuda_pretrain.h"
#include "rt_cuda_dcn_prod.h"
#include "rt_cuda_interact_bmm.h"
#include "rt_cuda_moe.h"
#include "rt_cuda_rl.h"
#include "rt_cuda_8gpu_scale.h"
#include "rt_cuda_4d_parallel.h"
#include "rt_cuda_async_ckpt.h"
#include "rt_cuda_ep8_train.h"
#include "rt_cuda_elastic_tbe.h"
#include "rt_nccl_opt.h"

static int split_ws(char *s, char **toks, int max_toks) {
    int n = 0;
    char *p = s;
    while (*p) {
        while (*p == ' ' || *p == '\t') p++;
        if (!*p) break;
        if (n == max_toks) return -1;
        toks[n++] = p;
        while (*p && *p != ' ' && *p != '\t') p++;
        if (*p) *p++ = '\0';
    }
    return n;
}

static bool parse_i64_csv(const char *s, int expected_n, int64_t *out) {
    if (!s || expected_n <= 0 || expected_n > 8 || strnlen(s, 256) == 256) return false;
    const char *p = s;
    for (int i = 0; i < expected_n; ++i) {
        bool neg = false;
        if (*p == '-') {
            neg = true;
            ++p;
        }
        unsigned char c = (unsigned char)*p;
        if (c < '0' || c > '9') return false;
        uint64_t limit = neg ? ((uint64_t)INT64_MAX + 1ULL) : (uint64_t)INT64_MAX;
        uint64_t v = (uint64_t)(c - '0');
        ++p;
        while (*p >= '0' && *p <= '9') {
            uint64_t d = (uint64_t)(*p - '0');
            if (v > (limit - d) / 10ULL) return false;
            v = v * 10ULL + d;
            ++p;
        }
        if (i < expected_n - 1) {
            if (*p != ',') return false;
            ++p;
        } else {
            if (*p != '\0') return false;
        }
        out[i] = neg ? ((v == ((uint64_t)INT64_MAX + 1ULL)) ? INT64_MIN : -(int64_t)v) : (int64_t)v;
    }
    return true;
}

static const char RT_MMAP_OP_ERR[] = "mmap-backed TBE handle is only supported by TBE ops and DOWNLOAD";

static inline bool rt_handle_is_mmap(RtState *st, uint64_t h) {
    RtSlot *s = rt_lookup_handle(st, h);
    return s && s->is_mmap;
}

/* Resolve handle reference: either plain "<u64>" (standalone) or "h:<u64>" / "r:<idx>" (batch).
 * Rejects TBE_MMAP_OPEN slots when allow_mmap is false so non-TBE ops never dereference a
 * potentially truncated file mapping without a SIGBUS guard. */
static bool resolve_ref_ex(RtState *st, const char *tok, bool in_batch,
                           const uint64_t *reg_h, int cur_op, bool allow_mmap,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    RtSlot *s = NULL;
    if (in_batch) {
        if (tok[0] == 'h' && tok[1] == ':') {
            if (!rt_parse_u64(tok + 2, &h)) return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "bad handle ref");
            s = rt_lookup_handle(st, h);
            if (!s) return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale handle");
        } else if (tok[0] == 'r' && tok[1] == ':') {
            uint64_t r = 0;
            if (!rt_parse_u64(tok + 2, &r) || r >= (uint64_t)cur_op || reg_h[r] == 0) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid batch register ref");
            h = reg_h[r];
            s = rt_lookup_handle(st, h);
        } else return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "batch ref must start with h: or r:");
    } else {
        if (!rt_parse_u64(tok, &h)) return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "invalid handle integer");
        s = rt_lookup_handle(st, h);
        if (!s) return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale or invalid handle");
    }
    if (!allow_mmap && s && s->is_mmap) return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s", RT_MMAP_OP_ERR);
    *out_h = h;
    return true;
}

static bool resolve_ref(RtState *st, const char *tok, bool in_batch,
                        const uint64_t *reg_h, int cur_op,
                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return resolve_ref_ex(st, tok, in_batch, reg_h, cur_op, false, out_h, errcode, errbuf, errsz);
}

static bool parse_kernel_arg(RtState *st, const char *spec, bool in_batch,
                             const uint64_t *reg_h, int cur_op,
                             AlienArg *arg, int *arg_slot,
                             char *errcode, char *errbuf, size_t errsz) {
    memset(arg, 0, sizeof(*arg));
    *arg_slot = 0;
    if (!spec || spec[0] == '\0' || spec[1] != ':') return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "bad kernel arg spec");
    char kind_c = spec[0];
    const char *c2 = strchr(spec + 2, ':');
    if (!c2) return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "missing dtype in kernel arg");
    char dt_str[16];
    size_t dlen = (size_t)(c2 - (spec + 2));
    if (dlen == 0 || dlen >= sizeof(dt_str)) return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "bad dtype in kernel arg");
    memcpy(dt_str, spec + 2, dlen);
    dt_str[dlen] = '\0';
    RtDtype dt;
    if (!rt_parse_dtype(dt_str, &dt)) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "unknown dtype");
    const char *val_s = c2 + 1;
    if (kind_c == 's') {
        if (!rt_parse_scalar_val(dt, val_s, arg)) return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "bad scalar value");
        return true;
    } else if (kind_c == 'r' || kind_c == 'w') {
        uint64_t h = 0;
        if (!resolve_ref(st, val_s, in_batch, reg_h, cur_op, &h, errcode, errbuf, errsz)) return false;
        RtSlot *s = rt_lookup_handle(st, h);
        if (!s) return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale handle");
        if (s->dtype != dt) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "kernel arg dtype mismatch");
        if (kind_c == 'w' && rt_slot_is_readonly(s)) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "cannot pass read-only mmap slot as writable slice");
        arg->kind = (kind_c == 'r') ? 1 : 2;
        arg->dtype = (int32_t)dt;
        arg->ptr = s->is_cuda ? (void *)(uintptr_t)s->dev_ptr : s->host_ptr;
        arg->len = s->numel;
        *arg_slot = rt_handle_slot(h);
        return true;
    }
    return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "unknown kernel arg kind");
}

/* -------------------------------------------------------------------------
 * CUDA-Native Fill Helper
 * ------------------------------------------------------------------------- */

static bool rt_cuda_fill(RtState *st, RtDtype dt, int64_t numel, const AlienArg *val,
                         uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded) return rt_op_err(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA not initialized");
    if (!val || numel < 0 || (!rt_is_std_dtype(dt) && dt != DT_U8)) return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA fill args");
    if (numel == 0) {
        if (rt_alloc_slot(st, dt, numel, out_h, errbuf, errsz) < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        return true;
    }
    size_t es = rt_dtype_size(dt);
    uint8_t elem[8];
    memset(elem, 0, sizeof(elem));

    switch (dt) {
        case DT_BOOL:
            elem[0] = (uint8_t)(val->val.b ? 1 : 0);
            break;
        case DT_U8:
            elem[0] = val->val.b;
            break;
        case DT_F16:
        case DT_BF16:
            memcpy(elem, &val->val.u16, 2);
            break;
        case DT_F32:
            memcpy(elem, &val->val.f32, 4);
            break;
        case DT_I32:
            memcpy(elem, &val->val.i32, 4);
            break;
        case DT_U32:
            memcpy(elem, &val->val.u32, 4);
            break;
        case DT_F64:
            memcpy(elem, &val->val.f64, 8);
            break;
        case DT_I64:
            memcpy(elem, &val->val.i64, 8);
            break;
        case DT_U64:
            memcpy(elem, &val->val.u64, 8);
            break;
        default:
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "unsupported CUDA fill dtype");
            return false;
    }

    /* Pick the fill path before allocating, so a pattern a capture cannot record is refused
     * without touching the slot table or the pool: freeing a just-allocated slot mid-capture
     * can reach cuMemFree when the pool is full, which a capture forbids (rev-1 R47 HIGH-1). */
    bool all_zero = true;
    for (size_t i = 0; i < es; ++i) all_zero = all_zero && elem[i] == 0;
    bool byte_or_word = es == 1 || all_zero || es == 4;
    /* The legacy-stream cuMemsetD16_v2 would invalidate a capture; the async form records a node. */
    bool half_word = !byte_or_word && es == 2 &&
                     (st->cu.cuMemsetD16Async || (st->cu.cuMemsetD16_v2 && !st->cu.is_capturing));
    /* Nonzero 64-bit patterns: fast stream-ordered PTX fill on real CUDA (CUDA-Graph-capturable).
     * The built-in module targets sm_80; when it cannot load, fall back to the paths below. A
     * capture never loads it (a module load mid-capture invalidates it), only reuses it. */
    bool fill_kernel = false;
    if (!byte_or_word && es == 8 && !st->cu.is_mock) {
        if (st->cu.recsys_mod) {
            fill_kernel = true;
        } else if (!st->cu.is_capturing) {
            fill_kernel = rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz);
            if (!fill_kernel) {
                errcode[0] = '\0';
                if (errsz > 0) errbuf[0] = '\0';
            }
        }
    }
    /* Otherwise, during capture, small nonzero 64-bit patterns are recorded as 32-bit memset nodes. */
    bool split_words = !byte_or_word && es == 8 && !fill_kernel && st->cu.is_capturing &&
                       (size_t)numel <= 64 && st->cu.cuMemsetD32Async;
    if (st->cu.is_capturing && !byte_or_word && !half_word && !fill_kernel && !split_words) {
        /* Only the legacy-stream HtoD fallback below is left, and it would invalidate the capture. */
        return rt_op_err(errcode, errbuf, errsz, "ERR_CAPTURE", "this FILL pattern cannot be captured in a CUDA Graph");
    }

    int slot = rt_alloc_slot(st, dt, numel, out_h, errbuf, errsz);
    if (slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[slot];

    if (byte_or_word) {
        CUresult r;
        if (es == 1 || all_zero) {
            r = st->cu.cuMemsetD8Async(out->dev_ptr, elem[0], out->nbytes, st->cu.stream);
        } else {
            uint32_t u32;
            memcpy(&u32, elem, sizeof(u32));
            r = st->cu.cuMemsetD32Async(out->dev_ptr, u32, (size_t)numel, st->cu.stream);
        }
        if (r != CUDA_SUCCESS) {
            rt_free_slot_idx(st, slot);
            *out_h = 0;
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
            snprintf(errbuf, errsz, "CUDA stream fill failed: %d", r);
            return false;
        }
        return true;
    }

    if (half_word) {
        uint16_t u16 = 0;
        memcpy(&u16, elem, 2);
        CUresult r = st->cu.cuMemsetD16Async
                         ? st->cu.cuMemsetD16Async(out->dev_ptr, (unsigned short)u16,
                                                   (size_t)numel, st->cu.stream)
                         : st->cu.cuMemsetD16_v2(out->dev_ptr, (unsigned short)u16, (size_t)numel);
        if (r != CUDA_SUCCESS) {
            rt_free_slot_idx(st, slot);
            *out_h = 0;
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
            snprintf(errbuf, errsz, "CUDA 16-bit fill failed: %d", r);
            return false;
        }
        return true;
    }

    if (fill_kernel) {
        uint64_t u64 = 0;
        memcpy(&u64, elem, 8);
        if (!rt_cuda_fill_u64_async(st, out->dev_ptr, u64, (uint64_t)numel, errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, slot);
            *out_h = 0;
            return false;
        }
        return true;
    }
    if (split_words) {
        uint32_t lo = 0, hi = 0;
        memcpy(&lo, elem, 4);
        memcpy(&hi, elem + 4, 4);
        for (int64_t i = 0; i < numel; ++i) {
            CUdeviceptr p = out->dev_ptr + (CUdeviceptr)((size_t)i * 8);
            CUresult r0 = st->cu.cuMemsetD32Async(p, lo, 1, st->cu.stream);
            CUresult r1 = (r0 == CUDA_SUCCESS) ? st->cu.cuMemsetD32Async(p + 4, hi, 1, st->cu.stream) : r0;
            if (r1 != CUDA_SUCCESS) {
                rt_free_slot_idx(st, slot);
                *out_h = 0;
                return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "CUDA capture 64-bit fill failed: %d", r1);
            }
        }
        return true;
    }
    uint8_t chunk[8192];
    size_t chunk_elems = sizeof(chunk) / es;
    size_t fill_elems = ((size_t)numel < chunk_elems) ? (size_t)numel : chunk_elems;
    for (size_t i = 0; i < fill_elems; ++i) {
        memcpy(chunk + i * es, elem, es);
    }
    size_t off = 0;
    while (off < out->nbytes) {
        size_t take = out->nbytes - off;
        size_t max_take = fill_elems * es;
        if (take > max_take) take = max_take;
        CUresult r = st->cu.cuMemcpyHtoD_v2(out->dev_ptr + (CUdeviceptr)off, chunk, take);
        if (r != CUDA_SUCCESS) {
            rt_free_slot_idx(st, slot);
            *out_h = 0;
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
            snprintf(errbuf, errsz, "cuMemcpyHtoD_v2 fill failed: %d", r);
            return false;
        }
        off += take;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * Unified Compute Op Executor (Standalone + BATCH_RUN)
 * ------------------------------------------------------------------------- */

/* CR1-W5 begin */
#include "rt_featprep_ops.h"
/* CR1-W5 end */
/* Fused CPU_* Transformer/optimizer verbs (needs resolve_ref above). */
#include "rt_cpu_fused_verbs.h"

static bool exec_compute_op(RtState *st, char **toks, int ntoks, bool in_batch,
                            const uint64_t *reg_h, int cur_op,
                            uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
#define V_IS(s) (strcmp(verb, (s)) == 0)
#define E_OUT out_h, errcode, errbuf, errsz
#define E_STALE E_ERR("ERR_STALE_HANDLE", "stale handle")
#define E_LU(h) rt_lookup_handle(st, (h))
#define E_ERR(c, m) rt_op_err(errcode, errbuf, errsz, (c), (m))
#define E_REF(t, h) resolve_ref(st, (t), in_batch, reg_h, cur_op, &(h), errcode, errbuf, errsz)
    const char *verb = toks[0];
    int mtl_r = rt_mtl_exec_compute(st, toks, ntoks, in_batch, reg_h, cur_op, E_OUT);
    if (mtl_r != 0) return mtl_r > 0;
    /* Fused inference batches use CPU_* frequently. Skip the generic verb chain. */
    if (strncmp(verb, "CPU_", 4) == 0) {
        int fr = rt_cpu_fused_exec(st, toks, ntoks, in_batch, reg_h, cur_op, E_OUT);
        if (fr != 0) return fr > 0;
        goto unknown_verb;
    }
    if (V_IS("ALLOC")) {
        bool zero_init = true;
        if (ntoks != 3 && ntoks != 4) return E_ERR("ERR_PARSE", "ALLOC expects <dtype> <numel> [UNINIT|ZERO_ONCE]");
        if (ntoks == 4) {
            if (strcmp(toks[3], "UNINIT") == 0) zero_init = false;
            else if (strcmp(toks[3], "ZERO_ONCE") == 0) zero_init = true;
            else return E_ERR("ERR_PARSE", "ALLOC expects <dtype> <numel> [UNINIT|ZERO_ONCE]");
        }
        RtDtype dt;
        int64_t numel = 0;
        if (!rt_parse_dtype(toks[1], &dt) || !rt_parse_i64(toks[2], &numel) || numel < 0) return E_ERR("ERR_PARSE", "bad ALLOC args");
        int slot = rt_alloc_slot_ex(st, dt, numel, zero_init, out_h, errbuf, errsz);
        if (slot < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        RtSlot *s = &st->slots[slot];
        if (zero_init && st->is_cuda && s->nbytes > 0 &&
            st->cu.cuMemsetD8Async(s->dev_ptr, 0, s->nbytes, st->cu.stream) != CUDA_SUCCESS) {
            if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
            rt_free_slot_idx(st, slot);
            *out_h = 0;
            return E_ERR("ERR_CUDA", "ALLOC zero fill failed");
        }
        return true;
    }
    if (V_IS("FILL")) {
        if (ntoks != 4) return E_ERR("ERR_PARSE", "FILL expects 3 args");
        RtDtype dt;
        int64_t numel = 0;
        AlienArg val;
        if (!rt_parse_dtype(toks[1], &dt) || !rt_parse_i64(toks[2], &numel) || !rt_parse_scalar_val(dt, toks[3], &val)) return E_ERR("ERR_PARSE", "bad FILL args");
        if (st->is_cuda) {
            return rt_cuda_fill(st, dt, numel, &val, E_OUT);
        }
        return rt_op_fill(st, dt, numel, &val, E_OUT);
    }
    /* FILL_RAND <f32|bf16|u32> <numel> <seed_i64> <scale_f32>: deterministic counter-based fmix32 uniform [-scale, scale]. */
    if (V_IS("FILL_RAND")) {
        if (ntoks != 5) return E_ERR("ERR_PARSE", "FILL_RAND expects 4 args");
        RtDtype dt;
        int64_t numel = 0, seed64 = 0;
        AlienArg sc_arg;
        if (!rt_parse_dtype(toks[1], &dt) || !rt_parse_i64(toks[2], &numel) || numel < 0 ||
            !rt_parse_i64(toks[3], &seed64) || !rt_parse_scalar_val(DT_F32, toks[4], &sc_arg) ||
            (dt != DT_F32 && dt != DT_BF16 && dt != DT_U32)) return E_ERR("ERR_PARSE", "bad FILL_RAND args");
        uint32_t seed = (uint32_t)(uint64_t)seed64;
        float sc = sc_arg.val.f32;
        if (st->is_cuda) {
            if (!st->cu.loaded) return E_ERR("ERR_NO_CUDA", "CUDA not initialized");
            if (numel > 0 && !rt_cuda_ensure_half_mod(st, errcode, errbuf, errsz)) return false;
            int slot = rt_alloc_slot(st, dt, numel, out_h, errbuf, errsz);
            if (slot < 0) { strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM"); return false; }
            if (numel > 0) {
                CUfunction fn = (dt == DT_F32) ? st->cu.fn_fill_rand_f32
                              : (dt == DT_BF16) ? st->cu.fn_fill_rand_bf16 : st->cu.fn_fill_rand_u32;
                CUdeviceptr dp = st->slots[slot].dev_ptr;
                uint64_t un = (uint64_t)numel;
                void *params[4] = { &dp, &un, &seed, &sc };
                unsigned int bx = 256u;
                unsigned int gx = rt_cuda_grid_1d_capped(un, bx);
                CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
                if (r != CUDA_SUCCESS) {
                    rt_free_slot_idx(st, slot); *out_h = 0;
                    return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "FILL_RAND launch failed: %d", (int)r);
                }
                st->cuda_launches++;
            }
            return true;
        }
        int slot = rt_alloc_slot(st, dt, numel, out_h, errbuf, errsz);
        if (slot < 0) { strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM"); return false; }
        float sc2 = sc * 4.656612873077393e-10f;
        uint32_t s1 = seed * 0x9E3779B9u;
        uint32_t s2 = seed * 0xC2B2AE35u;
        for (int64_t i = 0; i < numel; ++i) {
            uint32_t x = ((uint32_t)i + s1) * 0x9E3779B1u;
            x = (x ^ (x >> 16)) * 0x85EBCA6Bu;
            x = ((x ^ (x >> 13)) ^ s2) * 0xC2B2AE35u;
            x = x ^ (x >> 16);
            if (dt == DT_F32) ((float *)st->slots[slot].host_ptr)[i] = (float)(int32_t)x * sc2;
            else if (dt == DT_BF16) ((uint16_t *)st->slots[slot].host_ptr)[i] = rt_f32_to_bf16((float)(int32_t)x * sc2);
            else ((uint32_t *)st->slots[slot].host_ptr)[i] = x;
        }
        return true;
    }
    if (V_IS("ARANGE")) {
        if (ntoks != 3) return E_ERR("ERR_PARSE", "ARANGE expects 2 args");
        if (st->is_cuda) return E_ERR("ERR_NO_CUDA", "ARANGE is CPU-only");
        RtDtype dt;
        int64_t n = 0;
        if (!rt_parse_dtype(toks[1], &dt) || !rt_parse_i64(toks[2], &n)) return E_ERR("ERR_PARSE", "bad ARANGE args");
        return rt_op_arange(st, dt, n, E_OUT);
    }
    if (V_IS("EW_UNARY")) {
        if (ntoks != 3) return E_ERR("ERR_PARSE", "EW_UNARY expects 2 args");
        uint64_t h = 0;
        if (!E_REF(toks[2], h)) return false;
        RtSlot *s = E_LU(h);
        if (st->is_cuda || (s && s->is_cuda)) return E_ERR("ERR_NO_CUDA", "EW_UNARY is CPU-only");
        return rt_op_ew_unary(st, toks[1], s, E_OUT);
    }
    if (V_IS("EW_BINARY")) {
        if (ntoks != 4) return E_ERR("ERR_PARSE", "EW_BINARY expects 3 args");
        uint64_t ha = 0, hb = 0;
        if (!E_REF(toks[2], ha)) return false;
        if (!E_REF(toks[3], hb)) return false;
        RtSlot *sa = E_LU(ha);
        RtSlot *sb = E_LU(hb);
        if (st->is_cuda || (sa && sa->is_cuda) || (sb && sb->is_cuda)) return E_ERR("ERR_NO_CUDA", "EW_BINARY is CPU-only");
        return rt_op_ew_binary(st, toks[1], sa, sb, E_OUT);
    }
    if (V_IS("EW_TERNARY")) {
        if (ntoks != 5 || strcmp(toks[1], "where") != 0) return E_ERR("ERR_PARSE", "EW_TERNARY expects: where cond a b");
        uint64_t hc = 0, ha = 0, hb = 0;
        if (!E_REF(toks[2], hc)) return false;
        if (!E_REF(toks[3], ha)) return false;
        if (!E_REF(toks[4], hb)) return false;
        RtSlot *sc = E_LU(hc);
        RtSlot *sa = E_LU(ha);
        RtSlot *sb = E_LU(hb);
        if (st->is_cuda || (sc && sc->is_cuda) || (sa && sa->is_cuda) || (sb && sb->is_cuda)) return E_ERR("ERR_NO_CUDA", "EW_TERNARY is CPU-only");
        return rt_op_ew_ternary_where(st, sc, sa, sb, E_OUT);
    }
    if (V_IS("CAST")) {
        if (ntoks != 3) return E_ERR("ERR_PARSE", "CAST expects 2 args");
        RtDtype dt;
        if (!rt_parse_dtype(toks[1], &dt)) return E_ERR("ERR_PARSE", "bad CAST dtype");
        uint64_t h = 0;
        if (!E_REF(toks[2], h)) return false;
        RtSlot *s = E_LU(h);
        if (st->is_cuda || (s && s->is_cuda)) {
            if (st->is_cuda && s && s->is_cuda &&
                (dt == DT_BF16 || dt == DT_F16 || s->dtype == DT_BF16 || s->dtype == DT_F16)) {
                return rt_cuda_half_cast(st, dt, s, E_OUT);
            }
            return E_ERR("ERR_NO_CUDA", "CAST is CPU-only");
        }
        return rt_op_cast(st, dt, s, E_OUT);
    }
    if (V_IS("COPY_STRIDED")) {
        if (ntoks != 9) return E_ERR("ERR_PARSE", "COPY_STRIDED expects 8 args");
        uint64_t h = 0;
        if (!E_REF(toks[1], h)) return false;
        RtSlot *s = E_LU(h);
        bool cuda_half_copy = (st->is_cuda && s && s->is_cuda &&
                               (s->dtype == DT_BF16 || s->dtype == DT_F16));
        if ((st->is_cuda || (s && s->is_cuda)) && !cuda_half_copy) return E_ERR("ERR_NO_CUDA", "COPY_STRIDED is CPU-only");
        int64_t rank = 0, in_off = 0, out_numel = 0, out_off = 0;
        if (!rt_parse_i64(toks[2], &rank) || rank < 1 || rank > 8 ||
            !rt_parse_i64(toks[3], &in_off) || !rt_parse_i64(toks[6], &out_numel) || !rt_parse_i64(toks[7], &out_off)) return E_ERR("ERR_PARSE", "bad COPY_STRIDED ints");
        int64_t shape[8], in_st[8], out_st[8];
        if (!parse_i64_csv(toks[4], (int)rank, shape) ||
            !parse_i64_csv(toks[5], (int)rank, in_st) ||
            !parse_i64_csv(toks[8], (int)rank, out_st)) return E_ERR("ERR_PARSE", "bad COPY_STRIDED shape/strides");
        if (cuda_half_copy) {
            return rt_cuda_half_copy_strided(st, s, (int)rank, in_off, shape, in_st,
                                             out_numel, out_off, out_st, E_OUT);
        }
        return rt_op_copy_strided(st, s, (int)rank, in_off, shape, in_st,
                                  out_numel, out_off, out_st, E_OUT);
    }
    if (V_IS("CONCAT2")) {
        if (ntoks != 6) return E_ERR("ERR_PARSE", "CONCAT2 expects 5 args");
        uint64_t ha = 0, hb = 0;
        if (!E_REF(toks[1], ha) ||
            !E_REF(toks[2], hb)) return false;
        int64_t rows, acols, bcols;
        if (!rt_parse_i64(toks[3], &rows) || !rt_parse_i64(toks[4], &acols) || !rt_parse_i64(toks[5], &bcols)) return E_ERR("ERR_PARSE", "bad CONCAT2 dims");
        return rt_op_concat2(st, E_LU(ha), E_LU(hb),
                             rows, acols, bcols, E_OUT);
    }
    if (V_IS("GEMM")) {
        if (ntoks != 8) return E_ERR("ERR_PARSE", "GEMM expects 7 args");
        uint64_t ha = 0, hb = 0;
        if (!E_REF(toks[1], ha)) return false;
        if (!E_REF(toks[2], hb)) return false;
        int64_t M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (!rt_parse_i64(toks[3], &M) || !rt_parse_i64(toks[4], &N) || !rt_parse_i64(toks[5], &K) ||
            !rt_parse_i64(toks[6], &ta) || !rt_parse_i64(toks[7], &tb)) return E_ERR("ERR_PARSE", "bad GEMM args");
        RtSlot *sa = E_LU(ha);
        RtSlot *sb = E_LU(hb);
        if (st->is_cuda || (sa && sa->is_cuda) || (sb && sb->is_cuda)) {
            if (!st->is_cuda || !st->cublas.loaded) return E_ERR("ERR_NO_CUDA", "cuBLAS not initialized for CUDA GEMM");
            if (!sa || !sb || !sa->is_cuda || !sb->is_cuda ||
                sa->dtype != sb->dtype ||
                (sa->dtype != DT_F32 && sa->dtype != DT_F64 &&
                 sa->dtype != DT_F16 && sa->dtype != DT_BF16)) return E_ERR("ERR_INVALID_ARG", "CUDA GEMM requires matching f32/f64/f16/bf16 CUDA slots");
            int64_t mk = 0, kn = 0, mn = 0;
            if (M < 0 || N < 0 || K < 0 ||
                M > INT_MAX || N > INT_MAX || K > INT_MAX ||
                __builtin_mul_overflow(M, K, &mk) ||
                __builtin_mul_overflow(K, N, &kn) ||
                __builtin_mul_overflow(M, N, &mn) ||
                sa->numel < mk || sb->numel < kn) return E_ERR("ERR_INVALID_ARG", "CUDA GEMM shape mismatch");
            int out_slot = rt_alloc_slot(st, sa->dtype, mn, out_h, errbuf, errsz);
            if (out_slot < 0) {
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                return false;
            }
            if (!rt_cublas_gemm(st, sa, sb, &st->slots[out_slot], M, N, K, ta != 0, tb != 0, errbuf, errsz)) {
                rt_free_slot_idx(st, out_slot);
                *out_h = 0;
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
                return false;
            }
            return true;
        }
#ifdef ALIEN_ML_WITH_VULKAN
        if (st->vulkan) {
            int vk = rt_vk_try_gemm(st, sa, sb, M, N, K, ta != 0, tb != 0, E_OUT);
            if (vk != 0) return vk > 0;
        }
#endif
        return rt_gemm2_op(st, sa, sb, M, N, K, ta != 0, tb != 0,
                           E_OUT);
    }
    if (V_IS("GEMV_ROWS")) {
        if (ntoks != 6) return E_ERR("ERR_PARSE", "GEMV_ROWS expects 5 args");
        uint64_t ha = 0, hb = 0;
        if (!E_REF(toks[1], ha)) return false;
        if (!E_REF(toks[2], hb)) return false;
        int64_t M = 0, N = 0, K = 0;
        if (!rt_parse_i64(toks[3], &M) || !rt_parse_i64(toks[4], &N) || !rt_parse_i64(toks[5], &K)) return E_ERR("ERR_PARSE", "bad GEMV_ROWS dims");
        return rt_op_gemv_rows(st, E_LU(ha), E_LU(hb),
                               M, N, K, E_OUT);
    }
    if (V_IS("BMM")) {
        if (ntoks != 9) return E_ERR("ERR_PARSE", "BMM expects 8 args");
        uint64_t ha = 0, hb = 0;
        if (!E_REF(toks[1], ha)) return false;
        if (!E_REF(toks[2], hb)) return false;
        int64_t B = 0, M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (!rt_parse_i64(toks[3], &B) || !rt_parse_i64(toks[4], &M) || !rt_parse_i64(toks[5], &N) ||
            !rt_parse_i64(toks[6], &K) || !rt_parse_i64(toks[7], &ta) || !rt_parse_i64(toks[8], &tb)) return E_ERR("ERR_PARSE", "bad BMM args");
        RtSlot *sa = E_LU(ha);
        RtSlot *sb = E_LU(hb);
        if (st->is_cuda || (sa && sa->is_cuda) || (sb && sb->is_cuda)) {
            if (!st->is_cuda || !st->cublas.loaded) return E_ERR("ERR_NO_CUDA", "cuBLAS not initialized for CUDA BMM");
            if (!sa || !sb || !sa->is_cuda || !sb->is_cuda ||
                sa->dtype != sb->dtype ||
                (sa->dtype != DT_F32 && sa->dtype != DT_F64 &&
                 sa->dtype != DT_F16 && sa->dtype != DT_BF16)) return E_ERR("ERR_INVALID_ARG", "CUDA BMM requires matching f32/f64/f16/bf16 CUDA slots");
            int64_t mk = 0, bmk = 0, kn = 0, bkn = 0, mn = 0, bmn = 0;
            if (B < 0 || M < 0 || N < 0 || K < 0 ||
                B > INT_MAX || M > INT_MAX || N > INT_MAX || K > INT_MAX ||
                __builtin_mul_overflow(M, K, &mk) || __builtin_mul_overflow(B, mk, &bmk) ||
                __builtin_mul_overflow(K, N, &kn) || __builtin_mul_overflow(B, kn, &bkn) ||
                __builtin_mul_overflow(M, N, &mn) || __builtin_mul_overflow(B, mn, &bmn) ||
                sa->numel < bmk || sb->numel < bkn) return E_ERR("ERR_INVALID_ARG", "CUDA BMM shape mismatch");
            int out_slot = rt_alloc_slot(st, sa->dtype, bmn, out_h, errbuf, errsz);
            if (out_slot < 0) {
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                return false;
            }
            if (!rt_cublas_bmm(st, sa, sb, &st->slots[out_slot], B, M, N, K, ta != 0, tb != 0, errbuf, errsz)) {
                rt_free_slot_idx(st, out_slot);
                *out_h = 0;
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
                return false;
            }
            return true;
        }
        return rt_gemm2_bmm_op(st, sa, sb, B, M, N, K, ta != 0, tb != 0,
                               E_OUT);
    }
    if (V_IS("BMM_EX")) {
        int64_t dims[6];
        RtDtype out_dt;
        AlienArg alpha_arg;
        if (!rt_bmm_ex_parse(toks, ntoks, dims, &out_dt, &alpha_arg)) return E_ERR("ERR_PARSE", "expected BMM_EX A B batch M N K [ta tb] out_dtype [alpha]");
        uint64_t ha = 0, hb = 0;
        if (!E_REF(toks[1], ha)) return false;
        if (!E_REF(toks[2], hb)) return false;
        int64_t B = dims[0], M = dims[1], N = dims[2], K = dims[3], ta = dims[4], tb = dims[5];
        if ((ta != 0 && ta != 1) || (tb != 0 && tb != 1) || !isfinite(alpha_arg.val.f32)) return E_ERR("ERR_INVALID_ARG", "BMM_EX requires 0/1 transpose flags and finite alpha");
        RtSlot *sa = E_LU(ha);
        RtSlot *sb = E_LU(hb);
        if (!sa || !sb) return E_STALE;
        if (st->is_cuda || sa->is_cuda || sb->is_cuda) {
            return rt_cuda_op_bmm_ex(st, sa, sb, B, M, N, K, ta != 0, tb != 0, out_dt, alpha_arg.val.f32,
                                     NULL, E_OUT);
        }
        return rt_op_bmm_ex(st, sa, sb, B, M, N, K, ta != 0, tb != 0, out_dt, alpha_arg.val.f32,
                            E_OUT);
    }
    if (V_IS("REDUCE_AXIS")) {
        if (ntoks != 6) return E_ERR("ERR_PARSE", "REDUCE_AXIS expects 5 args");
        uint64_t h = 0;
        if (!E_REF(toks[2], h)) return false;
        RtSlot *s = E_LU(h);
        if (st->is_cuda || (s && s->is_cuda)) return E_ERR("ERR_NO_CUDA", "REDUCE_AXIS is CPU-only");
        int64_t outer = 0, axis_len = 0, inner = 0;
        if (!rt_parse_i64(toks[3], &outer) || !rt_parse_i64(toks[4], &axis_len) || !rt_parse_i64(toks[5], &inner)) return E_ERR("ERR_PARSE", "bad REDUCE_AXIS dims");
        return rt_op_reduce_axis(st, toks[1], s, outer, axis_len, inner,
                                 E_OUT);
    }
    if (V_IS("GATHER")) {
        if (ntoks != 5) return E_ERR("ERR_PARSE", "GATHER expects 4 args");
        uint64_t ht = 0, hi = 0;
        if (!E_REF(toks[1], ht)) return false;
        if (!E_REF(toks[2], hi)) return false;
        RtSlot *stbl = E_LU(ht);
        RtSlot *sidx = E_LU(hi);
        if (st->is_cuda || (stbl && stbl->is_cuda) || (sidx && sidx->is_cuda)) return E_ERR("ERR_NO_CUDA", "GATHER is CPU-only");
        int64_t rows = 0, cols = 0;
        if (!rt_parse_i64(toks[3], &rows) || !rt_parse_i64(toks[4], &cols)) return E_ERR("ERR_PARSE", "bad GATHER dims");
        return rt_op_gather(st, stbl, sidx, rows, cols,
                            E_OUT);
    }
    if (V_IS("SCATTER_ADD")) {
        if (ntoks != 5) return E_ERR("ERR_PARSE", "SCATTER_ADD expects 4 args");
        int64_t rows = 0, cols = 0;
        if (!rt_parse_i64(toks[1], &rows) || !rt_parse_i64(toks[2], &cols)) return E_ERR("ERR_PARSE", "bad SCATTER_ADD dims");
        uint64_t hi = 0, hs = 0;
        if (!E_REF(toks[3], hi)) return false;
        if (!E_REF(toks[4], hs)) return false;
        RtSlot *sidx = E_LU(hi);
        RtSlot *ssrc = E_LU(hs);
        if (st->is_cuda || (sidx && sidx->is_cuda) || (ssrc && ssrc->is_cuda)) return E_ERR("ERR_NO_CUDA", "SCATTER_ADD is CPU-only");
        return rt_op_scatter_add(st, rows, cols, sidx, ssrc,
                                 E_OUT);
    }
    if (V_IS("QUANT_PACK_W") || V_IS("QUANT_PACK_S")) {
        if (ntoks != 6) return rt_op_errf(errcode, errbuf, errsz, "BAD_ARGS", "%s expects 5 args", verb);
        uint64_t hs = 0;
        if (!E_REF(toks[2], hs)) return false;
        int64_t n = 0, k = 0, gsz = 0;
        if (!rt_parse_i64(toks[3], &n) || !rt_parse_i64(toks[4], &k) || !rt_parse_i64(toks[5], &gsz)) return rt_op_errf(errcode, errbuf, errsz, "BAD_ARGS", "bad %s dims", verb);
        return rt_op_quant_pack(st, V_IS("QUANT_PACK_W"), toks[1],
                                E_LU(hs), n, k, gsz,
                                E_OUT);
    }
    if (V_IS("QGEMM")) {
        if (ntoks != 8) return E_ERR("BAD_ARGS", "QGEMM expects 7 args");
        uint64_t ha = 0, hqw = 0, hsc = 0;
        if (!E_REF(toks[2], ha)) return false;
        if (!E_REF(toks[3], hqw)) return false;
        if (!E_REF(toks[4], hsc)) return false;
        int64_t m = 0, n = 0, k = 0;
        if (!rt_parse_i64(toks[5], &m) || !rt_parse_i64(toks[6], &n) || !rt_parse_i64(toks[7], &k)) return E_ERR("BAD_ARGS", "bad QGEMM dims");
        return rt_dispatch_qgemm(st, toks[1], E_LU(ha), E_LU(hqw),
                                 E_LU(hsc), m, n, k, E_OUT);
    }
    if (V_IS("QUANT_MATMUL")) {
        if (ntoks != 11) return E_ERR("BAD_ARGS", "QUANT_MATMUL expects 10 args: mode A W w_scale a_scale|none bias|none M N K out_dtype");
        uint32_t qmode = 0;
        RtDtype odt = DT_F32;
        uint64_t ha = 0, hw = 0, hws = 0, has = 0, hbias = 0;
        if (!rt_qm_parse_mode(toks[1], &qmode) || !rt_parse_dtype(toks[10], &odt)) return E_ERR("BAD_ARGS", "bad QUANT_MATMUL mode or out_dtype");
        if (!E_REF(toks[2], ha)) return false;
        if (!E_REF(toks[3], hw)) return false;
        if (!E_REF(toks[4], hws)) return false;
        if (strcmp(toks[5], "none") != 0 && strcmp(toks[5], "0") != 0) {
            if (!E_REF(toks[5], has)) return false;
        }
        if (strcmp(toks[6], "none") != 0 && strcmp(toks[6], "0") != 0) {
            if (!E_REF(toks[6], hbias)) return false;
        }
        int64_t m = 0, n = 0, k = 0;
        if (!rt_parse_i64(toks[7], &m) || !rt_parse_i64(toks[8], &n) || !rt_parse_i64(toks[9], &k)) return E_ERR("BAD_ARGS", "bad QUANT_MATMUL dims");
        RtSlot *sa = E_LU(ha);
        RtSlot *sw = E_LU(hw);
        RtSlot *sws = E_LU(hws);
        RtSlot *sas = has ? E_LU(has) : NULL;
        RtSlot *sbias = hbias ? E_LU(hbias) : NULL;
        if (!sa || !sw || !sws || (has && !sas) || (hbias && !sbias)) return E_ERR("ERR_STALE_HANDLE", "stale handle in QUANT_MATMUL");
        return rt_op_quant_matmul(st, qmode, sa, sw, sws, sas, sbias, m, n, k, odt,
                                  E_OUT);
    }
    /* GGML block formats (rt_qdecode.h): QD_PACK_W / QD_PACK_S <fmt> <raw> <n> <k> <heads>. */
    if (V_IS("QD_PACK_W") || V_IS("QD_PACK_S")) {
        if (ntoks != 6) return rt_op_errf(errcode, errbuf, errsz, "BAD_ARGS", "%s expects 5 args", verb);
        uint64_t hr = 0;
        int64_t n = 0, k = 0, heads = 0;
        if (!E_REF(toks[2], hr)) return false;
        if (!rt_parse_i64(toks[3], &n) || !rt_parse_i64(toks[4], &k) || !rt_parse_i64(toks[5], &heads)) return rt_op_errf(errcode, errbuf, errsz, "BAD_ARGS", "bad %s dims", verb);
        return rt_qd_op_pack(st, verb[8] == 'W', toks[1], E_LU(hr), n, k, heads,
                             E_OUT);
    }
    /* FILE_READ <path> <offset> <dtype> <numel>: tensor bytes straight from a regular file. */
    if (V_IS("FILE_READ")) {
        int64_t off = 0, numel = 0;
        if (ntoks != 5 || !rt_parse_i64(toks[2], &off) || !rt_parse_i64(toks[4], &numel)) return E_ERR("BAD_ARGS", "FILE_READ expects <path> <offset> <dtype> <numel>");
        return rt_qd_op_file_read(st, toks[1], off, toks[3], numel, E_OUT);
    }
    /* QD_QUANTIZE <fmt> <src f32> <n> <k>: llama.cpp-reference GGUF blocks of f32 rows. */
    if (V_IS("QD_QUANTIZE")) {
        if (ntoks != 5) return E_ERR("BAD_ARGS", "QD_QUANTIZE expects 4 args");
        uint64_t hs = 0;
        int64_t n = 0, k = 0;
        if (!E_REF(toks[2], hs)) return false;
        if (!rt_parse_i64(toks[3], &n) || !rt_parse_i64(toks[4], &k)) return E_ERR("BAD_ARGS", "bad QD_QUANTIZE dims");
        return rt_qd_op_quantize(st, toks[1], E_LU(hs), n, k, E_OUT);
    }
    /* QGATHER <fmt> <qw> <sc> <ids> <rows> <cols>: dequantized rows of a packed GGML table. */
    if (V_IS("QGATHER")) {
        if (ntoks != 7) return E_ERR("BAD_ARGS", "QGATHER expects 6 args");
        uint64_t hw = 0, hs = 0, hi = 0;
        int64_t rows = 0, cols = 0;
        if (!E_REF(toks[2], hw)) return false;
        if (!E_REF(toks[3], hs)) return false;
        if (!E_REF(toks[4], hi)) return false;
        if (!rt_parse_i64(toks[5], &rows) || !rt_parse_i64(toks[6], &cols)) return E_ERR("BAD_ARGS", "bad QGATHER dims");
        return rt_qd_op_gather(st, toks[1], E_LU(hw), E_LU(hs),
                               E_LU(hi), rows, cols, E_OUT);
    }
    if (V_IS("PAGED_ATTN")) {
        if (ntoks != 13) return E_ERR("BAD_ARGS", "PAGED_ATTN expects 12 args");
        uint64_t hq = 0, hkp = 0, hvp = 0, hbt = 0, hql = 0, hsl = 0;
        if (!E_REF(toks[1], hq)) return false;
        if (!E_REF(toks[2], hkp)) return false;
        if (!E_REF(toks[3], hvp)) return false;
        if (!E_REF(toks[4], hbt)) return false;
        if (!E_REF(toks[5], hql)) return false;
        if (!E_REF(toks[6], hsl)) return false;
        int64_t batch = 0, n_heads = 0, n_kv_heads = 0, max_blk = 0, causal = 0;
        AlienArg scale_arg;
        if (!rt_parse_i64(toks[7], &batch) || !rt_parse_i64(toks[8], &n_heads) ||
            !rt_parse_i64(toks[9], &n_kv_heads) || !rt_parse_i64(toks[10], &max_blk) ||
            !rt_parse_i64(toks[11], &causal) || !rt_parse_scalar_val(DT_F32, toks[12], &scale_arg)) return E_ERR("BAD_ARGS", "bad PAGED_ATTN args");
        return rt_op_paged_attn(st,
                                E_LU(hq),
                                E_LU(hkp),
                                E_LU(hvp),
                                E_LU(hbt),
                                E_LU(hql),
                                E_LU(hsl),
                                batch, n_heads, n_kv_heads, max_blk, causal, scale_arg.val.f32,
                                E_OUT);
    }
    if (V_IS("EMBEDDING_BAG")) {
        if (ntoks != 9) return E_ERR("ERR_PARSE", "EMBEDDING_BAG expects 8 args");
        uint64_t ht = 0, hv = 0, ho = 0, hw = 0;
        if (!E_REF(toks[1], ht)) return false;
        if (!E_REF(toks[2], hv)) return false;
        if (!E_REF(toks[3], ho)) return false;
        RtSlot *sw = NULL;
        if (strcmp(toks[4], "none") != 0) {
            if (!E_REF(toks[4], hw)) return false;
            sw = E_LU(hw);
            if (!sw) return E_ERR("ERR_STALE_HANDLE", "stale EMBEDDING_BAG weights handle");
        }
        int64_t V = 0, B = 0, D = 0, mode = 0;
        if (!rt_parse_i64(toks[5], &V) || !rt_parse_i64(toks[6], &B) ||
            !rt_parse_i64(toks[7], &D) || !rt_parse_i64(toks[8], &mode) ||
            (mode != 0 && mode != 1)) return E_ERR("ERR_PARSE", "bad EMBEDDING_BAG dims or mode");
        if (st->is_cuda) return rt_cuda_op_embedding_bag(st, E_LU(ht), E_LU(hv),
                                                         E_LU(ho), sw, V, B, D, (int)mode,
                                                         E_OUT);
        return rt_op_embedding_bag(st, E_LU(ht), E_LU(hv),
                                   E_LU(ho), sw, V, B, D, (int)mode,
                                   E_OUT);
    }
    if (V_IS("EMBEDDING_BAG_BWD")) {
        if (ntoks != 9) return E_ERR("ERR_PARSE", "EMBEDDING_BAG_BWD expects 8 args");
        uint64_t hg = 0, hv = 0, ho = 0, hw = 0;
        if (!E_REF(toks[1], hg)) return false;
        if (!E_REF(toks[2], hv)) return false;
        if (!E_REF(toks[3], ho)) return false;
        RtSlot *sw = NULL;
        if (strcmp(toks[4], "none") != 0) {
            if (!E_REF(toks[4], hw)) return false;
            sw = E_LU(hw);
            if (!sw) return E_ERR("ERR_STALE_HANDLE", "stale EMBEDDING_BAG_BWD weights handle");
        }
        int64_t V = 0, B = 0, D = 0, mode = 0;
        if (!rt_parse_i64(toks[5], &V) || !rt_parse_i64(toks[6], &B) ||
            !rt_parse_i64(toks[7], &D) || !rt_parse_i64(toks[8], &mode) ||
            (mode != 0 && mode != 1)) return E_ERR("ERR_PARSE", "bad EMBEDDING_BAG_BWD dims or mode");
        if (st->is_cuda) return rt_cuda_op_embedding_bag_bwd(st, E_LU(hg), E_LU(hv),
                                                             E_LU(ho), sw, V, B, D, (int)mode,
                                                             E_OUT);
        return rt_op_embedding_bag_bwd(st, E_LU(hg), E_LU(hv),
                                       E_LU(ho), sw, V, B, D, (int)mode,
                                       E_OUT);
    }
    if (V_IS("ROWWISE_ADAGRAD_STATE")) {
        if (ntoks != 7) return E_ERR("ERR_PARSE", "ROWWISE_ADAGRAD_STATE expects 6 args");
        uint64_t hw = 0, hg = 0, hs = 0;
        if (!E_REF(toks[1], hw)) return false;
        if (!E_REF(toks[2], hg)) return false;
        if (!E_REF(toks[3], hs)) return false;
        int64_t V = 0, D = 0;
        AlienArg wd_a;
        if (!rt_parse_i64(toks[4], &V) || !rt_parse_i64(toks[5], &D) || !rt_parse_scalar_val(DT_F64, toks[6], &wd_a)) return E_ERR("ERR_PARSE", "bad ROWWISE_ADAGRAD_STATE args");
        if (st->is_cuda) return rt_cuda_op_rowwise_adagrad_state(st, E_LU(hw), E_LU(hg),
                                                                 E_LU(hs), V, D, wd_a.val.f64,
                                                                 E_OUT);
        return rt_op_rowwise_adagrad_state(st, E_LU(hw), E_LU(hg),
                                           E_LU(hs), V, D, wd_a.val.f64,
                                           E_OUT);
    }
    if (V_IS("ROWWISE_ADAGRAD_PARAM")) {
        if (ntoks != 9) return E_ERR("ERR_PARSE", "ROWWISE_ADAGRAD_PARAM expects 8 args");
        uint64_t hw = 0, hg = 0, hs = 0;
        if (!E_REF(toks[1], hw)) return false;
        if (!E_REF(toks[2], hg)) return false;
        if (!E_REF(toks[3], hs)) return false;
        int64_t V = 0, D = 0;
        AlienArg lr_a, wd_a, eps_a;
        if (!rt_parse_i64(toks[4], &V) || !rt_parse_i64(toks[5], &D) ||
            !rt_parse_scalar_val(DT_F64, toks[6], &lr_a) ||
            !rt_parse_scalar_val(DT_F64, toks[7], &wd_a) ||
            !rt_parse_scalar_val(DT_F64, toks[8], &eps_a)) return E_ERR("ERR_PARSE", "bad ROWWISE_ADAGRAD_PARAM args");
        if (st->is_cuda) return rt_cuda_op_rowwise_adagrad_param(st, E_LU(hw), E_LU(hg),
                                                                 E_LU(hs), V, D,
                                                                 lr_a.val.f64, wd_a.val.f64, eps_a.val.f64,
                                                                 E_OUT);
        return rt_op_rowwise_adagrad_param(st, E_LU(hw), E_LU(hg),
                                           E_LU(hs), V, D,
                                           lr_a.val.f64, wd_a.val.f64, eps_a.val.f64,
                                           E_OUT);
    }
    if (V_IS("JAGGED_TO_PADDED")) {
        if (ntoks != 8) return E_ERR("ERR_PARSE", "JAGGED_TO_PADDED expects 7 args");
        RtDtype dt;
        uint64_t hv = 0, ho = 0;
        int64_t B = 0, ml = 0, D = 0;
        AlienArg pv;
        if (!rt_parse_dtype(toks[1], &dt)) return E_ERR("ERR_PARSE", "bad JAGGED_TO_PADDED dtype");
        if (!E_REF(toks[2], hv)) return false;
        if (!E_REF(toks[3], ho)) return false;
        if (!rt_parse_i64(toks[4], &B) || !rt_parse_i64(toks[5], &ml) || !rt_parse_i64(toks[6], &D) ||
            !rt_parse_scalar_val(dt, toks[7], &pv)) return E_ERR("ERR_PARSE", "bad JAGGED_TO_PADDED args");
        if (st->is_cuda) return rt_cuda_op_jagged_to_padded(st, E_LU(hv), E_LU(ho),
                                                            B, ml, D, &pv, E_OUT);
        return rt_op_jagged_to_padded(st, E_LU(hv), E_LU(ho),
                                      B, ml, D, &pv, E_OUT);
    }
    if (V_IS("PADDED_TO_JAGGED")) {
        if (ntoks != 7) return E_ERR("ERR_PARSE", "PADDED_TO_JAGGED expects 6 args");
        uint64_t hd = 0, ho = 0;
        int64_t B = 0, ml = 0, D = 0, L = 0;
        if (!E_REF(toks[1], hd)) return false;
        if (!E_REF(toks[2], ho)) return false;
        if (!rt_parse_i64(toks[3], &B) || !rt_parse_i64(toks[4], &ml) ||
            !rt_parse_i64(toks[5], &D) || !rt_parse_i64(toks[6], &L)) return E_ERR("ERR_PARSE", "bad PADDED_TO_JAGGED args");
        if (st->is_cuda) return rt_cuda_op_padded_to_jagged(st, E_LU(hd), E_LU(ho),
                                                            B, ml, D, L, E_OUT);
        return rt_op_padded_to_jagged(st, E_LU(hd), E_LU(ho),
                                      B, ml, D, L, E_OUT);
    }
    if (V_IS("ARGSORT")) {
        if (ntoks != 6) return E_ERR("ERR_PARSE", "ARGSORT expects 5 args");
        uint64_t hi = 0;
        int64_t outer = 0, alen = 0, inner = 0, desc = 0;
        if (!E_REF(toks[1], hi)) return false;
        if (!rt_parse_i64(toks[2], &outer) || !rt_parse_i64(toks[3], &alen) ||
            !rt_parse_i64(toks[4], &inner) || !rt_parse_i64(toks[5], &desc) ||
            (desc != 0 && desc != 1)) return E_ERR("ERR_PARSE", "bad ARGSORT args");
        if (st->is_cuda) return rt_cuda_op_argsort(st, E_LU(hi), outer, alen, inner, desc != 0,
                                                   E_OUT);
        return rt_op_argsort(st, E_LU(hi), outer, alen, inner, desc != 0,
                             E_OUT);
    }
    /* CR3-W1 begin */
    if (V_IS("TOPK_F32")) {
        /* TOPK_F32 <scores f32[B*N]> <B> <N> <K> <indices i64[B*K]> -> values f32[B*K]; indices in place. */
        if (ntoks != 6) return E_ERR("ERR_PARSE", "TOPK_F32 expects 5 args");
        uint64_t hx = 0, hi = 0;
        int64_t B = 0, N = 0, K = 0;
        if (!E_REF(toks[1], hx)) return false;
        if (!E_REF(toks[5], hi)) return false;
        if (!rt_parse_i64(toks[2], &B) || !rt_parse_i64(toks[3], &N) || !rt_parse_i64(toks[4], &K)) return E_ERR("ERR_PARSE", "bad TOPK_F32 args");
        if (st->is_cuda) return rt_cuda_topk_f32(st, E_LU(hx), B, N, K, E_LU(hi),
                                                 E_OUT);
        return rt_op_topk_f32(st, E_LU(hx), B, N, K, E_LU(hi),
                              E_OUT);
    }
    /* CR3-W1 end */
    if (V_IS("BUCKETIZE")) {
        if (ntoks != 4) return E_ERR("ERR_PARSE", "BUCKETIZE expects 3 args");
        uint64_t hi = 0, hb = 0;
        int64_t right = 0;
        if (!E_REF(toks[1], hi)) return false;
        if (!E_REF(toks[2], hb)) return false;
        if (!rt_parse_i64(toks[3], &right) || (right != 0 && right != 1)) return E_ERR("ERR_PARSE", "bad BUCKETIZE args");
        if (st->is_cuda) return rt_cuda_op_bucketize(st, E_LU(hi), E_LU(hb), right != 0,
                                                     E_OUT);
        return rt_op_bucketize(st, E_LU(hi), E_LU(hb), right != 0,
                               E_OUT);
    }
    if (V_IS("UNIQUE_CONSECUTIVE")) {
        if (ntoks != 2) return E_ERR("ERR_PARSE", "UNIQUE_CONSECUTIVE expects 1 arg");
        uint64_t hi = 0;
        if (!E_REF(toks[1], hi)) return false;
        if (st->is_cuda) return rt_cuda_op_unique_consecutive(st, E_LU(hi), E_OUT);
        return rt_op_unique_consecutive(st, E_LU(hi), E_OUT);
    }
    if (V_IS("HSTU_ATTN_FWD")) {
        if (ntoks != 15) return E_ERR("ERR_PARSE", "HSTU_ATTN_FWD expects 14 args");
        uint64_t hq = 0, hk = 0, hv = 0, ho = 0, hb = 0;
        if (!E_REF(toks[1], hq)) return false;
        if (!E_REF(toks[2], hk)) return false;
        if (!E_REF(toks[3], hv)) return false;
        if (!E_REF(toks[4], ho)) return false;
        RtSlot *sb = NULL;
        if (strcmp(toks[5], "none") != 0) {
            if (!E_REF(toks[5], hb)) return false;
            sb = E_LU(hb);
            if (!sb) return E_ERR("ERR_STALE_HANDLE", "stale HSTU_ATTN_FWD rel_bias handle");
        }
        int64_t B = 0, total_L = 0, H = 0, D = 0, max_S = 0, bias_H = 0, norm_mode = 0, causal = 0;
        AlienArg scale_a;
        if (!rt_parse_i64(toks[6], &B) || !rt_parse_i64(toks[7], &total_L) ||
            !rt_parse_i64(toks[8], &H) || !rt_parse_i64(toks[9], &D) ||
            !rt_parse_i64(toks[10], &max_S) || !rt_parse_i64(toks[11], &bias_H) ||
            !rt_parse_scalar_val(DT_F64, toks[12], &scale_a) ||
            !rt_parse_i64(toks[13], &norm_mode) || !rt_parse_i64(toks[14], &causal)) return E_ERR("ERR_PARSE", "bad HSTU_ATTN_FWD args");
        /* CR2-W3 begin */
        if (st->is_cuda)
            return rt_cuda_op_hstu_fwd(st, E_LU(hq), E_LU(hk),
                                       E_LU(hv), E_LU(ho), sb,
                                       B, total_L, H, D, max_S, bias_H, scale_a.val.f64,
                                       norm_mode, causal, E_OUT);
        /* CR2-W3 end */
        return rt_op_hstu_attn_fwd(st, E_LU(hq), E_LU(hk),
                                   E_LU(hv), E_LU(ho), sb,
                                   B, total_L, H, D, max_S, bias_H, scale_a.val.f64,
                                   norm_mode, causal, E_OUT);
    }
    if (V_IS("HSTU_ATTN_BWD")) {
        if (ntoks != 16) return E_ERR("ERR_PARSE", "HSTU_ATTN_BWD expects 15 args");
        uint64_t hdo = 0, hq = 0, hk = 0, hv = 0, ho = 0, hb = 0;
        if (!E_REF(toks[1], hdo)) return false;
        if (!E_REF(toks[2], hq)) return false;
        if (!E_REF(toks[3], hk)) return false;
        if (!E_REF(toks[4], hv)) return false;
        if (!E_REF(toks[5], ho)) return false;
        RtSlot *sb = NULL;
        if (strcmp(toks[6], "none") != 0) {
            if (!E_REF(toks[6], hb)) return false;
            sb = E_LU(hb);
            if (!sb) return E_ERR("ERR_STALE_HANDLE", "stale HSTU_ATTN_BWD rel_bias handle");
        }
        int64_t B = 0, total_L = 0, H = 0, D = 0, max_S = 0, bias_H = 0, norm_mode = 0, causal = 0;
        AlienArg scale_a;
        if (!rt_parse_i64(toks[7], &B) || !rt_parse_i64(toks[8], &total_L) ||
            !rt_parse_i64(toks[9], &H) || !rt_parse_i64(toks[10], &D) ||
            !rt_parse_i64(toks[11], &max_S) || !rt_parse_i64(toks[12], &bias_H) ||
            !rt_parse_scalar_val(DT_F64, toks[13], &scale_a) ||
            !rt_parse_i64(toks[14], &norm_mode) || !rt_parse_i64(toks[15], &causal)) return E_ERR("ERR_PARSE", "bad HSTU_ATTN_BWD args");
        /* CR2-W3 begin */
        if (st->is_cuda)
            return rt_cuda_op_hstu_bwd(st, E_LU(hdo),
                                       E_LU(hq), E_LU(hk),
                                       E_LU(hv), E_LU(ho), sb,
                                       B, total_L, H, D, max_S, bias_H, scale_a.val.f64,
                                       norm_mode, causal, E_OUT);
        /* CR2-W3 end */
        return rt_op_hstu_attn_bwd(st, E_LU(hdo),
                                   E_LU(hq), E_LU(hk),
                                   E_LU(hv), E_LU(ho), sb,
                                   B, total_L, H, D, max_S, bias_H, scale_a.val.f64,
                                   norm_mode, causal, E_OUT);
    }
    if (V_IS("TBE_FWD")) {
        if (ntoks != 10) return E_ERR("ERR_PARSE", "TBE_FWD expects 9 args");
        uint64_t hw = 0, hro = 0, hi = 0, hbo = 0, hpsw = 0;
        if (!resolve_ref_ex(st, toks[1], in_batch, reg_h, cur_op, true, &hw, errcode, errbuf, errsz)) return false;
        if (!resolve_ref_ex(st, toks[2], in_batch, reg_h, cur_op, true, &hro, errcode, errbuf, errsz)) return false;
        if (!resolve_ref_ex(st, toks[3], in_batch, reg_h, cur_op, true, &hi, errcode, errbuf, errsz)) return false;
        if (!resolve_ref_ex(st, toks[4], in_batch, reg_h, cur_op, true, &hbo, errcode, errbuf, errsz)) return false;
        RtSlot *spsw = NULL;
        if (strcmp(toks[5], "none") != 0) {
            if (!resolve_ref_ex(st, toks[5], in_batch, reg_h, cur_op, true, &hpsw, errcode, errbuf, errsz)) return false;
            spsw = E_LU(hpsw);
            if (!spsw) return E_ERR("ERR_STALE_HANDLE", "stale TBE_FWD per_sample_weights handle");
        }
        int64_t B = 0, T = 0, D = 0, mode = 0;
        if (!rt_parse_i64(toks[6], &B) || !rt_parse_i64(toks[7], &T) ||
            !rt_parse_i64(toks[8], &D) || !rt_parse_i64(toks[9], &mode) ||
            (mode != 0 && mode != 1)) return E_ERR("ERR_PARSE", "bad TBE_FWD dims or mode");
        /* CR2-W3 begin */
        if (st->is_cuda)
            return rt_cuda_op_tbe_fwd(st, E_LU(hw), E_LU(hro),
                                      E_LU(hi), E_LU(hbo), spsw,
                                      B, T, D, (int)mode, E_OUT);
        /* CR2-W3 end */
        return rt_op_tbe_fwd(st, E_LU(hw), E_LU(hro),
                             E_LU(hi), E_LU(hbo), spsw,
                             B, T, D, (int)mode, E_OUT);
    }
    if (V_IS("TBE_QUANT_FWD")) {
        if (ntoks != 12) return E_ERR("ERR_PARSE", "TBE_QUANT_FWD expects 11 args");
        uint64_t hq = 0, hp = 0, hro = 0, hi = 0, hbo = 0, hpsw = 0;
        if (!resolve_ref_ex(st, toks[1], in_batch, reg_h, cur_op, true, &hq, errcode, errbuf, errsz)) return false;
        if (!resolve_ref_ex(st, toks[2], in_batch, reg_h, cur_op, true, &hp, errcode, errbuf, errsz)) return false;
        if (!resolve_ref_ex(st, toks[3], in_batch, reg_h, cur_op, true, &hro, errcode, errbuf, errsz)) return false;
        if (!resolve_ref_ex(st, toks[4], in_batch, reg_h, cur_op, true, &hi, errcode, errbuf, errsz)) return false;
        if (!resolve_ref_ex(st, toks[5], in_batch, reg_h, cur_op, true, &hbo, errcode, errbuf, errsz)) return false;
        RtSlot *spsw = NULL;
        if (strcmp(toks[6], "none") != 0) {
            if (!resolve_ref_ex(st, toks[6], in_batch, reg_h, cur_op, true, &hpsw, errcode, errbuf, errsz)) return false;
            spsw = E_LU(hpsw);
            if (!spsw) return E_ERR("ERR_STALE_HANDLE", "stale TBE_QUANT_FWD per_sample_weights handle");
        }
        int64_t B = 0, T = 0, D = 0, bits = 0, mode = 0;
        if (!rt_parse_i64(toks[7], &B) || !rt_parse_i64(toks[8], &T) ||
            !rt_parse_i64(toks[9], &D) || !rt_parse_tbe_quant_mode(toks[10], &bits) ||
            !rt_parse_i64(toks[11], &mode) || (mode != 0 && mode != 1)) return E_ERR("ERR_PARSE", "bad TBE_QUANT_FWD dims, format, or mode");
        /* CR2-W3 begin */
        if (st->is_cuda)
            return rt_cuda_op_tbe_quant_fwd(st, E_LU(hq), E_LU(hp),
                                            E_LU(hro), E_LU(hi),
                                            E_LU(hbo), spsw,
                                            B, T, D, (int)bits, (int)mode, E_OUT);
        /* CR2-W3 end */
        return rt_op_tbe_quant_fwd(st, E_LU(hq), E_LU(hp),
                                   E_LU(hro), E_LU(hi),
                                   E_LU(hbo), spsw,
                                   B, T, D, (int)bits, (int)mode, E_OUT);
    }
    /* CR1-W2 begin */
    if (V_IS("INTERACT_DOT_FWD")) {
        if (ntoks != 6) return E_ERR("ERR_PARSE", "INTERACT_DOT_FWD expects 5 args");
        uint64_t hd = 0, hs = 0;
        if (!E_REF(toks[1], hd)) return false;
        if (!E_REF(toks[2], hs)) return false;
        int64_t B = 0, T = 0, D = 0;
        if (!rt_parse_i64(toks[3], &B) || !rt_parse_i64(toks[4], &T) || !rt_parse_i64(toks[5], &D)) return E_ERR("ERR_PARSE", "bad INTERACT_DOT_FWD dims");
        /* CR2-W3 begin */
        if (st->is_cuda)
            return rt_cuda_op_interact_fwd(st, E_LU(hd), E_LU(hs),
                                           B, T, D, E_OUT);
        /* CR2-W3 end */
        return rt_op_interact_dot_fwd(st, E_LU(hd), E_LU(hs),
                                      B, T, D, E_OUT);
    }
    if (V_IS("INTERACT_DOT_BWD")) {
        if (ntoks != 7) return E_ERR("ERR_PARSE", "INTERACT_DOT_BWD expects 6 args");
        uint64_t hdo = 0, hd = 0, hs = 0;
        if (!E_REF(toks[1], hdo)) return false;
        if (!E_REF(toks[2], hd)) return false;
        if (!E_REF(toks[3], hs)) return false;
        int64_t B = 0, T = 0, D = 0;
        if (!rt_parse_i64(toks[4], &B) || !rt_parse_i64(toks[5], &T) || !rt_parse_i64(toks[6], &D)) return E_ERR("ERR_PARSE", "bad INTERACT_DOT_BWD dims");
        /* CR2-W3 begin */
        if (st->is_cuda)
            return rt_cuda_op_interact_bwd(st, E_LU(hdo),
                                           E_LU(hd), E_LU(hs),
                                           B, T, D, E_OUT);
        /* CR2-W3 end */
        return rt_op_interact_dot_bwd(st, E_LU(hdo),
                                      E_LU(hd), E_LU(hs),
                                      B, T, D, E_OUT);
    }
    /* CR1-W2 end */
    if (V_IS("CUDA_VEC_BIN")) {
        if (ntoks != 4) return E_ERR("ERR_PARSE", "CUDA_VEC_BIN expects 3 args");
        if (!st->is_cuda) return E_ERR("ERR_NO_CUDA", "CUDA_VEC_BIN requires CUDA");
        uint64_t ha = 0, hb = 0;
        if (!E_REF(toks[2], ha)) return false;
        if (!E_REF(toks[3], hb)) return false;
        return rt_cuda_vec_bin(st, toks[1], E_LU(ha), E_LU(hb),
                               E_OUT);
    }
    if (V_IS("CUDA_VEC_BCAST")) {
        if (ntoks != 8) return E_ERR("ERR_PARSE", "CUDA_VEC_BCAST expects 7 args");
        if (!st->is_cuda) return E_ERR("ERR_NO_CUDA", "CUDA_VEC_BCAST requires CUDA");
        int mode = 0, swap = 0;
        int64_t rows = 0, cols = 0;
        if (!rt_parse_int(toks[2], &mode) || !rt_parse_int(toks[3], &swap) ||
            !rt_parse_i64(toks[4], &rows) || !rt_parse_i64(toks[5], &cols)) return E_ERR("ERR_PARSE", "bad CUDA_VEC_BCAST dims");
        uint64_t ha = 0, hb = 0;
        if (!E_REF(toks[6], ha)) return false;
        if (!E_REF(toks[7], hb)) return false;
        return rt_cuda_vec_bcast(st, toks[1], (int32_t)mode, (int32_t)swap, rows, cols,
                                 E_LU(ha), E_LU(hb),
                                 E_OUT);
    }
    if (V_IS("CUDA_VEC_UNARY")) {
        if (ntoks != 3) return E_ERR("ERR_PARSE", "CUDA_VEC_UNARY expects 2 args");
        if (!st->is_cuda) return E_ERR("ERR_NO_CUDA", "CUDA_VEC_UNARY requires CUDA");
        uint64_t h = 0;
        if (!E_REF(toks[2], h)) return false;
        return rt_cuda_vec_unary(st, toks[1], E_LU(h), E_OUT);
    }
    if (V_IS("CUDA_TRIL_MASK")) {
        if (ntoks != 2) return E_ERR("ERR_PARSE", "CUDA_TRIL_MASK expects 1 arg");
        if (!st->is_cuda) return E_ERR("ERR_NO_CUDA", "CUDA_TRIL_MASK requires CUDA");
        int64_t s = 0;
        if (!rt_parse_i64(toks[1], &s)) return E_ERR("ERR_PARSE", "bad CUDA_TRIL_MASK arg");
        return rt_cuda_vec_tril_mask(st, s, E_OUT);
    }
    if (V_IS("CUDA_COPY_STRIDED_F32")) {
        if (ntoks != 9) return E_ERR("ERR_PARSE", "CUDA_COPY_STRIDED_F32 expects 8 args");
        if (!st->is_cuda) return E_ERR("ERR_NO_CUDA", "CUDA_COPY_STRIDED_F32 requires CUDA");
        uint64_t h = 0;
        if (!E_REF(toks[1], h)) return false;
        RtSlot *s = E_LU(h);
        int64_t rank = 0, in_off = 0, out_numel = 0, out_off = 0;
        if (!rt_parse_i64(toks[2], &rank) || rank < 1 || rank > 8 ||
            !rt_parse_i64(toks[3], &in_off) || !rt_parse_i64(toks[6], &out_numel) || out_numel < 0 || !rt_parse_i64(toks[7], &out_off)) return E_ERR("ERR_PARSE", "bad CUDA_COPY_STRIDED_F32 ints");
        int64_t shape[8], in_st[8], out_st[8];
        if (!parse_i64_csv(toks[4], (int)rank, shape) ||
            !parse_i64_csv(toks[5], (int)rank, in_st) ||
            !parse_i64_csv(toks[8], (int)rank, out_st)) return E_ERR("ERR_PARSE", "bad CUDA_COPY_STRIDED_F32 shape/strides");
        int64_t iter_n = 1;
        bool iter_ok = true;
        for (int d = 0; d < (int)rank; ++d) {
            if (shape[d] < 0 || __builtin_mul_overflow(iter_n, shape[d], &iter_n)) { iter_ok = false; break; }
        }
        bool dense_cover = iter_ok && rt_strided_dense_cover((int)rank, shape, out_st, out_off, out_numel, iter_n);
        int out_slot = rt_alloc_slot_ex(st, DT_F32, out_numel, !dense_cover, out_h, errbuf, errsz);
        if (out_slot < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        if (!rt_cuda_vec_copy_row_strided_into(st, s, &st->slots[out_slot], (int)rank, in_off,
                                               shape, in_st, out_off, out_st, errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, out_slot);
            *out_h = 0;
            return false;
        }
        return true;
    }
    if (V_IS("CUDA_COPY_STRIDED_INTO_F32")) {
        if (ntoks != 9) return E_ERR("ERR_PARSE", "CUDA_COPY_STRIDED_INTO_F32 expects 8 args");
        if (!st->is_cuda) return E_ERR("ERR_NO_CUDA", "CUDA_COPY_STRIDED_INTO_F32 requires CUDA");
        uint64_t hin = 0, hout = 0;
        if (!E_REF(toks[1], hin)) return false;
        if (!E_REF(toks[2], hout)) return false;
        RtSlot *sin = E_LU(hin);
        RtSlot *sout = E_LU(hout);
        int64_t rank = 0, in_off = 0, out_off = 0;
        if (!rt_parse_i64(toks[3], &rank) || rank < 1 || rank > 8 ||
            !rt_parse_i64(toks[4], &in_off) || !rt_parse_i64(toks[7], &out_off)) return E_ERR("ERR_PARSE", "bad CUDA_COPY_STRIDED_INTO_F32 ints");
        int64_t shape[8], in_st[8], out_st[8];
        if (!parse_i64_csv(toks[5], (int)rank, shape) ||
            !parse_i64_csv(toks[6], (int)rank, in_st) ||
            !parse_i64_csv(toks[8], (int)rank, out_st)) return E_ERR("ERR_PARSE", "bad CUDA_COPY_STRIDED_INTO_F32 shape/strides");
        *out_h = 0;
        return rt_cuda_vec_copy_row_strided_into(st, sin, sout, (int)rank, in_off,
                                                 shape, in_st, out_off, out_st, errcode, errbuf, errsz);
    }
    if (V_IS("CUDA_REDUCE_ROW_F32")) {
        if (ntoks != 5) return E_ERR("ERR_PARSE", "CUDA_REDUCE_ROW_F32 expects 4 args");
        if (!st->is_cuda) return E_ERR("ERR_NO_CUDA", "CUDA_REDUCE_ROW_F32 requires CUDA");
        uint64_t h = 0;
        if (!E_REF(toks[2], h)) return false;
        int64_t rows = 0, cols = 0;
        if (!rt_parse_i64(toks[3], &rows) || !rt_parse_i64(toks[4], &cols)) return E_ERR("ERR_PARSE", "bad CUDA_REDUCE_ROW_F32 dims");
        return rt_cuda_vec_reduce_row(st, toks[1], E_LU(h), rows, cols,
                                      E_OUT);
    }
    if (V_IS("CUDA_SOFTMAX_ROW_F32")) {
        if (ntoks != 4) return E_ERR("ERR_PARSE", "CUDA_SOFTMAX_ROW_F32 expects 3 args");
        if (!st->is_cuda) return E_ERR("ERR_NO_CUDA", "CUDA_SOFTMAX_ROW_F32 requires CUDA");
        uint64_t h = 0;
        if (!E_REF(toks[1], h)) return false;
        int64_t rows = 0, cols = 0;
        if (!rt_parse_i64(toks[2], &rows) || !rt_parse_i64(toks[3], &cols)) return E_ERR("ERR_PARSE", "bad CUDA_SOFTMAX_ROW_F32 dims");
        return rt_cuda_vec_softmax_row(st, E_LU(h), rows, cols,
                                       E_OUT);
    }
    /* CR1-W5 begin */
    if (fp_verb(verb)) {
        FpRpc rpc = {st, in_batch, reg_h, cur_op, E_OUT};
        return fp_exec(&rpc, toks, ntoks);
    }
    /* CR1-W5 end */
    /* CR1-W3 begin */
    if (V_IS("GEMM_EPI")) {
        if (ntoks != 11) return E_ERR("ERR_PARSE", "GEMM_EPI expects 10 args");
        uint64_t ha = 0, hb = 0, hbias = 0, hres = 0;
        if (!E_REF(toks[2], ha)) return false;
        if (!E_REF(toks[3], hb)) return false;
        RtSlot *sbias = NULL, *sres = NULL;
        if (strcmp(toks[4], "none") != 0) {
            if (!E_REF(toks[4], hbias)) return false;
            sbias = E_LU(hbias);
            if (!sbias) return E_ERR("ERR_STALE_HANDLE", "stale GEMM_EPI bias handle");
        }
        if (strcmp(toks[5], "none") != 0) {
            if (!E_REF(toks[5], hres)) return false;
            sres = E_LU(hres);
            if (!sres) return E_ERR("ERR_STALE_HANDLE", "stale GEMM_EPI res handle");
        }
        int64_t M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (!rt_parse_i64(toks[6], &M) || !rt_parse_i64(toks[7], &N) || !rt_parse_i64(toks[8], &K) ||
            !rt_parse_i64(toks[9], &ta) || !rt_parse_i64(toks[10], &tb) ||
            (ta != 0 && ta != 1) || (tb != 0 && tb != 1)) return E_ERR("ERR_PARSE", "bad GEMM_EPI dims or transpose flags");
        /* CR2-W3 begin */
        if (st->is_cuda)
            return rt_cuda_op_gemm_epi(st, toks[1], E_LU(ha), E_LU(hb),
                                       sbias, sres, M, N, K, ta != 0, tb != 0, E_OUT);
        /* CR2-W3 end */
        return rt_op_gemm_epi(st, toks[1], E_LU(ha), E_LU(hb),
                              sbias, sres, M, N, K, ta != 0, tb != 0, E_OUT);
    }
    if (V_IS("LAYERNORM_FWD")) {
        if (ntoks != 7) return E_ERR("ERR_PARSE", "LAYERNORM_FWD expects 6 args");
        uint64_t hx = 0, hw = 0, hb = 0;
        if (!E_REF(toks[1], hx)) return false;
        if (!E_REF(toks[2], hw)) return false;
        RtSlot *sb = NULL;
        if (strcmp(toks[3], "none") != 0) {
            if (!E_REF(toks[3], hb)) return false;
            sb = E_LU(hb);
            if (!sb) return E_ERR("ERR_STALE_HANDLE", "stale LAYERNORM_FWD bias handle");
        }
        int64_t M = 0, D = 0;
        AlienArg eps_a;
        if (!rt_parse_i64(toks[4], &M) || !rt_parse_i64(toks[5], &D) ||
            !rt_parse_scalar_val(DT_F32, toks[6], &eps_a)) return E_ERR("ERR_PARSE", "bad LAYERNORM_FWD args");
        return rt_op_layernorm_fwd(st, E_LU(hx), E_LU(hw),
                                   sb, M, D, eps_a.val.f32, E_OUT);
    }
    if (V_IS("LAYERNORM_BWD")) {
        if (ntoks != 8) return E_ERR("ERR_PARSE", "LAYERNORM_BWD expects 7 args");
        uint64_t hdy = 0, hx = 0, hw = 0;
        if (!E_REF(toks[1], hdy)) return false;
        if (!E_REF(toks[2], hx)) return false;
        if (!E_REF(toks[3], hw)) return false;
        int64_t M = 0, D = 0, has_b = 0;
        AlienArg eps_a;
        if (!rt_parse_i64(toks[4], &M) || !rt_parse_i64(toks[5], &D) ||
            !rt_parse_scalar_val(DT_F32, toks[6], &eps_a) ||
            !rt_parse_i64(toks[7], &has_b) || (has_b != 0 && has_b != 1)) return E_ERR("ERR_PARSE", "bad LAYERNORM_BWD args");
        return rt_op_layernorm_bwd(st, E_LU(hdy), E_LU(hx),
                                   E_LU(hw), M, D, eps_a.val.f32, has_b != 0,
                                   E_OUT);
    }
    if (V_IS("EW_CHAIN")) {
        if (ntoks < 4) return E_ERR("ERR_PARSE", "EW_CHAIN expects in_ref n_steps op0...");
        uint64_t hx = 0;
        if (!E_REF(toks[1], hx)) return false;
        int64_t nsteps = 0;
        if (!rt_parse_i64(toks[2], &nsteps) || nsteps < 1 || nsteps > RT_EW_CHAIN_MAX_STEPS ||
            ntoks != 3 + (int)nsteps) return E_ERR("ERR_PARSE", "bad EW_CHAIN step count");
        RtEwChainSpec spec;
        spec.n_steps = (int)nsteps;
        for (int s = 0; s < spec.n_steps; ++s) {
            if (!rt_ew_chain_parse_step(toks[3 + s], &spec.steps[s])) return rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "bad EW_CHAIN step %d", s);
        }
        return rt_op_ew_chain(st, E_LU(hx), &spec, E_OUT);
    }
    /* CR1-W3 end */
unknown_verb:
    return E_ERR("ERR_PARSE", "unknown compute verb");
#undef E_REF
#undef E_ERR
#undef E_LU
#undef E_STALE
#undef E_OUT
#undef V_IS
}

static bool is_compute_verb(const char *v) {
    switch (v[0]) {
        case 'A':
            return strcmp(v, "ALLOC") == 0 || strcmp(v, "ARANGE") == 0 ||
                   strcmp(v, "ARGSORT") == 0;
        case 'B':
            return strcmp(v, "BMM") == 0 || strcmp(v, "BMM_EX") == 0 || strcmp(v, "BUCKETIZE") == 0;
        case 'C':
            return strcmp(v, "COPY_STRIDED") == 0 || strcmp(v, "CAST") == 0 ||
                   strcmp(v, "CONCAT2") == 0 ||
                   strcmp(v, "CUDA_VEC_BIN") == 0 || strcmp(v, "CUDA_VEC_BCAST") == 0 ||
                   strcmp(v, "CUDA_VEC_UNARY") == 0 || strcmp(v, "CUDA_TRIL_MASK") == 0 ||
                   strcmp(v, "CUDA_COPY_STRIDED_F32") == 0 ||
                   strcmp(v, "CUDA_COPY_STRIDED_INTO_F32") == 0 ||
                   strcmp(v, "CUDA_REDUCE_ROW_F32") == 0 ||
                   strcmp(v, "CUDA_SOFTMAX_ROW_F32") == 0 ||
                   rt_cpu_fused_is_verb(v);
        case 'E':
            return strcmp(v, "EW_BINARY") == 0 || strcmp(v, "EW_UNARY") == 0 ||
                   strcmp(v, "EW_TERNARY") == 0 || strcmp(v, "EMBEDDING_BAG") == 0 ||
                   strcmp(v, "EMBEDDING_BAG_BWD") == 0 || strcmp(v, "EW_CHAIN") == 0;
        case 'F':
            return strcmp(v, "FILL") == 0 || strcmp(v, "FILL_RAND") == 0 || strcmp(v, "FILE_READ") == 0;
        case 'G':
            return strcmp(v, "GEMM") == 0 || strcmp(v, "GEMM_EPI") == 0 ||
                   strcmp(v, "GEMV_ROWS") == 0 || strcmp(v, "GATHER") == 0;
        case 'H':
            return strcmp(v, "HSTU_ATTN_FWD") == 0 || strcmp(v, "HSTU_ATTN_BWD") == 0 ||
                   fp_verb(v);
        case 'I':
            /* CR1-W2 begin */
            return strcmp(v, "INTERACT_DOT_FWD") == 0 ||
                   strcmp(v, "INTERACT_DOT_BWD") == 0;
            /* CR1-W2 end */
        case 'J':
            return strcmp(v, "JAGGED_TO_PADDED") == 0;
        case 'P':
            return strcmp(v, "PAGED_ATTN") == 0 || strcmp(v, "PADDED_TO_JAGGED") == 0;
        case 'Q':
            return strcmp(v, "QGEMM") == 0 || strcmp(v, "QUANT_MATMUL") == 0 ||
                   strcmp(v, "QUANT_PACK_W") == 0 ||
                   strcmp(v, "QUANT_PACK_S") == 0 || strcmp(v, "QD_PACK_W") == 0 ||
                   strcmp(v, "QD_PACK_S") == 0 || strcmp(v, "QGATHER") == 0 ||
                   strcmp(v, "QD_QUANTIZE") == 0 || fp_verb(v);
        case 'R':
            return strcmp(v, "REDUCE_AXIS") == 0 ||
                   strcmp(v, "ROWWISE_ADAGRAD_STATE") == 0 ||
                   strcmp(v, "ROWWISE_ADAGRAD_PARAM") == 0;
        case 'S':
            return strcmp(v, "SCATTER_ADD") == 0;
        case 'T':
            return strcmp(v, "TBE_FWD") == 0 || strcmp(v, "TBE_QUANT_FWD") == 0 ||
                   strcmp(v, "TOPK_F32") == 0; /* CR3-W1 */
        case 'U':
            return strcmp(v, "UNIQUE_CONSECUTIVE") == 0;
        case 'L':
            return strcmp(v, "LAYERNORM_FWD") == 0 || strcmp(v, "LAYERNORM_BWD") == 0 || fp_verb(v);
        case 'D':
        case 'V':
            return fp_verb(v);
        default:
            return false;
    }
}

static bool parse_opt_handle(const char *tok, uint64_t *out_h) {
    if (!tok) return false;
    if (tok[0] == 'h' && tok[1] == ':') tok += 2;
    return rt_parse_u64(tok, out_h);
}

/* -------------------------------------------------------------------------
 * BATCH_RUN Execution with Prevalidation, Last-Use Recycling & Poisoning
 * ------------------------------------------------------------------------- */

#define MAX_BATCH_OPS 65536
#define MAX_BATCH_HANDLES 4096

typedef struct {
    char **lines;
    size_t lines_cap;
    char **toks;
    size_t toks_cap;
    uint64_t *donate_h;
    size_t donate_cap;
    uint64_t *out_regs;
    size_t out_regs_cap;
    bool *reg_is_out;
    int *last_use;
    char *(*op_toks)[64];
    int *op_ntoks;
    int *expire_head;
    int *expire_next;
    uint64_t *reg_h;
    size_t ops_cap;
    size_t op_toks_cap;
    char *out_buf;
    size_t out_buf_cap;
} RtBatchScratch;

/* Per-session batch scratch (lazily allocated, freed in rt_cleanup_all_ex and fork drop). */
#define RT_BATCH_CACHED_OPS 1024u
#define RT_BATCH_CACHED_LINES 2048u

static RtBatchScratch *rt_batch_ensure_scratch(RtState *st) {
    if (!st) return NULL;
    if (st->batch_scratch) return (RtBatchScratch *)st->batch_scratch;
    if (RT_SCRATCH_OOM_HIT(6)) return NULL;
    RtBatchScratch *bs = (RtBatchScratch *)calloc(1, sizeof(*bs));
    if (!bs) return NULL;
    st->batch_scratch = bs;
    return bs;
}

static void rt_batch_scratch_free(RtState *st) {
    if (!st || !st->batch_scratch) return;
    RtBatchScratch *bs = (RtBatchScratch *)st->batch_scratch;
    free(bs->lines);
    free(bs->toks);
    free(bs->donate_h);
    free(bs->out_regs);
    free(bs->reg_is_out);
    free(bs->last_use);
    free(bs->op_toks);
    free(bs->op_ntoks);
    free(bs->expire_head);
    free(bs->expire_next);
    free(bs->reg_h);
    free(bs->out_buf);
    free(bs);
    st->batch_scratch = NULL;
}

static bool rt_batch_ensure_lines(RtBatchScratch *bs, size_t need) {
    if (need <= bs->lines_cap) return true;
    size_t ncap = bs->lines_cap ? bs->lines_cap : 256u;
    while (ncap < need) ncap *= 2u;
    if (ncap > (size_t)(MAX_BATCH_OPS + 8)) ncap = (size_t)(MAX_BATCH_OPS + 8);
    char **nb = (char **)realloc(bs->lines, ncap * sizeof(char *));
    if (!nb) return false;
    bs->lines = nb;
    bs->lines_cap = ncap;
    return true;
}

static bool rt_batch_ensure_ops(RtBatchScratch *bs, size_t need) {
    if (need <= bs->ops_cap) return true;
    size_t ncap = bs->ops_cap ? bs->ops_cap : 256u;
    while (ncap < need) ncap *= 2u;
    if (ncap > (size_t)MAX_BATCH_OPS) ncap = (size_t)MAX_BATCH_OPS;
    bool *rio = (bool *)realloc(bs->reg_is_out, ncap * sizeof(bool));
    int *lu = (int *)realloc(bs->last_use, ncap * sizeof(int));
    int *ont = (int *)realloc(bs->op_ntoks, ncap * sizeof(int));
    int *eh = (int *)realloc(bs->expire_head, ncap * sizeof(int));
    int *en = (int *)realloc(bs->expire_next, ncap * sizeof(int));
    uint64_t *rh = (uint64_t *)realloc(bs->reg_h, ncap * sizeof(uint64_t));
    if (rio) bs->reg_is_out = rio;
    if (lu) bs->last_use = lu;
    if (ont) bs->op_ntoks = ont;
    if (eh) bs->expire_head = eh;
    if (en) bs->expire_next = en;
    if (rh) bs->reg_h = rh;
    if (!rio || !lu || !ont || !eh || !en || !rh) return false;
    bs->ops_cap = ncap;
    return true;
}

static bool rt_batch_ensure_op_toks(RtBatchScratch *bs, size_t need) {
    if (need <= bs->op_toks_cap) return true;
    size_t ncap = bs->op_toks_cap ? bs->op_toks_cap : 64u;
    while (ncap < need) ncap *= 2u;
    if (ncap > (size_t)MAX_BATCH_OPS) ncap = (size_t)MAX_BATCH_OPS;
    char *(*ot)[64] = (char *(*)[64])realloc(bs->op_toks, ncap * sizeof(*ot));
    if (!ot) return false;
    bs->op_toks = ot;
    bs->op_toks_cap = ncap;
    return true;
}

/* CR3-W1: true when a successful batch TOPK_F32 stored indices into a caller tensor. The op was
 * validated (0 <= K <= N, indices[B*K]), so it wrote exactly when B*K > 0 and the destination is
 * a handle; an empty TOPK, or one into a batch register, mutates nothing outside the batch. */
static bool rt_batch_topk_wrote_ext(char **toks, int ntoks) {
    int64_t b = 0, k = 0;
    return ntoks == 6 && toks[5][0] == 'h' && toks[5][1] == ':' && rt_parse_i64(toks[2], &b) &&
           rt_parse_i64(toks[4], &k) && b > 0 && k > 0;
}

RT_NOINLINE static void handle_batch_run_buf(RtState *st, int fd, uint64_t req_id,
                                 char *raw, size_t raw_len, bool free_raw, bool allow_semi) {
    if (!allow_semi && (memchr(raw, '\0', raw_len) || memchr(raw, '\r', raw_len))) {
        if (free_raw) free(raw);
        send_err(fd, req_id, 0, "ERR_PARSE", "NUL and CR are not allowed in batch blobs");
        return;
    }

    char *stack_lines[128];
    char **lines = stack_lines;
    size_t lines_cap = 128u;
    bool lines_on_heap = false;

    RtBatchScratch *bs = rt_batch_ensure_scratch(st);
    if (!bs) {
        if (free_raw) free(raw);
        send_err(fd, req_id, 0, "ERR_OOM", "OOM allocating batch parse buffers");
        return;
    }
    if (bs->toks_cap < (size_t)(MAX_BATCH_HANDLES + 8)) {
        char **ntb = (char **)realloc(bs->toks, (size_t)(MAX_BATCH_HANDLES + 8) * sizeof(char *));
        if (!ntb) {
            if (free_raw) free(raw);
            send_err(fd, req_id, 0, "ERR_OOM", "OOM allocating batch parse buffers");
            return;
        }
        bs->toks = ntb;
        bs->toks_cap = (size_t)(MAX_BATCH_HANDLES + 8);
    }
    char **toks = bs->toks;

    uint64_t stack_donate[64];
    uint64_t stack_out_regs[64];
    bool stack_reg_is_out[64];
    int stack_last_use[64];
    int stack_op_ntoks[64];
    int stack_expire_head[64];
    int stack_expire_next[64];
    uint64_t stack_reg_h[64];
    char stack_out_buf[1024];

    uint64_t *donate_h = NULL;
    uint64_t *out_regs = NULL;
    bool *reg_is_out = NULL;
    int *last_use = NULL;
    char *(*op_toks)[64] = NULL;
    int *op_ntoks = NULL;
    int *expire_head = NULL;
    int *expire_next = NULL;
    uint64_t *reg_h = NULL;
    char *out_buf = NULL;
    uint64_t k = 0;

    int nlines = 0;
    char *p = raw;
    while (*p && nlines < MAX_BATCH_OPS + 8) {
        char *start = p;
        if (allow_semi) {
            while (*p && *p != ';' && *p != '\n') ++p;
        } else {
            char *nl = strchr(p, '\n');
            p = nl ? nl : (p + strlen(p));
        }
        bool has_more = (*p != '\0');
        *p = '\0';
        if (start != p) {
            if ((size_t)nlines >= lines_cap) {
                if (!rt_batch_ensure_lines(bs, (size_t)nlines + 1u)) {
                    send_err(fd, req_id, 0, "ERR_OOM", "OOM allocating batch line table");
                    goto cleanup;
                }
                lines = bs->lines;
                if (!lines_on_heap) memcpy(lines, stack_lines, sizeof(stack_lines));
                lines_cap = bs->lines_cap;
                lines_on_heap = true;
            }
            lines[nlines++] = start;
        }
        if (!has_more) break;
        ++p;
    }
    if (nlines < 3) {
        send_err(fd, req_id, 0, "ERR_PARSE", "batch blob too short");
        goto cleanup;
    }

    /* Line 0: DONATE <nd> [h...] */
    int nt = split_ws(lines[0], toks, MAX_BATCH_HANDLES + 8);
    uint64_t nd = 0;
    if (nt < 2 || strcmp(toks[0], "DONATE") != 0 || !rt_parse_u64(toks[1], &nd) ||
        nd > MAX_BATCH_HANDLES || nt != (int)nd + 2) {
        send_err(fd, req_id, 0, "ERR_PARSE", "malformed DONATE line");
        goto cleanup;
    }
    if (nd > 0) {
        if (nd <= 64u) {
            donate_h = stack_donate;
        } else {
            if (nd > bs->donate_cap) {
                uint64_t *nb = (uint64_t *)realloc(bs->donate_h, (size_t)nd * sizeof(uint64_t));
                if (!nb) {
                    send_err(fd, req_id, 0, "ERR_OOM", "OOM allocating donate_h");
                    goto cleanup;
                }
                bs->donate_h = nb;
                bs->donate_cap = (size_t)nd;
            }
            donate_h = bs->donate_h;
        }
    }
    for (uint64_t i = 0; i < nd; ++i) {
        if (!rt_parse_u64(toks[2 + i], &donate_h[i]) || !rt_lookup_any(st, donate_h[i])) {
            send_err(fd, req_id, 0, "ERR_STALE_HANDLE", "invalid donate handle");
            goto cleanup;
        }
        for (uint64_t j = 0; j < i; ++j) {
            if (donate_h[j] == donate_h[i]) {
                send_err(fd, req_id, 0, "ERR_INVALID_ARG", "duplicate donate handle");
                goto cleanup;
            }
        }
    }

    /* Line 1: OUTPUTS <no> [r...] */
    nt = split_ws(lines[1], toks, MAX_BATCH_HANDLES + 8);
    uint64_t no = 0;
    if (nt < 2 || strcmp(toks[0], "OUTPUTS") != 0 || !rt_parse_u64(toks[1], &no) ||
        no > MAX_BATCH_HANDLES || nt != (int)no + 2) {
        send_err(fd, req_id, 0, "ERR_PARSE", "malformed OUTPUTS line");
        goto cleanup;
    }
    if (no > 0) {
        if (no <= 64u) {
            out_regs = stack_out_regs;
        } else {
            if (no > bs->out_regs_cap) {
                uint64_t *nb = (uint64_t *)realloc(bs->out_regs, (size_t)no * sizeof(uint64_t));
                if (!nb) {
                    send_err(fd, req_id, 0, "ERR_OOM", "OOM allocating out_regs");
                    goto cleanup;
                }
                bs->out_regs = nb;
                bs->out_regs_cap = (size_t)no;
            }
            out_regs = bs->out_regs;
        }
    }
    for (uint64_t i = 0; i < no; ++i) {
        if (!rt_parse_u64(toks[2 + i], &out_regs[i])) {
            send_err(fd, req_id, 0, "ERR_PARSE", "bad output reg index");
            goto cleanup;
        }
        for (uint64_t j = 0; j < i; ++j) {
            if (out_regs[j] == out_regs[i]) {
                send_err(fd, req_id, 0, "ERR_INVALID_ARG", "duplicate output reg index");
                goto cleanup;
            }
        }
    }

    /* Line 2: NOPS <k> */
    nt = split_ws(lines[2], toks, 8);
    if (nt != 2 || strcmp(toks[0], "NOPS") != 0 || !rt_parse_u64(toks[1], &k) ||
        k > MAX_BATCH_OPS || (uint64_t)(nlines - 3) != k) {
        send_err(fd, req_id, 0, "ERR_PARSE", "malformed NOPS line or op count mismatch");
        goto cleanup;
    }

    size_t k_alloc = k > 0 ? (size_t)k : 1u;
    if (!rt_batch_ensure_op_toks(bs, k_alloc)) {
        send_err(fd, req_id, 0, "ERR_OOM", "OOM allocating batch op_toks");
        goto cleanup;
    }
    op_toks = bs->op_toks;

    if (k_alloc <= 64u) {
        reg_is_out = stack_reg_is_out;
        last_use = stack_last_use;
        op_ntoks = stack_op_ntoks;
        expire_head = stack_expire_head;
        expire_next = stack_expire_next;
        reg_h = stack_reg_h;
    } else {
        if (!rt_batch_ensure_ops(bs, k_alloc)) {
            send_err(fd, req_id, 0, "ERR_OOM", "OOM allocating batch tables");
            goto cleanup;
        }
        reg_is_out = bs->reg_is_out;
        last_use = bs->last_use;
        op_ntoks = bs->op_ntoks;
        expire_head = bs->expire_head;
        expire_next = bs->expire_next;
        reg_h = bs->reg_h;
    }
    memset(reg_is_out, 0, k_alloc * sizeof(bool));
    memset(reg_h, 0, k_alloc * sizeof(uint64_t));

    size_t out_cap = (size_t)no * 22u + 16u;
    if (out_cap <= sizeof(stack_out_buf)) {
        out_buf = stack_out_buf;
    } else {
        if (out_cap > bs->out_buf_cap) {
            char *nb = (char *)realloc(bs->out_buf, out_cap);
            if (!nb) {
                send_err(fd, req_id, 0, "ERR_OOM", "OOM allocating batch out_buf");
                goto cleanup;
            }
            bs->out_buf = nb;
            bs->out_buf_cap = out_cap;
        }
        out_buf = bs->out_buf;
    }

    for (uint64_t i = 0; i < k; ++i) last_use[i] = (int)i;
    for (uint64_t i = 0; i < no; ++i) {
        if (out_regs[i] >= k) {
            send_err(fd, req_id, 0, "ERR_INVALID_ARG", "output reg out of range");
            goto cleanup;
        }
        reg_is_out[out_regs[i]] = true;
    }

    /* Prevalidate all ops & compute last_use before running op 0 */
    for (uint64_t i = 0; i < k; ++i) {
        op_ntoks[i] = split_ws(lines[3 + i], op_toks[i], 64);
        if (op_ntoks[i] < 1) {
            send_err(fd, req_id, (int)i, "ERR_PARSE", "empty op line");
            goto cleanup;
        }
        const char *v = op_toks[i][0];
        if ((v[0] == 'E' && strcmp(v, "EPOCH_KEEP") == 0) ||
            (v[0] == 'K' && (strcmp(v, "KV_POOL_ALLOC") == 0 || strcmp(v, "KV_POOL_APPLY") == 0))) {
            send_err(fd, req_id, (int)i, "BATCH_FORBIDDEN", "top-level verb forbidden inside BATCH_RUN");
            goto cleanup;
        }
        if (!is_compute_verb(v) &&
            !(v[0] == 'K' && strcmp(v, "KERNEL_LAUNCH") == 0) &&
            !(v[0] == 'F' && strcmp(v, "FAIL_TEST") == 0)) {
            send_err(fd, req_id, (int)i, "ERR_PARSE", "unknown batch op verb");
            goto cleanup;
        }
        /* Scan tokens for kernel slice args (r|w):<dtype>:(h|r):<val> BEFORE plain h:<handle> / r:<reg> */
        int nti = op_ntoks[i];
        char **ot = op_toks[i];
        for (int t = 1; t < nti; ++t) {
            const char *s = ot[t];
            if (s[1] != ':') continue;
            const char *ref = NULL;
            if (s[0] == 'h') {
                ref = s;
            } else if (s[0] == 'r' || s[0] == 'w') {
                const char *c2 = strchr(s + 2, ':');
                if (c2) {
                    if ((c2[1] == 'h' || c2[1] == 'r') && c2[2] == ':') {
                        ref = c2 + 1;
                    }
                } else if (s[0] == 'r') {
                    ref = s;
                }
            }
            if (!ref) continue;
            if (ref[0] == 'h') {
                uint64_t h = 0;
                RtSlot *hs = NULL;
                if (!rt_parse_u64(ref + 2, &h) || !(hs = rt_lookup_handle(st, h))) {
                    send_err(fd, req_id, (int)i, "ERR_STALE_HANDLE", "invalid handle in batch op");
                    goto cleanup;
                }
                if (hs->is_mmap && strcmp(v, "TBE_FWD") != 0 && strcmp(v, "TBE_QUANT_FWD") != 0) {
                    send_err(fd, req_id, (int)i, "ERR_INVALID_ARG", RT_MMAP_OP_ERR);
                    goto cleanup;
                }
            } else {
                uint64_t r = 0;
                if (!rt_parse_u64(ref + 2, &r) || r >= i) {
                    send_err(fd, req_id, (int)i, "ERR_INVALID_ARG", "invalid reg ref in batch op");
                    goto cleanup;
                }
                last_use[r] = (int)i;
            }
        }
    }

    /* Bucket each non-output register by its final consumer. Iterating the
     * buckets costs O(k), rather than scanning every older register at each op. */
    for (uint64_t i = 0; i < k; ++i) expire_head[i] = -1;
    for (int j = (int)k - 1; j >= 0; --j) {
        if (!reg_is_out[j]) {
            int use = last_use[j];
            expire_next[j] = expire_head[use];
            expire_head[use] = j;
        }
    }

    /* Large batches: refuse up front if peak live registers exceed free slot capacity. */
    if (k > 8192) {
        int live = 0, peak = 0;
        for (uint64_t i = 0; i < k; ++i) {
            if (++live > peak) peak = live;
            for (int j = expire_head[i]; j >= 0; j = expire_next[j]) --live;
        }
        int free_slots = RT_MAX_SLOTS - 1 - st->active_handles;
        if (peak > free_slots) {
            char msg[160];
            snprintf(msg, sizeof(msg), "batch needs up to %d live registers but only %d slots are free", peak, free_slots);
            send_err(fd, req_id, 0, "ERR_OOM", msg);
            goto cleanup;
        }
    }

    /* Execute ops 0..k-1 */
    char errcode[64];
    char errbuf[256];
    bool mutated_external = false;
    int failed_at = 0;
    bool did_commit_sync = false;

    bool use_cuda_events = false;
    if (st->is_cuda && st->cu.loaded && !rt_cuda_any_capturing(st) && st->cu.has_batch_events && st->cu.cuEventRecord) {
        if (st->cu.cuEventRecord(st->cu.ev_start, st->cu.stream) == CUDA_SUCCESS) {
            use_cuda_events = true;
        }
    }

    for (uint64_t i = 0; i < k; ++i) {
        const char *v = op_toks[i][0];
        failed_at = (int)i;
        uint64_t out_h = 0;
        bool step_ok = false;
        errcode[0] = '\0';
        errbuf[0] = '\0';

        if (v[0] == 'F' && strcmp(v, "FAIL_TEST") == 0) {
            int64_t after = 0;
            if (op_ntoks[i] != 2 || !rt_parse_i64(op_toks[i][1], &after)) {
                strcpy(errcode, "ERR_PARSE");
                strcpy(errbuf, "bad FAIL_TEST args");
            } else {
                mutated_external = mutated_external || after != 0;
                strcpy(errcode, "ERR_INTERNAL");
                strcpy(errbuf, mutated_external ? "post-overwrite batch failure" : "pre-overwrite fail_test");
            }
            goto batch_failed;
        }

        if (v[0] == 'K' && strcmp(v, "KERNEL_LAUNCH") == 0) {
            if (op_ntoks[i] < 10) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, sizeof(errbuf), "KERNEL_LAUNCH too few args");
            } else {
                int64_t kid = 0, gx = 0, gy = 0, gz = 0, bx = 0, by = 0, bz = 0, chk = 0, nargs = 0;
                uint32_t dyn_smem = 0u;
                bool smem_ok = true;
                if (!rt_parse_i64(op_toks[i][1], &kid) || !rt_parse_i64(op_toks[i][2], &gx) ||
                    !rt_parse_i64(op_toks[i][3], &gy) || !rt_parse_i64(op_toks[i][4], &gz) ||
                    !rt_parse_i64(op_toks[i][5], &bx) || !rt_parse_i64(op_toks[i][6], &by) ||
                    !rt_parse_i64(op_toks[i][7], &bz) || !rt_parse_i64(op_toks[i][8], &chk) ||
                    !rt_parse_i64(op_toks[i][9], &nargs) ||
                    kid <= 0 || kid >= RT_MAX_KERNELS || (chk != 0 && chk != 1) || nargs < 0 || nargs > 48 ||
                    (op_ntoks[i] != 10 + (int)nargs &&
                     !(op_ntoks[i] == 11 + (int)nargs &&
                       (smem_ok = rt_parse_smem_opt(op_toks[i][10 + (int)nargs], &dyn_smem)))) ||
                    !smem_ok ||
                    gx < 1 || gx > (int64_t)UINT32_MAX || gy < 1 || gy > (int64_t)UINT32_MAX ||
                    gz < 1 || gz > (int64_t)UINT32_MAX || bx < 1 || bx > (int64_t)UINT32_MAX ||
                    by < 1 || by > (int64_t)UINT32_MAX || bz < 1 || bz > (int64_t)UINT32_MAX) {
                    strcpy(errcode, "ERR_PARSE");
                    snprintf(errbuf, sizeof(errbuf), "bad KERNEL_LAUNCH args");
                } else {
                    /* Zeroed so a kernel can never observe stale stack bytes as arguments. */
                    AlienArg kargs[48];
                    int kslots[48];
                    memset(kargs, 0, sizeof(kargs));
                    memset(kslots, 0, sizeof(kslots));
                    bool args_ok = true;
                    bool writes_ext = false;
                    for (int a = 0; a < (int)nargs; ++a) {
                        const char *aspec = op_toks[i][10 + a];
                        if (!parse_kernel_arg(st, aspec, true, reg_h, (int)i,
                                              &kargs[a], &kslots[a], errcode, errbuf, sizeof(errbuf))) {
                            args_ok = false;
                            break;
                        }
                        if (aspec[0] == 'w' && aspec[1] == ':') {
                            const char *c2 = strchr(aspec + 2, ':');
                            if (c2 && c2[1] == 'h' && c2[2] == ':') {
                                writes_ext = true;
                            }
                        }
                    }
                    if (args_ok) {
                        uint32_t eflag = 0;
                        bool submitted = false;
                        RtSlot *kptrs[48];
                        rt_kernel_slot_ptrs(st, (int)nargs, kslots, kptrs);
                        step_ok = rt_kernel_launch(st, (int)kid, (uint32_t)gx, (uint32_t)gy, (uint32_t)gz,
                                                   (uint32_t)bx, (uint32_t)by, (uint32_t)bz, dyn_smem, chk != 0,
                                                   false, false, (int)nargs, kargs, kptrs, &eflag, &submitted,
                                                   errcode, errbuf, sizeof(errbuf));
                        if (submitted && writes_ext) mutated_external = true;
                        if (step_ok && (reg_is_out[i] || last_use[i] != (int)i)) {
                            int eslot = rt_alloc_slot(st, DT_U32, 1, &out_h, errbuf, sizeof(errbuf));
                            if (eslot < 0) {
                                strcpy(errcode, "ERR_OOM");
                                step_ok = false;
                            } else if (st->is_cuda) {
                                CUresult cpr = st->cu.cuMemsetD32Async(st->slots[eslot].dev_ptr, eflag, 1,
                                                                       st->cu.stream);
                                if (cpr != CUDA_SUCCESS) {
                                    rt_free_slot_idx(st, eslot);
                                    out_h = 0;
                                    strcpy(errcode, "ERR_CUDA");
                                    snprintf(errbuf, sizeof(errbuf), "storing CUDA eflag failed");
                                    step_ok = false;
                                }
                            } else {
                                *(uint32_t *)st->slots[eslot].host_ptr = eflag;
                            }
                        }
                    }
                }
            }
        } else {
            if (v[0] == 'C' && strcmp(v, "CUDA_COPY_STRIDED_INTO_F32") == 0 && op_ntoks[i] >= 3 &&
                op_toks[i][2][0] == 'h' && op_toks[i][2][1] == ':') {
                mutated_external = true;
            }
            step_ok = exec_compute_op(st, op_toks[i], op_ntoks[i], true, reg_h, (int)i,
                                      &out_h, errcode, errbuf, sizeof(errbuf));
            /* CR3-W1: TOPK_F32 writes its indices into an existing tensor; once it stored into a
             * caller handle (not a batch register) a later failure must poison the session. */
            if (step_ok && v[0] == 'T' && strcmp(v, "TOPK_F32") == 0 && rt_batch_topk_wrote_ext(op_toks[i], op_ntoks[i]))
                mutated_external = true;
        }

        if (!step_ok) goto batch_failed;
        reg_h[i] = out_h;
        if (st->poisoned) goto batch_failed;

        for (int j = expire_head[i]; j >= 0; j = expire_next[j]) {
            if (reg_h[j]) {
                rt_free_slot_idx(st, rt_handle_slot(reg_h[j]));
                reg_h[j] = 0;
            }
        }
        if (st->poisoned) goto batch_failed;
    }

    /* Synchronize CUDA stream ONCE at batch commit and record batch elapsed ms (skipped during graph capture) */
    if (st->is_cuda && st->cu.loaded && !st->cu.is_capturing) {
        CUresult er = CUDA_SUCCESS;
        if (use_cuda_events) {
            er = st->cu.cuEventRecord(st->cu.ev_stop, st->cu.stream);
        }
        did_commit_sync = true;
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            failed_at = (int)k;
            strcpy(errcode, "ERR_CUDA");
            strcpy(errbuf, "CUDA batch commit sync failed");
            goto batch_failed;
        }
        if (use_cuda_events && er == CUDA_SUCCESS && st->cu.cuEventElapsedTime) {
            float ms = 0.0f;
            if (st->cu.cuEventElapsedTime(&ms, st->cu.ev_start, st->cu.ev_stop) == CUDA_SUCCESS) {
                st->last_batch_ms = (double)ms;
            }
        }
    }

    /* Invalidate all donated handles (bumps gen++) */
    for (uint64_t d = 0; d < nd; ++d) {
        rt_free_slot_idx(st, rt_handle_slot(donate_h[d]));
    }
    /* A pool-full donate free synchronizes the stream; if that poisoned the
     * session, release the outputs and report it instead of handing back
     * handles the client can no longer use. */
    if (st->poisoned) {
        failed_at = (int)k;
        strcpy(errcode, "ERR_SESSION_POISONED");
        strcpy(errbuf, "cuStreamSynchronize failed freeing donated handles");
        goto batch_failed;
    }

    /* Set owner_epoch = st->epoch_depth on outputs and format response */
    if (no == 1u) {
        uint64_t oh = reg_h[out_regs[0]];
        RtSlot *os = rt_lookup_handle(st, oh);
        if (os) os->epoch = st->epoch_depth;
        send_ok_u64(fd, req_id, oh);
        goto cleanup;
    }
    size_t pos = 0;
    for (uint64_t i = 0; i < no; ++i) {
        uint64_t oh = reg_h[out_regs[i]];
        RtSlot *os = rt_lookup_handle(st, oh);
        if (os) os->epoch = st->epoch_depth;
        if (i > 0u && pos + 1u < out_cap) out_buf[pos++] = ' ';
        if (pos + 21u < out_cap) pos += rt_fmt_u64(out_buf + pos, oh);
    }
    out_buf[pos] = '\0';

    send_ok(fd, req_id, out_buf);
    goto cleanup;

batch_failed:
    if (st->is_cuda && !did_commit_sync && !st->poisoned && !rt_cuda_any_capturing(st)) (void)rt_cuda_sync(st);
    for (uint64_t j = 0; j < k; ++j) {
        if (reg_h[j]) rt_free_slot_idx(st, rt_handle_slot(reg_h[j]));
    }
    /* Mid-capture, kernel writes to external handles were only recorded, never executed, and
     * send_err aborts the capture: that is not a mutation that requires poisoning. */
    if ((mutated_external && !rt_cuda_any_capturing(st)) || st->poisoned) {
        st->poisoned = true;
        send_err(fd, req_id, failed_at, "ERR_SESSION_POISONED",
                 errbuf[0] ? errbuf : "post-mutation batch failure");
    } else {
        send_err(fd, req_id, failed_at, errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
    }

cleanup:
    if (free_raw) free(raw);
    /* A one-off large (or malformed) batch must not pin tens of MiB for the session. */
    if (bs->op_toks_cap > RT_BATCH_CACHED_OPS ||
        bs->lines_cap > RT_BATCH_CACHED_LINES) rt_batch_scratch_free(st);
}

static void handle_batch_run(RtState *st, int fd, uint64_t req_id, uint64_t blob_id) {
    RtBlob *b = rt_blob_find(st, blob_id);
    if (!b) {
        send_err(fd, req_id, 0, "ERR_INVALID_ARG", "unknown batch blob_id");
        return;
    }
    uint8_t *raw = NULL;
    size_t raw_len = 0;
    bool ok = rt_read_file_all(st->dir_fd, b->name, &raw, &raw_len);
    rt_blob_unlink(st, b);
    if (!ok) {
        send_err(fd, req_id, 0, "ERR_IO", "failed to read batch blob");
        return;
    }
    handle_batch_run_buf(st, fd, req_id, (char *)raw, raw_len, true, false);
}

static inline int rt_hex_nibble(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

static bool rt_parse_header3(char *line, char **t0, char **t1, char **t2, char **rest) {
    char *p = line;
    while (*p == ' ' || *p == '\t') p++;
    if (!*p) return false;
    *t0 = p;
    while (*p && *p != ' ' && *p != '\t') p++;
    if (!*p) return false;
    *p++ = '\0';
    while (*p == ' ' || *p == '\t') p++;
    if (!*p) return false;
    *t1 = p;
    while (*p && *p != ' ' && *p != '\t') p++;
    if (!*p) return false;
    *p++ = '\0';
    while (*p == ' ' || *p == '\t') p++;
    if (!*p) return false;
    *t2 = p;
    while (*p && *p != ' ' && *p != '\t') p++;
    if (*p) {
        *p++ = '\0';
        while (*p == ' ' || *p == '\t') p++;
    }
    *rest = p;
    /* The wire session is bound for both socket/ring and in-process dispatch.
     * Only these two commands can preserve the dense-prefix producer fence. */
    if (g_wire_st && g_wire_st->hybrid_tbe_state && strcmp(*t2, "HYBRID_TBE_DENSE") &&
        strcmp(*t2, "HYBRID_TBE_PREFETCH")) ht_dense_invalidate(g_wire_st);
    return true;
}

#include "rt_plan.h"

/* --- Multi-tensor GRAD_NORM / EMB_BAG / ROWWISE_ADAGRAD, VIEW, and PLAN_PROFILE --- */
static bool rt_gnorm_multi_build_desc(int k, RtSlot *const *slots, uint64_t **desc_out, size_t *bytes_out,
                                      uint64_t *blk_off_out, uint64_t *part_off_out, uint64_t *chunk_out,
                                      uint32_t *nblk_out, char *ec, char *eb, size_t esz) {
    uint64_t total = 0, nblk = 0;
    for (int t = 0; t < k; ++t) total += (uint64_t)slots[t]->numel;
    uint64_t chunk = (total <= 262144ULL) ? 4096ULL : 8192ULL;
    for (int t = 0; t < k; ++t) {
        uint64_t nc = ((uint64_t)slots[t]->numel + chunk - 1ULL) / chunk;
        if (nc > 0xFFFFFFFFULL) return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "GRAD_NORM_MULTI tensor too large");
        nblk += nc;
    }
    bool dummy = (nblk == 0); if (dummy) nblk = 1;
    if (nblk > 0x7FFFFFFFULL) return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "GRAD_NORM_MULTI grid overflow");
    uint64_t tw = ((uint64_t)k + 1ULL) * 8ULL, words = 8ULL + tw + nblk, poff = words * 8ULL, boff = (8ULL + tw) * 8ULL, b = 0;
    uint64_t *buf = (uint64_t *)calloc((size_t)words, sizeof(uint64_t));
    if (!buf) return rt_op_errf(ec, eb, esz, "ERR_OOM", "GRAD_NORM_MULTI desc OOM");
    buf[0] = RT_OPTIM_MAGIC | ((uint64_t)RT_OPTIM_KIND_G << 32);
    buf[1] = (uint64_t)k; buf[2] = nblk; buf[3] = chunk; buf[4] = 8; buf[5] = 64; buf[6] = boff;
    for (int t = 0; t < k; ++t) {
        uint64_t *e = buf + 8 + (size_t)t * 8; int64_t n = slots[t]->numel;
        e[0] = (uint64_t)n; e[1] = (uint64_t)slots[t]->dev_ptr;
        for (uint64_t c = 0, nc = ((uint64_t)n + chunk - 1ULL) / chunk; c < nc; ++c) buf[8 + tw + b++] = ((uint64_t)t << 32) | c;
    }
    if (dummy) buf[8 + tw] = ((uint64_t)k << 32);
    *desc_out = buf; *bytes_out = (size_t)poff; *blk_off_out = boff; *part_off_out = poff; *chunk_out = chunk; *nblk_out = (uint32_t)nblk;
    return true;
}
static void rt_gnorm_multi_cpu(RtSlot *state, int k, RtSlot *const *slots, double max_norm, uint32_t flags) {
    RtOptimStateImg img; memcpy(&img, state->host_ptr, sizeof(img));
    float inv_sc = (flags & RT_OPTIM_N_USE_SCALER) ? (float)(1.0 / (double)img.scale) : 1.0f;
    double acc = img.acc_sq; uint32_t inf_f = img.acc_inf;
    for (int t = 0; t < k; ++t) {
        int64_t n = slots[t]->numel; bool bf = (slots[t]->dtype == DT_BF16);
        for (int64_t i = 0; i < n; ++i) {
            float g; if (bf) { uint32_t u = ((uint32_t)((const uint16_t *)slots[t]->host_ptr)[i]) << 16; memcpy(&g, &u, 4); }
            else g = ((const float *)slots[t]->host_ptr)[i];
            float gs = g * inv_sc; acc = fma((double)gs, (double)gs, acc); if (!isfinite(gs)) inf_f = 1u;
        }
    }
    if (flags & RT_OPTIM_N_NO_FINALIZE) { img.acc_sq = acc; img.acc_inf = inf_f; img.reserved[0] = 1u; }
    else {
        img.acc_sq = 0.0; img.acc_inf = 0u; img.reserved[0] = 2u; float norm = (float)sqrt(acc), cc = 1.0f;
        img.total_norm = norm; img.norm_sq = (float)acc; img.found_inf = inf_f ? 1.0f : 0.0f;
        if (max_norm > 0.0) { float raw = (1.0f / (norm + 1e-6f)) * (float)max_norm; cc = isnan(raw) ? raw : (raw < 1.0f ? raw : 1.0f); }
        img.clip_coef = cc;
    }
    memcpy(state->host_ptr, &img, sizeof(img));
}
static bool rt_plan_multi_stage_desc(RtState *st, const RtPlanOp *op, struct RtPlanAdamwMulti *am,
                                     uint64_t **desc_io, size_t db, size_t tot, uint64_t bo, uint64_t po,
                                     uint64_t ch, uint32_t nb, CUdeviceptr *base_out, uint64_t *blk_out,
                                     uint64_t *part_out, uint64_t *ch_out, uint32_t *nb_out, bool *dry_out,
                                     char *ec, char *eb, size_t esz) {
    uint64_t *desc = *desc_io; *desc_io = NULL; *dry_out = false;
    if (st->plan_warmup_dry) {
        bool fresh = false, ok = op->dscratch && rt_cuda_scratch_ensure(st, op->dscratch, tot, &fresh, ec, eb, esz);
        free(desc); if (!ok) return false;
        am->desc_uploaded = false; am->desc_pending_flush = false; *dry_out = true; return true;
    }
    if (st->cu.is_capturing) {
        if (!op->dscratch || !op->dscratch->ptr || op->dscratch->bytes < tot) {
            free(desc); rt_cgraph_mark_failed(st); return rt_op_errf(ec, eb, esz, "ERR_CAPTURE", "multi-op scratch too small");
        }
        free(am->host_desc); am->host_desc = desc; am->host_desc_bytes = db; am->blk_off = bo; am->part_off = po;
        am->chunk = ch; am->n_blocks = nb; am->desc_uploaded = false; am->desc_pending_flush = true;
        *base_out = op->dscratch->ptr; *blk_out = bo; *part_out = po; *ch_out = ch; *nb_out = nb; return true;
    }
    bool same = am->eager_uploaded && am->eager_dscratch.ptr && am->eager_host_desc &&
                am->eager_host_desc_bytes == db && memcmp(am->eager_host_desc, desc, db) == 0;
    if (!same) {
        bool fresh = false;
        am->eager_uploaded = false; am->eager_host_desc_bytes = 0;
        if (!rt_cuda_scratch_ensure(st, &am->eager_dscratch, tot, &fresh, ec, eb, esz) || rt_cuda_sync(st) != CUDA_SUCCESS ||
            st->cu.cuMemcpyHtoD_v2(am->eager_dscratch.ptr, desc, db) != CUDA_SUCCESS) {
            free(desc); return rt_op_errf(ec, eb, esz, "ERR_CUDA", "multi-op desc upload failed");
        }
        free(am->eager_host_desc); am->eager_host_desc = desc; am->eager_host_desc_bytes = db; am->eager_blk_off = bo;
        am->eager_part_off = po; am->eager_chunk = ch; am->eager_n_blocks = nb; am->eager_uploaded = true;
    } else free(desc);
    *base_out = am->eager_dscratch.ptr; *blk_out = am->eager_blk_off; *part_out = am->eager_part_off;
    *ch_out = am->eager_chunk; *nb_out = am->eager_n_blocks; return true;
}
static bool rt_plan_multi_prep_cuda(RtState *st, const RtPlanOp *op, struct RtPlanAdamwMulti *am, int oslot,
                                    uint64_t *out_h, uint64_t **desc_io, size_t db, size_t tot, uint64_t bo,
                                    uint64_t po, uint64_t ch, uint32_t nb, CUdeviceptr *base, uint64_t *ubo,
                                    uint64_t *upo, uint64_t *uch, uint32_t *unb, bool *dry, char *ec, char *eb, size_t esz) {
    if (st->cu.cuMemsetD32Async(st->slots[oslot].dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
        free(*desc_io); *desc_io = NULL; rt_free_slot_idx(st, oslot); *out_h = 0;
        return rt_op_errf(ec, eb, esz, "ERR_CUDA", "multi-op status zero failed");
    }
    if (!rt_plan_multi_stage_desc(st, op, am, desc_io, db, tot, bo, po, ch, nb, base, ubo, upo, uch, unb, dry, ec, eb, esz)) {
        rt_free_slot_idx(st, oslot); *out_h = 0; return false;
    }
    return true;
}
static bool rt_plan_parse_grad_norm_multi(RtState *st, char **toks, int ntoks, int n_inputs, int cur_op,
                                          int *last_use, RtPlanOp *op, bool *has_in_ref_out, char *eb, size_t esz) {
    RtPlanRef sr = {0}; double mn = 0.0; uint64_t fl = 0; int k = 0;
    if (ntoks < 6 || !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &sr, eb, esz) ||
        !rt_optim_parse_f64(toks[2], &mn) || !rt_parse_u64(toks[3], &fl) || !rt_parse_int(toks[4], &k) ||
        k < 1 || k > RT_PLAN_ADAMW_MULTI_MAX_K || ntoks != 5 + k || (fl & ~RT_OPTIM_N_ALL) || !(mn >= 0.0) || !isfinite((float)mn))
        return (eb[0] ? 0 : snprintf(eb, esz, "bad plan GRAD_NORM_MULTI args")), false;
    if (sr.kind == REF_INPUT || (st->is_cuda && sr.kind != REF_HANDLE))
        return snprintf(eb, esz, "plan GRAD_NORM_MULTI state must be h:"), false;
    struct RtPlanAdamwMulti *am = (struct RtPlanAdamwMulti *)calloc(1, sizeof(*am));
    RtPlanRef *refs = (RtPlanRef *)calloc((size_t)k, sizeof(RtPlanRef));
    if (!am || !refs) { free(am); free(refs); return snprintf(eb, esz, "GRAD_NORM_MULTI OOM"), false; }
    bool has_in = false;
    for (int t = 0; t < k; ++t) {
        if (!rt_plan_parse_ref(toks[5 + t], n_inputs, cur_op, last_use, &refs[t], eb, esz)) { free(am); free(refs); return false; }
        if (refs[t].kind == REF_INPUT) has_in = true;
    }
    if (st->is_cuda && !(op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch)))) { free(am); free(refs); return snprintf(eb, esz, "OOM"), false; }
    am->state_ref = sr; am->k = k; am->nrefs = k; am->refs = refs; am->max_norm = mn; am->flags = (uint32_t)fl; am->is_gnorm = true;
    op->kind = POP_GRAD_NORM_MULTI; op->adamw_multi = am; if (has_in_ref_out && has_in) *has_in_ref_out = true; return true;
}
static bool rt_plan_exec_grad_norm_multi(RtState *st, const RtPlanOp *op, const uint64_t *reg_h,
                                         RtSlot *const *in_slots, uint64_t *out_h, bool *mutated_ext,
                                         char *ec, char *eb, size_t esz) {
    struct RtPlanAdamwMulti *am = op->adamw_multi;
    if (!am) return rt_op_errf(ec, eb, esz, "ERR_INTERNAL", "missing GRAD_NORM_MULTI config");
    if (st->is_cuda && st->cu.is_capturing && !st->plan_own_capture) return rt_op_errf(ec, eb, esz, "ERR_CAPTURE", "requires plan capture");
    RtSlot *state = rt_plan_resolve_state(st, &am->state_ref, reg_h, in_slots);
    if (!state) return rt_op_errf(ec, eb, esz, "ERR_STALE_HANDLE", "stale state");
    uint64_t sh = am->state_ref.kind == REF_HANDLE ? am->state_ref.handle : 0; RtOptimStateReg *reg = NULL;
    if (st->is_cuda) { if (!sh || !rt_optim_state_by_handle(st, sh, &reg, ec, eb, esz)) return false; }
    else if (state->is_cuda || state->dtype != DT_F32 || state->numel < RT_OPTIM_STATE_LANES || !state->host_ptr ||
             state->is_readonly || state->is_mmap)
        return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "CPU state must be writable f32[64]");
    RtSlot *gs[RT_PLAN_ADAMW_MULTI_MAX_K]; RtDtype gdt = DT_F32;
    uint64_t sb = st->is_cuda ? (uint64_t)state->dev_ptr : (uint64_t)(uintptr_t)state->host_ptr, se = sb + (uint64_t)state->nbytes;
    for (int t = 0; t < am->k; ++t) {
        gs[t] = rt_plan_resolve_slot(st, &am->refs[t], reg_h, in_slots);
        if (!gs[t]) return rt_op_errf(ec, eb, esz, "ERR_STALE_HANDLE", "stale grad");
        if (gs[t]->is_cuda != st->is_cuda || (gs[t]->dtype != DT_F32 && gs[t]->dtype != DT_BF16))
            return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "grads must be f32/bf16");
        if (t == 0) gdt = gs[t]->dtype; else if (gs[t]->dtype != gdt) return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "mixed grad dtypes");
        if (gs[t]->nbytes > 0) {
            uint64_t gb = st->is_cuda ? (uint64_t)gs[t]->dev_ptr : (uint64_t)(uintptr_t)gs[t]->host_ptr;
            if (!gb || (st->is_cuda && (gb & (gdt == DT_BF16 ? 7ULL : 15ULL))) || (gb < se && sb < gb + (uint64_t)gs[t]->nbytes))
                return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "bad/aliased grad");
        }
    }
    int oslot = rt_alloc_slot_ex(st, DT_U32, 1, false, out_h, eb, esz);
    if (oslot < 0) { strcpy(ec, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM"); return false; }
    if (!st->is_cuda) { *(uint32_t *)st->slots[oslot].host_ptr = 0u; rt_gnorm_multi_cpu(state, am->k, gs, am->max_norm, am->flags); if (mutated_ext && rt_plan_op_mutates_ext(op)) *mutated_ext = true; return true; }
    if (!rt_cuda_ensure_optim_mod(st, ec, eb, esz)) { rt_free_slot_idx(st, oslot); *out_h = 0; return false; }
    uint64_t *desc = NULL, bo = 0, po = 0, ch = 0; size_t db = 0; uint32_t nb = 0;
    if (!rt_gnorm_multi_build_desc(am->k, gs, &desc, &db, &bo, &po, &ch, &nb, ec, eb, esz)) { rt_free_slot_idx(st, oslot); *out_h = 0; return false; }
    CUdeviceptr base = 0; uint64_t ubo = 0, upo = 0, uch = 0; uint32_t unb = 0; bool dry = false;
    if (!rt_plan_multi_prep_cuda(st, op, am, oslot, out_h, &desc, db, (size_t)po + (size_t)nb * 8u, bo, po, ch, nb, &base, &ubo, &upo, &uch, &unb, &dry, ec, eb, esz)) return false;
    if (dry) return true;
    RtOptimCtx *cx = (RtOptimCtx *)st->cu.optim_ctx;
    CUdeviceptr pblk = base + (CUdeviceptr)ubo, ptens = base + 64u, pst = state->dev_ptr, ppart = base + (CUdeviceptr)upo;
    uint32_t gw = 1u, fl = am->flags; float mn_f = (float)am->max_norm;
    void *params[9] = { &pblk, &ptens, &uch, &pst, &unb, &gw, &mn_f, &fl, &ppart };
    if (st->cu.cuLaunchKernel(gdt == DT_BF16 ? cx->fn_gnorm_bf16 : cx->fn_gnorm_f32, unb, 1u, 1u, RT_OPTIM_THREADS, 1u, 1u, 0, st->cu.stream, params, NULL) != CUDA_SUCCESS) {
        rt_free_slot_idx(st, oslot); *out_h = 0; if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return rt_op_errf(ec, eb, esz, "ERR_CUDA", "GRAD_NORM_MULTI launch failed");
    }
    st->cuda_launches++; if (reg && !st->cu.is_capturing) { if (am->flags & RT_OPTIM_N_NO_FINALIZE) reg->norm_pending = true; else { reg->norm_pending = false; reg->norm_round++; } }
    if (mutated_ext && rt_plan_op_mutates_ext(op) && !st->cu.is_capturing) { *mutated_ext = true; } return true;
}
static bool rt_plan_exec_view(RtState *st, const RtPlanOp *op, const uint64_t *reg_h,
                              RtSlot *const *in_slots, uint64_t *out_h, char *ec, char *eb, size_t esz) {
    RtSlot *src = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
    if (!src) return rt_op_errf(ec, eb, esz, "ERR_STALE_HANDLE", "stale VIEW source");
    int64_t eoff = op->dims[0], numel = op->dims[1]; size_t es = rt_dtype_size(op->dtype);
    if (src->dtype != op->dtype || !es || eoff < 0 || numel < 0 || eoff > src->numel || numel > src->numel - eoff)
        return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "bad VIEW dtype or bounds");
    size_t boff = (size_t)eoff * es, nb = (size_t)numel * es;
    int slot = st->free_slot_head ? st->free_slot_head : st->last_new_slot + 1;
    if (slot >= RT_MAX_SLOTS) return rt_op_errf(ec, eb, esz, "ERR_OOM", "slot table full");
    RtSlot *s = &st->slots[slot];
    if (st->free_slot_head) st->free_slot_head = s->next_free; else st->last_new_slot = slot;
    uint32_t old_gen = s->gen; memset(s, 0, sizeof(*s));
    s->gen = rt_advance_gen(old_gen == 0 ? st->handle_seed : old_gen);
    s->in_use = true; s->epoch = st->epoch_depth; s->dtype = op->dtype; s->numel = numel; s->nbytes = nb;
    s->is_cuda = src->is_cuda; s->is_external = true; s->is_readonly = true; s->is_view = true;
    s->dev_ptr = src->is_cuda ? (nb ? src->dev_ptr + (CUdeviceptr)boff : src->dev_ptr) : 0;
    s->host_ptr = src->is_cuda ? NULL : (src->host_ptr ? (void *)((uint8_t *)src->host_ptr + boff) : NULL);
    s->last_use_epoch = st->comp_epoch ? st->comp_epoch : 1u;
    st->active_handles++; *out_h = rt_make_handle(slot, s->gen); return true;
}
static bool rt_plan_multi_push_span(const RtState *st, const RtSlot *sl, bool is_write, RtAdamwSpan *sp, size_t *ns) {
    if (!sl || sl->nbytes == 0) return true;
    uint64_t b = st->is_cuda ? (uint64_t)sl->dev_ptr : (uint64_t)(uintptr_t)sl->host_ptr;
    if (!b || UINT64_MAX - b < (uint64_t)sl->nbytes) return false;
    sp[(*ns)++] = (RtAdamwSpan){ b, b + (uint64_t)sl->nbytes, is_write };
    return true;
}
static bool rt_plan_multi_spans_ok(RtAdamwSpan *sp, size_t n) {
    return n < 2 || w5a_cp_spans_ok((uint8_t *)sp, (int64_t)(n * sizeof(RtAdamwSpan)), (int64_t)n) != 0;
}

static bool rt_plan_parse_emb_multi(RtState *st, char **toks, int ntoks, int n_inputs, int cur_op,
                                    int *last_use, RtPlanOp *op, bool is_bwd, bool *has_in_ref_out, char *eb, size_t esz) {
    int k = 0;
    if (ntoks < 12 || !rt_parse_int(toks[1], &k) || k < 1 || k > 192 || ntoks != 2 + 10 * k)
        return snprintf(eb, esz, "bad plan EMB_BAG%s_MULTI args", is_bwd ? "_BWD" : ""), false;
    struct RtPlanAdamwMulti *am = (struct RtPlanAdamwMulti *)calloc(1, sizeof(*am));
    RtPlanRef *refs = (RtPlanRef *)calloc((size_t)k * 5u, sizeof(RtPlanRef));
    int64_t *dims = (int64_t *)calloc((size_t)k * 5u, sizeof(int64_t));
    if (!am || !refs || !dims) { free(am); free(refs); free(dims); return snprintf(eb, esz, "EMB_BAG_MULTI OOM"), false; }
    bool has_in = false;
    for (int t = 0; t < k; ++t) {
        int b = 2 + 10 * t; int64_t mode = !strcmp(toks[b], "sum") ? 0 : !strcmp(toks[b], "mean") ? 1 : -1;
        if (mode < 0 || !rt_plan_parse_ref(toks[b + 1], n_inputs, cur_op, last_use, &refs[t * 5 + 0], eb, esz) ||
            !rt_plan_parse_ref(toks[b + 2], n_inputs, cur_op, last_use, &refs[t * 5 + 1], eb, esz) ||
            !rt_plan_parse_ref(toks[b + 3], n_inputs, cur_op, last_use, &refs[t * 5 + 2], eb, esz) ||
            !rt_plan_parse_opt_ref(toks[b + 4], n_inputs, cur_op, last_use, &refs[t * 5 + 3], eb, esz) ||
            !rt_plan_parse_ref(toks[b + 5], n_inputs, cur_op, last_use, &refs[t * 5 + 4], eb, esz) ||
            !rt_parse_i64(toks[b + 6], &dims[t * 5 + 0]) || !rt_parse_i64(toks[b + 7], &dims[t * 5 + 1]) ||
            !rt_parse_i64(toks[b + 8], &dims[t * 5 + 2]) || !rt_parse_i64(toks[b + 9], &dims[t * 5 + 3]) ||
            dims[t * 5 + 0] < 0 || dims[t * 5 + 1] < 0 || dims[t * 5 + 2] < -1 || dims[t * 5 + 3] < 0 || refs[t * 5 + 4].kind == REF_INPUT) {
            free(am); free(refs); free(dims); if (!eb[0]) snprintf(eb, esz, "bad EMB_BAG_MULTI table %d", t); return false;
        }
        dims[t * 5 + 4] = mode; for (int j = 0; j < 4; ++j) if (refs[t * 5 + j].kind == REF_INPUT) has_in = true;
    }
    if (st->is_cuda && !(op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch)))) { free(am); free(refs); free(dims); return snprintf(eb, esz, "OOM"), false; }
    am->k = k; am->nrefs = 5 * k; am->refs = refs; am->dims = dims;
    op->kind = is_bwd ? POP_EMB_BAG_BWD_MULTI : POP_EMB_BAG_MULTI; op->adamw_multi = am;
    if (has_in_ref_out && has_in) { *has_in_ref_out = true; }
    return true;
}
static bool rt_plan_exec_emb_multi(RtState *st, const RtPlanOp *op, const uint64_t *reg_h,
                                   RtSlot *const *in_slots, uint64_t *out_h, bool *mutated_ext, char *ec, char *eb, size_t esz) {
    struct RtPlanAdamwMulti *am = op->adamw_multi; bool is_bwd = (op->kind == POP_EMB_BAG_BWD_MULTI);
    if (!am) return rt_op_errf(ec, eb, esz, "ERR_INTERNAL", "missing EMB_BAG_MULTI config");
    if (st->is_cuda && st->cu.is_capturing && !st->plan_own_capture) return rt_op_errf(ec, eb, esz, "ERR_CAPTURE", "requires plan capture");
    RtPlanEmbMultiDesc *hd = (RtPlanEmbMultiDesc *)calloc((size_t)am->k, sizeof(*hd));
    RtAdamwSpan *spans = (RtAdamwSpan *)malloc((size_t)am->k * 5u * sizeof(RtAdamwSpan));
    if (!hd || !spans) { free(hd); free(spans); return rt_op_errf(ec, eb, esz, "ERR_OOM", "EMB_BAG_MULTI OOM"); }
    size_t ns = 0; bool bwd_large = false, bwd_all_f32 = true;
    for (int t = 0; t < am->k; ++t) {
        RtSlot *s0 = rt_plan_resolve_slot(st, &am->refs[t * 5 + 0], reg_h, in_slots), *sv = rt_plan_resolve_slot(st, &am->refs[t * 5 + 1], reg_h, in_slots);
        RtSlot *so = rt_plan_resolve_slot(st, &am->refs[t * 5 + 2], reg_h, in_slots), *su = rt_plan_resolve_slot(st, &am->refs[t * 5 + 4], reg_h, in_slots);
        RtSlot *sw = am->refs[t * 5 + 3].kind == REF_NONE ? NULL : rt_plan_resolve_slot(st, &am->refs[t * 5 + 3], reg_h, in_slots);
        if (!s0 || !sv || !so || (am->refs[t * 5 + 3].kind != REF_NONE && !sw) || !su) { free(hd); free(spans); return rt_op_errf(ec, eb, esz, "ERR_STALE_HANDLE", "stale EMB_BAG_MULTI handle"); }
        int64_t V = am->dims[t * 5 + 0], D = am->dims[t * 5 + 1], L = am->dims[t * 5 + 2] < 0 ? sv->numel : am->dims[t * 5 + 2], B = am->dims[t * 5 + 3], md = am->dims[t * 5 + 4], vd = 0, bd = 0;
        int c0 = rt_plan_emb_dt_code(s0->dtype), cu = rt_plan_emb_dt_code(su->dtype), cw = sw ? rt_plan_emb_dt_code(sw->dtype) : 0;
        if (__builtin_mul_overflow(V, D, &vd) || __builtin_mul_overflow(B, D, &bd) || c0 < 0 || cu < 0 || cw < 0 || (is_bwd && cu != 0) ||
            (sv->dtype != DT_I32 && sv->dtype != DT_I64) || (so->dtype != DT_I32 && so->dtype != DT_I64) || (md && sw) ||
            s0->is_cuda != st->is_cuda || sv->is_cuda != st->is_cuda || so->is_cuda != st->is_cuda || su->is_cuda != st->is_cuda || (sw && sw->is_cuda != st->is_cuda) ||
            rt_slot_is_readonly(su) || s0->numel != (is_bwd ? bd : vd) || su->numel != (is_bwd ? vd : bd) || sv->numel < L || so->numel <= B || (sw && sw->numel < L) ||
            !rt_plan_multi_push_span(st, su, true, spans, &ns) || !rt_plan_multi_push_span(st, s0, false, spans, &ns) ||
            !rt_plan_multi_push_span(st, sv, false, spans, &ns) || !rt_plan_multi_push_span(st, so, false, spans, &ns) ||
            (sw && !rt_plan_multi_push_span(st, sw, false, spans, &ns))) {
            free(hd); free(spans); return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "invalid EMB_BAG_MULTI table %d", t);
        }
        bwd_all_f32 = bwd_all_f32 && (c0 | cu | cw) == 0; bwd_large = bwd_large || (is_bwd && (V > 8192 || L > 8192));
        hd[t].p0 = st->is_cuda ? (uint64_t)s0->dev_ptr : (uint64_t)(uintptr_t)s0->host_ptr;
        hd[t].p_vals = st->is_cuda ? (uint64_t)sv->dev_ptr : (uint64_t)(uintptr_t)sv->host_ptr;
        hd[t].p_offs = st->is_cuda ? (uint64_t)so->dev_ptr : (uint64_t)(uintptr_t)so->host_ptr;
        hd[t].p_w = sw ? (st->is_cuda ? (uint64_t)sw->dev_ptr : (uint64_t)(uintptr_t)sw->host_ptr) : 0ULL;
        hd[t].p_out = st->is_cuda ? (uint64_t)su->dev_ptr : (uint64_t)(uintptr_t)su->host_ptr;
        hd[t].V = V; hd[t].D = D; hd[t].L = L; hd[t].B = B;
        hd[t].flags = (md ? RT_PLAN_EMB_F_MEAN : 0u) | (sw ? RT_PLAN_EMB_F_HAS_W : 0u) | ((uint64_t)c0 << 4) | ((uint64_t)cu << 6) | ((uint64_t)cw << 8) |
                      (sv->dtype == DT_I64 ? RT_PLAN_EMB_F_IDX_I64 : 0u) | (so->dtype == DT_I64 ? RT_PLAN_EMB_F_OFF_I64 : 0u);
    }
    bool alias_ok = rt_plan_multi_spans_ok(spans, ns); free(spans);
    if (!alias_ok) { free(hd); return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "overlapping EMB_BAG_MULTI buffers"); }
    int oslot = rt_alloc_slot_ex(st, DT_U32, 1, false, out_h, eb, esz);
    if (oslot < 0) { free(hd); strcpy(ec, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM"); return false; }
    if (!st->is_cuda) { *(uint32_t *)st->slots[oslot].host_ptr = 0u; (is_bwd ? rt_cpu_emb_bag_bwd_multi_f32 : rt_cpu_emb_bag_multi_f32)(hd, am->k); free(hd); if (mutated_ext && rt_plan_op_mutates_ext(op)) *mutated_ext = true; return true; }
    if (bwd_large && bwd_all_f32 && !st->deterministic) {
        for (int t = 0; t < am->k; ++t) if (hd[t].V > 0 && hd[t].D > 0 && hd[t].B > 0 && hd[t].L > 0 && (hd[t].B > INT32_MAX || hd[t].D > RT_CUDA_PLAN_EMB_MAX_D)) { free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "large bwd dim overflow"); }
        if (!rt_cuda_ensure_plan_ops_mod(st, ec, eb, esz)) { free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return false; }
        if (st->cu.cuMemsetD32Async(st->slots[oslot].dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) { free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return rt_op_errf(ec, eb, esz, "ERR_CUDA", "status zero failed"); }
        if (st->plan_warmup_dry) { free(hd); return true; }
        for (int t = 0; t < am->k; ++t) {
            int64_t V = hd[t].V, D = hd[t].D, L = hd[t].L, B = hd[t].B;
            if (V <= 0 || D <= 0) continue;
            if (mutated_ext && rt_plan_op_mutates_ext(op) && !st->cu.is_capturing) *mutated_ext = true;
            if (!rt_cuda_plan_fill_f32(st, (CUdeviceptr)hd[t].p_out, V * D, 0.0f, ec, eb, esz)) { free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return false; }
            if (B <= 0 || L <= 0) continue;
            int32_t Bi = (int32_t)B, mi = (hd[t].flags & RT_PLAN_EMB_F_MEAN) ? 1 : 0, hw = (hd[t].flags & RT_PLAN_EMB_F_HAS_W) ? 1 : 0, ii64 = (hd[t].flags & RT_PLAN_EMB_F_IDX_I64) ? 1 : 0, oi64 = (hd[t].flags & RT_PLAN_EMB_F_OFF_I64) ? 1 : 0;
            CUdeviceptr p_go = (CUdeviceptr)hd[t].p0, p_val = (CUdeviceptr)hd[t].p_vals, p_off = (CUdeviceptr)hd[t].p_offs, p_w = (CUdeviceptr)hd[t].p_w, p_dt = (CUdeviceptr)hd[t].p_out;
            void *params[13] = { &p_go, &p_val, &p_off, &p_w, &p_dt, &V, &D, &L, &Bi, &mi, &hw, &ii64, &oi64 };
            unsigned int bx = rt_cuda_plan_emb_bx(D), gy = (unsigned int)((D + bx - 1) / bx);
            if (st->cu.cuLaunchKernel(st->cu.fn_plan_emb_bag_bwd, (unsigned int)B, gy, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL) != CUDA_SUCCESS) {
                free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; if (st->cu.is_capturing) rt_cgraph_mark_failed(st); return rt_op_errf(ec, eb, esz, "ERR_CUDA", "bwd fallback launch failed");
            }
            st->cuda_launches++;
        }
        free(hd); if (mutated_ext && rt_plan_op_mutates_ext(op) && !st->cu.is_capturing) *mutated_ext = true; return true;
    }
    if (!rt_cuda_plan_multi_get_fns(st, is_bwd ? NULL : &st->cu.fn_plan_emb_bag_multi, is_bwd ? &st->cu.fn_plan_emb_bag_bwd_multi : NULL, NULL, ec, eb, esz)) { free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return false; }
    uint32_t nblk = 0, gy = 1u;
    if (!rt_plan_emb_multi_build_blk(hd, am->k, is_bwd, NULL, &nblk, &gy)) { free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "grid overflow"); }
    size_t db = (size_t)am->k * sizeof(RtPlanEmbMultiDesc), bb = (size_t)nblk * sizeof(uint64_t), tot = (db + bb) ? (db + bb) : 16u;
    uint64_t *buf = (uint64_t *)calloc(1, tot);
    if (!buf) { free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return rt_op_errf(ec, eb, esz, "ERR_OOM", "desc OOM"); }
    memcpy(buf, hd, db); if (nblk > 0) (void)rt_plan_emb_multi_build_blk(hd, am->k, is_bwd, (uint64_t *)((uint8_t *)buf + db), &nblk, &gy);
    free(hd);
    CUdeviceptr base = 0; uint64_t u_blk = 0, u_part = 0, u_gy = 0; uint32_t u_nb = 0; bool dry = false;
    if (!rt_plan_multi_prep_cuda(st, op, am, oslot, out_h, &buf, tot, tot, (uint64_t)db, 0, (uint64_t)gy, nblk, &base, &u_blk, &u_part, &u_gy, &u_nb, &dry, ec, eb, esz)) return false;
    if (dry) return true;
    if (!rt_cuda_launch_emb_bag_multi_dev(st, is_bwd ? st->cu.fn_plan_emb_bag_bwd_multi : st->cu.fn_plan_emb_bag_multi, base, base + (CUdeviceptr)u_blk, u_nb, (uint32_t)u_gy, is_bwd, ec, eb, esz)) {
        rt_free_slot_idx(st, oslot); *out_h = 0; if (st->cu.is_capturing) rt_cgraph_mark_failed(st); return false;
    }
    if (mutated_ext && rt_plan_op_mutates_ext(op) && !st->cu.is_capturing) { *mutated_ext = true; }
    return true;
}

/* Parses ROWWISE_ADAGRAD_MULTI <state|none> <lr> <eps> <wd> <flags> <K> [<w> <g> <acc> <V> <D>]... */
static bool rt_plan_parse_rwad_multi(RtState *st, char **toks, int ntoks, int n_inputs, int cur_op,
                                     int *last_use, RtPlanOp *op, bool *has_in_ref_out, char *eb, size_t esz) {
    RtPlanRef sref = {0}; double lr = 0.0, eps = 0.0, wd = 0.0; uint64_t fl = 0; int k = 0;
    if (ntoks < 12 || !rt_plan_parse_opt_ref(toks[1], n_inputs, cur_op, last_use, &sref, eb, esz) ||
        !rt_optim_parse_f64(toks[2], &lr) || !rt_optim_parse_f64(toks[3], &eps) || !rt_optim_parse_f64(toks[4], &wd) ||
        !rt_parse_u64(toks[5], &fl) || !rt_parse_int(toks[6], &k) || k < 1 || k > 384 || ntoks != 7 + 5 * k ||
        (fl & ~(uint64_t)(RT_PLAN_RWAD_F_LR_STATE | RT_PLAN_RWAD_F_F16_SR)) != 0u ||
        !(lr >= 0.0) || !isfinite((float)lr) || !((float)eps > 0.0f) || !isfinite((float)eps) || !(wd >= 0.0) || !isfinite((float)wd) ||
        (fl != 0u && sref.kind == REF_NONE) || sref.kind == REF_INPUT) {
        if (!eb[0]) snprintf(eb, esz, "bad plan ROWWISE_ADAGRAD_MULTI args");
        return false;
    }
    struct RtPlanAdamwMulti *am = (struct RtPlanAdamwMulti *)calloc(1, sizeof(*am));
    RtPlanRef *refs = (RtPlanRef *)calloc((size_t)k * 3u, sizeof(RtPlanRef));
    int64_t *dims = (int64_t *)calloc((size_t)k * 2u, sizeof(int64_t));
    if (!am || !refs || !dims) { free(am); free(refs); free(dims); snprintf(eb, esz, "ROWWISE_ADAGRAD_MULTI OOM"); return false; }
    bool has_in = false;
    for (int t = 0; t < k; ++t) {
        int b = 7 + 5 * t;
        if (!rt_plan_parse_ref(toks[b + 0], n_inputs, cur_op, last_use, &refs[t * 3 + 0], eb, esz) ||
            !rt_plan_parse_ref(toks[b + 1], n_inputs, cur_op, last_use, &refs[t * 3 + 1], eb, esz) ||
            !rt_plan_parse_ref(toks[b + 2], n_inputs, cur_op, last_use, &refs[t * 3 + 2], eb, esz) ||
            !rt_parse_i64(toks[b + 3], &dims[t * 2 + 0]) || !rt_parse_i64(toks[b + 4], &dims[t * 2 + 1]) ||
            dims[t * 2 + 0] < 0 || dims[t * 2 + 1] < 0 || refs[t * 3 + 0].kind == REF_INPUT || refs[t * 3 + 2].kind == REF_INPUT) {
            free(am); free(refs); free(dims); if (!eb[0]) snprintf(eb, esz, "bad ROWWISE_ADAGRAD_MULTI table %d", t); return false;
        }
        if (refs[t * 3 + 1].kind == REF_INPUT) has_in = true;
    }
    if (st->is_cuda && !(op->dscratch = (RtCudaScratch *)calloc(1, sizeof(RtCudaScratch)))) {
        free(am); free(refs); free(dims); snprintf(eb, esz, "ROWWISE_ADAGRAD_MULTI scratch OOM"); return false;
    }
    am->state_ref = sref; am->k = k; am->nrefs = 3 * k; am->refs = refs; am->dims = dims; am->gy = (uint32_t)cur_op;
    am->lr = lr; am->eps = eps; am->wd = wd; am->flags = (uint32_t)fl; op->kind = POP_RWAD_MULTI; op->adamw_multi = am;
    if (has_in_ref_out && has_in) { *has_in_ref_out = true; } return true;
}

static bool rt_plan_exec_rwad_multi(RtState *st, const RtPlanOp *op, const uint64_t *reg_h,
                                    RtSlot *const *in_slots, uint64_t *out_h, bool *mutated_ext,
                                    char *ec, char *eb, size_t esz) {
    struct RtPlanAdamwMulti *am = op->adamw_multi;
    if (!am) return rt_op_errf(ec, eb, esz, "ERR_INTERNAL", "missing ROWWISE_ADAGRAD_MULTI config");
    if (st->is_cuda && st->cu.is_capturing && !st->plan_own_capture)
        return rt_op_errf(ec, eb, esz, "ERR_CAPTURE", "plan ROWWISE_ADAGRAD_MULTI requires plan capture");
    RtSlot *state = am->state_ref.kind == REF_NONE ? NULL : rt_plan_resolve_state(st, &am->state_ref, reg_h, in_slots);
    if (am->state_ref.kind != REF_NONE && !state) return rt_op_errf(ec, eb, esz, "ERR_STALE_HANDLE", "stale state");
    if (state) {
        if (st->is_cuda) {
            if (am->state_ref.kind != REF_HANDLE || !rt_optim_state_by_handle(st, am->state_ref.handle, NULL, ec, eb, esz)) return false;
        } else if (state->is_cuda || state->dtype != DT_F32 || state->numel < RT_OPTIM_STATE_LANES || !state->host_ptr)
            return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "ROWWISE_ADAGRAD_MULTI CPU state must be f32[64]");
    }
    bool is_f16 = (am->flags & RT_PLAN_RWAD_F_F16_SR) != 0;
    RtPlanRwadMultiDesc *hd = (RtPlanRwadMultiDesc *)calloc((size_t)am->k, sizeof(*hd));
    RtAdamwSpan *spans = (RtAdamwSpan *)malloc(((size_t)am->k * 3u + 1u) * sizeof(RtAdamwSpan));
    if (!hd || !spans) { free(hd); free(spans); return rt_op_errf(ec, eb, esz, "ERR_OOM", "ROWWISE_ADAGRAD_MULTI OOM"); }
    size_t ns = 0;
    if (state && !rt_plan_multi_push_span(st, state, false, spans, &ns)) { free(hd); free(spans); return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "bad state span"); }
    for (int t = 0; t < am->k; ++t) {
        RtSlot *sw = rt_plan_resolve_slot(st, &am->refs[t * 3 + 0], reg_h, in_slots);
        RtSlot *sg = rt_plan_resolve_slot(st, &am->refs[t * 3 + 1], reg_h, in_slots);
        RtSlot *sa = rt_plan_resolve_slot(st, &am->refs[t * 3 + 2], reg_h, in_slots);
        if (!sw || !sg || !sa) { free(hd); free(spans); return rt_op_errf(ec, eb, esz, "ERR_STALE_HANDLE", "stale ROWWISE_ADAGRAD_MULTI handle"); }
        int64_t V = am->dims[t * 2 + 0], D = am->dims[t * 2 + 1], vd = 0;
        if (__builtin_mul_overflow(V, D, &vd) || sw->dtype != (is_f16 ? DT_F16 : DT_F32) || sg->dtype != DT_F32 || sa->dtype != DT_F32 ||
            sw->is_cuda != st->is_cuda || sg->is_cuda != st->is_cuda || sa->is_cuda != st->is_cuda ||
            rt_slot_is_readonly(sw) || rt_slot_is_readonly(sa) || sw->numel != vd || sg->numel != vd || sa->numel != V ||
            !rt_plan_multi_push_span(st, sw, true, spans, &ns) || !rt_plan_multi_push_span(st, sa, true, spans, &ns) ||
            !rt_plan_multi_push_span(st, sg, false, spans, &ns)) {
            free(hd); free(spans); return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "invalid ROWWISE_ADAGRAD_MULTI table %d", t);
        }
        hd[t].p_w = st->is_cuda ? (uint64_t)sw->dev_ptr : (uint64_t)(uintptr_t)sw->host_ptr;
        hd[t].p_g = st->is_cuda ? (uint64_t)sg->dev_ptr : (uint64_t)(uintptr_t)sg->host_ptr;
        hd[t].p_acc = st->is_cuda ? (uint64_t)sa->dev_ptr : (uint64_t)(uintptr_t)sa->host_ptr;
        hd[t].V = V; hd[t].D = D; hd[t].flags = am->flags;
        uint64_t tid_k = ((uint64_t)am->gy << 32) ^ ((uint64_t)(uint32_t)t * UINT64_C(0xBF58476D1CE4E5B9)) ^ ((uint64_t)V << 21) ^ (uint64_t)D;
        tid_k = (tid_k ^ (tid_k >> 30)) * UINT64_C(0xBF58476D1CE4E5B9); tid_k = (tid_k ^ (tid_k >> 27)) * UINT64_C(0x94D049BB133111EB);
        hd[t].sr_seed = UINT64_C(0x9E3779B97F4A7C15) ^ tid_k ^ (tid_k >> 31);
    }
    bool alias_ok = rt_plan_multi_spans_ok(spans, ns); free(spans);
    if (!alias_ok) { free(hd); return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "overlapping ROWWISE_ADAGRAD_MULTI buffers"); }
    int oslot = rt_alloc_slot_ex(st, DT_U32, 1, false, out_h, eb, esz);
    if (oslot < 0) { free(hd); strcpy(ec, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM"); return false; }
    RtSlot *out_s = &st->slots[oslot];
    if (!st->is_cuda) {
        *(uint32_t *)out_s->host_ptr = 0u;
        rt_cpu_rwad_multi_f32(hd, am->k, state ? (const uint8_t *)state->host_ptr : NULL, (float)am->lr, (float)am->eps, (float)am->wd);
        free(hd); if (mutated_ext && rt_plan_op_mutates_ext(op)) *mutated_ext = true;
        return true;
    }
    if (!rt_cuda_plan_multi_get_fns(st, NULL, NULL, &st->cu.fn_plan_rwad_multi, ec, eb, esz)) {
        free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return false;
    }
    uint32_t nblk = 0;
    if (!rt_plan_rwad_multi_build_blk(hd, am->k, NULL, &nblk)) {
        free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return rt_op_errf(ec, eb, esz, "ERR_INVALID_ARG", "ROWWISE_ADAGRAD_MULTI grid overflow");
    }
    size_t db = (size_t)am->k * sizeof(RtPlanRwadMultiDesc), bb = (size_t)nblk * sizeof(uint64_t), tot = (db + bb) ? (db + bb) : 16u;
    uint64_t *buf = (uint64_t *)calloc(1, tot);
    if (!buf) { free(hd); rt_free_slot_idx(st, oslot); *out_h = 0; return rt_op_errf(ec, eb, esz, "ERR_OOM", "ROWWISE_ADAGRAD_MULTI desc OOM"); }
    memcpy(buf, hd, db);
    if (nblk > 0) (void)rt_plan_rwad_multi_build_blk(hd, am->k, (uint64_t *)((uint8_t *)buf + db), &nblk);
    free(hd);
    CUdeviceptr base = 0; uint64_t u_blk = 0, u_part = 0, u_ch = 0; uint32_t u_nb = 0; bool dry = false;
    if (!rt_plan_multi_prep_cuda(st, op, am, oslot, out_h, &buf, tot, tot, (uint64_t)db, 0, 0, nblk,
                                 &base, &u_blk, &u_part, &u_ch, &u_nb, &dry, ec, eb, esz)) return false;
    if (dry) return true;
    if (!rt_cuda_launch_rwad_multi_dev(st, st->cu.fn_plan_rwad_multi, base, base + (CUdeviceptr)u_blk,
                                       state ? state->dev_ptr : (CUdeviceptr)0, u_nb, (float)am->lr, (float)am->eps, (float)am->wd,
                                       ec, eb, esz)) {
        rt_free_slot_idx(st, oslot); *out_h = 0; if (st->cu.is_capturing) rt_cgraph_mark_failed(st); return false;
    }
    if (mutated_ext && rt_plan_op_mutates_ext(op) && !st->cu.is_capturing) *mutated_ext = true;
    return true;
}

typedef struct { const char *name; double ms; uint32_t cnt; } RtPlanProfCat;
typedef struct { int idx; const char *name; double ms; } RtPlanProfOp;
static const char *rt_plan_op_prof_label(const RtState *st, const RtPlanOp *op) {
    if (op->kind == POP_KERNEL_LAUNCH && op->klaunch) {
        int kid = op->klaunch->kid;
        if (kid > 0 && kid < RT_MAX_KERNELS && st->kernels[kid].in_use)
            return strncmp(st->kernels[kid].name, "fz_", 3) == 0 ? "k:fused" : st->kernels[kid].name;
        return "k:unknown";
    }
    switch (op->kind) {
        case POP_ALLOC: return "ALLOC"; case POP_FILL: return "FILL"; case POP_VIEW: return "VIEW";
        case POP_GEMM: return "GEMM"; case POP_LT_GEMM: return "LT_GEMM"; case POP_BMM: return "BMM"; case POP_BMM_EX: return "BMM_EX";
        case POP_EMBEDDING_BAG: return "EMBEDDING_BAG"; case POP_EMBEDDING_BAG_BWD: return "EMBEDDING_BAG_BWD";
        case POP_EMB_BAG_MULTI: return "EMB_BAG_MULTI"; case POP_EMB_BAG_BWD_MULTI: return "EMB_BAG_BWD_MULTI";
        case POP_RWAD_MULTI: return "ROWWISE_ADAGRAD_MULTI"; case POP_ROWWISE_ADAGRAD_STATE: return "ROWWISE_ADAGRAD_STATE";
        case POP_ROWWISE_ADAGRAD_PARAM: return "ROWWISE_ADAGRAD_PARAM"; case POP_ADAMW_MULTI: return "ADAMW_MULTI_STEP";
        case POP_ADAMW_AMP_MULTI: return "ADAMW_AMP_MULTI_STEP"; case POP_GRAD_NORM_MULTI: return "GRAD_NORM_MULTI";
        case POP_CAST: return "CAST"; case POP_COPY_STRIDED: return "COPY_STRIDED";
        case POP_REDUCE_AXIS: return "REDUCE_AXIS"; case POP_TBE_FWD: return "TBE_FWD"; case POP_TBE_BWD_ADAGRAD: return "TBE_BWD_ADAGRAD";
        default: return "OTHER";
    }
}
RT_NOINLINE static void handle_plan_profile(RtState *st, int fd, uint64_t req_id, char **toks, int ntoks) {
#define P_FAIL(i, c, m) rt_plan_reply_err(st, fd, req_id, (i), (c), (m))
    int pid = 0; uint64_t ni = 0; RtCompiledPlan *pl = NULL;
    if (ntoks < 5 || !rt_parse_int(toks[3], &pid) || !(pl = rt_plan_lookup(st, pid)) || !rt_parse_u64(toks[4], &ni) ||
        ni != (uint64_t)pl->n_inputs || ntoks != 5 + (int)ni) { P_FAIL(0, "ERR_PARSE", "bad PLAN_PROFILE"); return; }
    if (st->is_cuda && st->cu.is_capturing) { P_FAIL(0, "ERR_CAPTURE", "cannot profile in capture"); return; }
    if (pl->cg_async_pending && !rt_plan_async_wait_stream(st, pl, st->cu.stream)) { P_FAIL(0, "ERR_SESSION_POISONED", "join failed"); return; }
    if ((pl->cg_exec || pl->cg_captured) && !rt_plan_cg_destroy(st, pl)) { P_FAIL(0, "ERR_SESSION_POISONED", "cg destroy failed"); return; }
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!ps) { P_FAIL(0, "ERR_OOM", "plan scratch OOM"); return; }
    RtSlot **in_slots = ps->run_in_slots;
    for (uint64_t i = 0; i < ni; ++i) {
        uint64_t h = 0; if (!rt_parse_u64(toks[5 + i], &h) || !(in_slots[i] = rt_lookup_handle(st, h))) { P_FAIL(0, "ERR_STALE_HANDLE", "invalid input"); return; }
    }
    { int kv_fail = 0; char kvec[64] = {0}, kveb[256] = {0}; if (!rt_plan_kv_preflight(st, pl, in_slots, NULL, &kv_fail, kvec, kveb, sizeof(kveb))) { P_FAIL(kv_fail, kvec, kveb); return; } }
    int nops = pl->n_ops; uint32_t pcat_cap = 16u; while (pcat_cap < (uint32_t)(nops > 0 ? nops : 1) * 2u) pcat_cap <<= 1;
    bool use_ev = st->is_cuda && st->cu.loaded && st->cu.cuEventCreate && st->cu.cuEventRecord && st->cu.cuEventElapsedTime && st->cu.cuEventDestroy_v2;
    CUevent *evs = use_ev ? (CUevent *)calloc((size_t)nops + 1u, sizeof(CUevent)) : NULL;
    double *op_ms = (double *)calloc((size_t)(nops > 0 ? nops : 1), sizeof(double));
    RtPlanProfCat *cats = (RtPlanProfCat *)calloc(pcat_cap, sizeof(RtPlanProfCat));
    if ((use_ev && !evs) || !op_ms || !cats) { free(evs); free(op_ms); free(cats); P_FAIL(0, "ERR_OOM", "PLAN_PROFILE OOM"); return; }
    if (use_ev) {
        for (int i = 0; i <= nops; ++i) if (st->cu.cuEventCreate(&evs[i], 0u) != CUDA_SUCCESS) {
            for (int j = 0; j < i; ++j) (void)st->cu.cuEventDestroy_v2(evs[j]);
            free(evs); free(op_ms); free(cats); P_FAIL(0, "ERR_CUDA", "cuEventCreate failed"); return;
        }
        if (!pl->cg_mutates_ext) {
            uint64_t *wreg = ps->run_reg_h; memset(wreg, 0, (size_t)(nops > 0 ? nops : 1) * sizeof(uint64_t));
            st->plan_warmup_dry = true; bool wok = true;
            for (int i = 0; i < nops && wok; ++i) { uint64_t woh = 0; char wec[64] = {0}, web[256] = {0}; wok = rt_plan_exec_op(st, &pl->ops[i], wreg, in_slots, &woh, NULL, NULL, wec, web, sizeof(web)); wreg[i] = (woh && rt_lookup_handle(st, woh)) ? woh : 0; }
            st->plan_warmup_dry = false; if (rt_cuda_sync(st) != CUDA_SUCCESS) { st->poisoned = true; wok = false; }
            int nw = 0; for (int i = 0; i < nops; ++i) nw += wreg[i] != 0;
            st->plan_pool_limit = rt_plan_warmup_pool_limit(st, nw);
            for (int i = 0; i < nops; ++i) if (wreg[i]) { rt_free_slot_idx(st, rt_handle_slot(wreg[i])); wreg[i] = 0; }
            st->plan_pool_limit = 0; (void)rt_plan_zero_once_reset(st, pl);
            if (!wok || st->poisoned) { for (int j = 0; j <= nops; ++j) if (evs[j]) (void)st->cu.cuEventDestroy_v2(evs[j]); free(evs); free(op_ms); free(cats); P_FAIL(0, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "warmup failed"); return; }
        }
    }
    uint64_t *reg_h = ps->run_reg_h; memset(reg_h, 0, (size_t)(nops > 0 ? nops : 1) * sizeof(uint64_t));
    RtPlanKvTxn kv_txn = { .entries = pl->kv_undo, .next = pl->kv_undo_data };
    char ec[64] = {0}, eb[256] = {0}; bool ok = true, mut_ext = false; int n_wr = 0, fail_i = 0;
    if (use_ev && st->cu.cuEventRecord(evs[0], st->cu.stream) != CUDA_SUCCESS) { ok = false; strcpy(ec, "ERR_CUDA"); strcpy(eb, "cuEventRecord failed"); }
    for (int i = 0; i < nops && ok; ++i) {
        fail_i = i; uint64_t oh = 0; ec[0] = '\0'; eb[0] = '\0'; struct timespec t0 = {0}, t1 = {0};
        if (!use_ev) clock_gettime(CLOCK_MONOTONIC, &t0);
        ok = rt_plan_exec_op(st, &pl->ops[i], reg_h, in_slots, &oh, &mut_ext, &kv_txn, ec, eb, sizeof(eb));
        if (use_ev) { if (ok && st->cu.cuEventRecord(evs[i + 1], st->cu.stream) != CUDA_SUCCESS) { ok = false; strcpy(ec, "ERR_CUDA"); strcpy(eb, "cuEventRecord failed"); } }
        else { clock_gettime(CLOCK_MONOTONIC, &t1); op_ms[i] = (t1.tv_sec - t0.tv_sec) * 1e3 + (t1.tv_nsec - t0.tv_nsec) * 1e-6; }
        reg_h[i] = (ok || rt_lookup_handle(st, oh)) ? oh : 0; n_wr = i + 1;
        if (!ok || !oh || st->poisoned) { ok = false; break; }
        if (!st->is_cuda) for (int j = pl->expire_head[i]; j >= 0; j = pl->expire_next[j]) if (reg_h[j]) { rt_free_slot_idx(st, rt_handle_slot(reg_h[j])); reg_h[j] = 0; }
    }
    if (st->is_cuda && st->cu.loaded && rt_cuda_sync(st) != CUDA_SUCCESS) { ok = false; st->poisoned = true; strcpy(ec, "ERR_SESSION_POISONED"); }
    if (ok && use_ev) for (int i = 0; i < nops; ++i) { float ms = 0.0f; if (st->cu.cuEventElapsedTime(&ms, evs[i], evs[i + 1]) != CUDA_SUCCESS) { ok = false; strcpy(ec, "ERR_CUDA"); strcpy(eb, "cuEventElapsedTime failed"); break; } op_ms[i] = (double)ms; }
    if (evs) { for (int i = 0; i <= nops; ++i) if (evs[i]) (void)st->cu.cuEventDestroy_v2(evs[i]); free(evs); }
    for (int i = 0; i < n_wr; ++i) if (reg_h[i]) { rt_free_slot_idx(st, rt_handle_slot(reg_h[i])); reg_h[i] = 0; }
    if (mut_ext) st->comp_any_slot_epoch++;
    if (!ok) { while (kv_txn.used) rt_plan_kv_copy(&kv_txn.entries[--kv_txn.used], true); if (mut_ext) st->poisoned = true; free(cats); free(op_ms); P_FAIL(fail_i, st->poisoned ? "ERR_SESSION_POISONED" : (ec[0] ? ec : "ERR_INTERNAL"), eb[0] ? eb : "PLAN_PROFILE failed"); return; }
    pl->run_count++;
    enum { TOP_K = 10 }; RtPlanProfOp top[TOP_K]; int ntop = 0; double total_ms = 0.0;
    for (int i = 0; i < nops; ++i) {
        const char *lb = rt_plan_op_prof_label(st, &pl->ops[i]); double m = op_ms[i]; total_ms += m;
        const char *ex = (pl->ops[i].kind == POP_KERNEL_LAUNCH && pl->ops[i].klaunch && pl->ops[i].klaunch->kid > 0 && pl->ops[i].klaunch->kid < RT_MAX_KERNELS && st->kernels[pl->ops[i].klaunch->kid].in_use) ? st->kernels[pl->ops[i].klaunch->kid].name : lb;
        if (ntop < TOP_K || m > top[ntop - 1].ms) {
            int pos_t = ntop < TOP_K ? ntop++ : TOP_K - 1;
            while (pos_t > 0 && m > top[pos_t - 1].ms) { top[pos_t] = top[pos_t - 1]; --pos_t; }
            top[pos_t] = (RtPlanProfOp){ i, ex, m };
        }
        uint32_t h = 2166136261u; for (const unsigned char *p = (const unsigned char *)lb; *p; ++p) h = (h ^ *p) * 16777619u;
        for (uint32_t s = 0; s < pcat_cap; ++s) {
            uint32_t idx = (h + s) & (pcat_cap - 1u);
            if (!cats[idx].name) { cats[idx] = (RtPlanProfCat){ lb, m, 1u }; break; }
            if (strcmp(cats[idx].name, lb) == 0) { cats[idx].ms += m; cats[idx].cnt++; break; }
        }
    }
    RtPlanProfCat t16[16]; int nt16 = 0, nextra = 0; uint32_t oc = 0; double om = 0.0;
    for (uint32_t i = 0; i < pcat_cap; ++i) {
        if (!cats[i].name) continue;
        if (nt16 < 16 || cats[i].ms > t16[15].ms) {
            if (nt16 == 16) { oc += t16[15].cnt; om += t16[15].ms; nextra++; }
            int p = nt16 < 16 ? nt16++ : 15;
            while (p > 0 && cats[i].ms > t16[p - 1].ms) { t16[p] = t16[p - 1]; --p; }
            t16[p] = cats[i];
        } else { oc += cats[i].cnt; om += cats[i].ms; nextra++; }
    }
    char out[4096]; int nw = snprintf(out, sizeof(out), "total_ms=%.3f n_ops=%d by_kind=", total_ms, nops);
    size_t pos = nw > 0 ? ((size_t)nw < sizeof(out) ? (size_t)nw : sizeof(out) - 1) : 0;
    int emitted = 0; for (int i = 0; i < nt16 && pos + 160 < sizeof(out); ++i, ++emitted) {
        nw = snprintf(out + pos, sizeof(out) - pos, "%s%s:%u:%.3f", i ? "," : "", t16[i].name, t16[i].cnt, t16[i].ms);
        if (nw > 0) pos += ((size_t)nw < sizeof(out) - pos) ? (size_t)nw : sizeof(out) - pos - 1;
    }
    for (int i = emitted; i < nt16; ++i) { oc += t16[i].cnt; om += t16[i].ms; nextra++; }
    if (nextra > 0 && pos + 64 < sizeof(out)) {
        nw = snprintf(out + pos, sizeof(out) - pos, " other_kinds=%d:%u:%.3f", nextra, oc, om);
        if (nw > 0) pos += ((size_t)nw < sizeof(out) - pos) ? (size_t)nw : sizeof(out) - pos - 1;
    }
    if (pos + 32 < sizeof(out)) {
        nw = snprintf(out + pos, sizeof(out) - pos, " top_ops=");
        if (nw > 0) pos += ((size_t)nw < sizeof(out) - pos) ? (size_t)nw : sizeof(out) - pos - 1;
        for (int i = 0; i < ntop && pos + 64 < sizeof(out); ++i) {
            nw = snprintf(out + pos, sizeof(out) - pos, "%s#%d:%s:%.3f", i ? "," : "", top[i].idx, top[i].name, top[i].ms);
            if (nw > 0) pos += ((size_t)nw < sizeof(out) - pos) ? (size_t)nw : sizeof(out) - pos - 1;
        }
    }
    free(cats); free(op_ms); send_ok(fd, req_id, out);
#undef P_FAIL
}
#include "rt_qdecode_loop.h"
#include "rt_parquet_ops.h"

_Static_assert((RT_PLAN_MAX_IO + 63) / 64 <= RT_PLAN_MMAP_MAX_IO_WORDS,
               "RT_PLAN_MMAP_MAX_IO_WORDS must cover RT_PLAN_MAX_IO");

static void rt_plan_mmap_record_ref(RtPlanMmapCache *mc, const RtPlanRef *ref, int n_inputs) {
    if (ref->kind == REF_INPUT) {
        if (ref->idx >= 0 && ref->idx < n_inputs) {
            mc->non_tbe_in_mask[(unsigned)ref->idx >> 6] |= UINT64_C(1) << ((unsigned)ref->idx & 63u);
            mc->has_non_tbe_in = true;
        }
    } else if (ref->kind == REF_HANDLE && mc->n_ext_handles >= 0) {
        for (int i = 0; i < mc->n_ext_handles; ++i) {
            if (mc->ext_handles[i] == ref->handle) return;
        }
        if (mc->n_ext_handles < RT_PLAN_MMAP_EXT_INLINE) {
            mc->ext_handles[mc->n_ext_handles++] = ref->handle;
        } else {
            mc->n_ext_handles = -1;
        }
    }
}

static void rt_plan_mmap_cache_build(RtPlanMmapCache *mc, const RtCompiledPlan *pl) {
    memset(mc, 0, sizeof(*mc));
    mc->plan_id = pl->id;
    for (int i = 0; i < pl->n_ops; ++i) {
        const RtPlanOp *op = &pl->ops[i];
        if (op->kind == POP_TBE_FWD || op->kind == POP_TBE_QUANT_FWD) continue;
        if (op->kind == POP_TBE_BWD_ADAGRAD) {
            rt_plan_mmap_record_ref(mc, &op->refs[7], pl->n_inputs);
            continue;
        }
        for (int r = 0; r < (int)(sizeof(op->refs) / sizeof(op->refs[0])); ++r) rt_plan_mmap_record_ref(mc, &op->refs[r], pl->n_inputs);
        if (rt_plan_is_multi_op(op->kind) && op->adamw_multi) {
            rt_plan_mmap_record_ref(mc, &op->adamw_multi->state_ref, pl->n_inputs);
            for (int t = 0; t < op->adamw_multi->nrefs; ++t) rt_plan_mmap_record_ref(mc, &op->adamw_multi->refs[t], pl->n_inputs);
        }
        if (op->kind == POP_KERNEL_LAUNCH && op->klaunch) {
            for (int a = 0; a < op->klaunch->nargs; ++a)
                if (op->klaunch->args[a].arg_kind == 1 || op->klaunch->args[a].arg_kind == 2)
                    rt_plan_mmap_record_ref(mc, &op->klaunch->args[a].ref, pl->n_inputs);
        }
        if (op->kind == POP_CPU_FUSED && op->cpu_fused) {
            for (int k = 0; k < op->cpu_fused->count; ++k) {
                if (op->cpu_fused->insns[k].code == CF_INPUT &&
                    op->cpu_fused->insns[k].input < (uint16_t)pl->n_inputs) {
                    unsigned idx = (unsigned)op->cpu_fused->insns[k].input;
                    mc->non_tbe_in_mask[idx >> 6] |= UINT64_C(1) << (idx & 63u);
                    mc->has_non_tbe_in = true;
                }
            }
        }
    }
}

static bool rt_plan_ext_handles_have_mmap_slow(RtState *st, const RtCompiledPlan *pl) {
    for (int i = 0; i < pl->n_ops; ++i) {
        const RtPlanOp *op = &pl->ops[i];
        if (op->kind == POP_TBE_FWD || op->kind == POP_TBE_QUANT_FWD) continue;
        if (op->kind == POP_TBE_BWD_ADAGRAD) {
            if (op->refs[7].kind == REF_HANDLE && rt_handle_is_mmap(st, op->refs[7].handle)) return true;
            continue;
        }
        for (int r = 0; r < (int)(sizeof(op->refs) / sizeof(op->refs[0])); ++r)
            if (op->refs[r].kind == REF_HANDLE && rt_handle_is_mmap(st, op->refs[r].handle)) return true;
        if (rt_plan_is_multi_op(op->kind) && op->adamw_multi) {
            if (op->adamw_multi->state_ref.kind == REF_HANDLE && rt_handle_is_mmap(st, op->adamw_multi->state_ref.handle)) return true;
            for (int t = 0; t < op->adamw_multi->nrefs; ++t)
                if (op->adamw_multi->refs[t].kind == REF_HANDLE && rt_handle_is_mmap(st, op->adamw_multi->refs[t].handle)) return true;
        }
        if (op->kind == POP_KERNEL_LAUNCH && op->klaunch) {
            for (int a = 0; a < op->klaunch->nargs; ++a) {
                const RtPlanKernelArg *pa = &op->klaunch->args[a];
                if ((pa->arg_kind == 1 || pa->arg_kind == 2) && pa->ref.kind == REF_HANDLE && rt_handle_is_mmap(st, pa->ref.handle)) return true;
            }
        }
    }
    return false;
}

static bool rt_plan_check_mmap_allowed_ex(RtState *st, char **toks, int ntoks, int hdr_toks) {
    if (st->active_mmap_handles <= 0 || ntoks < hdr_toks) return true;
    int plan_id = 0; uint64_t ni = 0; RtCompiledPlan *pl = NULL;
    if (!rt_parse_int(toks[3], &plan_id) || !(pl = rt_plan_lookup(st, plan_id))) return true;
    if (!rt_parse_u64(toks[4], &ni) || ni > RT_PLAN_MAX_IO ||
        ni != (uint64_t)pl->n_inputs || ntoks < hdr_toks + (int)ni) return true;
    RtPlanMmapCache *mc = &st->plan_mmap[plan_id & (RT_MAX_PLANS - 1)];
    if (mc->plan_id != pl->id) {
        rt_plan_mmap_cache_build(mc, pl);
    }
    if (mc->n_ext_handles < 0) {
        if (rt_plan_ext_handles_have_mmap_slow(st, pl)) return false;
    } else {
        for (int i = 0; i < mc->n_ext_handles; ++i) {
            if (rt_handle_is_mmap(st, mc->ext_handles[i])) return false;
        }
    }
    if (mc->has_non_tbe_in) {
        for (uint64_t i = 0; i < ni; ++i) {
            if (mc->non_tbe_in_mask[i >> 6] & (UINT64_C(1) << (i & 63u))) {
                uint64_t h = 0;
                if (rt_parse_u64(toks[5 + i], &h) && rt_handle_is_mmap(st, h)) return false;
            }
        }
    }
    return true;
}
static inline bool rt_plan_check_mmap_allowed(RtState *st, char **toks, int ntoks) { return rt_plan_check_mmap_allowed_ex(st, toks, ntoks, 6); }

static bool rt_tok_is_mmap_handle(RtState *st, const char *tok) {
    uint64_t h = 0;
    return parse_opt_handle(tok, &h) && rt_handle_is_mmap(st, h);
}

/* True when any of toks[from, to) is an mmap handle; opt_from.. positions count only as "h:" refs (they may
 * also hold numeric literals such as a static step or a literal inverse scale). */
static bool rt_toks_any_mmap(RtState *st, char **toks, int from, int to, int opt_from) {
    for (int i = from; i < to; ++i) {
        if (i >= opt_from && !(toks[i][0] == 'h' && toks[i][1] == ':')) continue;
        if (rt_tok_is_mmap_handle(st, toks[i])) return true;
    }
    return false;
}

/* CR11-W3 optimizer-guard verbs: every tensor operand position (the guard ops also reject mmap and
 * KV-pool slots themselves; this keeps the refusal uniform with the other extension verbs). */
static bool rt_og_verb_uses_mmap(RtState *st, const char *verb, char **toks, int ntoks) {
    if (strcmp(verb, "GRAD_FINITE_INIT") == 0 || strcmp(verb, "GRAD_FINITE_POLL_ASYNC") == 0 ||
        strcmp(verb, "GRAD_GUARD_SCALE_SET") == 0)
        return ntoks >= 4 && rt_toks_any_mmap(st, toks, 3, 4, 4);
    if (strcmp(verb, "GRAD_FINITE_CHECK") == 0 || strcmp(verb, "GRAD_GUARD_STEP_ADVANCE") == 0)
        return ntoks >= 5 && rt_toks_any_mmap(st, toks, 3, 5, 5);
    if (strcmp(verb, "ADAMW_STEP_GUARDED") == 0)
        return ntoks >= 8 && rt_toks_any_mmap(st, toks, 3, ntoks < 15 ? ntoks : 15, 8);
    if (strcmp(verb, "ROWWISE_ADAGRAD_GUARDED") == 0)
        return ntoks >= 7 && rt_toks_any_mmap(st, toks, 3, ntoks < 13 ? ntoks : 13, 7);
    return false;
}

static bool rt_ext_verb_uses_mmap(RtState *st, const char *verb, char **toks, int ntoks) {
    if (st->active_mmap_handles <= 0) return false;
    if (rt_og_verb_uses_mmap(st, verb, toks, ntoks)) return true;
    if ((strcmp(verb, "SAFETENSORS_LOAD_INTO") == 0 && ntoks == 7) ||
        (strcmp(verb, "SAFETENSORS_SAVE_ADD") == 0 && ntoks == 6)) {
        return rt_tok_is_mmap_handle(st, toks[5]);
    }
    if (strcmp(verb, "ANN_TRAIN") == 0 && ntoks == 6) {
        return rt_tok_is_mmap_handle(st, toks[4]);
    }
    if (strcmp(verb, "ANN_ADD") == 0 && ntoks == 7) {
        return rt_tok_is_mmap_handle(st, toks[4]) ||
               (strcmp(toks[6], "none") != 0 && rt_tok_is_mmap_handle(st, toks[6]));
    }
    if (strcmp(verb, "ANN_SEARCH") == 0 && ntoks >= 7) {
        if (rt_tok_is_mmap_handle(st, toks[4])) return true;
        for (int i = 7; i < ntoks; ++i) {
            if (strncmp(toks[i], "filter=", 7) == 0 && rt_tok_is_mmap_handle(st, toks[i] + 7)) return true;
            if (strncmp(toks[i], "rerank_src=", 11) == 0 && rt_tok_is_mmap_handle(st, toks[i] + 11)) return true;
        }
        return false;
    }
    if (strcmp(verb, "DYN_EMB_LOOKUP") == 0 && ntoks == 8) {
        return rt_tok_is_mmap_handle(st, toks[4]) || rt_tok_is_mmap_handle(st, toks[5]);
    }
    if (strcmp(verb, "DYN_EMB_BWD_ADAGRAD") == 0 && ntoks == 11) {
        return rt_tok_is_mmap_handle(st, toks[4]) || rt_tok_is_mmap_handle(st, toks[5]) ||
               rt_tok_is_mmap_handle(st, toks[6]);
    }
    if (strcmp(verb, "DYN_EMB_IMPORT") == 0 && ntoks == 6) {
        return rt_tok_is_mmap_handle(st, toks[4]) || rt_tok_is_mmap_handle(st, toks[5]);
    }
    if (strcmp(verb, "DIST_SEND") == 0 && ntoks == 7) {
        return rt_tok_is_mmap_handle(st, toks[6]);
    }
    if (strcmp(verb, "DIST_SENDRECV") == 0 && ntoks == 10) {
        return rt_tok_is_mmap_handle(st, toks[6]);
    }
    if (strcmp(verb, "DIST_ALLTOALL") == 0 && (ntoks == 6 || ntoks == 7)) {
        return rt_tok_is_mmap_handle(st, toks[5]) || (ntoks == 7 && rt_tok_is_mmap_handle(st, toks[6]));
    }
    return false;
}

#include "rt_bulk_io.h"

/* -------------------------------------------------------------------------
 * V1 ASCII-Line Protocol Dispatcher
 * ------------------------------------------------------------------------- */


#define RT_EXT_MULTI_MAX_OPS 4096

static bool rt_ext_multi_verb_disallowed(const char *verb) {
    return strncmp(verb, "CGRAPH_", 7) == 0 ||
           strncmp(verb, "DIST_GRAPH_", 11) == 0 ||
           strncmp(verb, "PROF_", 5) == 0 ||
           (strncmp(verb, "SHM_", 4) == 0 &&
            strcmp(verb, "SHM_DMA_AR_ASYNC") != 0 &&
            strcmp(verb, "SHM_DMA_AG_ASYNC") != 0 &&
            strcmp(verb, "SHM_DMA_RS_ASYNC") != 0) ||
           strcmp(verb, "EXT_MULTI") == 0 ||
           strcmp(verb, "UPLOAD_MULTI") == 0 ||
           strcmp(verb, "DOWNLOAD_MULTI") == 0 ||
           strcmp(verb, "BATCH_INLINE") == 0 ||
           strcmp(verb, "BATCH_RUN") == 0 ||
           strcmp(verb, "PLAN_RUN") == 0 ||
           strcmp(verb, "PLAN_PROFILE") == 0 ||
           strcmp(verb, "PLAN_CREATE") == 0 ||
           strcmp(verb, "PLAN_CREATE_INLINE") == 0 ||
           strcmp(verb, "SHUTDOWN") == 0;
}

/* Prepares all lazy PTX/workspace state required before CUDA Graph capture begins. */
static void rt_cgraph_prepare_all(RtState *st) {
    if (!st || !st->is_cuda || st->cu.is_capturing) return;
    rt_cuda_w4_turbo_prepare_capture(st);
    rt_cuda_mxfp4_prepare_capture(st);
    rt_cuda_w8a8_prepare_capture(st);
    if (!st->cu.is_mock) rt_quant_matmul_prepare_capture(st);
    rt_cuda_sp24_prepare_capture(st);
    rt_cuda_qs_prepare_capture(st);
    rt_cuda_rq_prepare_capture(st);
    rt_cuda_grammar_prepare_capture(st);
}

static bool rt_is_big_ext_verb(const char *verb) {
    return strncmp(verb, "SAFETENSORS_", 12) == 0 ||
           strncmp(verb, "LLAMA3_", 7) == 0 ||
           strncmp(verb, "L3_", 3) == 0 ||
           strncmp(verb, "M2_", 3) == 0 ||
           strncmp(verb, "SV_", 3) == 0 ||
           strncmp(verb, "Q3_", 3) == 0 ||
           strncmp(verb, "DS_", 3) == 0 ||
           strncmp(verb, "DSTC_", 5) == 0 ||
           strncmp(verb, "MLA_", 4) == 0 ||
           strncmp(verb, "L4_", 3) == 0 ||
           strncmp(verb, "KIMI_", 5) == 0 ||
           strncmp(verb, "DN_", 3) == 0 ||
           strncmp(verb, "AWQ_", 4) == 0 ||
           strncmp(verb, "NVFP4_", 6) == 0 ||
           strncmp(verb, "G4_", 3) == 0 ||
           strncmp(verb, "VLM_", 4) == 0 ||
           strncmp(verb, "Q3VL_", 5) == 0 ||
           strncmp(verb, "FX_", 3) == 0 ||
           strncmp(verb, "VD_", 3) == 0 ||
           strncmp(verb, "EP8T_", 5) == 0 ||
           strncmp(verb, "ANN_", 4) == 0 ||
           strncmp(verb, "VITF_", 5) == 0 ||
           strncmp(verb, "HSTUP_", 6) == 0;
}

static void rt_daemon_fp8_lt_teardown(void *vp) {
    RtState *st = (RtState *)vp;
    if (!st || !st->cu.fp8_lt_state) return;
    RtFp8LtEngine *eng = (RtFp8LtEngine *)st->cu.fp8_lt_state;
    if (eng->initialized) rt_fp8_lt_engine_free(st, eng);
    free(eng);
    st->cu.fp8_lt_state = NULL;
    st->cu.fp8_lt_teardown = NULL;
    st->cu.fp8_lt_on_stream_free = NULL;
}

static void rt_daemon_fp8_lt_on_stream_free(void *vp, CUstream stream) {
    RtState *st = (RtState *)vp;
    if (!st || !st->cu.fp8_lt_state) return;
    rt_fp8_lt_on_stream_free(st, (RtFp8LtEngine *)st->cu.fp8_lt_state, stream);
}

static RtFp8LtEngine *rt_daemon_fp8_lt_ensure(RtState *st, size_t scratch_bytes,
                                              char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_NO_CUDA");
        snprintf(errbuf, errsz, "FP8_LT requires CUDA session");
        return NULL;
    }
    RtFp8LtEngine *eng = (RtFp8LtEngine *)st->cu.fp8_lt_state;
    if (!eng) {
        if (st->cu.is_capturing) {
            strcpy(errcode, "ERR_CAPTURE");
            snprintf(errbuf, errsz, "call FP8_LT_PREPARE before CUDA Graph capture");
            return NULL;
        }
        eng = (RtFp8LtEngine *)calloc(1, sizeof(*eng));
        if (!eng) { strcpy(errcode, "ERR_OOM"); snprintf(errbuf, errsz, "FP8_LT OOM"); return NULL; }
        st->cu.fp8_lt_state = eng;
        st->cu.fp8_lt_teardown = rt_daemon_fp8_lt_teardown;
        st->cu.fp8_lt_on_stream_free = rt_daemon_fp8_lt_on_stream_free;
    }
    if (!eng->initialized || scratch_bytes > 0) {
        if (!rt_fp8_lt_engine_warmup_stream(st, eng, st->cu.stream, scratch_bytes, errbuf, errsz)) {
            strcpy(errcode, "ERR_CUDA");
            return NULL;
        }
    }
    return eng;
}

static bool rt_fp8_parse_slot_off(RtState *st, const char *tok, RtSlot **out_s, int64_t *out_off) {
    uint64_t h = 0;
    int64_t off = 0;
    const char *plus = strchr(tok, '+');
    if (plus) {
        char hbuf[32];
        size_t hl = (size_t)(plus - tok);
        if (hl == 0 || hl >= sizeof(hbuf)) return false;
        memcpy(hbuf, tok, hl);
        hbuf[hl] = '\0';
        if (!rt_parse_u64(hbuf, &h) || !rt_parse_i64(plus + 1, &off) || off < 0) return false;
    } else {
        if (!rt_parse_u64(tok, &h)) return false;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || off > s->numel) return false;
    *out_s = s;
    *out_off = off;
    return true;
}

static bool rt_fp8_parse_opt_slot_off(RtState *st, const char *tok, RtSlot **out_s, int64_t *out_off) {
    if (strcmp(tok, "0") == 0) { *out_s = NULL; *out_off = 0; return true; }
    return rt_fp8_parse_slot_off(st, tok, out_s, out_off);
}

static bool rt_fp8_ranges_overlap(const RtSlot *a, int64_t a_off, int64_t a_len,
                                  const RtSlot *b, int64_t b_off, int64_t b_len) {
    if (!a || !b || a != b || a_len <= 0 || b_len <= 0) return false;
    return a_off < b_off + b_len && b_off < a_off + a_len;
}

static bool rt_fp8_nonexact_overlap(const RtSlot *a, int64_t a_off, int64_t a_len,
                                    const RtSlot *b, int64_t b_off, int64_t b_len) {
    if (!rt_fp8_ranges_overlap(a, a_off, a_len, b, b_off, b_len)) return false;
    return !(a_off == b_off && a_len == b_len);
}

static bool rt_fp8_ptr_ranges_overlap(uint64_t a, uint64_t alen, uint64_t b, uint64_t blen) {
    if (alen == 0u || blen == 0u) return false;
    if (alen > UINT64_MAX - a || blen > UINT64_MAX - b) return true;
    return a < b + blen && b < a + alen;
}

static bool rt_fp8_ptr_nonexact_overlap(uint64_t a, uint64_t alen, uint64_t b, uint64_t blen) {
    if (!rt_fp8_ptr_ranges_overlap(a, alen, b, blen)) return false;
    return !(a == b && alen == blen);
}

/* Daemon RPC bridge for Hopper/Ada cuBLASLt FP8 GEMM & BF16->E4M3 quantization (rt_cublaslt_fp8.h):
 *   FP8_LT_PREPARE [scratch_bytes]
 *   FP8_LT_GEMM a[+off] b[+off] d[+off] scale_a_h scale_b_h M N K [fast_accum]
 *   FP8_QUANT_BF16 src_bf16[+off] dst_u8[+off] scale_inv_f32_or_0 rows cols
 *   FP8_RESIDUAL_RMSNORM_BF16 x[+off] r_or_0[+off] w[+off] xsum_or_0[+off] y_u8[+off] rows cols eps
 *   FP8_SWIGLU_BF16 gate[+off] up[+off] y_u8[+off] rows cols ld_in */
static int rt_cuda_fp8_rpc_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "FP8_LT_PREPARE") == 0) {
        int64_t sb = 0;
        if (ntoks != 3 && ntoks != 4) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP8_LT_PREPARE expects 0 or 1 arg"); return -1;
        }
        if (ntoks == 4 && (!rt_parse_i64(toks[3], &sb) || sb < 0)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "bad scratch_bytes"); return -1;
        }
        return rt_daemon_fp8_lt_ensure(st, (size_t)sb, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "FP8_LT_GEMM") == 0) {
        if (ntoks != 11 && ntoks != 12) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "FP8_LT_GEMM expects a b d sa sb M N K [fast_accum]");
            return -1;
        }
        uint64_t sah = 0, sbh = 0;
        int64_t m = 0, n = 0, k = 0, fa = 0, mk = 0, nk = 0, mn = 0;
        int64_t a_off = 0, b_off = 0, d_off = 0;
        RtSlot *sa_s = NULL, *sb_s = NULL, *sd_s = NULL;
        if (!rt_fp8_parse_slot_off(st, toks[3], &sa_s, &a_off) ||
            !rt_fp8_parse_slot_off(st, toks[4], &sb_s, &b_off) ||
            !rt_fp8_parse_slot_off(st, toks[5], &sd_s, &d_off) ||
            !rt_parse_u64(toks[6], &sah) || !rt_parse_u64(toks[7], &sbh) ||
            !rt_parse_i64(toks[8], &m) || !rt_parse_i64(toks[9], &n) || !rt_parse_i64(toks[10], &k) ||
            (ntoks == 12 && !rt_parse_i64(toks[11], &fa)) || m <= 0 || n <= 0 || k <= 0 ||
            __builtin_mul_overflow(m, k, &mk) || __builtin_mul_overflow(n, k, &nk) || __builtin_mul_overflow(m, n, &mn)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "bad FP8_LT_GEMM args"); return -1;
        }
        RtSlot *sca = sah ? rt_lookup_handle(st, sah) : NULL, *scb = sbh ? rt_lookup_handle(st, sbh) : NULL;
        if ((sah && !sca) || (sbh && !scb)) {
            strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale FP8_LT_GEMM scale handle"); return -1;
        }
        size_t d_eb = (sd_s->dtype == DT_BF16) ? 2u : ((sd_s->dtype == DT_F32) ? 4u : 1u);
        uint64_t a_ptr = sa_s->dev_ptr + (uint64_t)a_off;
        uint64_t b_ptr = sb_s->dev_ptr + (uint64_t)b_off;
        uint64_t d_ptr = sd_s->dev_ptr + (uint64_t)d_off * (uint64_t)d_eb;
        uint64_t d_bytes = 0;
        if (!sa_s->is_cuda || !sb_s->is_cuda || !sd_s->is_cuda || sa_s->dtype != DT_U8 || sb_s->dtype != DT_U8 ||
            (sd_s->dtype != DT_BF16 && sd_s->dtype != DT_F32 && sd_s->dtype != DT_U8) ||
            (sca && (!sca->is_cuda || sca->dtype != DT_F32 || sca->numel < 1)) ||
            (scb && (!scb->is_cuda || scb->dtype != DT_F32 || scb->numel < 1)) ||
            sa_s->numel - a_off < mk || sb_s->numel - b_off < nk || sd_s->numel - d_off < mn ||
            __builtin_mul_overflow((uint64_t)mn, (uint64_t)d_eb, &d_bytes) ||
            sd_s == sa_s || sd_s == sb_s || (sca && sd_s == sca) || (scb && sd_s == scb) ||
            rt_fp8_ptr_ranges_overlap(d_ptr, d_bytes, a_ptr, (uint64_t)mk) ||
            rt_fp8_ptr_ranges_overlap(d_ptr, d_bytes, b_ptr, (uint64_t)nk) ||
            (sca && rt_fp8_ptr_ranges_overlap(d_ptr, d_bytes, sca->dev_ptr, 4u)) ||
            (scb && rt_fp8_ptr_ranges_overlap(d_ptr, d_bytes, scb->dev_ptr, 4u))) {
            strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "invalid FP8_LT_GEMM slot dtype/shape/alias"); return -1;
        }
        RtFp8LtEngine *eng = rt_daemon_fp8_lt_ensure(st, 0, errcode, errbuf, errsz);
        if (!eng) return -1;
        RtFp8GemmDesc gd;
        memset(&gd, 0, sizeof(gd));
        gd.a_ptr = a_ptr;
        gd.b_ptr = b_ptr;
        gd.d_ptr = d_ptr;
        gd.scale_a_ptr = sca ? sca->dev_ptr : 0; gd.scale_b_ptr = scb ? scb->dev_ptr : 0;
        gd.m = m; gd.n = n; gd.k = k; gd.alpha = 1.0f; gd.beta = 0.0f;
        gd.a_dtype = RT_FP8_DT_E4M3; gd.b_dtype = RT_FP8_DT_E4M3;
        gd.d_dtype = (sd_s->dtype == DT_BF16) ? RT_FP8_DT_BF16
                   : (sd_s->dtype == DT_F32)  ? RT_FP8_DT_F32 : RT_FP8_DT_E4M3;
        gd.epilogue = RT_FP8_EPI_NONE;
        gd.scale_mode = (sca || scb) ? RT_FP8_SCALE_TENSOR : RT_FP8_SCALE_NONE;
        gd.trans_a = 0; gd.trans_b = 1; gd.fast_accum = fa ? 1 : 0;
        return rt_fp8_lt_gemm_ex_cap(st, eng, &gd, st->cu.is_capturing, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "FP8_QUANT_BF16") == 0) {
        if (ntoks != 8) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "FP8_QUANT_BF16 expects src dst scale_inv_or_0 rows cols");
            return -1;
        }
        uint64_t scih = 0;
        int64_t rows = 0, cols = 0, rc = 0, s_off = 0, d_off = 0;
        RtSlot *ss = NULL, *ds = NULL;
        if (!rt_fp8_parse_slot_off(st, toks[3], &ss, &s_off) ||
            !rt_fp8_parse_slot_off(st, toks[4], &ds, &d_off) ||
            !rt_parse_u64(toks[5], &scih) ||
            !rt_parse_i64(toks[6], &rows) || !rt_parse_i64(toks[7], &cols) || rows <= 0 || cols <= 0 ||
            __builtin_mul_overflow(rows, cols, &rc)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "bad FP8_QUANT_BF16 args"); return -1;
        }
        RtSlot *scs = scih ? rt_lookup_handle(st, scih) : NULL;
        if (scih && !scs) {
            strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale FP8_QUANT_BF16 scale handle"); return -1;
        }
        uint64_t s_ptr = ss->dev_ptr + (uint64_t)s_off * 2u;
        uint64_t d_ptr = ds->dev_ptr + (uint64_t)d_off;
        if (!ss->is_cuda || !ds->is_cuda || ss->dtype != DT_BF16 || ds->dtype != DT_U8 ||
            (scs && (!scs->is_cuda || scs->dtype != DT_F32 || scs->numel < 1)) ||
            ((ss->dev_ptr & 1ULL) != 0ULL) || (scs && ((scs->dev_ptr & 3ULL) != 0ULL)) ||
            ss->numel - s_off < rc || ds->numel - d_off < rc ||
            ss == ds || (scs && ds == scs) ||
            rt_fp8_ptr_ranges_overlap(d_ptr, (uint64_t)rc, s_ptr, (uint64_t)rc * 2u) ||
            (scs && rt_fp8_ptr_ranges_overlap(d_ptr, (uint64_t)rc, scs->dev_ptr, 4u))) {
            strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "invalid FP8_QUANT_BF16 slot dtype/shape"); return -1;
        }
        RtFp8LtEngine *eng = rt_daemon_fp8_lt_ensure(st, 0, errcode, errbuf, errsz);
        if (!eng) return -1;
        return rt_fp8_launch_quant_bf16_vec(st, eng, st->cu.stream,
                                            s_ptr, d_ptr,
                                            scs ? scs->dev_ptr : 0, rc,
                                            errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "FP8_RESIDUAL_RMSNORM_BF16") == 0) {
        if (ntoks != 11) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "FP8_RESIDUAL_RMSNORM_BF16 expects x r_or_0 w xsum_or_0 y rows cols eps");
            return -1;
        }
        int64_t x_off = 0, r_off = 0, w_off = 0, xs_off = 0, y_off = 0, rows = 0, cols = 0, rc = 0;
        RtSlot *xs = NULL, *rs = NULL, *ws = NULL, *xss = NULL, *ys = NULL;
        AlienArg eps_a;
        if (!rt_fp8_parse_slot_off(st, toks[3], &xs, &x_off) ||
            !rt_fp8_parse_opt_slot_off(st, toks[4], &rs, &r_off) ||
            !rt_fp8_parse_slot_off(st, toks[5], &ws, &w_off) ||
            !rt_fp8_parse_opt_slot_off(st, toks[6], &xss, &xs_off) ||
            !rt_fp8_parse_slot_off(st, toks[7], &ys, &y_off) ||
            !rt_parse_i64(toks[8], &rows) || !rt_parse_i64(toks[9], &cols) ||
            !rt_parse_scalar_val(DT_F32, toks[10], &eps_a) ||
            rows <= 0 || cols <= 0 || !isfinite(eps_a.val.f32) || eps_a.val.f32 < 0.0f ||
            __builtin_mul_overflow(rows, cols, &rc)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "bad FP8_RESIDUAL_RMSNORM_BF16 args"); return -1;
        }
        uint64_t rr_x = xs->dev_ptr + (uint64_t)x_off * 2u, rr_xb = (uint64_t)rc * 2u, rr_yb = (uint64_t)rc;
        uint64_t rr_r = rs ? rs->dev_ptr + (uint64_t)r_off * 2u : 0, rr_w = ws->dev_ptr + (uint64_t)w_off * 2u;
        uint64_t rr_wb = (uint64_t)cols * 2u, rr_s = xss ? xss->dev_ptr + (uint64_t)xs_off * 2u : 0;
        uint64_t rr_y = ys->dev_ptr + (uint64_t)y_off;
        if (!xs->is_cuda || !ws->is_cuda || !ys->is_cuda ||
            xs->dtype != DT_BF16 || ws->dtype != DT_BF16 || ys->dtype != DT_U8 ||
            (rs && (!rs->is_cuda || rs->dtype != DT_BF16 || rs->numel - r_off < rc)) ||
            (xss && (!xss->is_cuda || xss->dtype != DT_BF16 || xss->numel - xs_off < rc)) ||
            xs->numel - x_off < rc || ws->numel - w_off < cols || ys->numel - y_off < rc ||
            ys == xs || ys == rs || ys == ws || ys == xss ||
            (xss && (rt_fp8_ranges_overlap(xss, xs_off, rc, ws, w_off, cols) ||
                     rt_fp8_nonexact_overlap(xss, xs_off, rc, xs, x_off, rc) ||
                     (rs && rt_fp8_nonexact_overlap(xss, xs_off, rc, rs, r_off, rc)))) ||
            /* byte ranges, so distinct handles (e.g. DLPack views) of one buffer cannot alias an output either */
            rt_fp8_ptr_ranges_overlap(rr_y, rr_yb, rr_x, rr_xb) || rt_fp8_ptr_ranges_overlap(rr_y, rr_yb, rr_w, rr_wb) ||
            (rs && rt_fp8_ptr_ranges_overlap(rr_y, rr_yb, rr_r, rr_xb)) ||
            (xss && (rt_fp8_ptr_ranges_overlap(rr_y, rr_yb, rr_s, rr_xb) || rt_fp8_ptr_ranges_overlap(rr_s, rr_xb, rr_w, rr_wb) ||
                     rt_fp8_ptr_nonexact_overlap(rr_s, rr_xb, rr_x, rr_xb) ||
                     (rs && rt_fp8_ptr_nonexact_overlap(rr_s, rr_xb, rr_r, rr_xb))))) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid FP8_RESIDUAL_RMSNORM_BF16 slot dtype/shape/alias");
            return -1;
        }
        RtFp8LtEngine *eng = rt_daemon_fp8_lt_ensure(st, 0, errcode, errbuf, errsz);
        if (!eng) return -1;
        return rt_fp8_launch_res_rmsnorm_bf16(st, eng, st->cu.stream,
                                              xs->dev_ptr + (uint64_t)x_off * 2u,
                                              rs ? (rs->dev_ptr + (uint64_t)r_off * 2u) : 0,
                                              ws->dev_ptr + (uint64_t)w_off * 2u,
                                              xss ? (xss->dev_ptr + (uint64_t)xs_off * 2u) : 0,
                                              ys->dev_ptr + (uint64_t)y_off,
                                              rows, cols, eps_a.val.f32,
                                              errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "FP8_SWIGLU_BF16") == 0) {
        if (ntoks != 9) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "FP8_SWIGLU_BF16 expects gate up y rows cols ld_in");
            return -1;
        }
        int64_t g_off = 0, u_off = 0, y_off = 0, rows = 0, cols = 0, ldin = 0;
        int64_t in_stride = 0, in_ext = 0, out_ext = 0;
        RtSlot *gs = NULL, *us = NULL, *ys = NULL;
        if (!rt_fp8_parse_slot_off(st, toks[3], &gs, &g_off) ||
            !rt_fp8_parse_slot_off(st, toks[4], &us, &u_off) ||
            !rt_fp8_parse_slot_off(st, toks[5], &ys, &y_off) ||
            !rt_parse_i64(toks[6], &rows) || !rt_parse_i64(toks[7], &cols) || !rt_parse_i64(toks[8], &ldin) ||
            rows <= 0 || cols <= 0 || ldin < cols ||
            __builtin_mul_overflow(rows - 1, ldin, &in_stride) ||
            __builtin_add_overflow(in_stride, cols, &in_ext) ||
            __builtin_mul_overflow(rows, cols, &out_ext)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "bad FP8_SWIGLU_BF16 args"); return -1;
        }
        uint64_t sw_g = gs->dev_ptr + (uint64_t)g_off * 2u, sw_u = us->dev_ptr + (uint64_t)u_off * 2u;
        uint64_t sw_y = ys->dev_ptr + (uint64_t)y_off, sw_ib = (uint64_t)in_ext * 2u;
        if (!gs->is_cuda || !us->is_cuda || !ys->is_cuda ||
            gs->dtype != DT_BF16 || us->dtype != DT_BF16 || ys->dtype != DT_U8 ||
            gs->numel - g_off < in_ext || us->numel - u_off < in_ext || ys->numel - y_off < out_ext ||
            ys == gs || ys == us ||
            rt_fp8_ptr_ranges_overlap(sw_y, (uint64_t)out_ext, sw_g, sw_ib) ||
            rt_fp8_ptr_ranges_overlap(sw_y, (uint64_t)out_ext, sw_u, sw_ib)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid FP8_SWIGLU_BF16 slot dtype/shape/alias");
            return -1;
        }
        RtFp8LtEngine *eng = rt_daemon_fp8_lt_ensure(st, 0, errcode, errbuf, errsz);
        if (!eng) return -1;
        return rt_fp8_launch_swiglu_bf16(st, eng, st->cu.stream,
                                         gs->dev_ptr + (uint64_t)g_off * 2u,
                                         us->dev_ptr + (uint64_t)u_off * 2u,
                                         ys->dev_ptr + (uint64_t)y_off,
                                         rows, cols, ldin,
                                         errcode, errbuf, errsz) ? 1 : -1;
    }
    return 0;
}

/* Out-of-line big-payload extension chain so its locals never inflate rt_try_ext_dispatch's stack. */
RT_NOINLINE static int rt_try_big_ext_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                               char *big_payload, size_t bpsz,
                                               char *errcode, char *errbuf, size_t errsz) {
    bool daemon_only = strncmp(verb, "LLAMA3_", 7) == 0;
    if (daemon_only && !rt_serving_daemon_paths()) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "native Llama-3 engine requires the daemon");
        return -1;
    }
    int dr = rt_safetensors_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_l3am_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_llama3_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_mamba2_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_serve_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_mla_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_mw_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_kimi_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_deepseek_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_llama4_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_qwen3_tp8_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_mig_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_kvx_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_llama3_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_qwen3_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_ep8t_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_awq_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_vlm_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_qwen3_vl_tp8_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_flux_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_video_dit_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_deltanet_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_nvfp4_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_ann_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_vitf_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_hstup_try_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
    return dr;
}

/* Out-of-line non-distributed CUDA extension chain so its inlined locals never inflate
 * rt_try_ext_dispatch's stack frame on distributed or tight-stack calls. */
RT_NOINLINE static int rt_try_cuda_ext_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                char *payload, size_t psz,
                                                char *errcode, char *errbuf, size_t errsz) {
    int dr = rt_cuda_xform_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_sampling_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_optim_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_paged_attn_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) {
        dr = rt_cuda_kv_quant_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
        if (dr == 0) dr = rt_cuda_lora_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
        if (dr < 0) rt_cgraph_mark_failed(st);
    }
    if (dr == 0) dr = rt_cuda_quant_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
    if (dr == 0 && rt_smp_replay_wrong_stream(st, verb, toks, ntoks)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "sampling graph must replay on its capture stream");
        dr = -1;
    }
    if (dr == 0 && rt_smp_stream_has_graph(st, verb, toks, ntoks)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "free the sampling graph before destroying its capture stream");
        dr = -1;
    }
    if (dr == 0) dr = rt_cuda_ext_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_streams_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_dma_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_fsdp_overlap_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_recsys_v2_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) {
        dr = rt_cublaslt_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
        if (dr < 0 && st->cu.is_capturing) rt_cgraph_mark_failed(st);
    }
    if (dr == 0) dr = rt_cuda_w4_turbo_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
    if (dr == 0) {
        dr = rt_flash_b128_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
        if (dr < 0 && st->cu.is_capturing) rt_cgraph_mark_failed(st);
    }
    if (dr == 0) dr = rt_cuda_flash_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
    if (dr == 0) {
        dr = rt_cuda_fp8_rpc_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
        if (dr < 0 && st->cu.is_capturing) rt_cgraph_mark_failed(st);
    }
    if (dr == 0) {
        dr = rt_fp4_lt_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
        if (dr < 0 && st->cu.is_capturing) rt_cgraph_mark_failed(st);
    }
    if (dr == 0) dr = rt_cuda_vit_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_sp24_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_w8a8_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_mxfp4_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_qs_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_rq_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_grammar_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_jba_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_jagged_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_whisper_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_tts_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_omni_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_omni_talker_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_conv1d_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_8gpu_scale_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_moe_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_pretrain_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_dcn_prod_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_interact_bmm_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_rl_try_dispatch(st, verb, toks, ntoks, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_4d_parallel_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_async_ckpt_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_cuda_etbe_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) { /* CR11-W3 */
        dr = rt_og_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
        if (dr < 0 && st->cu.is_capturing) rt_cgraph_mark_failed(st);
    }
    return dr;
}

/* Unified extension dispatcher shared by handle_line and EXT_MULTI. */
RT_NOINLINE static int rt_try_ext_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                           char *payload, size_t psz, char *big_payload, size_t bpsz,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (rt_is_big_ext_verb(verb)) {
        int dr = rt_try_big_ext_dispatch(st, verb, toks, ntoks, big_payload, bpsz, errcode, errbuf, errsz);
        if (dr != 0) return dr;
    }
    int dr = rt_nccl_p2p_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_nccl_opt_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_dist_graph_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_os_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_hr_try_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    if (dr == 0) dr = rt_try_cuda_ext_dispatch(st, verb, toks, ntoks, payload, psz, errcode, errbuf, errsz);
    return dr;
}

/* EXT_MULTI <cmd> ; <cmd> ; ... runs extension-chain verbs in order in one round trip. */
/* Executes ';'-separated extension verbs in order through the unified rt_try_ext_dispatch chain,
 * stopping at the first failure. Shared by daemon EXT_MULTI and in-process alien_ml_ffi_ext_multi. */
static bool rt_ext_multi_exec(RtState *st, char *t0, char *t1, char *rest, int *out_count,
                              char *errcode, char *errbuf, size_t errsz) {
    if (out_count) *out_count = 0;
    if (st->ext_multi_depth > 0) return rt_op_err(errcode, errbuf, errsz, "ERR_PARSE", "EXT_MULTI: nested EXT_MULTI not allowed");
    st->ext_multi_depth++;
    char *big_payload = (char *)malloc(RT_ST_PAYLOAD);
    if (!big_payload) {
        st->ext_multi_depth--;
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "EXT_MULTI: reply buffer allocation failed");
    }
    char *toks[256];
    char *p = rest;
    int idx = 0;
    while (p && *p) {
        char *semi = strchr(p, ';');
        if (semi) *semi = '\0';
        toks[0] = t0;
        toks[1] = t1;
        const int n = split_ws(p, toks + 2, 254);
        if (n < 0) {
            free(big_payload);
            st->ext_multi_depth--;
            return rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "EXT_MULTI op %d: too many tokens (max 254)", idx);
        }
        if (n > 0) {
            if (idx >= RT_EXT_MULTI_MAX_OPS) {
                free(big_payload);
                st->ext_multi_depth--;
                return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "EXT_MULTI op %d: batch limit exceeded (max %d)", idx, RT_EXT_MULTI_MAX_OPS);
            }
            const char *verb = toks[2];
            char payload[128] = {0}, sub_code[64] = {0}, sub_buf[256] = {0};
            big_payload[0] = '\0';
            int dr = -1;
            if (st->poisoned) {
                strcpy(sub_code, "ERR_SESSION_POISONED");
                snprintf(sub_buf, sizeof(sub_buf), "session is poisoned");
            } else if (st->is_inproc && strncmp(verb, "SHM_", 4) == 0) {
                /* Same in-process SHM refusal as handle_line (SHM_DMA_*_ASYNC must not bypass it via EXT_MULTI). */
                strcpy(sub_code, "ERR_UNSUPPORTED");
                snprintf(sub_buf, sizeof(sub_buf), "SHM transport verbs are not available in-process");
            } else if (rt_ext_multi_verb_disallowed(verb)) {
                strcpy(sub_code, "ERR_PARSE");
                snprintf(sub_buf, sizeof(sub_buf), "verb not allowed in EXT_MULTI");
            } else if (rt_ext_verb_uses_mmap(st, verb, toks, n + 2)) {
                /* Same mmap-handle refusal as the single-line path (a batched op must not bypass it). */
                strcpy(sub_code, "ERR_INVALID_ARG");
                snprintf(sub_buf, sizeof(sub_buf), "%s", RT_MMAP_OP_ERR);
            } else {
                dr = rt_try_ext_dispatch(st, verb, toks, n + 2, payload, sizeof(payload),
                                         big_payload, RT_ST_PAYLOAD, sub_code, sub_buf, sizeof(sub_buf));
                if (dr == 0) {
                    dr = -1;
                    strcpy(sub_code, "ERR_PARSE");
                    snprintf(sub_buf, sizeof(sub_buf), "not an extension verb");
                }
            }
            if (dr < 0) {
                free(big_payload);
                st->ext_multi_depth--;
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : (sub_code[0] ? sub_code : "ERR_INTERNAL"));
                snprintf(errbuf, errsz, "EXT_MULTI op %d (%.32s): %.180s", idx, verb,
                         sub_buf[0] ? sub_buf : "extension op failed");
                return false;
            }
            idx++;
        }
        p = semi ? semi + 1 : NULL;
    }
    free(big_payload);
    st->ext_multi_depth--;
    if (out_count) *out_count = idx;
    return true;
}

RT_NOINLINE static void handle_ext_multi(RtState *st, int fd, uint64_t req_id, char *t0, char *t1, char *rest) {
    char errcode[64] = {0}, errbuf[256] = {0};
    int idx = 0;
    if (!rt_ext_multi_exec(st, t0, t1, rest, &idx, errcode, errbuf, sizeof(errbuf))) {
        send_err(fd, req_id, 0, st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_INTERNAL"), errbuf);
        return;
    }
    char reply[32];
    snprintf(reply, sizeof(reply), "%d", idx);
    send_ok(fd, req_id, reply);
}

/* CR11-W5 begin */
/* Appends the cu_pool cap / reclaim and zero-copy CUDA Graph patch counters (space-led) to buf. */
static void rt_info_append_cg_pool(const RtState *st, char *payload, size_t sz) {
    size_t used = strlen(payload);
    if (used >= sz) return;
    snprintf(payload + used, sz - used,
             " cu_pool_bytes=%zu cu_pool_cap_bytes=%zu cu_pool_entries=%d cu_pool_trims=%" PRIu64
             " cu_pool_trimmed_bytes=%" PRIu64 " cu_pool_evictions=%" PRIu64 " cu_pool_oom_flushes=%" PRIu64
             " cg_patch_hits=%" PRIu64 " cg_patch_fallbacks=%" PRIu64 " cg_d2d_bytes_saved=%" PRIu64
             " cg_patch_node_sets=%" PRIu64 " cg_patch_plans=%" PRIu64 " cg_patch_rejects=%" PRIu64,
             st->cu_pool_bytes, st->cu_pool_cap_bytes, st->cu_pool_len, st->cu_pool_trims,
             st->cu_pool_trimmed_bytes, st->cu_pool_evictions, st->cu_pool_oom_flushes,
             st->cg_patch_hits, st->cg_patch_fallbacks, st->cg_d2d_bytes_saved,
             st->cg_patch_node_sets, st->cg_patch_plans, st->cg_patch_rejects);
}

/* Formats the CU_POOL_STATS / CU_POOL_TRIM / CU_POOL_CAP reply (freed: bytes this verb released). */
static void rt_cu_pool_reply(const RtState *st, int fd, uint64_t req_id, size_t freed) {
    RtCtxPoolStats ps;
    rt_ctx_pool_stats(st, &ps);
    char payload[384];
    snprintf(payload, sizeof(payload),
             "freed_bytes=%zu cu_pool_bytes=%" PRIu64 " cu_pool_cap_bytes=%" PRIu64 " cu_pool_entries=%" PRIu64
             " cu_pool_trims=%" PRIu64 " cu_pool_trimmed_bytes=%" PRIu64 " cu_pool_evictions=%" PRIu64
             " cu_pool_oom_flushes=%" PRIu64,
             freed, ps.pool_bytes, ps.cap_bytes, ps.entries, ps.trims, ps.trimmed_bytes, ps.evictions, ps.oom_flushes);
    send_ok(fd, req_id, payload);
}

/* PLAN_CG_PATCH <plan_id> <0|1>: switches zero-copy pointer patching for one plan; a live graph is
 * dropped (joining any async replay first) so the next PLAN_RUN recaptures with the new setting. */
static void rt_handle_plan_cg_patch(RtState *st, int fd, uint64_t req_id, char **toks, int ntoks) {
    int plan_id = 0;
    RtCompiledPlan *pl = NULL;
    if (ntoks != 5 || (strcmp(toks[4], "0") != 0 && strcmp(toks[4], "1") != 0)) {
        send_err(fd, req_id, 0, "ERR_PARSE", "PLAN_CG_PATCH expects plan_id 0|1");
        return;
    }
    if (!rt_parse_int(toks[3], &plan_id) || !(pl = rt_plan_lookup(st, plan_id))) {
        send_err(fd, req_id, 0, "ERR_INVALID_ARG", "unknown plan_id");
        return;
    }
    if (st->is_cuda && st->cu.is_capturing) {
        send_err(fd, req_id, 0, "ERR_CAPTURE", "PLAN_CG_PATCH is not allowed during CUDA Graph capture");
        return;
    }
    bool on = toks[4][0] == '1';
    if (on && pl->has_adamw_multi_in_ref) {
        send_err(fd, req_id, 0, "ERR_INVALID_ARG", "PLAN_CG_PATCH is unsupported on plans with p: ADAMW_MULTI_STEP inputs");
        return;
    }
    if (on != pl->cg_patch_enable && (pl->cg_exec || pl->cg_captured) && !rt_plan_cg_destroy(st, pl)) {
        send_err(fd, req_id, 0, "ERR_SESSION_POISONED", "session poisoned; plan CUDA Graph storage quarantined");
        return;
    }
    const char *ren = getenv("ALIEN_ML_PLAN_CG_PATCH_RELEASE");
    pl->cg_patch_enable = on;
    pl->cg_patch_release = !(ren && strcmp(ren, "0") == 0);
    send_ok(fd, req_id, pl->cgraph_enable ? "cgraph=1" : "cgraph=0");
}

/* CU_POOL_TRIM [target_mb] / CU_POOL_CAP <mb> / CU_POOL_STATS: bounded, reclaimable cu_pool. */
static void rt_handle_cu_pool(RtState *st, int fd, uint64_t req_id, const char *verb, char **toks, int ntoks) {
    uint64_t mb = 0;
    bool stats = strcmp(verb, "CU_POOL_STATS") == 0, cap = strcmp(verb, "CU_POOL_CAP") == 0;
    if ((stats && ntoks != 3) || (cap && (ntoks != 4 || !rt_cu_pool_parse_mb(toks[3], &mb))) ||
        (!stats && !cap && (ntoks > 4 || (ntoks == 4 && !rt_cu_pool_parse_mb(toks[3], &mb))))) {
        send_err(fd, req_id, 0, "ERR_PARSE",
                 stats ? "CU_POOL_STATS takes no arguments"
                       : cap ? "CU_POOL_CAP expects a MiB count (0 = unbounded)"
                             : "CU_POOL_TRIM expects an optional target MiB count");
        return;
    }
    if (!stats && st->is_cuda && st->cu.is_capturing) {
        send_err(fd, req_id, 0, "ERR_CAPTURE", "cu_pool trims are not allowed during CUDA Graph capture");
        return;
    }
    size_t freed = 0, before = st->cu_pool_bytes;
    bool joined = true;
    if (cap) {
        joined = rt_ctx_set_pool_cap_mb(st, mb);
        freed = before > st->cu_pool_bytes ? before - st->cu_pool_bytes : 0;
    } else if (!stats) {
        freed = rt_ctx_trim_pool(st, (size_t)(mb << 20), &joined);
    }
    if (st->poisoned || !joined) {
        send_err(fd, req_id, 0, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                 "stream join before the pool trim failed; nothing was freed");
        return;
    }
    rt_cu_pool_reply(st, fd, req_id, freed);
}

/* Dispatches the CR11-W5 verbs; false for any other verb. */
static bool rt_handle_cg_pool_verbs(RtState *st, int fd, uint64_t req_id, const char *verb, char **toks, int ntoks) {
    if (strcmp(verb, "PLAN_CG_PATCH") == 0) {
        rt_handle_plan_cg_patch(st, fd, req_id, toks, ntoks);
        return true;
    }
    if (strcmp(verb, "CU_POOL_TRIM") == 0 || strcmp(verb, "CU_POOL_CAP") == 0 || strcmp(verb, "CU_POOL_STATS") == 0) {
        rt_handle_cu_pool(st, fd, req_id, verb, toks, ntoks);
        return true;
    }
    return false;
}
/* CR11-W5 end */

/* Out-of-line INFO handler so its PATH_MAX * 2 + 4096 reply buffer does not inflate handle_line. */
RT_NOINLINE static void rt_handle_info_verb(RtState *st, int fd, uint64_t req_id) {
    char payload[PATH_MAX * 2 + 4096];
    const RtLlama3Model *model = st->llama3_model;
    size_t vram_free = 0, vram_total = 0;
    if (st->is_cuda && st->cu.cuMemGetInfo_v2 && !st->cu.is_capturing) {
        (void)st->cu.cuMemGetInfo_v2(&vram_free, &vram_total);
    }
    const char *cp_ac_env = getenv("ALIEN_ML_CP_AC");
    int cp_ac_mode = (cp_ac_env && strcmp(cp_ac_env, "0") == 0) ? 0 :
                     (cp_ac_env && strcmp(cp_ac_env, "1") == 0) ? 1 : -1;
    unsigned int nccl_pg_mask = 0u;
    for (int i = 0; i < RT_MAX_DIST_GROUPS && i < 31; ++i) {
        if (rt_dist_group_live(i) && g_dist_groups[i].is_nccl && g_dist_groups[i].nccl_comm != NULL) {
            nccl_pg_mask |= (1u << (unsigned int)i);
        }
    }
    int live_graphs = 0;
    for (int g = 1; g < RT_MAX_CGRAPHS; ++g) live_graphs += st->cgraphs[g].in_use ? 1 : 0;
    int dyn_tables = rt_dyn_emb_active_count();
    size_t dyn_bytes = rt_dyn_emb_active_bytes();
    int fa4_ready = 0;
    uint64_t fa4_fwd_bf16 = 0, fa4_fwd_fp8 = 0, fa4_bwd_bf16 = 0, fa4_fwd_b256 = 0;
    rt_fa4_sm100_info(st, &fa4_ready, &fa4_fwd_bf16, &fa4_fwd_fp8, &fa4_bwd_bf16, &fa4_fwd_b256);
    uint64_t fa4_total = fa4_fwd_bf16 + fa4_fwd_fp8 + fa4_bwd_bf16;
    /* CR11-W5: pool / patch counters go before the two trailing path fields clients parse last. */
    char cg_pool[768];
    cg_pool[0] = '\0';
    rt_info_append_cg_pool(st, cg_pool, sizeof(cg_pool));
    snprintf(payload, sizeof(payload),
             "backend=%s device_id=%d device_name=%s sm_arch=%s cublas=%d cublas_gemm_ex=%d "
             "active_handles=%d active_dyn_tables=%d active_blobs=%d epoch_depth=%d "
             "active_bytes=%zu dyn_emb_bytes=%zu peak_bytes=%zu "
             "pool_bytes=%zu cuda_allocs=%" PRIu64 " cuda_reuses=%" PRIu64 " "
             "cuda_launches=%" PRIu64 " cuda_syncs=%" PRIu64 " "
             "cublas_calls=%" PRIu64 " lt_tune_scratch_allocs=%" PRIu64 " last_batch_ms=%.6f fp8_qgemm=%s "
             "fa4_ready=%d fa4_launches=%" PRIu64 " fa4_fwd_bf16_launches=%" PRIu64 " "
             "fa4_fwd_fp8_launches=%" PRIu64 " fa4_bwd_bf16_launches=%" PRIu64 " "
             "fa4_fwd_b256_launches=%" PRIu64 " fa4_fwd_cg2_launches=%" PRIu64 " "
             "fa4_fwd_fp8_cg2_launches=%" PRIu64 " "
             "hsoc_fa3_bf16_launches=%" PRIu64 " hsoc_fa3_fp8_launches=%" PRIu64 " "
             "hsoc_gg_launches=%" PRIu64 " hsoc_rms_launches=%" PRIu64 " "
             "legacy_fa3_bf16_launches=%" PRIu64 " legacy_fa3_fp8_launches=%" PRIu64 " "
             "legacy_gg_tma_launches=%" PRIu64 " legacy_gg_fb_launches=%" PRIu64 " "
             "gqa16_tc_launches=%" PRIu64 " flash_bwd_v2_ready=%d flash_bwd_v2_launches=%" PRIu64 " "
             "flash_det_bwd_launches=%" PRIu64 " xform_det_embed_launches=%" PRIu64 " sk_swiglu_avail=%d "
             "sk_swiglu_m32_avail=%d sk_swiglu_128x80_avail=%d sk_swiglu_m32_hits=%" PRIu64 " "
             "sk_f32_inplace_hits=%" PRIu64 " sk_f32_inplace_last_splitk=%d lt_graph_ws_recycled=%" PRIu64 " "
             "vram_free=%zu vram_total=%zu cp_ac=%d nccl_pg_mask=%u capturing=%d live_graphs=%d deterministic=%d cublas_workspaces=%d "
             "dist_colls=%" PRIu64 " dist_coll_ns=%" PRIu64 " dist_fx_inline=%" PRIu64 " dist_fx_hdr=%" PRIu64
             " dist_fx_trusted=%" PRIu64 " dist_fx_audit_notes=%" PRIu64 " dist_fx_lane_audits=%" PRIu64
             " dist_graph_colls=%" PRIu64 " dist_graph_replays=%" PRIu64
             " dist_graph_replay_colls=%" PRIu64 " dist_graph_ns=%" PRIu64
             " dist_oneshot_colls=%" PRIu64 " dist_oneshot_replay_colls=%" PRIu64 " dist_oneshot_ready_groups=%d"
             " dist_oneshot_transport=%s dist_oneshot_reason=%s dist_oneshot_errors=%" PRIu64
             " dist_oneshot_drain_us=%" PRIu64 " dist_oneshot_parked=%d dist_twoshot_colls=%" PRIu64
             " dist_oneshot_twoshot_colls=%" PRIu64 " dist_oneshot_twoshot_bytes=%u "
             "dist_hostred_colls=%" PRIu64 " dist_hostred_bytes=%" PRIu64 " dist_hostred_chunks=%" PRIu64
             " dist_hostred_fallbacks=%" PRIu64 " dist_hostred_min_bytes=%u "
             "llama3_mode=%s llama3_mode_reason=%s llama3_step_replays=%" PRIu64 " llama3_control_us=%.0f "
             "llama3_oneshot_bytes=%" PRId64 " llama3_oneshot_reason=%s llama3_gemm=%s "
             "llama3_load_ms=%.1f llama3_rope_scaling=%s llama3_kv_dtype=%s llama3_spec=%d "
             /* CR1-W3 begin */
             "host_allocs=%" PRIu64 " arena_slot_reuses=%" PRIu64 " arena_bytes=%zu "
             /* CR1-W3 end */
             "host_pool_bytes=%zu cpu_fused=%d cpu_avx512=%d cpu_avx512_bf16=%d qd_fast_hits=%" PRIu64 " "
             /* CR1-W2 begin */
             "cpu_threads=%d pool_threads=%d tbe_scratch_bytes=%zu qgemm_scratch_bytes=%zu%s session_dir=%s cache_dir=%s",
             /* CR1-W2 end */
             rt_mtl_backend_name(st),
             st->is_cuda ? st->device_id : 0,
             st->device_name[0] ? st->device_name : "cpu",
             (st->is_cuda && st->sm_arch[0]) ? st->sm_arch : "none",
             (st->is_cuda && st->cublas.loaded) ? 1 : 0,
             (st->is_cuda && st->cublas.loaded &&
              st->cublas.cublasGemmEx != NULL &&
              st->cublas.cublasGemmStridedBatchedEx != NULL) ? 1 : 0,
             st->active_handles + dyn_tables, dyn_tables, st->active_blobs, st->epoch_depth,
             st->active_bytes + dyn_bytes, dyn_bytes, st->peak_bytes,
             st->cu_pool_bytes, st->cuda_allocs, st->cuda_reuses,
             st->cuda_launches, st->cuda_syncs,
             st->cublas_calls, st->lt_tune_scratch_allocs, st->last_batch_ms,
             st->cu.fn_fp8_lt_pack ? "native" : st->cu.fn_fp8_qgemm ? "portable" : "none",
             fa4_ready, fa4_total, fa4_fwd_bf16, fa4_fwd_fp8, fa4_bwd_bf16, fa4_fwd_b256,
             rt_fa4_sm100_cg2_launches(st),
             rt_fa4_sm100_fp8_cg2_launches(st),
             st->cu.hsoc_fa3_bf16_launches,
             st->cu.hsoc_fa3_fp8_launches,
             st->cu.hsoc_gg_launches,
             st->cu.hsoc_rms_launches,
             st->cu.legacy_fa3_bf16_launches,
             st->cu.legacy_fa3_fp8_launches,
             st->cu.legacy_gg_tma_launches,
             st->cu.legacy_gg_fb_launches,
             st->cu.splitk.gqa16_launches,
             (st->cu.flash.bwd_v2_fn[0] != NULL && st->cu.flash.bwd_v2_fn[1] != NULL) ? 1 : 0,
             st->cu.flash.bwd_v2_launches,
             st->cu.flash.det_launches, st->cu.xform_det_launches, rt_sk_swiglu_avail(st),
             rt_sk_swiglu_m32_avail(st), rt_sk_swiglu_128x80_avail(st), rt_sk_swiglu_m32_hits(st),
             rt_sk_f32_inplace_hits(st), rt_sk_f32_inplace_last_splitk(st), rt_lt_graph_ws_recycled(st),
             vram_free, vram_total, cp_ac_mode, nccl_pg_mask, st->cu.is_capturing ? 1 : 0, live_graphs,
             st->deterministic ? 1 : 0, st->cublas.n_ws,
             g_fx.colls, g_fx.coll_ns, g_fx.n_inline, g_fx.n_hdr, g_fx.n_trusted, g_fx.n_audit_notes,
             g_fx.n_lane_audits,
             g_dg.n_captured, g_dg.n_replays, g_dg.n_replay_colls, g_dg.replay_ns,
             g_osg.n_captured, g_osg.n_replay_colls, rt_os_ready_groups(), rt_os_tname(g_osg.last_transport),
             g_osg.last_reason[0] ? g_osg.last_reason : "none", g_osg.n_errors, g_osg.last_drain_us, g_os_n_parked,
             g_osg.n_ts_captured, g_osg.n_ts_captured, g_osg.ts_env_bytes,
             g_hrg.n_colls, g_hrg.n_bytes, g_hrg.n_chunks, g_hrg.n_fallbacks, g_hrg.env_bytes,
             rt_llama3_mode_name(st), (model && model->mode_reason[0]) ? model->mode_reason : "none",
             model ? model->step_replays : (uint64_t)0,
             model ? model->control_ms * 1000.0 : 0.0,
             model ? model->oneshot_req : (int64_t)0,
             (model && model->oneshot_reason[0]) ? model->oneshot_reason : "none",
             (model && model->gemm_name[0]) ? model->gemm_name : "none",
             model ? model->load_ms : 0.0, (model && model->rope_desc[0]) ? model->rope_desc : "none",
             model ? rt_l3t_kv_name(model->kv_dtype) : "none",
             model ? model->spec : 0,
             /* CR1-W3 begin */
             st->host_allocs, st->arena_slot_reuses, st->arena_total_bytes,
             /* CR1-W3 end */
             st->host_pool_bytes,
             st->is_cuda ? 0 : 1, /* cpu_fused */
#if defined(__AVX512F__)
             1,
#else
             0,
#endif
             RT_CPU_HAS_AVX512_BF16, /* cpu_avx512_bf16: native vdpbf16ps BF16 GEMM compiled in */
             st->qd_fast_hits,
             /* CR1-W2 begin */
             rt_pool_default_threads(&st->pool), st->pool.initialized ? st->pool.nthreads : 0,
             rt_tbe_scratch_bytes(st), rt_qgemm_scratch_bytes(st), cg_pool, st->session_dir, st->cache_dir);
             /* CR1-W2 end */
#ifdef ALIEN_ML_WITH_VULKAN
    rt_vk_append_info(st, payload, sizeof(payload));
#endif
    send_ok(fd, req_id, payload);
}

/* Out-of-line blob / inline upload / download / SHM_INIT handlers so their PATH_MAX and 4 KiB
 * buffers never inflate handle_line's stack frame on tight pthread stacks. */
RT_NOINLINE static bool rt_handle_io_verbs(RtState *st, int fd, uint64_t req_id,
                                           const char *verb, char **toks, int ntoks) {
#define E_BUF errcode, errbuf, sizeof(errbuf)
#define R_ERR(c, m) rt_ret_err(fd, req_id, (c), (m))
#define V_IS(s) (strcmp(verb, (s)) == 0)
    if (V_IS("SHM_INIT")) {
        if (st->shm_active) return R_ERR("ERR_INVALID_ARG", "SHM_INIT cannot be called while SHM is active");
        uint64_t cap = RT_SHM_DEFAULT_CAP;
        if (ntoks == 4) {
            if (!rt_parse_u64(toks[3], &cap)) return R_ERR("ERR_PARSE", "SHM_INIT cap_bytes must be an integer");
        } else if (ntoks != 3) return R_ERR("ERR_PARSE", "SHM_INIT expects optional cap_bytes");
        char errbuf[256] = {0};
        if (!rt_shm_init(st, cap, errbuf, sizeof(errbuf))) return R_ERR("ERR_IO", errbuf);
        char payload[PATH_MAX + 64];
        snprintf(payload, sizeof(payload), "SHM %s %zu", st->shm_path, st->shm_size);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("BLOB_ALLOC")) {
        uint64_t nbytes = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &nbytes)) return R_ERR("ERR_PARSE", "BLOB_ALLOC expects nbytes");
        char errbuf[256];
        RtBlob *b = rt_blob_alloc(st, (size_t)nbytes, errbuf, sizeof(errbuf));
        if (!b) return R_ERR("ERR_IO", errbuf);
        char payload[PATH_MAX + 64];
        snprintf(payload, sizeof(payload), "%" PRIu64 " %s", b->id, b->path);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("UPLOAD_INLINE")) {
        RtDtype dt;
        int64_t numel = 0;
        if ((ntoks != 5 && ntoks != 6) ||
            !rt_parse_dtype(toks[3], &dt) || !rt_parse_i64(toks[4], &numel) || numel < 0) return R_ERR("ERR_PARSE", "UPLOAD_INLINE expects dtype numel [hex]");
        size_t expected = 0;
        if (__builtin_mul_overflow((size_t)numel, rt_dtype_size(dt), &expected) || expected > 4096u) return R_ERR("ERR_INVALID_ARG", "UPLOAD_INLINE size invalid or > 4096");
        const char *hex = (ntoks == 6) ? toks[5] : "";
        if (strlen(hex) != expected * 2u) return R_ERR("ERR_INVALID_ARG", "UPLOAD_INLINE hex length mismatch");
        uint8_t tmp[4096];
        for (size_t i = 0; i < expected; ++i) {
            int hi = rt_hex_nibble(hex[i * 2u]);
            int lo = rt_hex_nibble(hex[i * 2u + 1u]);
            if (hi < 0 || lo < 0) return R_ERR("ERR_PARSE", "UPLOAD_INLINE invalid hex byte");
            tmp[i] = (uint8_t)((hi << 4) | lo);
        }
        if (st->is_cuda && st->cu.is_capturing && !rt_cuda_upload_capturable(expected)) return R_ERR("ERR_CAPTURE", RT_CGRAPH_NO_UPLOAD);
        uint64_t h = 0;
        char errbuf[256];
        int slot = rt_alloc_slot_ex(st, dt, numel, false, &h, errbuf, sizeof(errbuf));
        if (slot < 0) return R_ERR(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM", errbuf);
        RtSlot *s = &st->slots[slot];
        if (expected > 0) {
            if (s->is_cuda) {
                CUresult r = rt_cuda_upload_bytes_cap_safe(st, s->dev_ptr, tmp, expected);
                if (r != CUDA_SUCCESS) {
                    rt_free_slot_idx(st, slot);
                    send_err(fd, req_id, 0, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA",
                             "cuMemcpyHtoD_v2 failed");
                    return true;
                }
            } else {
                memcpy(s->host_ptr, tmp, expected);
            }
        }
        char payload[64];
        snprintf(payload, sizeof(payload), "%" PRIu64, h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("DOWNLOAD_INLINE")) {
        uint64_t h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) return R_ERR("ERR_PARSE", "DOWNLOAD_INLINE expects handle");
        RtSlot *s = rt_lookup_any(st, h);
        if (!s) return R_ERR("ERR_STALE_HANDLE", "stale handle");
        if (s->nbytes <= 512u) {
            if (s->is_cuda) {
                CUresult sr = rt_cuda_sync(st);
                if (sr != CUDA_SUCCESS) {
                    send_err(fd, req_id, 0,
                             st->poisoned ? "ERR_SESSION_POISONED"
                                          : (sr == CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED
                                                 ? "ERR_INVALID_ARG"
                                                 : "ERR_DIST_TIMEOUT"),
                             st->poisoned ? "cuStreamSynchronize before download failed"
                                          : (sr == CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED
                                                 ? "DOWNLOAD_INLINE is not allowed during CUDA Graph capture"
                                                 : "nccl_comm_stream drain timed out before download"));
                    return true;
                }
            }
            static const char HEX[] = "0123456789abcdef";
            uint8_t tmp[512];
            const uint8_t *src = (const uint8_t *)s->host_ptr;
            if (s->nbytes > 0) {
                if (s->is_cuda) {
                    if (st->cu.cuMemcpyDtoH_v2(tmp, s->dev_ptr, s->nbytes) != CUDA_SUCCESS) return R_ERR("ERR_CUDA", "cuMemcpyDtoH_v2 failed");
                    src = tmp;
                } else if (s->is_mmap) {
                    if (!rt_memcpy_sigbus_guarded(tmp, s->host_ptr, s->nbytes)) {
                        send_err(fd, req_id, 0, "ERR_IO",
                                 "DOWNLOAD_INLINE mmap I/O error (SIGBUS: backing file truncated)");
                        return true;
                    }
                    src = tmp;
                }
            }
            char payload[512 * 2 + 48];
            int pfx = snprintf(payload, sizeof(payload), "INLINE %zu", s->nbytes);
            if (s->nbytes > 0 && pfx > 0) {
                payload[pfx++] = ' ';
                for (size_t i = 0; i < s->nbytes; ++i) {
                    payload[pfx++] = HEX[src[i] >> 4];
                    payload[pfx++] = HEX[src[i] & 0xFu];
                }
                payload[pfx] = '\0';
            }
            send_ok(fd, req_id, payload);
            return true;
        }
        char errbuf[256];
        RtBlob *b = rt_blob_alloc(st, s->nbytes, errbuf, sizeof(errbuf));
        if (!b) return R_ERR("ERR_IO", errbuf);
        int bfd = openat(st->dir_fd, b->name, O_WRONLY | O_TRUNC | O_NOFOLLOW | O_CLOEXEC);
        if (bfd < 0) {
            rt_blob_unlink(st, b);
            send_err(fd, req_id, 0, "ERR_IO", "failed to open download blob");
            return true;
        }
        bool wok = true;
        bool sigbus = false;
        if (s->nbytes > 0) {
            if (s->is_cuda) {
                wok = rt_cuda_download_to_fd(st, s->dev_ptr, s->nbytes, bfd);
            } else if (s->is_mmap) {
                wok = rt_write_mmap_to_fd(bfd, s->host_ptr, s->nbytes, &sigbus);
            } else {
                wok = rt_write_file_all(bfd, s->host_ptr, s->nbytes);
            }
        }
        close(bfd);
        if (!wok) {
            rt_blob_unlink(st, b);
            send_err(fd, req_id, 0, s->is_cuda ? "ERR_CUDA" : "ERR_IO",
                     sigbus ? "DOWNLOAD_INLINE mmap I/O error (SIGBUS: backing file truncated)"
                            : "download write failed");
            return true;
        }
        char payload[PATH_MAX + 96];
        snprintf(payload, sizeof(payload), "BLOB %" PRIu64 " %s %zu", b->id, b->path, s->nbytes);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("UPLOAD")) {
        uint64_t blob_id = 0;
        RtDtype dt;
        int64_t numel = 0;
        if (ntoks != 6 || !rt_parse_u64(toks[3], &blob_id) ||
            !rt_parse_dtype(toks[4], &dt) || !rt_parse_i64(toks[5], &numel) || numel < 0) return R_ERR("ERR_PARSE", "UPLOAD expects blob_id dtype numel");
        RtBlob *b = rt_blob_find(st, blob_id);
        if (!b) return R_ERR("ERR_INVALID_ARG", "unknown blob_id");
        int ufd = openat(st->dir_fd, b->name, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
        rt_blob_unlink(st, b);
        if (ufd < 0) return R_ERR("ERR_IO", "failed to open upload blob");
        struct stat usb;
        if (fstat(ufd, &usb) != 0 || !S_ISREG(usb.st_mode) || usb.st_size < 0 ||
            (uint64_t)usb.st_size > RT_MAX_TENSOR_BLOB_BYTES) {
            close(ufd);
            send_err(fd, req_id, 0, "ERR_IO", "failed to stat upload blob");
            return true;
        }
        size_t len = (size_t)usb.st_size;
        size_t expected = 0;
        if (__builtin_mul_overflow((size_t)numel, rt_dtype_size(dt), &expected) || len != expected) {
            close(ufd);
            send_err(fd, req_id, 0, "ERR_INVALID_ARG", "upload byte size mismatch");
            return true;
        }
        if (st->is_cuda && st->cu.is_capturing && !rt_cuda_upload_capturable(len)) {
            close(ufd);
            send_err(fd, req_id, 0, "ERR_CAPTURE", RT_CGRAPH_NO_UPLOAD);
            return true;
        }
        uint64_t h = 0;
        char errbuf[256];
        int slot = rt_alloc_slot_ex(st, dt, numel, false, &h, errbuf, sizeof(errbuf));
        if (slot < 0) {
            close(ufd);
            send_err(fd, req_id, 0, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM", errbuf);
            return true;
        }
        RtSlot *s = &st->slots[slot];
        bool uok = true;
        bool cuda_err = false;
        if (len > 0) {
            if (s->is_cuda) {
                uok = rt_cuda_upload_from_fd(st, s->dev_ptr, len, ufd, &cuda_err);
            } else {
                uok = rt_read_fd_exact(ufd, s->host_ptr, len);
            }
        }
        close(ufd);
        if (!uok) {
            rt_free_slot_idx(st, slot);
            send_err(fd, req_id, 0,
                     st->poisoned ? "ERR_SESSION_POISONED" : (cuda_err ? "ERR_CUDA" : "ERR_IO"),
                     cuda_err ? "cuMemcpyHtoD_v2 failed" : "upload read failed");
            return true;
        }
        char payload[64];
        snprintf(payload, sizeof(payload), "%" PRIu64, h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("DOWNLOAD")) {
        uint64_t h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) return R_ERR("ERR_PARSE", "DOWNLOAD expects handle");
        RtSlot *s = rt_lookup_any(st, h);
        if (!s) return R_ERR("ERR_STALE_HANDLE", "stale handle");
        char errbuf[256];
        RtBlob *b = rt_blob_alloc(st, s->nbytes, errbuf, sizeof(errbuf));
        if (!b) return R_ERR("ERR_IO", errbuf);
        int bfd = openat(st->dir_fd, b->name, O_WRONLY | O_TRUNC | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
        if (bfd < 0) {
            rt_blob_unlink(st, b);
            send_err(fd, req_id, 0, "ERR_IO", "failed to open download blob");
            return true;
        }
        bool wok = true;
        bool sigbus = false;
        if (s->is_cuda) {
            wok = rt_cuda_download_to_fd(st, s->dev_ptr, s->nbytes, bfd);
        } else if (s->nbytes > 0) {
            if (s->is_mmap) wok = rt_write_mmap_to_fd(bfd, s->host_ptr, s->nbytes, &sigbus);
            else wok = rt_write_file_all(bfd, s->host_ptr, s->nbytes);
        }
        close(bfd);
        if (!wok) {
            rt_blob_unlink(st, b);
            send_err(fd, req_id, 0, s->is_cuda ? "ERR_CUDA" : "ERR_IO",
                     sigbus ? "DOWNLOAD mmap I/O error (SIGBUS: backing file truncated)"
                            : "download write failed");
            return true;
        }
        char payload[PATH_MAX + 96];
        snprintf(payload, sizeof(payload), "%" PRIu64 " %s %zu", b->id, b->path, s->nbytes);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("BLOB_ACK")) {
        uint64_t blob_id = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &blob_id)) return R_ERR("ERR_PARSE", "BLOB_ACK expects blob_id");
        RtBlob *b = rt_blob_find(st, blob_id);
        if (!b) return R_ERR("ERR_INVALID_ARG", "unknown blob_id");
        rt_blob_unlink(st, b);
        send_ok(fd, req_id, NULL);
        return true;
    }
    return false;
#undef V_IS
#undef R_ERR
#undef E_BUF
}

/* Out-of-line KERNEL_LIST / KERNEL_LOAD / KERNEL_LAUNCH handlers so their kargs/aliases arrays
 * never inflate handle_line's stack frame. */
RT_NOINLINE static bool rt_handle_kernel_verbs(RtState *st, int fd, uint64_t req_id,
                                               const char *verb, char **toks, int ntoks) {
#define E_BUF errcode, errbuf, sizeof(errbuf)
#define R_ERR(c, m) rt_ret_err(fd, req_id, (c), (m))
#define V_IS(s) (strcmp(verb, (s)) == 0)
    if (V_IS("KERNEL_LIST")) {
        if (ntoks != 3) return R_ERR("ERR_PARSE", "KERNEL_LIST takes no args");
        /* Each loaded PTX kernel contributes the legacy `name=kid` token (parsed by
         * rt-kernel-list) followed by a full signature token
         *   @kid:nparams:bx:by:bz:smem:aliases:code_sha:name
         * where nparams counts the .entry params including a checked-mode error flag (-1 when
         * unknown), aliases is the alias count followed by `,ro.mut` per declared pair, and
         * code_sha is the sha256 of the loaded PTX text. The name goes last so any non-space
         * byte in it stays unambiguous. A by-name cache (exec_rt) must match the whole
         * signature, so a same-named checked, custom, or differently shaped kernel can never
         * stand in for the kernel it expects. */
        enum { RT_KLIST_ENTRY_MAX = 640 };
        size_t count = 0;
        for (int i = 1; i < RT_MAX_KERNELS; ++i) {
            const RtKernel *k = &st->kernels[i];
            if (k->in_use && k->is_ptx && k->name[0] != '\0') count++;
        }
        size_t cap = count * RT_KLIST_ENTRY_MAX + 1;
        char *klist_buf = malloc(cap);
        if (!klist_buf) return R_ERR("ERR_OOM", "KERNEL_LIST reply buffer");
        size_t pos = 0;
        klist_buf[0] = '\0';
        for (int i = 1; i < RT_MAX_KERNELS; ++i) {
            const RtKernel *k = &st->kernels[i];
            if (!k->in_use || !k->is_ptx || k->name[0] == '\0') continue;
            char al[16 + RT_MAX_ALIASES * 24];
            int ap = snprintf(al, sizeof(al), "%d", k->naliases);
            for (int a = 0; a < k->naliases && a < RT_MAX_ALIASES && ap > 0 && (size_t)ap < sizeof(al); ++a) {
                int aw = snprintf(al + ap, sizeof(al) - (size_t)ap, ",%d.%d",
                                  k->aliases[a].ro_idx, k->aliases[a].mut_idx);
                if (aw < 0) break;
                ap += aw;
            }
            int w = snprintf(klist_buf + pos, cap - pos,
                             "%s%s=%d @%d:%d:%" PRIu32 ":%" PRIu32 ":%" PRIu32 ":%" PRIu32 ":%s:%s:%s",
                             pos == 0 ? "" : " ", k->name, i, i, k->ptx_nparams,
                             k->bx, k->by, k->bz, k->smem_bytes, al, k->code_sha, k->name);
            if (w < 0 || (size_t)w >= cap - pos) {
                /* Never send a truncated (and possibly misnumbered) entry. */
                free(klist_buf);
                send_err(fd, req_id, 0, "ERR_INTERNAL", "KERNEL_LIST overflow");
                return true;
            }
            pos += (size_t)w;
        }
        send_ok(fd, req_id, klist_buf);
        free(klist_buf);
        return true;
    }
    if (V_IS("KERNEL_LOAD")) {
        if (ntoks < 11) return R_ERR("ERR_PARSE", "KERNEL_LOAD too few args");
        bool is_ptx = false;
        if (strcmp(toks[3], "ptx") == 0) is_ptx = true;
        else if (strcmp(toks[3], "c11") != 0) return R_ERR("ERR_PARSE", "kind must be c11 or ptx");
        const char *kname = toks[4];
        int64_t bx = 0, by = 0, bz = 0, smem = 0, naliases = 0;
        if (!rt_parse_i64(toks[5], &bx) || !rt_parse_i64(toks[6], &by) || !rt_parse_i64(toks[7], &bz) ||
            !rt_parse_i64(toks[8], &smem) || !rt_parse_i64(toks[9], &naliases) ||
            naliases < 0 || naliases > RT_MAX_ALIASES ||
            (ntoks != 11 + (int)naliases && ntoks != 12 + (int)naliases)) return R_ERR("ERR_PARSE", "bad KERNEL_LOAD header");
        uint32_t dyn_smem = 0u;
        if (ntoks == 12 + (int)naliases) {
            const char *dtok = toks[11 + (int)naliases];
            if (strncmp(dtok, "DYN_SMEM=", 9) != 0 || dtok[9] == '\0') return R_ERR("ERR_PARSE", "bad KERNEL_LOAD DYN_SMEM token");
            const char *ds = dtok + 9;
            for (const char *p = ds; *p; ++p) {
                if (*p < '0' || *p > '9') return R_ERR("ERR_PARSE", "bad KERNEL_LOAD DYN_SMEM value");
            }
            uint64_t dv = 0;
            if (!rt_parse_u64(ds, &dv) || dv > (uint64_t)UINT32_MAX) return R_ERR("ERR_INVALID_ARG", "KERNEL_LOAD DYN_SMEM out of u32 range");
            if (!is_ptx) return R_ERR("ERR_UNSUPPORTED", "KERNEL_LOAD DYN_SMEM requires a PTX kernel");
            dyn_smem = (uint32_t)dv;
        }
        RtAlias aliases[RT_MAX_ALIASES];
        for (int i = 0; i < (int)naliases; ++i) {
            char *colon = strchr(toks[10 + i], ':');
            if (!colon) return R_ERR("ERR_PARSE", "bad alias pair");
            *colon = '\0';
            int64_t ro_i = 0, mut_i = 0;
            if (!rt_parse_i64(toks[10 + i], &ro_i) || !rt_parse_i64(colon + 1, &mut_i) ||
                ro_i < 0 || ro_i >= RT_MAX_KERNEL_ARGS || mut_i < 0 || mut_i >= RT_MAX_KERNEL_ARGS || ro_i == mut_i) return R_ERR("ERR_PARSE", "bad alias indices");
            aliases[i].ro_idx = (int)ro_i;
            aliases[i].mut_idx = (int)mut_i;
        }
        if (bx < 1 || bx > (int64_t)UINT32_MAX || by < 1 || by > (int64_t)UINT32_MAX ||
            bz < 1 || bz > (int64_t)UINT32_MAX || smem < 0 || smem > (int64_t)UINT32_MAX) return R_ERR("ERR_INVALID_ARG", "block/smem dims out of range");
        if (is_ptx && st->cu.is_capturing) return R_ERR("ERR_CAPTURE", "cannot load PTX during capture");
        if (strlen(kname) >= sizeof(st->kernels[0].name)) return R_ERR("ERR_INVALID", "invalid kernel_load args");
        if (is_ptx && (!st->is_cuda || !st->cu.loaded)) return R_ERR("ERR_NO_CUDA", "PTX kernel requires CUDA");
        uint64_t blob_id = 0;
        if (!rt_parse_u64(toks[10 + (int)naliases], &blob_id)) return R_ERR("ERR_PARSE", "bad code blob_id");
        RtBlob *b = rt_blob_find(st, blob_id);
        if (!b) return R_ERR("ERR_INVALID_ARG", "unknown code blob_id");
        uint8_t *code = NULL;
        size_t code_len = 0;
        bool ok = rt_read_file_all(st->dir_fd, b->name, &code, &code_len);
        rt_blob_unlink(st, b);
        if (!ok) return R_ERR("ERR_IO", "failed to read code blob");
        char errcode[64] = {0}, errbuf[256] = {0};
        int kid = rt_kernel_load(st, is_ptx, kname, (uint32_t)bx, (uint32_t)by, (uint32_t)bz,
                                 (uint32_t)smem, dyn_smem, (int)naliases, aliases, code, code_len,
                                 E_BUF);
        free(code);
        if (kid < 0) return R_ERR(errcode[0] ? errcode : "ERR_COMPILE", errbuf);
        char payload[32];
        snprintf(payload, sizeof(payload), "%d", kid);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("KERNEL_LAUNCH")) {
        if (ntoks < 12) return R_ERR("ERR_PARSE", "KERNEL_LAUNCH too few args");
        int64_t kid = 0, gx = 0, gy = 0, gz = 0, bx = 0, by = 0, bz = 0, chk = 0, nargs = 0;
        uint32_t dyn_smem = 0u;
        bool smem_ok = true;
        if (!rt_parse_i64(toks[3], &kid) || !rt_parse_i64(toks[4], &gx) || !rt_parse_i64(toks[5], &gy) ||
            !rt_parse_i64(toks[6], &gz) || !rt_parse_i64(toks[7], &bx) || !rt_parse_i64(toks[8], &by) ||
            !rt_parse_i64(toks[9], &bz) || !rt_parse_i64(toks[10], &chk) || !rt_parse_i64(toks[11], &nargs) ||
            kid <= 0 || kid >= RT_MAX_KERNELS || (chk != 0 && chk != 1) ||
            nargs < 0 || nargs > RT_MAX_KERNEL_ARGS ||
            (ntoks != 12 + (int)nargs &&
             !(ntoks == 13 + (int)nargs && (smem_ok = rt_parse_smem_opt(toks[12 + (int)nargs], &dyn_smem)))) ||
            !smem_ok ||
            gx < 1 || gx > (int64_t)UINT32_MAX || gy < 1 || gy > (int64_t)UINT32_MAX ||
            gz < 1 || gz > (int64_t)UINT32_MAX || bx < 1 || bx > (int64_t)UINT32_MAX ||
            by < 1 || by > (int64_t)UINT32_MAX || bz < 1 || bz > (int64_t)UINT32_MAX) return R_ERR("ERR_PARSE", "bad KERNEL_LAUNCH header");
        /* Zeroed so a kernel can never observe stale stack bytes as arguments. */
        AlienArg kargs[RT_MAX_KERNEL_ARGS];
        int kslots[RT_MAX_KERNEL_ARGS];
        memset(kargs, 0, sizeof(kargs));
        memset(kslots, 0, sizeof(kslots));
        char errcode[64] = {0}, errbuf[256] = {0};
        for (int i = 0; i < (int)nargs; ++i) {
            if (!parse_kernel_arg(st, toks[12 + i], false, NULL, 0, &kargs[i], &kslots[i],
                                  E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_PARSE", errbuf);
        }
        uint32_t eflag = 0;
        RtSlot *kptrs[RT_MAX_KERNEL_ARGS];
        rt_kernel_slot_ptrs(st, (int)nargs, kslots, kptrs);
        if (!rt_kernel_launch(st, (int)kid, (uint32_t)gx, (uint32_t)gy, (uint32_t)gz,
                              (uint32_t)bx, (uint32_t)by, (uint32_t)bz, dyn_smem, chk != 0,
                              !st->cu.is_capturing, false, (int)nargs, kargs, kptrs, &eflag, NULL, E_BUF)) return R_ERR(st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_INTERNAL"), errbuf);
        char payload[32];
        snprintf(payload, sizeof(payload), "%u", eflag);
        send_ok(fd, req_id, payload);
        return true;
    }
    return false;
#undef V_IS
#undef R_ERR
#undef E_BUF
}

/* Out-of-line PLAN_* / DIST_* / TBE_* handlers so their per-branch error and reply buffers never
 * accumulate in handle_line's stack frame under GCC -O1/-O2 or Clang -O2. */
RT_NOINLINE static bool rt_handle_plan_dist_tbe_verbs(RtState *st, int fd, uint64_t req_id,
                                                      const char *verb, char **toks, int ntoks) {
#define E_BUF errcode, errbuf, sizeof(errbuf)
#define R_ERR(c, m) rt_ret_err(fd, req_id, (c), (m))
#define V_IS(s) (strcmp(verb, (s)) == 0)
    if (V_IS("BATCH_RUN")) {
        uint64_t blob_id = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &blob_id)) return R_ERR("ERR_PARSE", "BATCH_RUN expects blob_id");
        handle_batch_run(st, fd, req_id, blob_id);
        return true;
    }
    if (V_IS("PLAN_CREATE")) {
        uint64_t blob_id = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &blob_id)) return R_ERR("ERR_PARSE", "PLAN_CREATE expects blob_id");
        RtBlob *b = rt_blob_find(st, blob_id);
        if (!b) return R_ERR("ERR_INVALID_ARG", "unknown plan blob_id");
        uint8_t *raw = NULL;
        size_t raw_len = 0;
        bool ok = rt_read_file_all(st->dir_fd, b->name, &raw, &raw_len);
        rt_blob_unlink(st, b);
        if (!ok || !raw || raw_len == 0) {
            free(raw);
            send_err(fd, req_id, 0, "ERR_IO", "failed to read plan blob");
            return true;
        }
        int plan_id = 0, failed_at = 0;
        char errcode[64] = {0}, errbuf[256] = {0};
        bool created = rt_plan_create_buf(st, (char *)raw, raw_len, &plan_id, &failed_at, E_BUF);
        free(raw);
        if (!created) {
            send_err(fd, req_id, failed_at, errcode[0] ? errcode : "ERR_PARSE", errbuf);
            return true;
        }
        char payload[32];
        snprintf(payload, sizeof(payload), "%d", plan_id);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("PLAN_FREE")) {
        int plan_id = 0;
        RtCompiledPlan *pl = NULL;
        if (ntoks != 4 || !rt_parse_int(toks[3], &plan_id) || !(pl = rt_plan_lookup(st, plan_id))) return R_ERR("ERR_INVALID_ARG", "unknown plan_id");
        if ((st->cu.is_capturing || st->cu.capture_stuck) && rt_plan_holds_cuda(pl)) {
            /* Releasing the plan's own CUDA Graph resources would free or destroy them mid-capture. */
            send_err(fd, req_id, 0, "ERR_CAPTURE",
                     "PLAN_FREE of a plan that owns a CUDA Graph is not allowed during CUDA Graph capture");
            return true;
        }
        st->plans[plan_id & (RT_MAX_PLANS - 1)] = NULL;
        st->plan_mmap[plan_id & (RT_MAX_PLANS - 1)].plan_id = 0;
        /* CR9-W3: a failed join of an async replay quarantines the plan's device memory. */
        if (!rt_plan_free_with_cg(st, pl)) {
            send_err(fd, req_id, 0, "ERR_SESSION_POISONED", "session poisoned; plan CUDA Graph storage quarantined");
            return true;
        }
        send_ok(fd, req_id, NULL);
        return true;
    }
    /* CR11-W5: PLAN_CG_PATCH, CU_POOL_TRIM, CU_POOL_CAP, CU_POOL_STATS. */
    if (rt_handle_cg_pool_verbs(st, fd, req_id, verb, toks, ntoks)) return true;
    if (V_IS("PLAN_INFO")) {
        int plan_id = 0; RtCompiledPlan *pl = NULL;
        if (ntoks != 4 || !rt_parse_int(toks[3], &plan_id) || !(pl = rt_plan_lookup(st, plan_id))) return R_ERR("ERR_INVALID_ARG", "unknown plan_id");
        char payload[1024]; rt_plan_info_payload(pl, payload, sizeof(payload));
        send_ok(fd, req_id, payload); return true;
    }
    if (V_IS("DIST_ALL_TO_ALL")) {
        if (ntoks != 6) return R_ERR("ERR_PARSE", "DIST_ALL_TO_ALL expects 3 args");
        int pg_id = 0;
        int64_t seq_num = 0;
        uint64_t in_h = 0, out_h = 0;
        if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq_num) ||
            !rt_parse_u64(toks[5], &in_h)) return R_ERR("ERR_PARSE", "bad DIST_ALL_TO_ALL args");
        if (rt_handle_is_mmap(st, in_h)) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_dist_all_to_all(st, pg_id, seq_num, in_h, &out_h, E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[64];
        snprintf(payload, sizeof(payload), "%" PRIu64, out_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("DIST_INIT")) {
        if (ntoks != 11) return R_ERR("ERR_PARSE", "DIST_INIT expects 8 args");
        int pg_id = 0, rank = 0, world_size = 0, master_port = 0, timeout_ms = 0;
        if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &rank) ||
            !rt_parse_int(toks[5], &world_size) || !rt_parse_int(toks[8], &master_port) ||
            !rt_parse_int(toks[10], &timeout_ms)) return R_ERR("ERR_PARSE", "bad DIST_INIT integer args");
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_dist_init(st, pg_id, rank, world_size, toks[6], toks[7],
                          master_port, toks[9], timeout_ms,
                          E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[32];
        snprintf(payload, sizeof(payload), "%d", pg_id);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("DIST_ALLREDUCE_SLICE")) {
        /* DIST_ALLREDUCE_SLICE pg seq op in_h into_h elem_off numel */
        if (ntoks != 10) return R_ERR("ERR_PARSE", "DIST_ALLREDUCE_SLICE expects 7 args");
        int pg_id = 0;
        int64_t seq_num = 0, elem_off = 0, numel = 0;
        uint64_t in_h = 0, into_h = 0;
        if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq_num) ||
            !rt_parse_u64(toks[6], &in_h) || !rt_parse_u64(toks[7], &into_h) ||
            !rt_parse_i64(toks[8], &elem_off) || !rt_parse_i64(toks[9], &numel) ||
            elem_off < 0 || numel < 0) return R_ERR("ERR_PARSE", "bad DIST_ALLREDUCE_SLICE args");
        if (rt_handle_is_mmap(st, in_h) || rt_handle_is_mmap(st, into_h)) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
        char errcode[64] = {0}, errbuf[256] = {0};
        RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, into_h);
        if (!in || !out || !in->is_cuda || !out->is_cuda || !in->dev_ptr || !out->dev_ptr ||
            in->dtype != out->dtype ||
            elem_off > in->numel || numel > in->numel - elem_off ||
            elem_off > out->numel || numel > out->numel - elem_off) return R_ERR("ERR_INVALID_ARG", "invalid DIST_ALLREDUCE_SLICE slots or range");
        int red_op = strcmp(toks[5], "sum") == 0 ? 0 : (strcmp(toks[5], "mean") == 0 ? 1 : (strcmp(toks[5], "max") == 0 ? 2 : -1));
        if (red_op < 0) return R_ERR("ERR_INVALID_ARG", "unsupported DIST_ALLREDUCE_SLICE op");
        size_t es = rt_dtype_size(in->dtype);
        uint64_t off_bytes = 0, slice_bytes = 0;
        if (es == 0 || __builtin_mul_overflow((uint64_t)elem_off, (uint64_t)es, &off_bytes) ||
            __builtin_mul_overflow((uint64_t)numel, (uint64_t)es, &slice_bytes) ||
            (uint64_t)in->dev_ptr > UINT64_MAX - off_bytes ||
            (uint64_t)out->dev_ptr > UINT64_MAX - off_bytes) return R_ERR("ERR_INVALID_ARG", "DIST_ALLREDUCE_SLICE byte range overflow");
        CUdeviceptr ip = in->dev_ptr + (CUdeviceptr)off_bytes;
        CUdeviceptr op = out->dev_ptr + (CUdeviceptr)off_bytes;
        if (slice_bytes > 0 && ip != op &&
            ((ip <= op) ? ((uint64_t)(op - ip) < slice_bytes) : ((uint64_t)(ip - op) < slice_bytes))) return R_ERR("ERR_INVALID_ARG", "DIST_ALLREDUCE_SLICE: partially overlapping slices");
        if (st->cu.is_capturing) {
            if (!rt_dist_graph_capture_allreduce_ptr(st, pg_id, seq_num, red_op, ip, op, numel, in->dtype,
                                                     E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        } else {
            RtDistGroup *pg = rt_dist_get_group(pg_id, E_BUF);
            ncclDataType_t ndt = ncclFloat32;
            if (!pg || !pg->is_nccl || !pg->nccl_comm || !rt_dtype_to_nccl(in->dtype, &ndt)) {
                send_err(fd, req_id, 0, errcode[0] ? errcode : "ERR_INVALID_ARG",
                         errbuf[0] ? errbuf : "DIST_ALLREDUCE_SLICE requires an active NCCL group and valid dtype");
                return true;
            }
            ncclRedOp_t nop = (red_op == 0) ? ncclSum : (red_op == 1 ? ncclAvg : ncclMax);
            DistPreflight npf = { pg_id, 1, seq_num, numel, (int32_t)in->dtype, red_op };
            if (!dist_nccl_preflight(st, pg, &npf, true, NULL, E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_DIST_NCCL", errbuf);
            if (numel > 0 && g_nccl.ncclAllReduce((const void *)(uintptr_t)ip, (void *)(uintptr_t)op,
                                                  (size_t)numel, ndt, nop, pg->nccl_comm, st->cu.stream) != ncclSuccess) {
                rt_nccl_abort_comm(pg);
                send_err(fd, req_id, 0, "ERR_DIST_NCCL", "DIST_ALLREDUCE_SLICE ncclAllReduce failed");
                return true;
            }
            if (!dist_nccl_wait(st, pg, "ncclAllReduce", E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_DIST_NCCL", errbuf);
        }
        char payload[64];
        snprintf(payload, sizeof(payload), "%" PRIu64, into_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("DIST_ALLREDUCE")) {
        if (ntoks != 7 && ntoks != 8) return R_ERR("ERR_PARSE", "DIST_ALLREDUCE expects 4 or 5 args");
        int pg_id = 0;
        int64_t seq_num = 0;
        uint64_t in_h = 0, into_h = 0, out_h = 0;
        if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq_num) ||
            !rt_parse_u64(toks[6], &in_h) || (ntoks == 8 && !rt_parse_u64(toks[7], &into_h))) return R_ERR("ERR_PARSE", "bad DIST_ALLREDUCE args");
        if (rt_handle_is_mmap(st, in_h) || (into_h && rt_handle_is_mmap(st, into_h))) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_dist_allreduce_into(st, pg_id, seq_num, toks[5], in_h, into_h, &out_h,
                                    E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[64];
        snprintf(payload, sizeof(payload), "%" PRIu64, out_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("DIST_ALLGATHER")) {
        if (ntoks != 6 && ntoks != 7) return R_ERR("ERR_PARSE", "DIST_ALLGATHER expects 3 or 4 args");
        int pg_id = 0;
        int64_t seq_num = 0;
        uint64_t in_h = 0, into_h = 0, out_h = 0;
        if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq_num) ||
            !rt_parse_u64(toks[5], &in_h) || (ntoks == 7 && !rt_parse_u64(toks[6], &into_h))) return R_ERR("ERR_PARSE", "bad DIST_ALLGATHER args");
        if (rt_handle_is_mmap(st, in_h) || (into_h && rt_handle_is_mmap(st, into_h))) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_dist_allgather_into(st, pg_id, seq_num, in_h, into_h, &out_h,
                                    E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[64];
        snprintf(payload, sizeof(payload), "%" PRIu64, out_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("DIST_REDUCESCATTER")) {
        if (ntoks != 7 && ntoks != 8) return R_ERR("ERR_PARSE", "DIST_REDUCESCATTER expects 4 or 5 args");
        int pg_id = 0;
        int64_t seq_num = 0;
        uint64_t in_h = 0, into_h = 0, out_h = 0;
        if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq_num) ||
            !rt_parse_u64(toks[6], &in_h) || (ntoks == 8 && !rt_parse_u64(toks[7], &into_h))) return R_ERR("ERR_PARSE", "bad DIST_REDUCESCATTER args");
        if (rt_handle_is_mmap(st, in_h) || (into_h && rt_handle_is_mmap(st, into_h))) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_dist_reducescatter_into(st, pg_id, seq_num, toks[5], in_h, into_h, &out_h,
                                        E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[64];
        snprintf(payload, sizeof(payload), "%" PRIu64, out_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("DIST_BROADCAST")) {
        if (ntoks != 7 && ntoks != 8) return R_ERR("ERR_PARSE", "DIST_BROADCAST expects 4 or 5 args");
        int pg_id = 0, src_rank = 0;
        int64_t seq_num = 0;
        uint64_t in_h = 0, into_h = 0, out_h = 0;
        if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq_num) ||
            !rt_parse_int(toks[5], &src_rank) || !rt_parse_u64(toks[6], &in_h) ||
            (ntoks == 8 && !rt_parse_u64(toks[7], &into_h))) return R_ERR("ERR_PARSE", "bad DIST_BROADCAST args");
        if (rt_handle_is_mmap(st, in_h) || (into_h && rt_handle_is_mmap(st, into_h))) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_dist_broadcast_into(st, pg_id, seq_num, src_rank, in_h, into_h, &out_h,
                                    E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[64];
        snprintf(payload, sizeof(payload), "%" PRIu64, out_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("DIST_BARRIER")) {
        if (ntoks != 5) return R_ERR("ERR_PARSE", "DIST_BARRIER expects 2 args");
        int pg_id = 0;
        int64_t seq_num = 0;
        if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq_num)) return R_ERR("ERR_PARSE", "bad DIST_BARRIER args");
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_dist_barrier(st, pg_id, seq_num, E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        send_ok(fd, req_id, NULL);
        return true;
    }
    if (V_IS("DIST_DESTROY")) {
        if (ntoks != 4) return R_ERR("ERR_PARSE", "DIST_DESTROY expects 1 arg");
        int pg_id = 0;
        if (!rt_parse_int(toks[3], &pg_id)) return R_ERR("ERR_PARSE", "bad DIST_DESTROY args");
        char errcode[64] = {0}, errbuf[256] = {0};
        if (st->llama3_model && st->llama3_model->pg_id == pg_id) return R_ERR("ERR_INVALID_ARG", "close the Llama-3 model before destroying its group");
        if (!dist_reject_capture(st, E_BUF)) rt_cuda_streams_sync_comm(st);
        if (!rt_dist_destroy(st, pg_id, E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        send_ok(fd, req_id, NULL);
        return true;
    }
    if (V_IS("TBE_BWD_ADAGRAD") && ntoks == 25 && !st->is_cuda) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0, ht_cap = 0, max_active = 0;
        float lr = 0.0f, eps = 0.0f;
        if (!rt_parse_int(toks[15], &B) || !rt_parse_int(toks[16], &T) || !rt_parse_int(toks[17], &D) ||
            !rt_parse_int(toks[18], &out_F) || !rt_parse_int(toks[19], &out_f_off) || !rt_parse_int(toks[20], &mode_mean) ||
            !rt_parse_int(toks[21], &ht_cap) || !rt_parse_int(toks[22], &max_active) ||
            !rt_ext_parse_f32(toks[23], &lr) || !rt_ext_parse_f32(toks[24], &eps)) return R_ERR("ERR_PARSE", "TBE_BWD_ADAGRAD expects 22 args");
        send_err(fd, req_id, 0, "ERR_INVALID_ARG", "CUDA TBE_BWD_ADAGRAD requires CUDA backend");
        return true;
    }
    if (V_IS("TBE_BWD_ADAGRAD") && ntoks != 25) {
        if (ntoks != 18) return R_ERR("ERR_PARSE", "TBE_BWD_ADAGRAD expects 15 args");
        uint64_t hw = 0, ha = 0, hd = 0, hro = 0, hi = 0, hbo = 0, hpsw = 0;
        RtSlot *spsw = NULL;
        int64_t B = 0, T = 0, D = 0, mode = 0, in_place = 0;
        AlienArg lr_a, eps_a, wd_a;
        if (!parse_opt_handle(toks[3], &hw) || !parse_opt_handle(toks[4], &ha) ||
            !parse_opt_handle(toks[5], &hd) || !parse_opt_handle(toks[6], &hro) ||
            !parse_opt_handle(toks[7], &hi) || !parse_opt_handle(toks[8], &hbo)) return R_ERR("ERR_PARSE", "bad TBE_BWD_ADAGRAD handle args");
        if (strcmp(toks[9], "none") != 0) {
            if (!parse_opt_handle(toks[9], &hpsw)) return R_ERR("ERR_PARSE", "bad TBE_BWD_ADAGRAD psw handle");
            spsw = rt_lookup_handle(st, hpsw);
            if (!spsw) return R_ERR("ERR_STALE_HANDLE", "stale TBE_BWD_ADAGRAD psw handle");
        }
        if (!rt_parse_i64(toks[10], &B) || !rt_parse_i64(toks[11], &T) || !rt_parse_i64(toks[12], &D) ||
            !rt_parse_scalar_val(DT_F64, toks[13], &lr_a) ||
            !rt_parse_scalar_val(DT_F64, toks[14], &eps_a) ||
            !rt_parse_scalar_val(DT_F64, toks[15], &wd_a) ||
            !rt_parse_i64(toks[16], &mode) || !rt_parse_i64(toks[17], &in_place) ||
            (mode != 0 && mode != 1) || (in_place != 0 && in_place != 1)) return R_ERR("ERR_PARSE", "bad TBE_BWD_ADAGRAD scalar args");
        RtSlot *sw = rt_lookup_handle(st, hw);
        RtSlot *sa = rt_lookup_handle(st, ha);
        RtSlot *sd = rt_lookup_handle(st, hd);
        if (!sw || !sa || !sd) return R_ERR("ERR_STALE_HANDLE", "stale TBE_BWD_ADAGRAD handle");
        uint64_t out_w_h = hw, out_acc_h = ha;
        int64_t active_rows = 0;
        char errcode[64] = {0}, errbuf[256] = {0};
        /* CR2-W3 begin */
        if (st->is_cuda) {
            if (!rt_cuda_tbe_bwd_direct(st, sw, sa, sd, rt_lookup_handle(st, hro), rt_lookup_handle(st, hi),
                                        rt_lookup_handle(st, hbo), spsw, B, T, D,
                                        lr_a.val.f64, eps_a.val.f64, wd_a.val.f64, (int)mode, in_place != 0, 0,
                                        &out_w_h, &out_acc_h, E_BUF)) return R_ERR(st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_INTERNAL"), errbuf);
            char payload[128];
            snprintf(payload, sizeof(payload), "%" PRIu64 " %" PRIu64, out_w_h, out_acc_h);
            send_ok(fd, req_id, payload);
            return true;
        }
        /* CR2-W3 end */
        if (!rt_op_tbe_bwd_adagrad_core(st, sw, sa, sd,
                                        rt_lookup_handle(st, hro), rt_lookup_handle(st, hi),
                                        rt_lookup_handle(st, hbo), spsw,
                                        B, T, D, lr_a.val.f64, eps_a.val.f64, wd_a.val.f64,
                                        (int)mode, in_place != 0,
                                        &out_w_h, &out_acc_h, &active_rows,
                                        E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[128];
        snprintf(payload, sizeof(payload), "%" PRIu64 " %" PRIu64, out_w_h, out_acc_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    /* CR1-W2 begin */
    if (V_IS("TBE_BWD_ADAGRAD_SR")) {
        if (ntoks != 21) return R_ERR("ERR_PARSE", "TBE_BWD_ADAGRAD_SR expects 18 args");
        uint64_t hw = 0, ha = 0, hd = 0, hro = 0, hi = 0, hbo = 0, hpsw = 0;
        RtSlot *spsw = NULL;
        int64_t B = 0, T = 0, D = 0, mode = 0, in_place = 0, sr_mode = 0;
        uint64_t sr_seed = 0, sr_step = 0;
        AlienArg lr_a, eps_a, wd_a;
        if (!parse_opt_handle(toks[3], &hw) || !parse_opt_handle(toks[4], &ha) ||
            !parse_opt_handle(toks[5], &hd) || !parse_opt_handle(toks[6], &hro) ||
            !parse_opt_handle(toks[7], &hi) || !parse_opt_handle(toks[8], &hbo)) return R_ERR("ERR_PARSE", "bad TBE_BWD_ADAGRAD_SR handle args");
        if (strcmp(toks[9], "none") != 0) {
            if (!parse_opt_handle(toks[9], &hpsw)) return R_ERR("ERR_PARSE", "bad TBE_BWD_ADAGRAD_SR psw handle");
            spsw = rt_lookup_handle(st, hpsw);
            if (!spsw) return R_ERR("ERR_STALE_HANDLE", "stale TBE_BWD_ADAGRAD_SR psw handle");
        }
        if (!rt_parse_i64(toks[10], &B) || !rt_parse_i64(toks[11], &T) || !rt_parse_i64(toks[12], &D) ||
            !rt_parse_scalar_val(DT_F64, toks[13], &lr_a) ||
            !rt_parse_scalar_val(DT_F64, toks[14], &eps_a) ||
            !rt_parse_scalar_val(DT_F64, toks[15], &wd_a) ||
            !rt_parse_i64(toks[16], &mode) || !rt_parse_i64(toks[17], &in_place) ||
            !rt_parse_i64(toks[18], &sr_mode) ||
            !rt_parse_u64(toks[19], &sr_seed) || !rt_parse_u64(toks[20], &sr_step) ||
            (mode != 0 && mode != 1) || (in_place != 0 && in_place != 1) ||
            (sr_mode != 0 && sr_mode != 1)) return R_ERR("ERR_PARSE", "bad TBE_BWD_ADAGRAD_SR scalar args");
        RtSlot *sw = rt_lookup_handle(st, hw);
        RtSlot *sa = rt_lookup_handle(st, ha);
        RtSlot *sd = rt_lookup_handle(st, hd);
        if (!sw || !sa || !sd) return R_ERR("ERR_STALE_HANDLE", "stale TBE_BWD_ADAGRAD_SR handle");
        uint64_t out_w_h = hw, out_acc_h = ha;
        int64_t active_rows = 0;
        char errcode[64] = {0}, errbuf[256] = {0};
        /* CR2-W3 begin */
        if (st->is_cuda) {
            if (!rt_cuda_tbe_bwd_direct(st, sw, sa, sd, rt_lookup_handle(st, hro), rt_lookup_handle(st, hi),
                                        rt_lookup_handle(st, hbo), spsw, B, T, D,
                                        lr_a.val.f64, eps_a.val.f64, wd_a.val.f64, (int)mode, in_place != 0,
                                        (int)sr_mode, &out_w_h, &out_acc_h, E_BUF)) return R_ERR(st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_INTERNAL"), errbuf);
            char payload[128];
            snprintf(payload, sizeof(payload), "%" PRIu64 " %" PRIu64, out_w_h, out_acc_h);
            send_ok(fd, req_id, payload);
            return true;
        }
        /* CR2-W3 end */
        if (!rt_op_tbe_bwd_adagrad_ex(st, sw, sa, sd,
                                      rt_lookup_handle(st, hro), rt_lookup_handle(st, hi),
                                      rt_lookup_handle(st, hbo), spsw,
                                      B, T, D, lr_a.val.f64, eps_a.val.f64, wd_a.val.f64,
                                      (int)mode, in_place != 0,
                                      (int)sr_mode, sr_seed, sr_step,
                                      &out_w_h, &out_acc_h, &active_rows,
                                      E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[128];
        snprintf(payload, sizeof(payload), "%" PRIu64 " %" PRIu64, out_w_h, out_acc_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    /* CR1-W2 end */
    if (V_IS("TBE_QUANT_PACK")) {
        if (ntoks != 7) return R_ERR("ERR_PARSE", "TBE_QUANT_PACK expects 4 args");
        uint64_t hw = 0;
        int64_t rows = 0, D = 0, bits = 0;
        bool fp8 = rt_is_fp8(toks[6]);
        if (!parse_opt_handle(toks[3], &hw) || !rt_parse_i64(toks[4], &rows) || !rt_parse_i64(toks[5], &D) ||
            (!fp8 && !rt_parse_i64(toks[6], &bits))) return R_ERR("ERR_PARSE", "bad TBE_QUANT_PACK args");
        RtSlot *sw = rt_lookup_handle(st, hw);
        if (!sw) return R_ERR("ERR_STALE_HANDLE", "stale TBE_QUANT_PACK handle");
        if (fp8) bits = RT_TBE_FP8;
        else if (bits != 4 && bits != 8) return R_ERR("ERR_INVALID_ARG", "TBE_QUANT_PACK format must be 4, 8, or fp8");
        uint64_t out_q_h = 0, out_p_h = 0;
        char errcode[64] = {0}, errbuf[256] = {0};
        /* CR2-W3 begin */
        bool packed = st->is_cuda
            ? rt_cuda_op_tbe_quant_pack(st, sw, rows, D, (int)bits, &out_q_h, &out_p_h, E_BUF)
            : rt_op_tbe_quant_pack(st, sw, rows, D, (int)bits, &out_q_h, &out_p_h, E_BUF);
        /* CR2-W3 end */
        if (!packed) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[128];
        snprintf(payload, sizeof(payload), "%" PRIu64 " %" PRIu64, out_q_h, out_p_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("TBE_MMAP_OPEN")) {
        if (ntoks != 6 && ntoks != 7) return R_ERR("ERR_PARSE", "TBE_MMAP_OPEN expects 3 or 4 args: <path> <dtype> <numel> [writable=0|1]");
        RtDtype dt;
        int64_t numel = 0;
        bool writable = false;
        if (!rt_parse_dtype(toks[4], &dt) || !rt_parse_i64(toks[5], &numel)) return R_ERR("ERR_PARSE", "bad TBE_MMAP_OPEN dtype or numel");
        if (ntoks == 7) {
            if (strcmp(toks[6], "1") == 0 || strcmp(toks[6], "writable=1") == 0) {
                writable = true;
            } else if (strcmp(toks[6], "0") == 0 || strcmp(toks[6], "writable=0") == 0) {
                writable = false;
            } else return R_ERR("ERR_PARSE", "bad TBE_MMAP_OPEN writable flag");
        }
        uint64_t out_h = 0;
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_op_tbe_mmap_open(st, toks[3], dt, numel, writable, &out_h, E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        send_ok_u64(fd, req_id, out_h);
        return true;
    }
    if (V_IS("TBE_FWD") && ntoks == 14 && !st->is_cuda) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0;
        if (!rt_parse_int(toks[8], &B) || !rt_parse_int(toks[9], &T) || !rt_parse_int(toks[10], &D) ||
            !rt_parse_int(toks[11], &out_F) || !rt_parse_int(toks[12], &out_f_off) || !rt_parse_int(toks[13], &mode_mean)) return R_ERR("ERR_PARSE", "TBE_FWD expects 11 args");
        send_err(fd, req_id, 0, "ERR_INVALID_ARG", "CUDA TBE_FWD requires CUDA backend");
        return true;
    }
    return false;
#undef V_IS
#undef R_ERR
#undef E_BUF
}

static bool handle_line(RtState *st, int fd, char *line) {
#define E_BUF errcode, errbuf, sizeof(errbuf)
#define R_ERR(c, m) rt_ret_err(fd, req_id, (c), (m))
#define V_IS(s) (strcmp(verb, (s)) == 0)
    /* CR11-W5: blocks that re-entered cu_pool without a free (a released CUDA Graph's pinned pool)
     * are brought back under the idle-byte cap before the next verb. */
    if (st->cu_pool_cap_bytes && st->cu_pool_bytes > st->cu_pool_cap_bytes) rt_cu_pool_enforce_cap(st);
    char *t0 = NULL, *t1 = NULL, *t2 = NULL, *rest = NULL;
    if (!rt_parse_header3(line, &t0, &t1, &t2, &rest) || t0[0] != 'V' || t0[1] != '1' || t0[2] != '\0') {
        send_err(fd, 0, 0, "ERR_PARSE", "expected V1 <req_id> <VERB>");
        return true;
    }
    uint64_t req_id = 0;
    if (!rt_parse_u64(t1, &req_id)) {
        send_err(fd, 0, 0, "ERR_PARSE", "invalid req_id");
        return true;
    }
    const char *verb = t2;

    /* An in-process session has no SHM ring (its capture fields point at the caller's response buffer),
     * so every SHM_* verb is refused here whatever spelling of the request id reached the dispatcher. */
    if (st->is_inproc && strncmp(verb, "SHM_", 4) == 0) return R_ERR("ERR_UNSUPPORTED", "SHM transport verbs are not available in-process");
    rt_bulk_stage_guard(st, verb);
    if (st->poisoned && strcmp(verb, "SHUTDOWN") != 0) return R_ERR("ERR_SESSION_POISONED", "session is poisoned");
    if (st->cu.is_capturing && (V_IS("DOWNLOAD") || V_IS("DOWNLOAD_INLINE"))) return R_ERR("ERR_CAPTURE", RT_CGRAPH_NO_DOWNLOAD);

    if ((verb[0] == 'P' || verb[0] == 'A') && pq_dispatch(st, fd, req_id, verb, rest)) return true;
    /* Only bulk verbs enter rt_bulk_dispatch: GCC inlines its handlers into a ~20 KiB frame that DIST_* / DOWNLOAD / DELETE must not pay. */
    if ((verb[0] == 'U' || verb[0] == 'D') &&
        (strncmp(verb, "UPLOAD_MULTI", 12) == 0 || strncmp(verb, "DOWNLOAD_MULTI", 14) == 0 || strcmp(verb, "UL_RUN_DL") == 0) &&
        rt_bulk_dispatch(st, fd, req_id, verb, rest)) return true;
    if (verb[0] == 'E' && V_IS("EXT_MULTI")) {
        handle_ext_multi(st, fd, req_id, t0, t1, rest);
        return true;
    }

    /* Fast dispatch for highest-frequency verbs before generic split_ws. */
    switch (verb[0]) {
        case 'A':
            if (V_IS("ADAMW_MULTI_STEP") || V_IS("ADAMW_AMP_MULTI_STEP")) {
                RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
                if (!ds) return R_ERR("ERR_OOM", "multi-tensor AdamW scratch allocation failed");
                char **atoks = ds->line_toks;
                atoks[0] = t0; atoks[1] = t1; atoks[2] = t2;
                int nr = split_ws(rest, atoks + 3, RT_PLAN_MAX_IO + 13);
                if (nr < 0) return R_ERR("ERR_PARSE", "multi-tensor AdamW too many tokens");
                handle_adamw_multi_step(st, fd, req_id, atoks, 3 + nr, V_IS("ADAMW_AMP_MULTI_STEP"));
                return true;
            }
            break;
        case 'B':
            if (V_IS("BATCH_INLINE")) {
                handle_batch_run_buf(st, fd, req_id, rest, 0u, false, true);
                return true;
            }
            break;
        case 'P':
            if (V_IS("PING")) {
                send_ok(fd, req_id, "PONG");
                return true;
            }
            if (V_IS("PLAN_RUN") || V_IS("PLAN_PROFILE")) {
                bool is_prof = (verb[5] == 'P');
                RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
                if (!ds) return R_ERR("ERR_OOM", "plan scratch allocation failed");
                char **ptoks = ds->line_toks;
                ptoks[0] = t0; ptoks[1] = t1; ptoks[2] = t2;
                int nr = split_ws(rest, ptoks + 3, RT_PLAN_MAX_IO * 2 + 13);
                if (nr < 0) return R_ERR("ERR_PARSE", "plan command too many tokens");
                if (!rt_plan_check_mmap_allowed_ex(st, ptoks, 3 + nr, is_prof ? 5 : 6)) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
                if (is_prof) handle_plan_profile(st, fd, req_id, ptoks, 3 + nr);
                else handle_plan_run(st, fd, req_id, ptoks, 3 + nr);
                return true;
            }
            if (V_IS("PLAN_DECODE_GREEDY")) {
                RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
                if (!ds) return R_ERR("ERR_OOM", "PLAN_DECODE_GREEDY scratch allocation failed");
                char **gtoks = ds->line_toks;
                gtoks[0] = t0; gtoks[1] = t1; gtoks[2] = t2;
                int nr = split_ws(rest, gtoks + 3, RT_PLAN_MAX_IO * 2 + 13);
                if (nr < 0) return R_ERR("ERR_PARSE", "PLAN_DECODE_GREEDY too many tokens");
                rt_qd_plan_decode_greedy(st, fd, req_id, gtoks, 3 + nr);
                return true;
            }
            if (V_IS("PLAN_CREATE_INLINE")) {
                size_t rlen = strlen(rest);
                for (size_t i = 0; i < rlen; ++i) {
                    if (rest[i] == ';') rest[i] = '\n';
                }
                int plan_id = 0, failed_at = 0;
                char errcode[64] = {0}, errbuf[256] = {0};
                if (!rt_plan_create_buf(st, rest, rlen, &plan_id, &failed_at, E_BUF)) {
                    send_err(fd, req_id, failed_at, errcode[0] ? errcode : "ERR_PARSE", errbuf);
                    return true;
                }
                send_ok_u64(fd, req_id, (uint64_t)plan_id);
                return true;
            }
            break;
        case 'F':
            if (V_IS("FREE")) {
                char *ftoks[2];
                uint64_t h = 0;
                if (split_ws(rest, ftoks, 2) != 1 || !rt_parse_u64(ftoks[0], &h)) return R_ERR("ERR_PARSE", "FREE expects 1 handle");
                if (rt_dyn_emb_try_free(st, h)) {
                    send_ok(fd, req_id, NULL);
                    return true;
                }
                RtSlot *fs = rt_lookup_any(st, h);
                if (!fs) return R_ERR("ERR_STALE_HANDLE", "stale handle");
                if (fs->is_cuda && st->cu.async_dma_pending && rt_cuda_async_dma_capture_state(st) > 0) {
                    send_err(fd, req_id, 0, "ERR_CAPTURE",
                             "FREE cannot drain pending async DMA while stream capture is active");
                    return true;
                }
                rt_free_slot_idx(st, rt_handle_slot(h));
                if (st->poisoned) return R_ERR("ERR_SESSION_POISONED", "cuStreamSynchronize failed during free");
                send_ok(fd, req_id, NULL);
                return true;
            }
            break;
        case 'S':
            if (V_IS("SLOT_INFO")) {
                /* Host-side O(1) slot metadata query (zero GPU sync, safe during CUDA Graph capture).
                 * Accepts 1..16 handles and returns space-separated "<dtype>:<numel>" pairs. */
                char *stoks[17];
                int n = split_ws(rest, stoks, 17);
                if (n < 1 || n > 16) return R_ERR("ERR_PARSE", "SLOT_INFO expects 1..16 handles");
                char out[512];
                size_t pos = 0;
                out[0] = '\0';
                for (int i = 0; i < n; ++i) {
                    uint64_t h = 0;
                    if (!rt_parse_u64(stoks[i], &h)) return R_ERR("ERR_PARSE", "SLOT_INFO: bad handle");
                    RtSlot *sl = rt_lookup_any(st, h);
                    if (!sl) return R_ERR("ERR_STALE_HANDLE", "SLOT_INFO: stale handle");
                    int w = snprintf(out + pos, sizeof(out) - pos, "%s%s:%" PRId64,
                                     i ? " " : "", rt_dtype_name(sl->dtype), sl->numel);
                    if (w < 0 || (size_t)w >= sizeof(out) - pos) return R_ERR("ERR_INTERNAL", "SLOT_INFO: reply overflow");
                    pos += (size_t)w;
                }
                send_ok(fd, req_id, out);
                return true;
            }
            if (V_IS("SYNC")) {
                if (st->is_cuda && !st->cu.is_capturing) {
                    char c_ec[64] = {0}, c_eb[256] = {0};
                    if (!rt_dist_sync_comm_streams(st, true, false, c_ec, c_eb, sizeof(c_eb))) return R_ERR(c_ec[0] ? c_ec : "ERR_DIST_TIMEOUT", c_eb);
                }
                if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
                    send_err(fd, req_id, 0,
                             st->poisoned ? "ERR_SESSION_POISONED" : "ERR_INVALID_ARG",
                             st->poisoned ? "cuStreamSynchronize failed"
                                          : "SYNC is not allowed during CUDA Graph capture");
                    return true;
                }
                if (st->is_cuda) {
                    char p_ec[64] = {0}, p_eb[256] = {0};
                    rt_p2p_ar_on_stream_sync(st->cu.stream);
                    if (!rt_p2p_ar_check_poison(st, p_ec, p_eb, sizeof(p_eb))) return R_ERR(p_ec, p_eb);
                    if (!rt_dma_sync_all(st)) {
                        send_err(fd, req_id, 0,
                                 st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                                 "SYNC: SHM DMA channel fault or CUDA stream error");
                        return true;
                    }
                }
                if (!rt_mtl_sync(st)) return R_ERR("ERR_METAL", rt_metal_last_error(st->metal));
                send_ok(fd, req_id, NULL);
                return true;
            }
            if (V_IS("SHUTDOWN")) {
                send_ok_raw(fd, req_id, "BYE");
                return false;
            }
            break;
        case 'E':
            if (V_IS("EPOCH_PUSH")) {
                st->epoch_depth++;
                send_ok_u64(fd, req_id, (uint64_t)st->epoch_depth);
                return true;
            }
            break;
        default:
            break;
    }

    if (verb[0] == 'D' && V_IS("DIST_ALL_TO_ALL_V")) {
        /* V1 <req_id> DIST_ALL_TO_ALL_V <pg_id> <seq_num> <in_h> <W> [send_splits...] [recv_splits...] */
        RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
        if (!ds) return R_ERR("ERR_OOM", "DIST_ALL_TO_ALL_V scratch allocation failed");
        char **dtoks = ds->dist_toks;
        int nr = split_ws(rest, dtoks, RT_DIST_MAX_WORLD * 2 + 16);
        int pg_id = 0, W = 0;
        int64_t seq_num = 0;
        uint64_t in_h = 0, out_h = 0;
        if (nr < 4 || !rt_parse_int(dtoks[0], &pg_id) || !rt_parse_i64(dtoks[1], &seq_num) ||
            !rt_parse_u64(dtoks[2], &in_h) || !rt_parse_int(dtoks[3], &W) ||
            W <= 0 || W > RT_DIST_MAX_WORLD || nr != 4 + 2 * W) return R_ERR("ERR_PARSE", "bad DIST_ALL_TO_ALL_V args");
        int64_t *ss = ds->dist_ss, *rs = ds->dist_rs;
        memset(ss, 0, (size_t)W * sizeof(int64_t));
        memset(rs, 0, (size_t)W * sizeof(int64_t));
        for (int i = 0; i < W; ++i) {
            if (!rt_parse_i64(dtoks[4 + i], &ss[i]) || !rt_parse_i64(dtoks[4 + W + i], &rs[i])) return R_ERR("ERR_PARSE", "bad DIST_ALL_TO_ALL_V split integer");
        }
        char errcode[64] = {0}, errbuf[256] = {0};
        RtDistGroup *pg = rt_dist_get_group(pg_id, E_BUF);
        if (!pg) return R_ERR(errcode[0] ? errcode : "ERR_INVALID_ARG", errbuf);
        if (W != pg->world_size) return R_ERR("ERR_INVALID_ARG", "DIST_ALL_TO_ALL_V split count does not match world_size");
        if (rt_handle_is_mmap(st, in_h)) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
        if (!rt_dist_all_to_all_v(st, pg_id, seq_num, in_h, W, ss, rs, &out_h, E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        send_ok_u64(fd, req_id, out_h);
        return true;
    }

    if (verb[0] == 'D' && V_IS("DIST_ALLTOALLV_QUANT")) {
        /* V1 <req_id> DIST_ALLTOALLV_QUANT <pg_id> <seq_num> <in_h> <quant_dtype> <row_dim> <W> [send_splits...] [recv_splits...] */
        RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
        if (!ds) return R_ERR("ERR_OOM", "DIST_ALLTOALLV_QUANT scratch allocation failed");
        char **dtoks = ds->dist_toks;
        int nr = split_ws(rest, dtoks, RT_DIST_MAX_WORLD * 2 + 16);
        int pg_id = 0, W = 0, qmode = -1;
        int64_t seq_num = 0, row_dim = 0;
        uint64_t in_h = 0, out_h = 0, wire_bytes = 0;
        if (nr < 6 || !rt_parse_int(dtoks[0], &pg_id) || !rt_parse_i64(dtoks[1], &seq_num) ||
            !rt_parse_u64(dtoks[2], &in_h) || !rt_dist_parse_qmode(dtoks[3], &qmode) ||
            !rt_parse_i64(dtoks[4], &row_dim) || !rt_parse_int(dtoks[5], &W) ||
            W <= 0 || W > RT_DIST_MAX_WORLD || nr != 6 + 2 * W) return R_ERR("ERR_PARSE", "bad DIST_ALLTOALLV_QUANT args");
        int64_t *ss = ds->dist_ss, *rs = ds->dist_rs;
        memset(ss, 0, (size_t)W * sizeof(int64_t));
        memset(rs, 0, (size_t)W * sizeof(int64_t));
        for (int i = 0; i < W; ++i) {
            if (!rt_parse_i64(dtoks[6 + i], &ss[i]) || !rt_parse_i64(dtoks[6 + W + i], &rs[i])) return R_ERR("ERR_PARSE", "bad DIST_ALLTOALLV_QUANT split integer");
        }
        char errcode[64] = {0}, errbuf[256] = {0};
        RtDistGroup *pg = rt_dist_get_group(pg_id, E_BUF);
        if (!pg) return R_ERR(errcode[0] ? errcode : "ERR_INVALID_ARG", errbuf);
        if (W != pg->world_size) return R_ERR("ERR_INVALID_ARG", "DIST_ALLTOALLV_QUANT split count does not match world_size");
        if (rt_handle_is_mmap(st, in_h)) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
        if (!rt_dist_all_to_all_v_quant(st, pg_id, seq_num, in_h, qmode, row_dim,
                                        W, ss, rs, &out_h, &wire_bytes,
                                        E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[128];
        snprintf(payload, sizeof(payload), "%" PRIu64 " %" PRIu64, out_h, wire_bytes);
        send_ok(fd, req_id, payload);
        return true;
    }

    if (verb[0] == 'E' && V_IS("EPOCH_POP")) {
        if (st->epoch_depth <= 0) return R_ERR("ERR_INVALID_ARG", "epoch_depth already 0");
        char *p_ep = rest;
        while (*p_ep == ' ' || *p_ep == '\t') p_ep++;
        if (!*p_ep) return R_ERR("ERR_PARSE", "bad EPOCH_POP args");
        char *cnt_tok = p_ep;
        while (*p_ep && *p_ep != ' ' && *p_ep != '\t') p_ep++;
        if (*p_ep) *p_ep++ = '\0';
        uint64_t nkeep = 0;
        if (!rt_parse_u64(cnt_tok, &nkeep) || nkeep > (uint64_t)RT_MAX_SLOTS) return R_ERR("ERR_PARSE", "bad EPOCH_POP args");
        uint64_t stack_keep[64];
        uint64_t *keep_h = NULL;
        bool free_keep = false;
        if (nkeep > 0) {
            if (nkeep <= 64u) {
                keep_h = stack_keep;
            } else {
                keep_h = (uint64_t *)malloc((size_t)nkeep * sizeof(uint64_t));
                if (!keep_h) return R_ERR("ERR_OOM", "OOM allocating EPOCH_POP keep list");
                free_keep = true;
            }
        }
        uint64_t parsed = 0;
        while (*p_ep) {
            while (*p_ep == ' ' || *p_ep == '\t') p_ep++;
            if (!*p_ep) break;
            char *htok = p_ep;
            while (*p_ep && *p_ep != ' ' && *p_ep != '\t') p_ep++;
            if (*p_ep) *p_ep++ = '\0';
            if (parsed >= nkeep) {
                if (free_keep) free(keep_h);
                send_err(fd, req_id, 0, "ERR_PARSE", "bad EPOCH_POP args");
                return true;
            }
            if (!rt_parse_u64(htok, &keep_h[parsed]) ||
                (!rt_lookup_any(st, keep_h[parsed]) && !rt_dyn_emb_is_valid(st, keep_h[parsed]))) {
                if (free_keep) free(keep_h);
                send_err(fd, req_id, 0, "ERR_STALE_HANDLE", "invalid keep handle");
                return true;
            }
            parsed++;
        }
        if (parsed != nkeep) {
            if (free_keep) free(keep_h);
            send_err(fd, req_id, 0, "ERR_PARSE", "bad EPOCH_POP args");
            return true;
        }
        int cur_epoch = st->epoch_depth;
        if (st->cu.async_dma_pending && rt_cuda_async_dma_capture_state(st) > 0) {
            uint8_t *kept_bits = (uint8_t *)calloc((size_t)(st->last_new_slot + 1), 1u);
            bool has_cuda_to_free = false;
            if (!kept_bits) {
                has_cuda_to_free = true; /* fail closed on OOM */
            } else {
                for (uint64_t k = 0; k < nkeep; ++k) {
                    RtSlot *ks = rt_lookup_any(st, keep_h[k]);
                    if (ks) {
                        int idx = (int)(ks - st->slots);
                        if (idx > 0 && idx <= st->last_new_slot) kept_bits[idx] = 1u;
                    }
                }
                for (int i = 1; i <= st->last_new_slot; ++i) {
                    if (st->slots[i].in_use && st->slots[i].is_cuda &&
                        st->slots[i].epoch >= cur_epoch && !kept_bits[i]) {
                        has_cuda_to_free = true;
                        break;
                    }
                }
                free(kept_bits);
            }
            if (has_cuda_to_free) {
                if (free_keep) free(keep_h);
                send_err(fd, req_id, 0, "ERR_CAPTURE",
                         "EPOCH_POP cannot drain pending async DMA while stream capture is active");
                return true;
            }
        }
        st->epoch_depth--;
        for (uint64_t i = 0; i < nkeep; ++i) {
            RtSlot *s = rt_lookup_any(st, keep_h[i]);
            if (s && s->epoch == cur_epoch) s->epoch = st->epoch_depth;
            else rt_dyn_emb_epoch_promote(st, keep_h[i], cur_epoch);
        }
        if (free_keep) free(keep_h);
        int freed = 0;
        for (int i = 1; i <= st->last_new_slot; ++i) {
            if (st->slots[i].in_use && st->slots[i].epoch >= cur_epoch) {
                rt_free_slot_idx(st, i);
                freed++;
            }
        }
        freed += rt_dyn_emb_epoch_sweep(st, cur_epoch);
        if (st->poisoned) return R_ERR("ERR_SESSION_POISONED", "cuStreamSynchronize failed during epoch_pop");
        send_ok_u64(fd, req_id, (uint64_t)freed);
        return true;
    }

    char *toks[256];
    toks[0] = t0;
    toks[1] = t1;
    toks[2] = t2;
    int nr = split_ws(rest, toks + 3, 253);
    if (nr < 0) return R_ERR("ERR_PARSE", "too many command tokens");
    int ntoks = 3 + nr;
    if (rt_mtl_handle_line(st, fd, req_id, verb, toks, ntoks)) return true;

    /* Fast path for standalone compute verbs (GEMM, QGEMM, EW_*, PAGED_ATTN, etc.). */
    if (is_compute_verb(verb) && !(verb[0] == 'T' && V_IS("TBE_FWD") && ntoks == 14)) {
        uint64_t out_h = 0;
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!exec_compute_op(st, toks + 2, ntoks - 2, false, NULL, 0, &out_h, E_BUF)) {
            const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_INTERNAL");
            send_err(fd, req_id, 0, code, errbuf);
            return true;
        }
        send_ok_u64(fd, req_id, out_h);
        return true;
    }

    if (V_IS("INFO")) {
        rt_handle_info_verb(st, fd, req_id);
        return true;
    }
    if (V_IS("RESET_PEAK")) {
        st->peak_bytes = st->active_bytes + rt_dyn_emb_active_bytes();
        send_ok(fd, req_id, NULL);
        return true;
    }
    if (V_IS("SET_DETERMINISTIC")) {
        if (ntoks != 4 || (strcmp(toks[3], "0") != 0 && strcmp(toks[3], "1") != 0)) return R_ERR("ERR_PARSE", "SET_DETERMINISTIC expects 0 or 1");
        if (st->is_cuda && st->cu.is_capturing) return R_ERR("ERR_INVALID_ARG", "SET_DETERMINISTIC is not allowed during CUDA Graph capture");
        bool nd = toks[3][0] == '1';
        if (st->deterministic != nd) { st->deterministic = nd; rt_plan_on_tf32_change(st); }
        send_ok(fd, req_id, NULL);
        return true;
    }
    if (V_IS("SET_TF32")) {
        if (ntoks != 4 || (strcmp(toks[3], "0") != 0 && strcmp(toks[3], "1") != 0)) return R_ERR("ERR_PARSE", "SET_TF32 expects 0 or 1");
        if (st->is_cuda && st->cu.is_capturing) return R_ERR("ERR_INVALID_ARG", "SET_TF32 is not allowed during CUDA Graph capture");
        bool nt = toks[3][0] == '1';
        if (st->tf32 != nt) { st->tf32 = nt; rt_plan_on_tf32_change(st); }
        send_ok(fd, req_id, NULL);
        return true;
    }
    if (V_IS("SET_PLAN_CGRAPH")) {
        if (ntoks != 4 || (strcmp(toks[3], "0") != 0 && strcmp(toks[3], "1") != 0)) return R_ERR("ERR_PARSE", "SET_PLAN_CGRAPH expects 0 or 1");
        if (st->is_cuda && st->cu.is_capturing) return R_ERR("ERR_INVALID_ARG", "SET_PLAN_CGRAPH is not allowed during CUDA Graph capture");
        st->plan_cgraph_mode = toks[3][0] == '1' ? 1 : -1;
        send_ok(fd, req_id, NULL);
        return true;
    }
    if (V_IS("EPOCH_KEEP")) {
        uint64_t h = 0;
        if (ntoks != 4 || !rt_parse_u64(toks[3], &h)) return R_ERR("BAD_ARGS", "EPOCH_KEEP expects 1 handle");
        if (rt_dyn_emb_epoch_keep(st, h)) {
            send_ok(fd, req_id, NULL);
            return true;
        }
        RtSlot *s = rt_lookup_any(st, h);
        if (!s) return R_ERR("BAD_HANDLE", "invalid or stale handle");
        s->epoch = 0;
        send_ok(fd, req_id, NULL);
        return true;
    }
    if (V_IS("KV_POOL_ALLOC")) {
        if (ntoks != 8) return R_ERR("BAD_ARGS", "KV_POOL_ALLOC expects 5 args");
        RtDtype dt;
        int64_t num_blocks = 0, n_kv_heads = 0, block_size = 0, head_dim = 0;
        if (!rt_parse_dtype(toks[3], &dt) ||
            !rt_parse_i64(toks[4], &num_blocks) || !rt_parse_i64(toks[5], &n_kv_heads) ||
            !rt_parse_i64(toks[6], &block_size) || !rt_parse_i64(toks[7], &head_dim)) return R_ERR("BAD_ARGS", "bad KV_POOL_ALLOC args");
        uint64_t out_h = 0;
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_op_kv_pool_alloc(st, dt, num_blocks, n_kv_heads, block_size, head_dim,
                                 &out_h, E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        char payload[64];
        snprintf(payload, sizeof(payload), "%" PRIu64, out_h);
        send_ok(fd, req_id, payload);
        return true;
    }
    if (V_IS("KV_POOL_APPLY")) {
        if (ntoks != 11) return R_ERR("BAD_ARGS", "KV_POOL_APPLY expects 8 args");
        uint64_t k_pool_h = 0, v_pool_h = 0, copy_ops_h = 0, k_new_h = 0, v_new_h = 0, slot_map_h = 0;
        int64_t num_copies = 0, num_tokens = 0;
        if (!parse_opt_handle(toks[3], &k_pool_h) || !parse_opt_handle(toks[4], &v_pool_h) ||
            !parse_opt_handle(toks[5], &copy_ops_h) || !rt_parse_i64(toks[6], &num_copies) ||
            !parse_opt_handle(toks[7], &k_new_h) || !parse_opt_handle(toks[8], &v_new_h) ||
            !parse_opt_handle(toks[9], &slot_map_h) || !rt_parse_i64(toks[10], &num_tokens)) return R_ERR("BAD_ARGS", "bad KV_POOL_APPLY args");
        if (rt_handle_is_mmap(st, k_pool_h) || rt_handle_is_mmap(st, v_pool_h) ||
            rt_handle_is_mmap(st, copy_ops_h) || rt_handle_is_mmap(st, k_new_h) ||
            rt_handle_is_mmap(st, v_new_h) || rt_handle_is_mmap(st, slot_map_h)) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
        char errcode[64] = {0}, errbuf[256] = {0};
        if (!rt_op_kv_pool_apply(st, k_pool_h, v_pool_h, copy_ops_h, num_copies,
                                 k_new_h, v_new_h, slot_map_h, num_tokens,
                                 E_BUF)) return R_ERR(errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
        send_ok(fd, req_id, NULL);
        return true;
    }
    if (V_IS("SHM_ENTER")) {
        if (ntoks != 3) return R_ERR("ERR_PARSE", "SHM_ENTER takes no args");
        if (st->shm_base == NULL || st->shm_active) return R_ERR("ERR_INVALID_ARG", "SHM ring not initialized or already active");
        send_ok(fd, req_id, "SHM_READY");
        return rt_shm_serve_loop(st, fd, &g_stop, handle_line);
    }
    if (V_IS("SHM_DETACH")) {
        if (ntoks != 3) return R_ERR("ERR_PARSE", "SHM_DETACH takes no args");
        if (!st->shm_active) return R_ERR("ERR_INVALID_ARG", "SHM_DETACH requires active SHM session");
        st->shm_detach_requested = true;
        send_ok(fd, req_id, "SHM_DETACHED");
        return true;
    }
    if (rt_handle_io_verbs(st, fd, req_id, verb, toks, ntoks)) return true;
    if (rt_handle_kernel_verbs(st, fd, req_id, verb, toks, ntoks)) return true;
    if (rt_handle_plan_dist_tbe_verbs(st, fd, req_id, verb, toks, ntoks)) return true;
    /* CR1-W4 begin */
    if (rt_ext_verb_uses_mmap(st, verb, toks, ntoks)) return R_ERR("ERR_INVALID_ARG", RT_MMAP_OP_ERR);
    {
        char ann_payload[512] = {0}, errcode[64] = {0}, errbuf[256] = {0};
        int ar = rt_ann_try_dispatch(st, verb, toks, ntoks, ann_payload, sizeof(ann_payload),
                                     E_BUF);
        if (ar == 0) {
            ar = rt_dyn_emb_try_dispatch(st, verb, toks, ntoks, ann_payload, sizeof(ann_payload),
                                         E_BUF);
        }
        if (ar == 0) {
            ar = ht_try_dispatch(st, verb, toks, ntoks, ann_payload, sizeof(ann_payload),
                                 E_BUF);
        }
        if (ar != 0) {
            if (ar > 0) {
                send_ok(fd, req_id, ann_payload[0] ? ann_payload : NULL);
            } else {
                const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_INTERNAL");
                send_err(fd, req_id, 0, code, errbuf);
            }
            return true;
        }
    }
    /* CR1-W4 end */

    {
        if (ntoks == 3 && V_IS("CGRAPH_BEGIN")) rt_cgraph_prepare_all(st);
        char ext_payload[512] = {0}, errcode[64] = {0}, errbuf[256] = {0};
        char *big_payload = rt_is_big_ext_verb(verb) ? (char *)calloc(1, RT_ST_PAYLOAD) : NULL;
        if (rt_is_big_ext_verb(verb) && !big_payload) return R_ERR("ERR_OOM", "extension reply buffer allocation failed");
        int dr = rt_try_ext_dispatch(st, verb, toks, ntoks, ext_payload, sizeof(ext_payload),
                                     big_payload, big_payload ? RT_ST_PAYLOAD : 0u,
                                     E_BUF);
        if (dr != 0) {
            const char *out_p = (big_payload && big_payload[0]) ? big_payload : (ext_payload[0] ? ext_payload : NULL);
            if (dr > 0) {
                send_ok(fd, req_id, out_p);
            } else {
                const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_INTERNAL");
                send_err(fd, req_id, 0, code, errbuf);
            }
            free(big_payload);
            return true;
        }
        free(big_payload);
    }

    send_err(fd, req_id, 0, "ERR_PARSE", "unknown verb");
    return true;
#undef V_IS
#undef R_ERR
#undef E_BUF
}

/* -------------------------------------------------------------------------
 * Main Server Loop
 * ------------------------------------------------------------------------- */
#ifndef ALIEN_ML_RT_LIBRARY
int main(int argc, char **argv) {
    pid_t orig_ppid = getppid();
    rt_set_parent_death_sigterm(orig_ppid);
    if (getppid() != orig_ppid) _exit(0);

    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = rt_sig_handler;
    sigaction(SIGTERM, &sa, NULL);
    sigaction(SIGINT, &sa, NULL);
    signal(SIGPIPE, SIG_IGN);

    const char *backend = "auto";
    int device_id = 0;
    bool device_set = false, device_seen = false;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--serve") == 0) {
            continue; /* Legacy invocation; serving is now the only mode. */
        } else if (strcmp(argv[i], "--backend") == 0) {
            if (i + 1 >= argc) {
                fprintf(stderr, "[alien-ml-rt] --backend requires a value\n");
                return 1;
            }
            backend = argv[++i];
        } else if (strcmp(argv[i], "--device") == 0) {
            if (i + 1 >= argc || device_seen) {
                fprintf(stderr, "[alien-ml-rt] --device requires exactly one device name or ordinal\n");
                return 1;
            }
            uint64_t dev_v = 0;
            const char *dev_be = NULL;
            if (!rt_parse_device_name(argv[++i], &dev_be, &dev_v) &&
                (!rt_parse_u64(argv[i], &dev_v) || dev_v > INT_MAX)) {
                fprintf(stderr, "[alien-ml-rt] invalid --device value: %s\n", argv[i]);
                return 1;
            }
            if (dev_be) backend = dev_be;
            device_id = (int)dev_v;
            device_seen = true;
            device_set = !dev_be || strcmp(dev_be, "auto") != 0;
        } else {
            fprintf(stderr, "[alien-ml-rt] unknown argument: %s\n", argv[i]);
            return 1;
        }
    }
    bool cpu = strcmp(backend, "cpu") == 0;
    bool cuda = strcmp(backend, "cuda") == 0;
    bool metal = strcmp(backend, "metal") == 0;
    bool vulkan = strcmp(backend, "vulkan") == 0;
    if (!cpu && !cuda && !metal && !vulkan && strcmp(backend, "auto") != 0) {
        fprintf(stderr, "[alien-ml-rt] invalid --backend value: %s\n", backend);
        return 1;
    }
    if (vulkan && device_id != 0) {
        fprintf(stderr, "[alien-ml-rt] only vulkan:0 (the highest-ranked compute device) is supported\n");
        return 1;
    }
    if (!device_set && !cpu && !metal && !vulkan) {
        const char *env_dev = getenv("ALIEN_ML_DEVICE_ID");
        if (env_dev && env_dev[0] != '\0') {
            uint64_t dev_v = 0;
            if (!rt_parse_u64(env_dev, &dev_v) || dev_v > INT_MAX) {
                fprintf(stderr, "[alien-ml-rt] invalid ALIEN_ML_DEVICE_ID: %s\n", env_dev);
                return 1;
            }
            device_id = (int)dev_v;
            device_set = true;
        }
    }

    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    if (!st) return 1;
    st->dir_fd = -1;
    st->lock_fd = -1;
    /* Session-local opaque handles must not start with identical generations
     * on every device. A fresh seed also separates restarted daemons. */
    if (getentropy(&st->handle_seed, sizeof(st->handle_seed)) != 0) {
        fprintf(stderr, "[alien-ml-rt] failed to initialize handle namespace: %s\n", strerror(errno));
        free(st);
        return 1;
    }
    st->handle_seed &= RT_HANDLE_GEN_MASK;
    const char *env_det = getenv("ALIEN_ML_DETERMINISTIC");
    st->deterministic = env_det && strcmp(env_det, "1") == 0;
    const char *env_tf32 = getenv("ALIEN_ML_TF32");
    st->tf32 = env_tf32 && strcmp(env_tf32, "1") == 0;
    rt_cu_pool_cap_from_env(st); /* CR11-W5 */

    char errbuf[256] = {0};
    if (metal && !rt_mtl_init(st, device_id, errbuf, sizeof(errbuf))) return rt_mtl_fail_no_metal(st, errbuf);
    if (vulkan) {
        RtVulkanStatus rc = rt_open_vulkan(st, false, errbuf, sizeof(errbuf));
        if (rc != RT_VULKAN_OK) {
            const char *code = rc == RT_VULKAN_ERR_UNAVAILABLE ? "ERR_NO_VULKAN UNAVAILABLE" : "ERR_VULKAN";
            printf("%s: %s\n", code, errbuf);
            fprintf(stderr, "[alien-ml-rt] %s: %s\n", code, errbuf);
            free(st);
            return rc == RT_VULKAN_ERR_UNAVAILABLE ? RT_VULKAN_EXIT_UNAVAILABLE : 1;
        }
    }
    if (!cpu && !metal && !vulkan) {
        RtCudaInitStatus cu_rc = rt_cuda_init_ex(st, cuda || device_set, device_id, errbuf, sizeof(errbuf));
        if (cu_rc != RT_CUDA_INIT_OK) {
            const char *code = (cu_rc == RT_CUDA_INIT_UNAVAILABLE)
                ? "ERR_NO_CUDA UNAVAILABLE" : "ERR_CUDA_INIT_FAIL";
            printf("%s: %s\n", code, errbuf);
            fflush(stdout);
            fprintf(stderr, "[alien-ml-rt] %s: %s\n", code, errbuf);
            free(st);
            return 1;
        }
    }

#if defined(ALIEN_ML_WITH_VULKAN) && !defined(__APPLE__)
    if (!cpu && !metal && !vulkan && !cuda && !device_set && !st->is_cuda && !st->deterministic)
        (void)rt_open_vulkan(st, true, errbuf, sizeof(errbuf));
#endif
    bool cache_ready = rt_setup_cache_dir(st, errbuf, sizeof(errbuf));
    if (!cache_ready || !rt_create_session_dir(st, errbuf, sizeof(errbuf))) {
        fprintf(stderr, "[alien-ml-rt] %s dir failed: %s\n", cache_ready ? "session" : "cache", errbuf);
        rt_cuda_shutdown(st);
        rt_mtl_shutdown(st);
        rt_close_vulkan(st);
        free(st);
        return 1;
    }

    int srv_fd = rt_socket_cloexec(AF_UNIX, SOCK_STREAM, false);
    if (srv_fd < 0) {
        fprintf(stderr, "[alien-ml-rt] socket failed: %s\n", strerror(errno));
        rt_cleanup_all(st, -1, -1);
        free(st);
        return 1;
    }
    struct sockaddr_un addr;
    memset(&addr, 0, sizeof(addr));
    addr.sun_family = AF_UNIX;
    if (strlen(st->sock_path) >= sizeof(addr.sun_path)) {
        fprintf(stderr, "[alien-ml-rt] sock_path exceeds sun_path\n");
        rt_cleanup_all(st, srv_fd, -1);
        free(st);
        return 1;
    }
    strcpy(addr.sun_path, st->sock_path);
    if (bind(srv_fd, (struct sockaddr *)&addr, sizeof(addr)) != 0 ||
        chmod(st->sock_path, 0600) != 0 ||
        listen(srv_fd, 4) != 0) {
        fprintf(stderr, "[alien-ml-rt] bind/listen failed: %s\n", strerror(errno));
        rt_cleanup_all(st, srv_fd, -1);
        free(st);
        return 1;
    }

    printf("READY %s %s %s\n", st->sock_path, st->session_dir, rt_mtl_backend_name(st));
    fflush(stdout);

    g_wire_st = st;
    int cli_fd = -1;
    while (!g_stop) {
        cli_fd = rt_accept_cloexec(srv_fd);
        if (cli_fd < 0) {
            if (errno == EINTR) continue;
            break;
        }
        char *buf = (char *)malloc(RT_MAX_LINE_BYTES + 1);
        if (!buf) {
            close(cli_fd);
            cli_fd = -1;
            break;
        }
        size_t used = 0;
        bool running = true;
        while (!g_stop && running) {
            ssize_t n = recv(cli_fd, buf + used, RT_MAX_LINE_BYTES - used, 0);
            if (n < 0) {
                if (errno == EINTR) continue;
                break;
            }
            if (n == 0) break;
            used += (size_t)n;
            buf[used] = '\0';

            char *start = buf;
            char *nl;
            while (running) {
                size_t avail = used - (size_t)(start - buf);
                nl = (char *)memchr(start, '\n', avail);
                if (!nl) break;
                size_t line_len = (size_t)(nl - start);
                *nl = '\0';
                if (memchr(start, '\0', line_len) != NULL) {
                    send_err(cli_fd, 0, 0, "ERR_PARSE", "NUL byte not allowed");
                } else if (memchr(start, '\r', line_len) != NULL) {
                    send_err(cli_fd, 0, 0, "ERR_PARSE", "CR not allowed");
                } else {
                    running = handle_line(st, cli_fd, start);
                }
                start = nl + 1;
            }
            size_t rem = used - (size_t)(start - buf);
            if (rem > 0 && start != buf) memmove(buf, start, rem);
            used = rem;
            if (used >= RT_MAX_LINE_BYTES) {
                send_err(cli_fd, 0, 0, "ERR_PARSE", "line exceeds max bytes");
                break;
            }
        }
        free(buf);
        (void)rt_cgraph_abort_capture(st); /* a departed client cannot finish its capture (S7) */
        rt_cu_aux_force_join(st);
        close(cli_fd);
        cli_fd = -1;
        if (!running) break;
    }

    rt_cleanup_all(st, srv_fd, cli_fd);
    g_wire_st = NULL;
    free(st);
    return 0;
}
#endif /* ALIEN_ML_RT_LIBRARY */
