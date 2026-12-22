#ifndef ALIEN_ML_RT_FFI_SHAMPOO_H
#define ALIEN_ML_RT_FFI_SHAMPOO_H

/* Typed in-process C ABI bindings for ext/ml/rt_cuda_shampoo.h:
 *   - AdamClippy V3 (alien_ml_ffi_adam_clippy_step)
 *   - Distributed Shampoo state lifecycle (alien_ml_ffi_shampoo_create/step/destroy)
 *   - Indexed RowwiseAdagrad (alien_ml_ffi_rowwise_adagrad_step)
 *
 * Designed for direct #include in ext/ml/alien_ml_rt_lib.c after the session entry/exit
 * helpers (ffi_enter, ffi_leave, ffi_fail, ffi_check_poison, ffi_join_async_if_pending)
 * and any scratch helper block (DEFINE_HELPERS_BEGIN/END), before ALIEN_ML_RT_FFI_SELFTEST.
 *
 * Security and correctness invariants:
 *   - Uses the session's existing handle table, g_ffi_mu serialization, and CUDA context
 *     binding/restoration; never accepts raw device addresses from callers.
 *   - Validates every tensor handle, backend match, mmap/kv-pool restriction, dtype,
 *     exact element count, alignment, pairwise non-aliasing (by handle and byte range),
 *     CUDA Graph capture prohibition, and finite hyperparameter bounds before dispatch.
 *   - Invalidates CPU weight-pack snapshots and hybrid-TBE dense fences on mutable writes.
 *   - Never performs implicit host/device transfers or silent CPU fallback on GPU errors.
 *   - Session-scoped, generation-tagged Shampoo state handles (< 2^60, Alien fixnum safe)
 *     are automatically torn down by ffi_shampoo_cleanup_session() on session destroy.
 */

#include <stddef.h>
#include <stdint.h>

#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#pragma GCC diagnostic ignored "-Wshadow"
#endif
#include "rt_cuda_shampoo.h"
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic pop
#endif

_Static_assert(sizeof(RtFfiAdamClippyOpts) == 40 && offsetof(RtFfiAdamClippyOpts, gamma2) == 28 &&
                   offsetof(RtFfiAdamClippyOpts, step) == 32,
               "RtFfiAdamClippyOpts ABI layout mismatch");
_Static_assert(sizeof(RtFfiShampooOpts) == 28 && offsetof(RtFfiShampooOpts, graft) == 20 &&
                   offsetof(RtFfiShampooOpts, root_iterations) == 24,
               "RtFfiShampooOpts ABI layout mismatch");
_Static_assert(RT_FFI_SHAMPOO_GRAFT_ADAM == (uint32_t)RT_SHAMPOO_ADAM &&
                   RT_FFI_SHAMPOO_GRAFT_RMSPROP == (uint32_t)RT_SHAMPOO_RMSPROP,
               "Shampoo graft enum mismatch");
_Static_assert(RT_FFI_SHAMPOO_DEFAULT_BLOCK == RT_SHAMPOO_DEFAULT_BLOCK &&
                   RT_FFI_SHAMPOO_MAX_BLOCK == RT_SHAMPOO_MAX_BLOCK &&
                   RT_FFI_SHAMPOO_MAX_ITERATIONS == RT_SHAMPOO_MAX_ITERATIONS,
               "Shampoo constant mismatch");

#ifndef ALIEN_ML_HAVE_W2G_LEAVES
#error "rt_ffi_shampoo.h requires -DALIEN_ML_HAVE_W2G_LEAVES and rt_w2g_ffi_leaves.o"
#endif

#ifndef ALIEN_ML_W2G_FFI_DECLS_DEFINED
#define ALIEN_ML_W2G_FFI_DECLS_DEFINED
/* Pinned C-ABI structs matching ext/ml/kernels/rt_w2g_ffi_leaves.aln (w2gf_as_*). */
typedef struct { uint64_t handle, addr, nbytes, alloc_bytes; int64_t numel; uint64_t meta; } W2gFfiSlot;
typedef struct { int64_t v0, v1, v2, v3, v4, v5, v6, v7; } W2gFfiOut;
_Static_assert(sizeof(W2gFfiSlot) == 48 && offsetof(W2gFfiSlot, handle) == 0 && offsetof(W2gFfiSlot, addr) == 8 &&
               offsetof(W2gFfiSlot, nbytes) == 16 && offsetof(W2gFfiSlot, alloc_bytes) == 24 &&
               offsetof(W2gFfiSlot, numel) == 32 && offsetof(W2gFfiSlot, meta) == 40, "W2gFfiSlot layout mismatch");
_Static_assert(sizeof(W2gFfiOut) == 64 && offsetof(W2gFfiOut, v0) == 0 && offsetof(W2gFfiOut, v7) == 56,
               "W2gFfiOut layout mismatch");

static inline void w2gf_pack_slot(W2gFfiSlot *dst, uint64_t h, const RtSlot *s) {
    if (!s) { memset(dst, 0, sizeof(*dst)); return; }
    size_t eb = rt_dtype_size(s->dtype);
    dst->handle = h;
    dst->addr = s->is_cuda ? (uint64_t)s->dev_ptr : (uint64_t)(uintptr_t)s->host_ptr;
    dst->nbytes = (uint64_t)s->nbytes;
    dst->alloc_bytes = (uint64_t)s->alloc_bytes;
    dst->numel = s->numel;
    dst->meta = ((uint64_t)(uint8_t)s->dtype) | (((uint64_t)(uint8_t)eb) << 8) | (UINT64_C(1) << 16) |
                (s->is_cuda ? (UINT64_C(1) << 17) : 0u) | (s->is_external ? (UINT64_C(1) << 18) : 0u);
}
#endif

extern int64_t w2gf_as_e4m3_to_f32_bits(int64_t b);
extern int64_t w2gf_as_f32_bits_to_e4m3(int64_t u);
extern int64_t w2gf_as_f32_bits_to_e5m2(int64_t u);
extern int64_t w2gf_as_f32_amax_u32(const uint8_t *buf, int64_t len, int64_t n);
extern int64_t w2gf_as_quant_f32_to_fp8(const uint8_t *src, int64_t slen, uint8_t *dst, int64_t dlen, int64_t n, int64_t is_e5m2);
extern int64_t w2gf_as_clamp_range(const uint8_t *offs, int64_t olen, int64_t idx, int64_t total, uint8_t *out_se, int64_t out_len);
extern int64_t w2gf_as_max_range(const uint8_t *offs, int64_t olen, int64_t b_cnt, int64_t total);
extern int64_t w2gf_as_validate_backing(const uint8_t *slot, int64_t slen);
extern int64_t w2gf_as_slots_overlap(int64_t a0, int64_t an, int64_t a_cu, int64_t b0, int64_t bn, int64_t b_cu);
extern int64_t w2gf_as_check_disjoint(const uint8_t *slots, int64_t slen, int64_t cnt, int64_t wmask, uint8_t *outp, int64_t olen);
extern int64_t w2gf_as_sid_find(const uint8_t *tbl, int64_t tlen, int64_t cnt, int64_t stride, int64_t sid);
extern int64_t w2gf_as_shampoo_map_status(int64_t status);
extern int64_t w2gf_as_shampoo_handle_make(int64_t idx, int64_t gen);
extern int64_t w2gf_as_shampoo_handle_decode(int64_t h, int64_t cap);
extern int64_t w2gf_as_shampoo_create_check(int64_t rows, int64_t cols, int64_t block, int64_t rank, int64_t world, int64_t max_b);
extern int64_t w2gf_as_shampoo_step_validate(const uint8_t *slots, int64_t slen, int64_t rows, int64_t cols, int64_t graft);
extern int64_t w2gf_as_adam_validate_slots(const uint8_t *slots, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_rowwise_validate_slots(const uint8_t *slots, int64_t slen, int64_t rows_cols, int64_t cnt, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_attn_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_attn_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *plan, int64_t plen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_gemm_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_wgmma_gemm_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *plan, int64_t plen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_swish_fwd_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_swish_fwd_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_swish_bwd_desc_check(const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);
extern int64_t w2gf_as_swish_bwd_slots_check(const uint8_t *slots, int64_t slen, const uint8_t *desc, int64_t dlen, uint8_t *out, int64_t olen);

/* -------------------------------------------------------------------------
 * Session-scoped CUDA shampoo context and state registries (guarded by g_ffi_mu)
 * ------------------------------------------------------------------------- */

#define FFI_SHAMPOO_MAX_STATES 4096u
#define FFI_SHAMPOO_SLOT_MASK  UINT64_C(0xFFFF)
#define FFI_SHAMPOO_GEN_SHIFT  16u
#define FFI_SHAMPOO_GEN_MAX    ((UINT64_C(1) << 40) - 1u)

typedef struct {
    uint64_t sid;
    rt_cuda_shampoo_t *cu;
} FfiShampooCuEntry;

typedef struct {
    bool in_use;
    bool is_cuda;
    uint64_t sid;
    uint64_t gen;
    uint32_t rows;
    uint32_t cols;
    uint32_t block;
    uint32_t rank;
    uint32_t world;
    rt_cuda_shampoo_state_t *state;
} FfiShampooStateEntry;

typedef struct {
    void *data;
    size_t len;
    size_t cap;
} FfiSidTable;

static FfiSidTable g_ffi_shampoo_cus = { NULL, 0, 0 };

static FfiShampooStateEntry *g_ffi_shampoo_states = NULL;
static size_t g_ffi_shampoo_states_cap = 0;
static size_t g_ffi_shampoo_states_live = 0;
static uint64_t g_ffi_shampoo_next_gen = 0;

/* Fallback for driver mocks that do not export cuDriverGetVersion (prevents NULL call in rt_shampoo_lt_open). */
static CUresult ffi_shampoo_missing_driver_version(int *version) {
    if (version != NULL) *version = 0;
    return 1;
}

/* Maps rt_shampoo_status_t to RT_FFI_E_* and records a diagnostic message in g_ffi_err. */
static int32_t ffi_shampoo_map_status(rt_shampoo_status_t status, const char *op) {
    int32_t code = (int32_t)w2gf_as_shampoo_map_status((int64_t)status);
    if (code == RT_FFI_OK) return RT_FFI_OK;
    const char *tag = (status == RT_SHAMPOO_NO_CONVERGENCE) ? "ERR_NO_CONVERGENCE"
                      : (code == RT_FFI_E_INVAL ? "ERR_INVALID_ARG"
                      : (code == RT_FFI_E_OOM ? "ERR_OOM"
                      : (code == RT_FFI_E_UNSUPPORTED ? "ERR_UNSUPPORTED_BACKEND"
                      : (code == RT_FFI_E_CUDA ? "ERR_CUDA" : "ERR_INTERNAL"))));
    return ffi_fail(code, "%s %s: status %d", tag, op, (int)status);
}

/* Shared linear session-keyed registry helpers (every entry struct begins with uint64_t sid). */
static void *ffi_sid_table_find(const FfiSidTable *t, size_t stride, uint64_t sid) {
    if (!t->data || t->len == 0) return NULL;
    int64_t off = w2gf_as_sid_find((const uint8_t *)t->data, (int64_t)(t->len * stride),
                                   (int64_t)t->len, (int64_t)stride, (int64_t)sid);
    return off < 0 ? NULL : ((uint8_t *)t->data + (size_t)off);
}

static void *ffi_sid_table_get_or_alloc(FfiSidTable *t, size_t stride, uint64_t sid) {
    void *ex = ffi_sid_table_find(t, stride, sid);
    if (ex != NULL) return ex;
    if (t->len == t->cap) {
        size_t nc = t->cap ? t->cap * 2u : 4u;
        if (nc < t->cap || nc > SIZE_MAX / stride) return NULL;
        void *grown = realloc(t->data, nc * stride);
        if (grown == NULL) return NULL;
        t->data = grown;
        t->cap = nc;
    }
    uint8_t *slot = (uint8_t *)t->data + (t->len++) * stride;
    memset(slot, 0, stride);
    memcpy(slot, &sid, sizeof(sid));
    return slot;
}

static void ffi_sid_table_free_if_empty(FfiSidTable *t) {
    if (t->len == 0 && t->data != NULL) { free(t->data); t->data = NULL; t->cap = 0; }
}

static inline int32_t ffi_common_check_cu_launch_apis(const RtState *st, const char *op) {
    if (!st->cu.loaded || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction || !st->cu.cuLaunchKernel)
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_NO_CUDA %s requires CUDA driver module/launch APIs", op);
    return RT_FFI_OK;
}

static rt_cuda_shampoo_t *ffi_shampoo_cu_find(uint64_t sid) {
    FfiShampooCuEntry *e = (FfiShampooCuEntry *)ffi_sid_table_find(&g_ffi_shampoo_cus, sizeof(*e), sid);
    return e ? e->cu : NULL;
}

/* Closes a single borrowed-context rt_cuda_shampoo_t without closing st->cu's context, stream, or dl handle. */
static void ffi_shampoo_cu_close_one(rt_cuda_shampoo_t *cu, bool cuda_abandoned) {
    if (cu == NULL) return;
    if (cuda_abandoned) {
        /* Driver may be deinitialized or in a foreign context; avoid any driver calls. */
        free(cu);
        return;
    }
    if (cu->stream != NULL && cu->cuStreamSynchronize != NULL) {
        (void)cu->cuStreamSynchronize(cu->stream);
    }
    cu->stream = NULL; /* stream belongs to RtState, never destroyed here */
    rt_cuda_shampoo_close(cu);
}

/* Lazily initializes a per-session rt_cuda_shampoo_t borrowing st->cu's driver, context, and active stream. */
static int32_t ffi_shampoo_cu_ensure(RtState *st, uint64_t sid, rt_cuda_shampoo_t **out_cu) {
    rt_cuda_shampoo_t *existing = ffi_shampoo_cu_find(sid);
    if (existing != NULL) {
        existing->stream = st->cu.stream;
        *out_cu = existing;
        return RT_FFI_OK;
    }
    if (!st->is_cuda || !st->cu.loaded || st->cu.dl_handle == NULL) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED_BACKEND CUDA driver not loaded for session");
    }
    if (st->cu.cuDeviceGetAttribute == NULL || st->cu.cuModuleLoadDataEx == NULL ||
        st->cu.cuModuleGetFunction == NULL || st->cu.cuModuleUnload == NULL ||
        st->cu.cuLaunchKernel == NULL || st->cu.cuMemAlloc_v2 == NULL ||
        st->cu.cuMemFree_v2 == NULL || st->cu.cuMemsetD8Async == NULL ||
        st->cu.cuMemcpyDtoH_v2 == NULL || st->cu.cuMemcpyHtoD_v2 == NULL ||
        st->cu.cuStreamSynchronize == NULL) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED_BACKEND required CUDA driver entry points missing");
    }
    int major = 0;
    if (st->cu.cuDeviceGetAttribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, st->cu.dev) != CUDA_SUCCESS) {
        return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA failed to query device compute capability");
    }
    if (major < 8) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED,
                        "ERR_UNSUPPORTED_BACKEND shampoo CUDA kernels require sm_80+ (got sm_%d0)", major);
    }
    rt_cuda_shampoo_t *cu = (rt_cuda_shampoo_t *)calloc(1, sizeof(*cu));
    if (cu == NULL) {
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate shampoo CUDA context");
    }
    /* Borrow st->cu's driver, context, and stream; lib/retained/bound stay NULL/false. */
    cu->dev = st->cu.dev;
    cu->ctx = st->cu.ctx;
    cu->stream = st->cu.stream;
    cu->cuInit = st->cu.cuInit;
    cu->cuDeviceGetCount = st->cu.cuDeviceGetCount;
    cu->cuDeviceGet = st->cu.cuDeviceGet;
    cu->cuDeviceGetAttribute = st->cu.cuDeviceGetAttribute;
    cu->cuCtxGetCurrent = st->cu.cuCtxGetCurrent;
    cu->cuCtxSetCurrent = st->cu.cuCtxSetCurrent;
    cu->cuDevicePrimaryCtxRetain = st->cu.cuDevicePrimaryCtxRetain;
    cu->cuDevicePrimaryCtxRelease_v2 = st->cu.cuDevicePrimaryCtxRelease;
    cu->cuStreamCreate = st->cu.cuStreamCreate;
    cu->cuStreamDestroy_v2 = st->cu.cuStreamDestroy_v2;
    cu->cuStreamSynchronize = st->cu.cuStreamSynchronize;
    cu->cuModuleLoadDataEx = st->cu.cuModuleLoadDataEx;
    cu->cuModuleGetFunction = st->cu.cuModuleGetFunction;
    cu->cuModuleUnload = st->cu.cuModuleUnload;
    cu->cuLaunchKernel = st->cu.cuLaunchKernel;
    cu->cuMemAlloc_v2 = st->cu.cuMemAlloc_v2;
    cu->cuMemFree_v2 = st->cu.cuMemFree_v2;
    cu->cuMemsetD8Async = st->cu.cuMemsetD8Async;
    cu->cuMemcpyDtoH_v2 = st->cu.cuMemcpyDtoH_v2;
    cu->cuMemcpyHtoD_v2 = st->cu.cuMemcpyHtoD_v2;
    if (!rt_shampoo_load_symbol(st->cu.dl_handle, "cuDriverGetVersion", &cu->cuDriverGetVersion,
                                sizeof(cu->cuDriverGetVersion))) {
        cu->cuDriverGetVersion = ffi_shampoo_missing_driver_version;
    }
    if (cu->cuModuleLoadDataEx(&cu->module, rt_shampoo_ptx, 0, NULL, NULL) != CUDA_SUCCESS) {
        free(cu);
        return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA failed to load shampoo PTX module");
    }
    static const char *const k_names[RT_SH_NKERNELS] = { RT_SH_KERNEL_NAMES };
    for (unsigned i = 0; i < RT_SH_NKERNELS; ++i) {
        if (cu->cuModuleGetFunction(&cu->fn[i], cu->module, k_names[i]) != CUDA_SUCCESS) {
            cu->cuModuleUnload(cu->module); free(cu);
            return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA failed to resolve shampoo kernel %s", k_names[i]);
        }
    }
    if (cu->cuMemAlloc_v2(&cu->reduce, (RT_SHAMPOO_REDUCTION_BLOCKS + 2u) * sizeof(double)) != CUDA_SUCCESS) {
        cu->cuModuleUnload(cu->module); free(cu);
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate shampoo reduction scratch");
    }
    FfiShampooCuEntry *ent = (FfiShampooCuEntry *)ffi_sid_table_get_or_alloc(&g_ffi_shampoo_cus, sizeof(*ent), sid);
    if (ent == NULL) {
        (void)cu->cuMemFree_v2(cu->reduce); cu->cuModuleUnload(cu->module); free(cu);
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to grow shampoo CUDA context registry");
    }
    ent->cu = cu;
    *out_cu = cu;
    return RT_FFI_OK;
}

/* Destroys all Shampoo states and any lazy CUDA shampoo context owned by sid (called from alien_ml_ffi_destroy). */
static void ffi_shampoo_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned) {
    /* First tear down every Shampoo state belonging to sid (must happen before closing cu). */
    for (size_t i = 0; i < g_ffi_shampoo_states_cap; ++i) {
        FfiShampooStateEntry *e = &g_ffi_shampoo_states[i];
        if (!e->in_use || e->sid != sid) continue;
        if (e->state != NULL) {
            if (cuda_abandoned) {
                e->state->cu = NULL; /* free host structures only when CUDA context cannot be bound */
            } else if (e->state->cu != NULL && st != NULL && st->is_cuda) {
                e->state->cu->stream = st->cu.stream;
            }
            rt_shampoo_state_destroy(e->state);
        }
        e->state = NULL;
        e->in_use = false;
        e->sid = 0;
        if (g_ffi_shampoo_states_live > 0) g_ffi_shampoo_states_live--;
    }
    if (g_ffi_shampoo_states_live == 0 && g_ffi_shampoo_states != NULL) {
        free(g_ffi_shampoo_states);
        g_ffi_shampoo_states = NULL;
        g_ffi_shampoo_states_cap = 0;
    }
    /* Then release the session's lazy CUDA shampoo context, if any. */
    FfiShampooCuEntry *cus = (FfiShampooCuEntry *)g_ffi_shampoo_cus.data;
    size_t keep = 0;
    for (size_t i = 0; i < g_ffi_shampoo_cus.len; ++i) {
        if (cus[i].sid == sid) {
            rt_cuda_shampoo_t *cu = cus[i].cu;
            if (!cuda_abandoned && cu != NULL && st != NULL && st->is_cuda) {
                cu->stream = st->cu.stream;
            }
            ffi_shampoo_cu_close_one(cu, cuda_abandoned);
            continue;
        }
        cus[keep++] = cus[i];
    }
    g_ffi_shampoo_cus.len = keep;
    ffi_sid_table_free_if_empty(&g_ffi_shampoo_cus);
}

/* Drops inherited Shampoo state pointers in a fork() child (called from ffi_atfork_child). */
static void ffi_shampoo_fork_reset(void) {
    g_ffi_shampoo_cus.data = NULL;
    g_ffi_shampoo_cus.len = 0;
    g_ffi_shampoo_cus.cap = 0;
    g_ffi_shampoo_states = NULL;
    g_ffi_shampoo_states_cap = 0;
    g_ffi_shampoo_states_live = 0;
}

/* Encodes a 1-based slot index and generation into an opaque handle (< 2^56, Alien fixnum safe). */
static uint64_t ffi_shampoo_make_handle(size_t idx, uint64_t gen) {
    return (uint64_t)w2gf_as_shampoo_handle_make((int64_t)idx, (int64_t)gen);
}

/* Looks up a live Shampoo state belonging to the active session sid. */
static FfiShampooStateEntry *ffi_shampoo_lookup_state(uint64_t sid, uint64_t h) {
    int64_t idx = w2gf_as_shampoo_handle_decode((int64_t)h, (int64_t)g_ffi_shampoo_states_cap);
    if (idx < 0) return NULL;
    FfiShampooStateEntry *e = &g_ffi_shampoo_states[(size_t)idx];
    uint64_t gen = h >> FFI_SHAMPOO_GEN_SHIFT;
    if (!e->in_use || e->gen != gen || e->sid != sid || e->state == NULL) return NULL;
    return e;
}

/* Allocates a free slot in g_ffi_shampoo_states (caller holds g_ffi_mu). */
static int32_t ffi_shampoo_alloc_state_slot(size_t *out_idx) {
    for (size_t i = 0; i < g_ffi_shampoo_states_cap; ++i) {
        if (!g_ffi_shampoo_states[i].in_use) {
            *out_idx = i;
            return RT_FFI_OK;
        }
    }
    if (g_ffi_shampoo_states_cap >= FFI_SHAMPOO_MAX_STATES) {
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM shampoo state table full (%u live states)",
                        (unsigned)FFI_SHAMPOO_MAX_STATES);
    }
    size_t ncap = g_ffi_shampoo_states_cap ? g_ffi_shampoo_states_cap * 2u : 16u;
    if (ncap > FFI_SHAMPOO_MAX_STATES) ncap = FFI_SHAMPOO_MAX_STATES;
    FfiShampooStateEntry *nb = (FfiShampooStateEntry *)realloc(g_ffi_shampoo_states, ncap * sizeof(*nb));
    if (nb == NULL) {
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to grow shampoo state table");
    }
    memset(nb + g_ffi_shampoo_states_cap, 0, (ncap - g_ffi_shampoo_states_cap) * sizeof(*nb));
    *out_idx = g_ffi_shampoo_states_cap;
    g_ffi_shampoo_states = nb;
    g_ffi_shampoo_states_cap = ncap;
    return RT_FFI_OK;
}

/* -------------------------------------------------------------------------
 * Common tensor handle, backend, dtype, alignment, and aliasing validators
 * ------------------------------------------------------------------------- */

/* Checks session readiness: not poisoned, supported backend (CPU or CUDA), and not in CUDA Graph capture. */
static int32_t ffi_shampoo_check_session(RtState *st, const char *op) {
    int32_t rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return rc;
#ifndef ALIEN_ML_HAVE_W4A_LEAVES
    return ffi_fail(RT_FFI_E_UNSUPPORTED,
                    "ERR_UNSUPPORTED %s: requires -DALIEN_ML_HAVE_W4A_LEAVES + rt_cuda_shampoo_leaves.o", op);
#else
    if (st->is_metal) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED_BACKEND %s: Metal backend is not supported", op);
    }
    if (st->is_cuda) {
        if (!st->cu.loaded) {
            return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED_BACKEND %s: CUDA driver not loaded", op);
        }
        if (st->cu.is_capturing) {
            return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s is not CUDA Graph capturable", op);
        }
    }
    return RT_FFI_OK;
#endif
}

/* Shared slot backing validator and overlap helper used by rt_ffi_{shampoo,dist,swish_ln,sm90a_wgmma,fp8_lt}.h. */
static int32_t ffi_common_validate_backing(const RtSlot *s, const char *pfx, const char *name) {
    W2gFfiSlot ws;
    w2gf_pack_slot(&ws, 0, s);
    int64_t v = w2gf_as_validate_backing((const uint8_t *)&ws, (int64_t)sizeof(ws));
    if (v == 0) return RT_FFI_OK;
    return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s %s %s", pfx, name,
                    v == 2 ? "misaligned or null CUDA buffer"
                           : (v == 3 ? "misaligned or null host buffer" : "has malformed tensor backing"));
}

static inline bool ffi_common_slots_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    uint64_t a0 = a->is_cuda ? (uint64_t)a->dev_ptr : (uint64_t)(uintptr_t)a->host_ptr;
    uint64_t b0 = b->is_cuda ? (uint64_t)b->dev_ptr : (uint64_t)(uintptr_t)b->host_ptr;
    return w2gf_as_slots_overlap((int64_t)a0, (int64_t)a->nbytes, a->is_cuda ? 1 : 0,
                                 (int64_t)b0, (int64_t)b->nbytes, b->is_cuda ? 1 : 0) != 0;
}

/* Resolves and validates one tensor handle on st (no mmap, no kv_pool, no Metal, backend match, aligned). */
static int32_t ffi_shampoo_lookup_tensor(RtState *st, uint64_t h, const char *role, bool mutable_slot,
                                         RtSlot **out_slot) {
    RtSlot *s = rt_lookup_handle(st, h);
    if (s == NULL) {
        return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale or unknown %s handle", role);
    }
    if (s->is_mmap) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s: %s", role, RT_MMAP_OP_ERR);
    }
    if (s->is_kv_pool) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s: KV pool tensor is not valid for optimizer ops", role);
    }
    if (s->is_metal) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED_BACKEND %s: Metal tensor is not supported", role);
    }
    if (s->is_cuda != st->is_cuda) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED,
                        "ERR_UNSUPPORTED_BACKEND %s: tensor backend does not match session backend", role);
    }
    if (mutable_slot && rt_slot_is_readonly(s)) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_INVALID_ARG %s: tensor is read-only", role);
    }
    if (rt_dtype_size(s->dtype) == 0) {
        return ffi_fail(RT_FFI_E_DTYPE, "ERR_BAD_DTYPE %s: unknown tensor dtype", role);
    }
    int32_t brc = ffi_common_validate_backing(s, "shampoo", role);
    if (brc != RT_FFI_OK) return brc;
    *out_slot = s;
    return RT_FFI_OK;
}

/* Returns true when two live tensor handles identify the same handle or overlapping byte ranges. */
static inline bool ffi_shampoo_slots_alias(uint64_t ha, const RtSlot *sa, uint64_t hb, const RtSlot *sb) {
    return ha == hb || ffi_common_slots_overlap(sa, sb);
}

/* Invalidates CPU weight-pack caches and hybrid-TBE dense fence before mutating slots in place. */
static void ffi_shampoo_invalidate_mutable(RtState *st, const uint64_t *hs, RtSlot *const *slots, size_t n) {
    ht_dense_invalidate(st);
    if (st->is_cuda) return;
    for (size_t i = 0; i < n; ++i) {
        if (slots[i] != NULL && !slots[i]->is_cuda) {
            rt_wpack_invalidate_slot(st, hs[i], slots[i]->host_ptr);
        }
    }
}

/* Finish work before publishing state or allowing callers to switch streams.
 * This protects the borrowed CUDA module and state even when a caller switches
 * to an unrelated stream or destroys the runtime immediately after an update. */
static int32_t ffi_shampoo_finish_cuda(RtState *st, const char *op) {
    if (rt_cuda_sync(st) == CUDA_SUCCESS) return RT_FFI_OK;
    st->poisoned = true;
    return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED %s stream did not complete", op);
}

/* -------------------------------------------------------------------------
 * 1. AdamClippy V3
 * ------------------------------------------------------------------------- */

_Static_assert(sizeof(RtFfiAdamClippyOpts) == 40 && offsetof(RtFfiAdamClippyOpts, step) == 32,
               "RtFfiAdamClippyOpts ABI must stay 40 bytes");
_Static_assert(sizeof(RtFfiAdamClippyV3Opts) == 48 && offsetof(RtFfiAdamClippyV3Opts, flags) == 40 &&
                   offsetof(RtFfiAdamClippyV3Opts, reserved) == 44,
               "RtFfiAdamClippyV3Opts ABI must stay 48 bytes");
_Static_assert(RT_FFI_ADAM_CLIPPY_FLAG_NONE == RT_ADAM_CLIPPY_FLAG_NONE &&
                   RT_FFI_ADAM_CLIPPY_FLAG_TENSORWISE == RT_ADAM_CLIPPY_FLAG_TENSORWISE,
               "AdamClippy V3 flag bits must match rt_cuda_shampoo.h");

static int32_t ffi_adam_clippy_step_impl(RtFfiState *handle, uint64_t weights_h, uint64_t shadow_h, uint64_t grad_h,
                                         uint64_t m_h, uint64_t v_h, uint64_t v_max_h,
                                         const rt_adam_clippy_v3_options_t *v3, const char *op) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_shampoo_check_session(st, op);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (v3 == NULL) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s: NULL opts", op));
    }

    RtSlot *sw = NULL, *ss = NULL, *sg = NULL, *sm = NULL, *sv = NULL, *svm = NULL;
    if ((rc = ffi_shampoo_lookup_tensor(st, weights_h, "weights", true, &sw)) != RT_FFI_OK) return ffi_leave(rc);
    if ((rc = ffi_shampoo_lookup_tensor(st, grad_h, "grad", false, &sg)) != RT_FFI_OK) return ffi_leave(rc);
    if ((rc = ffi_shampoo_lookup_tensor(st, m_h, "m", true, &sm)) != RT_FFI_OK) return ffi_leave(rc);
    if ((rc = ffi_shampoo_lookup_tensor(st, v_h, "v", true, &sv)) != RT_FFI_OK) return ffi_leave(rc);
    if (shadow_h != 0 && (rc = ffi_shampoo_lookup_tensor(st, shadow_h, "shadow", true, &ss)) != RT_FFI_OK) {
        return ffi_leave(rc);
    }
    if (v_max_h != 0 && (rc = ffi_shampoo_lookup_tensor(st, v_max_h, "v_max", true, &svm)) != RT_FFI_OK) {
        return ffi_leave(rc);
    }

    W2gFfiSlot ws[6];
    w2gf_pack_slot(&ws[0], weights_h, sw);
    w2gf_pack_slot(&ws[1], grad_h, sg);
    w2gf_pack_slot(&ws[2], m_h, sm);
    w2gf_pack_slot(&ws[3], v_h, sv);
    w2gf_pack_slot(&ws[4], shadow_h, ss);
    w2gf_pack_slot(&ws[5], v_max_h, svm);
    W2gFfiOut vout = {0};
    int64_t vrc = w2gf_as_adam_validate_slots((const uint8_t *)ws, (int64_t)sizeof(ws),
                                              (uint8_t *)&vout, (int64_t)sizeof(vout));
    if (vrc != 0) {
        if (vrc <= 5) return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_BAD_DTYPE %s: invalid tensor dtype (%d)", op, (int)vrc));
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s: %s", op,
                                  vrc == 6 ? "element count out of uint32 range"
                                           : (vrc == 7 ? "tensor numel mismatch" : "buffers must not alias")));
    }
    rt_shampoo_dtype_t gdt = (rt_shampoo_dtype_t)vout.v0;
    int64_t count64 = vout.v1;

    if (!rt_shampoo_adam_v3_valid(gdt, v3)) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                  "ERR_INVALID_ARG %s: invalid hyperparameters or flags (check step>=1, "
                                  "lr/wd/grad_scale/gamma>=0, 0<=beta1<1, 0<=beta2<=1, eps>0, finite, reserved==0)",
                                  op));
    }

    uint64_t mut_hs[5] = {weights_h, m_h, v_h, shadow_h, v_max_h};
    RtSlot *mut_slots[5] = {sw, sm, sv, ss, svm};
    ffi_shampoo_invalidate_mutable(st, mut_hs, mut_slots, 5);

    uint32_t count = (uint32_t)count64;
    if (st->is_cuda) {
        if (!ffi_join_async_if_pending(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed"));
        }
        rt_cuda_shampoo_t *cu = NULL;
        rc = ffi_shampoo_cu_ensure(st, g_ffi_active_slot->session_id, &cu);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        rt_shampoo_status_t sr = rt_cuda_adam_clippy_v3_step(
            cu, sw->dev_ptr, ss != NULL ? ss->dev_ptr : 0, sg->dev_ptr, sm->dev_ptr, sv->dev_ptr,
            svm != NULL ? svm->dev_ptr : 0, count, gdt, v3);
        if (count > 0) {
            if (sr == RT_SHAMPOO_OK) {
                if ((v3->flags & RT_ADAM_CLIPPY_FLAG_TENSORWISE) != 0u) {
                    uint32_t grid = rt_shampoo_grid(count);
                    if (grid > RT_SHAMPOO_REDUCTION_BLOCKS) grid = RT_SHAMPOO_REDUCTION_BLOCKS;
                    st->cuda_launches += (grid > 1u) ? 3u : 2u;
                } else {
                    st->cuda_launches++;
                }
            }
            rc = ffi_shampoo_finish_cuda(st, op);
            if (rc != RT_FFI_OK) return ffi_leave(rc);
        }
        return ffi_leave(ffi_shampoo_map_status(sr, op));
    }
    rt_shampoo_status_t sr = rt_cpu_adam_clippy_v3_step(
        (float *)sw->host_ptr, ss != NULL ? (uint16_t *)ss->host_ptr : NULL, sg->host_ptr, (float *)sm->host_ptr,
        (float *)sv->host_ptr, svm != NULL ? (float *)svm->host_ptr : NULL, count, gdt, v3);
    return ffi_leave(ffi_shampoo_map_status(sr, op));
}

RT_FFI_API int32_t alien_ml_ffi_adam_clippy_step(RtFfiState *handle, uint64_t weights_h, uint64_t shadow_h,
                                                 uint64_t grad_h, uint64_t m_h, uint64_t v_h, uint64_t v_max_h,
                                                 const RtFfiAdamClippyOpts *opts) {
    if (opts == NULL) {
        return ffi_adam_clippy_step_impl(handle, weights_h, shadow_h, grad_h, m_h, v_h, v_max_h, NULL,
                                         "adam_clippy_step");
    }
    rt_adam_clippy_v3_options_t v3;
    memset(&v3, 0, sizeof(v3));
    v3.base.lr = opts->lr;
    v3.base.beta1 = opts->beta1;
    v3.base.beta2 = opts->beta2;
    v3.base.eps = opts->eps;
    v3.base.weight_decay = opts->weight_decay;
    v3.base.grad_scale = opts->grad_scale;
    v3.base.gamma1 = opts->gamma1;
    v3.base.gamma2 = opts->gamma2;
    v3.base.step = opts->step;
    v3.flags = RT_ADAM_CLIPPY_FLAG_NONE;
    v3.reserved = 0u;
    return ffi_adam_clippy_step_impl(handle, weights_h, shadow_h, grad_h, m_h, v_h, v_max_h, &v3, "adam_clippy_step");
}

RT_FFI_API int32_t alien_ml_ffi_adam_clippy_v3_step(RtFfiState *handle, uint64_t weights_h, uint64_t shadow_h,
                                                    uint64_t grad_h, uint64_t m_h, uint64_t v_h, uint64_t v_max_h,
                                                    const RtFfiAdamClippyV3Opts *opts) {
    if (opts == NULL) {
        return ffi_adam_clippy_step_impl(handle, weights_h, shadow_h, grad_h, m_h, v_h, v_max_h, NULL,
                                         "adam_clippy_v3_step");
    }
    rt_adam_clippy_v3_options_t v3;
    memset(&v3, 0, sizeof(v3));
    v3.base.lr = opts->lr;
    v3.base.beta1 = opts->beta1;
    v3.base.beta2 = opts->beta2;
    v3.base.eps = opts->eps;
    v3.base.weight_decay = opts->weight_decay;
    v3.base.grad_scale = opts->grad_scale;
    v3.base.gamma1 = opts->gamma1;
    v3.base.gamma2 = opts->gamma2;
    v3.base.step = opts->step;
    v3.flags = opts->flags;
    v3.reserved = opts->reserved;
    return ffi_adam_clippy_step_impl(handle, weights_h, shadow_h, grad_h, m_h, v_h, v_max_h, &v3,
                                     "adam_clippy_v3_step");
}

/* -------------------------------------------------------------------------
 * 2. Distributed Shampoo state create / step / destroy
 * ------------------------------------------------------------------------- */

RT_FFI_API int32_t alien_ml_ffi_shampoo_create(RtFfiState *handle, uint32_t rows, uint32_t cols, uint32_t block,
                                               uint32_t rank, uint32_t world, uint64_t *out_shampoo_h) {
    if (out_shampoo_h == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG shampoo_create: NULL out_shampoo_h");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    *out_shampoo_h = 0;
    rc = ffi_shampoo_check_session(st, "shampoo_create");
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    int64_t eff_b = w2gf_as_shampoo_create_check(rows, cols, block, rank, world, (int64_t)RT_MAX_SLOT_BYTES);
    if (eff_b <= 0) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                  "ERR_INVALID_ARG shampoo_create: invalid rows/cols/block/rank/world"));
    }
    uint32_t eff_block = (uint32_t)eff_b;
    if (g_ffi_shampoo_next_gen >= FFI_SHAMPOO_GEN_MAX) {
        return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM shampoo state generation counter exhausted"));
    }

    size_t idx = 0;
    rc = ffi_shampoo_alloc_state_slot(&idx);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    rt_cuda_shampoo_t *cu = NULL;
    if (st->is_cuda) {
        if (!ffi_join_async_if_pending(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed"));
        }
        rc = ffi_shampoo_cu_ensure(st, g_ffi_active_slot->session_id, &cu);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
    }

    rt_cuda_shampoo_state_t *s = NULL;
    rt_shampoo_status_t sr = rt_shampoo_state_init(&s, cu, rows, cols, eff_block, rank, world);
    if (sr != RT_SHAMPOO_OK) {
        return ffi_leave(ffi_shampoo_map_status(sr, "shampoo_create"));
    }

    if (cu != NULL && s->dev_state != 0) {
        rc = ffi_shampoo_finish_cuda(st, "shampoo_create");
        if (rc != RT_FFI_OK) {
            s->cu = NULL; /* An unsuccessful drain cannot prove the device buffers are idle. */
            rt_shampoo_state_destroy(s);
            return ffi_leave(rc);
        }
    }

    uint64_t gen = ++g_ffi_shampoo_next_gen;
    FfiShampooStateEntry *e = &g_ffi_shampoo_states[idx];
    e->in_use = true;
    e->is_cuda = st->is_cuda;
    e->sid = g_ffi_active_slot->session_id;
    e->gen = gen;
    e->rows = rows;
    e->cols = cols;
    e->block = eff_block;
    e->rank = rank;
    e->world = world;
    e->state = s;
    g_ffi_shampoo_states_live++;

    *out_shampoo_h = ffi_shampoo_make_handle(idx, gen);
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_shampoo_step(RtFfiState *handle, uint64_t shampoo_h, uint64_t weights_h,
                                             uint64_t grad_h, const RtFfiShampooOpts *opts) {
    if (opts == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG shampoo_step: NULL opts");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_shampoo_check_session(st, "shampoo_step");
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    FfiShampooStateEntry *e = ffi_shampoo_lookup_state(g_ffi_active_slot->session_id, shampoo_h);
    if (e == NULL) {
        return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale or foreign shampoo state handle"));
    }
    if (e->is_cuda != st->is_cuda) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED_BACKEND shampoo state backend mismatch"));
    }
    if (e->state->failed) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                  "ERR_INVALID_ARG shampoo_step: state previously failed; destroy and recreate"));
    }

    RtSlot *sw = NULL, *sg = NULL;
    if ((rc = ffi_shampoo_lookup_tensor(st, weights_h, "weights", true, &sw)) != RT_FFI_OK) return ffi_leave(rc);
    if ((rc = ffi_shampoo_lookup_tensor(st, grad_h, "grad", false, &sg)) != RT_FFI_OK) return ffi_leave(rc);
    W2gFfiSlot ws[2];
    w2gf_pack_slot(&ws[0], weights_h, sw);
    w2gf_pack_slot(&ws[1], grad_h, sg);
    int64_t vrc = w2gf_as_shampoo_step_validate((const uint8_t *)ws, (int64_t)sizeof(ws),
                                                (int64_t)e->rows, (int64_t)e->cols, (int64_t)opts->graft);
    if (vrc != 0) {
        if (vrc == 1) return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_BAD_DTYPE shampoo_step: weights and grad must be f32"));
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG shampoo_step: %s",
                                  vrc == 2 ? "tensor shape mismatch"
                                           : (vrc == 3 ? "weights and grad must not alias" : "unknown graft mode")));
    }
    rt_shampoo_options_t so;
    so.lr = opts->lr;
    so.beta1 = opts->beta1;
    so.beta2 = opts->beta2;
    so.eps = opts->eps;
    so.weight_decay = opts->weight_decay;
    so.graft = (rt_shampoo_graft_t)opts->graft;
    so.root_iterations = opts->root_iterations;
    if (!rt_shampoo_step_valid(e->state, &so)) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                  "ERR_INVALID_ARG shampoo_step: invalid hyperparameters or changed beta/graft"));
    }

    ffi_shampoo_invalidate_mutable(st, &weights_h, &sw, 1);

    if (st->is_cuda) {
        if (!ffi_join_async_if_pending(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed"));
        }
        e->state->cu->stream = st->cu.stream;
        rt_shampoo_status_t sr = rt_cuda_shampoo_step(e->state, sw->dev_ptr, sg->dev_ptr, &so);
        if (sr == RT_SHAMPOO_OK && e->state->count > 0) st->cuda_launches++;
        if (sr == RT_SHAMPOO_BACKEND) {
            rc = ffi_shampoo_finish_cuda(st, "shampoo_step");
            if (rc != RT_FFI_OK) return ffi_leave(rc);
        }
        return ffi_leave(ffi_shampoo_map_status(sr, "shampoo_step"));
    }
    rt_shampoo_status_t sr = rt_cpu_shampoo_step(e->state, (float *)sw->host_ptr, (const float *)sg->host_ptr, &so);
    return ffi_leave(ffi_shampoo_map_status(sr, "shampoo_step"));
}

RT_FFI_API int32_t alien_ml_ffi_shampoo_destroy(RtFfiState *handle, uint64_t shampoo_h) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_shampoo_check_session(st, "shampoo_destroy");
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    FfiShampooStateEntry *e = ffi_shampoo_lookup_state(g_ffi_active_slot->session_id, shampoo_h);
    if (e == NULL) {
        return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale or foreign shampoo state handle"));
    }
    if (e->state->cu != NULL && st->is_cuda) {
        e->state->cu->stream = st->cu.stream;
    }
    rt_shampoo_state_destroy(e->state);
    e->state = NULL;
    e->in_use = false;
    e->sid = 0;
    if (g_ffi_shampoo_states_live > 0) g_ffi_shampoo_states_live--;
    if (g_ffi_shampoo_states_live == 0 && g_ffi_shampoo_states != NULL) {
        free(g_ffi_shampoo_states);
        g_ffi_shampoo_states = NULL;
        g_ffi_shampoo_states_cap = 0;
    }
    return ffi_leave(RT_FFI_OK);
}

/* -------------------------------------------------------------------------
 * 3. Indexed RowwiseAdagrad
 * ------------------------------------------------------------------------- */

RT_FFI_API int32_t alien_ml_ffi_rowwise_adagrad_step(RtFfiState *handle, uint64_t weights_h, uint64_t acc_h,
                                                     uint64_t indices_h, uint64_t grad_h,
                                                     uint32_t rows, uint32_t cols, uint32_t count,
                                                     float lr, float eps, float weight_decay) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_shampoo_check_session(st, "rowwise_adagrad_step");
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    RtSlot *sw = NULL, *sa = NULL, *si = NULL, *sg = NULL;
    if ((rc = ffi_shampoo_lookup_tensor(st, weights_h, "weights", true, &sw)) != RT_FFI_OK) return ffi_leave(rc);
    if ((rc = ffi_shampoo_lookup_tensor(st, acc_h, "acc", true, &sa)) != RT_FFI_OK) return ffi_leave(rc);
    if ((rc = ffi_shampoo_lookup_tensor(st, indices_h, "indices", false, &si)) != RT_FFI_OK) return ffi_leave(rc);
    if ((rc = ffi_shampoo_lookup_tensor(st, grad_h, "grad", false, &sg)) != RT_FFI_OK) return ffi_leave(rc);

    W2gFfiSlot ws[4];
    w2gf_pack_slot(&ws[0], weights_h, sw);
    w2gf_pack_slot(&ws[1], acc_h, sa);
    w2gf_pack_slot(&ws[2], indices_h, si);
    w2gf_pack_slot(&ws[3], grad_h, sg);
    W2gFfiOut vout = {0};
    int64_t rc_arg = (int64_t)(((uint64_t)rows << 32) | (uint64_t)cols);
    int64_t vrc = w2gf_as_rowwise_validate_slots((const uint8_t *)ws, (int64_t)sizeof(ws), rc_arg,
                                                 (int64_t)count, (uint8_t *)&vout, (int64_t)sizeof(vout));
    if (vrc != 0) {
        if (vrc <= 4) return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_BAD_DTYPE rowwise_adagrad_step: bad dtype (%d)", (int)vrc));
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG rowwise_adagrad_step: invalid shape or aliasing (%d)", (int)vrc));
    }
    rt_shampoo_dtype_t wt = (rt_shampoo_dtype_t)vout.v0, gt = (rt_shampoo_dtype_t)vout.v1;
    if (!rt_shampoo_sparse_valid(rows, cols, count, wt, gt, lr, eps, weight_decay)) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                  "ERR_INVALID_ARG rowwise_adagrad_step: invalid dimensions or hyperparameters"));
    }

    uint64_t mut_hs[2] = {weights_h, acc_h};
    RtSlot *mut_slots[2] = {sw, sa};
    ffi_shampoo_invalidate_mutable(st, mut_hs, mut_slots, 2);

    if (st->is_cuda) {
        if (!ffi_join_async_if_pending(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed"));
        }
        rt_cuda_shampoo_t *cu = NULL;
        rc = ffi_shampoo_cu_ensure(st, g_ffi_active_slot->session_id, &cu);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        rt_shampoo_status_t sr = rt_cuda_rowwise_adagrad_sparse(
            cu, sw->dev_ptr, sa->dev_ptr, si->dev_ptr, sg->dev_ptr, rows, cols, count, wt, gt, lr, eps, weight_decay);
        if (count > 0) {
            if (sr == RT_SHAMPOO_OK) st->cuda_launches++;
            rc = ffi_shampoo_finish_cuda(st, "rowwise_adagrad_step");
            if (rc != RT_FFI_OK) return ffi_leave(rc);
        }
        return ffi_leave(ffi_shampoo_map_status(sr, "rowwise_adagrad_step"));
    }
    rt_shampoo_status_t sr = rt_cpu_rowwise_adagrad(
        sw->host_ptr, (float *)sa->host_ptr, (const uint32_t *)si->host_ptr, sg->host_ptr,
        rows, cols, count, wt, gt, lr, eps, weight_decay);
    return ffi_leave(ffi_shampoo_map_status(sr, "rowwise_adagrad_step"));
}

/* -------------------------------------------------------------------------
 * Self-contained C self-test (enabled under -DALIEN_ML_RT_FFI_SELFTEST)
 * ------------------------------------------------------------------------- */
#ifdef ALIEN_ML_RT_FFI_SELFTEST
#ifndef ALIEN_ML_HAVE_W4A_LEAVES
static int rt_ffi_shampoo_selftest(void) {
    fprintf(stderr, "[FAIL] shampoo_ffi: selftest requires -DALIEN_ML_HAVE_W4A_LEAVES + rt_cuda_shampoo_leaves.o\n");
    return 1;
}
#else

static int g_sh_st_fail = 0;

static void sh_st_chk(bool ok, const char *what) {
    if (!ok) {
        fprintf(stderr, "[FAIL] shampoo_ffi: %s (last_error=%s)\n", what, alien_ml_ffi_last_error());
        g_sh_st_fail++;
    }
}

/* Read the active-stream completion counter without submitting a sync. */
static uint64_t sh_st_syncs(RtFfiState *handle) {
    RtState *st = NULL;
    if (ffi_enter(handle, false, &st) != RT_FFI_OK) return 0;
    uint64_t n = st->cuda_syncs;
    (void)ffi_leave(RT_FFI_OK);
    return n;
}

static uint64_t sh_st_launches(RtFfiState *handle) {
    RtState *st = NULL;
    if (ffi_enter(handle, false, &st) != RT_FFI_OK) return 0;
    uint64_t n = st->cuda_launches;
    (void)ffi_leave(RT_FFI_OK);
    return n;
}

typedef struct {
    RtFfiState *st;
    int tid;
    int errs;
} ShStThreadArg;

static void *sh_st_concurrent_worker(void *arg) {
    ShStThreadArg *a = (ShStThreadArg *)arg;
    float w[16], g[16], m[16], v[16];
    for (int i = 0; i < 16; ++i) {
        w[i] = (float)(a->tid + 1) * 0.25f + (float)i * 0.0625f;
        g[i] = ((i % 2) ? 0.5f : -0.5f);
        m[i] = 0.0f;
        v[i] = 0.0f;
    }
    uint64_t hw = 0, hg = 0, hm = 0, hv = 0, sh = 0;
    if (alien_ml_ffi_upload_f32(a->st, w, 16, &hw) != RT_FFI_OK ||
        alien_ml_ffi_upload_f32(a->st, g, 16, &hg) != RT_FFI_OK ||
        alien_ml_ffi_upload_f32(a->st, m, 16, &hm) != RT_FFI_OK ||
        alien_ml_ffi_upload_f32(a->st, v, 16, &hv) != RT_FFI_OK ||
        alien_ml_ffi_shampoo_create(a->st, 4, 4, 4, 0, 1, &sh) != RT_FFI_OK) {
        a->errs++;
        return NULL;
    }
    RtFfiAdamClippyOpts ao = {0.01f, 0.9f, 0.999f, 1e-6f, 0.01f, 1.0f, 0.1f, 0.01f, 1};
    RtFfiShampooOpts so = {0.05f, 0.75f, 0.875f, 1e-3f, 0.01f, RT_FFI_SHAMPOO_GRAFT_ADAM, 0};
    for (int it = 0; it < 8; ++it) {
        ao.step = (uint64_t)(it + 1);
        if (alien_ml_ffi_adam_clippy_step(a->st, hw, 0, hg, hm, hv, 0, &ao) != RT_FFI_OK) a->errs++;
        if (alien_ml_ffi_shampoo_step(a->st, sh, hw, hg, &so) != RT_FFI_OK) a->errs++;
    }
    if (alien_ml_ffi_shampoo_destroy(a->st, sh) != RT_FFI_OK) a->errs++;
    if (alien_ml_ffi_free(a->st, hw) != RT_FFI_OK || alien_ml_ffi_free(a->st, hg) != RT_FFI_OK ||
        alien_ml_ffi_free(a->st, hm) != RT_FFI_OK || alien_ml_ffi_free(a->st, hv) != RT_FFI_OK) {
        a->errs++;
    }
    return NULL;
}

static int rt_ffi_shampoo_selftest(void) {
    g_sh_st_fail = 0;
    RtFfiState *s1 = alien_ml_ffi_gpu_create("cpu", -1, 2);
    RtFfiState *s2 = alien_ml_ffi_gpu_create("cpu", -1, 1);
    sh_st_chk(s1 != NULL && s2 != NULL, "create two cpu sessions");
    if (!s1 || !s2) {
        if (s1) alien_ml_ffi_destroy(s1);
        if (s2) alien_ml_ffi_destroy(s2);
        return 1;
    }

    /* 1. AdamClippy V3 parity (f32 + bf16 grad, shadow, v_max) + error paths. */
    {
        enum { N = 65 };
        float w[N], m[N], v[N], vm[N], g[N];
        float rw[N], rm[N], rv[N], rvm[N];
        uint16_t gb[N], sh_ref[N], sh_out[N];
        for (unsigned i = 0; i < N; ++i) {
            rw[i] = w[i] = ((int)(i % 15) - 7) * 0.125f;
            rm[i] = m[i] = 0.0f;
            rv[i] = v[i] = 0.0f;
            rvm[i] = vm[i] = 0.0f;
            sh_ref[i] = 0;
            sh_out[i] = 0;
        }
        uint64_t hw = 0, hs = 0, hgf = 0, hgb = 0, hm = 0, hv = 0, hvm = 0;
        sh_st_chk(alien_ml_ffi_upload_f32(s1, w, N, &hw) == RT_FFI_OK &&
                      alien_ml_ffi_upload(s1, RT_FFI_BF16, sh_out, N, &hs) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, w, N, &hgf) == RT_FFI_OK &&
                      alien_ml_ffi_upload(s1, RT_FFI_BF16, sh_out, N, &hgb) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, m, N, &hm) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, v, N, &hv) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, vm, N, &hvm) == RT_FFI_OK,
                  "adam upload tensors");
        RtFfiAdamClippyOpts opts = {0.0625f, 0.75f, 0.875f, 1e-4f, 0.125f, 0.5f, 0.03125f, 0.00390625f, 1};
        rt_adam_clippy_options_t ro = {opts.lr, opts.beta1, opts.beta2, opts.eps, opts.weight_decay,
                                       opts.grad_scale, opts.gamma1, opts.gamma2, 1};
        for (uint64_t step = 1; step <= 4; ++step) {
            opts.step = ro.step = step;
            bool mixed = (step % 2) == 1;
            bool ams = step <= 3;
            for (unsigned i = 0; i < N; ++i) {
                g[i] = ((int)(i % 33) - 16) * (step == 1 ? 0.5f : 0.0078125f);
                gb[i] = rt_shampoo_narrow(g[i], RT_SHAMPOO_BF16);
            }
            sh_st_chk(alien_ml_ffi_write(s1, mixed ? hgb : hgf, mixed ? (const void *)gb : (const void *)g,
                                         mixed ? sizeof(gb) : sizeof(g)) == RT_FFI_OK,
                      "adam write grad");
            sh_st_chk(rt_cpu_adam_clippy_step(rw, mixed ? sh_ref : NULL, mixed ? (const void *)gb : (const void *)g,
                                              rm, rv, ams ? rvm : NULL, N,
                                              mixed ? RT_SHAMPOO_BF16 : RT_SHAMPOO_F32, &ro) == RT_SHAMPOO_OK,
                      "adam cpu ref");
            sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, mixed ? hs : 0, mixed ? hgb : hgf, hm, hv,
                                                    ams ? hvm : 0, &opts) == RT_FFI_OK,
                      "adam ffi step");
            int64_t got = 0;
            uint64_t got_b = 0;
            sh_st_chk(alien_ml_ffi_download_f32(s1, hw, w, N, &got) == RT_FFI_OK && got == N &&
                          memcmp(w, rw, sizeof(w)) == 0,
                      "adam weights bit-exact");
            sh_st_chk(alien_ml_ffi_download_f32(s1, hm, m, N, &got) == RT_FFI_OK && memcmp(m, rm, sizeof(m)) == 0 &&
                          alien_ml_ffi_download_f32(s1, hv, v, N, &got) == RT_FFI_OK && memcmp(v, rv, sizeof(v)) == 0 &&
                          alien_ml_ffi_download_f32(s1, hvm, vm, N, &got) == RT_FFI_OK &&
                          memcmp(vm, rvm, sizeof(vm)) == 0,
                      "adam moments bit-exact");
            if (mixed) {
                sh_st_chk(alien_ml_ffi_download(s1, hs, sh_out, sizeof(sh_out), &got_b) == RT_FFI_OK &&
                              got_b == sizeof(sh_out) && memcmp(sh_out, sh_ref, sizeof(sh_out)) == 0,
                          "adam bf16 shadow bit-exact");
            }
        }
        /* Negative checks: NULL opts, alias, wrong dtype, wrong shape, bad hyperparams, stale handle. */
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, 0, hgf, hm, hv, 0, NULL) == RT_FFI_E_INVAL,
                  "adam NULL opts rejected");
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, 0, hgf, hw, hv, 0, &opts) == RT_FFI_E_INVAL,
                  "adam weights==m alias rejected");
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, hgf, hgf, hm, hv, 0, &opts) == RT_FFI_E_DTYPE,
                  "adam f32 shadow dtype rejected");
        uint64_t hf16 = 0, hshort = 0;
        uint16_t f16_buf[N] = {0};
        sh_st_chk(alien_ml_ffi_upload(s1, RT_FFI_F16, f16_buf, N, &hf16) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, w, N - 1, &hshort) == RT_FFI_OK,
                  "adam bad-tensor setup");
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, 0, hf16, hm, hv, 0, &opts) == RT_FFI_E_DTYPE,
                  "adam f16 grad rejected");
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, 0, hshort, hm, hv, 0, &opts) == RT_FFI_E_INVAL,
                  "adam shape mismatch rejected");
        RtFfiAdamClippyOpts bad = opts;
        bad.step = 0;
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, 0, hgf, hm, hv, 0, &bad) == RT_FFI_E_INVAL,
                  "adam step==0 rejected");
        bad = opts;
        bad.eps = 0.0f;
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, 0, hgf, hm, hv, 0, &bad) == RT_FFI_E_INVAL,
                  "adam eps==0 rejected");
        bad = opts;
        bad.beta1 = 1.0f;
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, 0, hgf, hm, hv, 0, &bad) == RT_FFI_E_INVAL,
                  "adam beta1==1 rejected");
        bad = opts;
        bad.beta2 = 1.0001f;
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, 0, hgf, hm, hv, 0, &bad) == RT_FFI_E_INVAL,
                  "adam beta2>1 rejected");
        bad = opts;
        bad.lr = NAN;
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hw, 0, hgf, hm, hv, 0, &bad) == RT_FFI_E_INVAL,
                  "adam NaN lr rejected");
        sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, 0, 0, hgf, hm, hv, 0, &opts) == RT_FFI_E_STALE,
                  "adam zero weights handle rejected");
        /* AdamClippy V3: beta2 == 1.0 (Adagrad-hybrid cumulative v) + opt-in tensorwise clipping. */
        {
            enum { NV3 = 513 };
            float wv3[NV3], mv3[NV3], vv3[NV3], vmv3[NV3], gv3[NV3];
            float rwv3[NV3], rmv3[NV3], rvv3[NV3], rvmv3[NV3];
            uint16_t gbv3[NV3], shv3[NV3], rshv3[NV3];
            for (unsigned i = 0; i < NV3; ++i) {
                rwv3[i] = wv3[i] = ((int)(i % 19) - 9) * 0.125f;
                rmv3[i] = mv3[i] = 0.0f;
                rvv3[i] = vv3[i] = 0.0f;
                rvmv3[i] = vmv3[i] = 0.0f;
                shv3[i] = rshv3[i] = 0u;
            }
            uint64_t hvw = 0, hvs = 0, hvgf = 0, hvgb = 0, hvm1 = 0, hvv = 0, hvvmax = 0;
            sh_st_chk(alien_ml_ffi_upload_f32(s1, wv3, NV3, &hvw) == RT_FFI_OK &&
                          alien_ml_ffi_upload(s1, RT_FFI_BF16, shv3, NV3, &hvs) == RT_FFI_OK &&
                          alien_ml_ffi_upload_f32(s1, wv3, NV3, &hvgf) == RT_FFI_OK &&
                          alien_ml_ffi_upload(s1, RT_FFI_BF16, shv3, NV3, &hvgb) == RT_FFI_OK &&
                          alien_ml_ffi_upload_f32(s1, mv3, NV3, &hvm1) == RT_FFI_OK &&
                          alien_ml_ffi_upload_f32(s1, vv3, NV3, &hvv) == RT_FFI_OK &&
                          alien_ml_ffi_upload_f32(s1, vmv3, NV3, &hvvmax) == RT_FFI_OK,
                      "adam v3 upload tensors");
            RtFfiAdamClippyV3Opts v3o = {0.0625f, 0.75f, 1.0f, 1e-4f, 0.125f, 0.5f,
                                         0.03125f, 0.00390625f, 1, RT_FFI_ADAM_CLIPPY_FLAG_TENSORWISE, 0};
            rt_adam_clippy_v3_options_t rv3 = {{v3o.lr, v3o.beta1, v3o.beta2, v3o.eps, v3o.weight_decay,
                                                v3o.grad_scale, v3o.gamma1, v3o.gamma2, 1},
                                               RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0};
            for (uint64_t step = 1; step <= 4; ++step) {
                v3o.step = rv3.base.step = step;
                bool mixed = (step % 2) == 1;
                bool ams = step <= 2;
                v3o.flags = rv3.flags = (step == 3) ? RT_FFI_ADAM_CLIPPY_FLAG_NONE : RT_FFI_ADAM_CLIPPY_FLAG_TENSORWISE;
                for (unsigned i = 0; i < NV3; ++i) {
                    gv3[i] = ((int)(i % 37) - 18) * (step == 1 ? 0.5f : 0.015625f);
                    gbv3[i] = rt_shampoo_narrow(gv3[i], RT_SHAMPOO_BF16);
                }
                sh_st_chk(alien_ml_ffi_write(s1, mixed ? hvgb : hvgf,
                                             mixed ? (const void *)gbv3 : (const void *)gv3,
                                             mixed ? sizeof(gbv3) : sizeof(gv3)) == RT_FFI_OK,
                          "adam v3 write grad");
                sh_st_chk(rt_cpu_adam_clippy_v3_step(rwv3, mixed ? rshv3 : NULL,
                                                     mixed ? (const void *)gbv3 : (const void *)gv3, rmv3, rvv3,
                                                     ams ? rvmv3 : NULL, NV3,
                                                     mixed ? RT_SHAMPOO_BF16 : RT_SHAMPOO_F32, &rv3) == RT_SHAMPOO_OK,
                          "adam v3 cpu ref");
                sh_st_chk(alien_ml_ffi_adam_clippy_v3_step(s1, hvw, mixed ? hvs : 0, mixed ? hvgb : hvgf,
                                                           hvm1, hvv, ams ? hvvmax : 0, &v3o) == RT_FFI_OK,
                          "adam v3 ffi step");
                int64_t got = 0;
                uint64_t got_b = 0;
                sh_st_chk(alien_ml_ffi_download_f32(s1, hvw, wv3, NV3, &got) == RT_FFI_OK && got == NV3 &&
                              memcmp(wv3, rwv3, sizeof(wv3)) == 0,
                          "adam v3 weights bit-exact");
                sh_st_chk(alien_ml_ffi_download_f32(s1, hvm1, mv3, NV3, &got) == RT_FFI_OK &&
                              memcmp(mv3, rmv3, sizeof(mv3)) == 0 &&
                              alien_ml_ffi_download_f32(s1, hvv, vv3, NV3, &got) == RT_FFI_OK &&
                              memcmp(vv3, rvv3, sizeof(vv3)) == 0,
                          "adam v3 moments bit-exact (cumulative v)");
                if (mixed) {
                    sh_st_chk(alien_ml_ffi_download(s1, hvs, shv3, sizeof(shv3), &got_b) == RT_FFI_OK &&
                                  got_b == sizeof(shv3) && memcmp(shv3, rshv3, sizeof(shv3)) == 0,
                              "adam v3 bf16 shadow bit-exact");
                }
            }
            /* Base entrypoint also accepts beta2 == 1.0 seamlessly (backward-compatible 40B ABI). */
            RtFfiAdamClippyOpts b2one = opts;
            b2one.beta2 = 1.0f;
            b2one.step = 5;
            sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, hvw, 0, hvgf, hvm1, hvv, 0, &b2one) == RT_FFI_OK,
                      "adam base entrypoint accepts beta2==1.0");
            /* Negative checks for V3 entrypoint: NULL opts, unknown flags, non-zero reserved, beta2>1. */
            sh_st_chk(alien_ml_ffi_adam_clippy_v3_step(s1, hvw, 0, hvgf, hvm1, hvv, 0, NULL) == RT_FFI_E_INVAL,
                      "adam v3 NULL opts rejected");
            RtFfiAdamClippyV3Opts badv3 = v3o;
            badv3.flags = 2u;
            sh_st_chk(alien_ml_ffi_adam_clippy_v3_step(s1, hvw, 0, hvgf, hvm1, hvv, 0, &badv3) == RT_FFI_E_INVAL,
                      "adam v3 unknown flags rejected");
            badv3 = v3o;
            badv3.reserved = 1u;
            sh_st_chk(alien_ml_ffi_adam_clippy_v3_step(s1, hvw, 0, hvgf, hvm1, hvv, 0, &badv3) == RT_FFI_E_INVAL,
                      "adam v3 non-zero reserved rejected");
            badv3 = v3o;
            badv3.beta2 = 1.0001f;
            sh_st_chk(alien_ml_ffi_adam_clippy_v3_step(s1, hvw, 0, hvgf, hvm1, hvv, 0, &badv3) == RT_FFI_E_INVAL,
                      "adam v3 beta2>1 rejected");
            alien_ml_ffi_free(s1, hvw); alien_ml_ffi_free(s1, hvs); alien_ml_ffi_free(s1, hvgf);
            alien_ml_ffi_free(s1, hvgb); alien_ml_ffi_free(s1, hvm1); alien_ml_ffi_free(s1, hvv);
            alien_ml_ffi_free(s1, hvvmax);
        }
        /* Zero-element AdamClippy succeeds. */
        uint64_t ez1 = 0, ez2 = 0, ez3 = 0, ez4 = 0;
        sh_st_chk(alien_ml_ffi_upload_f32(s1, NULL, 0, &ez1) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, NULL, 0, &ez2) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, NULL, 0, &ez3) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, NULL, 0, &ez4) == RT_FFI_OK &&
                      alien_ml_ffi_adam_clippy_step(s1, ez1, 0, ez2, ez3, ez4, 0, &opts) == RT_FFI_OK,
                  "adam 0-element step succeeds");
        alien_ml_ffi_free(s1, ez1); alien_ml_ffi_free(s1, ez2);
        alien_ml_ffi_free(s1, ez3); alien_ml_ffi_free(s1, ez4);
        alien_ml_ffi_free(s1, hf16); alien_ml_ffi_free(s1, hshort);
        alien_ml_ffi_free(s1, hw); alien_ml_ffi_free(s1, hs); alien_ml_ffi_free(s1, hgf);
        alien_ml_ffi_free(s1, hgb); alien_ml_ffi_free(s1, hm); alien_ml_ffi_free(s1, hv);
        alien_ml_ffi_free(s1, hvm);
    }

    /* 2. Byte-range overlap detection on distinct slots (unit check of ffi_shampoo_slots_alias). */
    {
        float storage[8] = {0};
        RtSlot sa, sb;
        memset(&sa, 0, sizeof(sa));
        memset(&sb, 0, sizeof(sb));
        sa.host_ptr = storage;
        sa.nbytes = 16;
        sb.host_ptr = storage + 2;
        sb.nbytes = 16;
        sh_st_chk(ffi_shampoo_slots_alias(1, &sa, 2, &sb), "overlapping host ranges detected");
        sb.host_ptr = storage + 4;
        sh_st_chk(!ffi_shampoo_slots_alias(1, &sa, 2, &sb), "adjacent non-overlapping host ranges allowed");
    }

    /* 3. Distributed Shampoo create / step / destroy + sharding + cross-session + failure state. */
    {
        enum { Rows = 5, Cols = 7, N = Rows * Cols, B = 3 };
        float w_ref[N] = {0}, w0[N] = {0}, w1[N] = {0}, w7[N] = {0}, g[N];
        uint32_t seed = 12345;
        rt_cuda_shampoo_state_t *cpu_ref = NULL;
        sh_st_chk(rt_shampoo_state_init(&cpu_ref, NULL, Rows, Cols, B, 0, 1) == RT_SHAMPOO_OK, "shampoo ref init");
        uint64_t sh0 = 0, sh1 = 0, sh7 = 0;
        sh_st_chk(alien_ml_ffi_shampoo_create(s1, Rows, Cols, B, 0, 2, &sh0) == RT_FFI_OK &&
                      alien_ml_ffi_shampoo_create(s1, Rows, Cols, B, 1, 2, &sh1) == RT_FFI_OK &&
                      alien_ml_ffi_shampoo_create(s1, Rows, Cols, B, 7, 8, &sh7) == RT_FFI_OK &&
                      sh0 > 0 && sh0 < (UINT64_C(1) << 60),
                  "shampoo sharded create");
        uint64_t hw0 = 0, hw1 = 0, hw7 = 0, hg = 0;
        sh_st_chk(alien_ml_ffi_upload_f32(s1, w0, N, &hw0) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, w1, N, &hw1) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, w7, N, &hw7) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, w0, N, &hg) == RT_FFI_OK,
                  "shampoo upload tensors");
        RtFfiShampooOpts so = {0.125f, 0.75f, 0.875f, 0.0001f, 0.0625f, RT_FFI_SHAMPOO_GRAFT_ADAM, 0};
        rt_shampoo_options_t ro = {so.lr, so.beta1, so.beta2, so.eps, so.weight_decay, RT_SHAMPOO_ADAM, 0};
        for (int step = 0; step < 3; ++step) {
            for (unsigned j = 0; j < N; ++j) {
                seed = seed * UINT32_C(1664525) + UINT32_C(1013904223);
                g[j] = (float)((int)(seed >> 24) - 128) / 128.0f;
            }
            sh_st_chk(alien_ml_ffi_write(s1, hg, g, sizeof(g)) == RT_FFI_OK, "shampoo write grad");
            sh_st_chk(rt_cpu_shampoo_step(cpu_ref, w_ref, g, &ro) == RT_SHAMPOO_OK, "shampoo ref step");
            sh_st_chk(alien_ml_ffi_shampoo_step(s1, sh0, hw0, hg, &so) == RT_FFI_OK &&
                          alien_ml_ffi_shampoo_step(s1, sh1, hw1, hg, &so) == RT_FFI_OK &&
                          alien_ml_ffi_shampoo_step(s1, sh7, hw7, hg, &so) == RT_FFI_OK,
                      "shampoo ffi sharded steps");
        }
        int64_t got = 0;
        sh_st_chk(alien_ml_ffi_download_f32(s1, hw0, w0, N, &got) == RT_FFI_OK &&
                      alien_ml_ffi_download_f32(s1, hw1, w1, N, &got) == RT_FFI_OK &&
                      alien_ml_ffi_download_f32(s1, hw7, w7, N, &got) == RT_FFI_OK,
                  "shampoo download sharded weights");
        bool shard_ok = true;
        for (unsigned j = 0; j < N; ++j) {
            unsigned owner = (((j / Cols) / B) * ((Cols + B - 1) / B) + ((j % Cols) / B)) % 2;
            float mine = owner == 0 ? w0[j] : w1[j];
            float other = owner == 0 ? w1[j] : w0[j];
            if (other != 0.0f || w7[j] != 0.0f || fabsf(mine - w_ref[j]) >= 1e-6f) shard_ok = false;
        }
        sh_st_chk(shard_ok, "shampoo sharded weights match reference");
        rt_shampoo_state_destroy(cpu_ref);

        /* Cross-session isolation, changed beta/graft, alias, non-convergence, double destroy. */
        sh_st_chk(alien_ml_ffi_shampoo_destroy(s2, sh0) == RT_FFI_E_STALE,
                  "shampoo foreign session destroy rejected");
        RtFfiShampooOpts changed = so;
        changed.beta1 = 0.5f;
        sh_st_chk(alien_ml_ffi_shampoo_step(s1, sh0, hw0, hg, &changed) == RT_FFI_E_INVAL,
                  "shampoo changed beta1 rejected");
        changed = so;
        changed.graft = RT_FFI_SHAMPOO_GRAFT_RMSPROP;
        sh_st_chk(alien_ml_ffi_shampoo_step(s1, sh0, hw0, hg, &changed) == RT_FFI_E_INVAL,
                  "shampoo changed graft rejected");
        sh_st_chk(alien_ml_ffi_shampoo_step(s1, sh0, hw0, hw0, &so) == RT_FFI_E_INVAL,
                  "shampoo weights==grad alias rejected");
        uint64_t sh_nc = 0;
        sh_st_chk(alien_ml_ffi_shampoo_create(s1, Rows, Cols, 1024, 0, 1, &sh_nc) == RT_FFI_OK,
                  "shampoo non-conv state create");
        RtFfiShampooOpts nc_opts = so;
        nc_opts.root_iterations = 1;
        sh_st_chk(alien_ml_ffi_shampoo_step(s1, sh_nc, hw0, hg, &nc_opts) == RT_FFI_E_RPC &&
                      strstr(alien_ml_ffi_last_error(), "ERR_NO_CONVERGENCE") != NULL,
                  "shampoo non-convergence reported");
        sh_st_chk(alien_ml_ffi_shampoo_step(s1, sh_nc, hw0, hg, &so) == RT_FFI_E_INVAL,
                  "shampoo failed state refuses retry");
        sh_st_chk(alien_ml_ffi_shampoo_destroy(s1, sh_nc) == RT_FFI_OK, "shampoo failed state destroy");
        sh_st_chk(alien_ml_ffi_shampoo_destroy(s1, sh0) == RT_FFI_OK &&
                      alien_ml_ffi_shampoo_destroy(s1, sh0) == RT_FFI_E_STALE &&
                      alien_ml_ffi_shampoo_step(s1, sh0, hw0, hg, &so) == RT_FFI_E_STALE,
                  "shampoo destroy + stale double-destroy/step");
        sh_st_chk(alien_ml_ffi_shampoo_destroy(s1, sh1) == RT_FFI_OK &&
                      alien_ml_ffi_shampoo_destroy(s1, sh7) == RT_FFI_OK,
                  "shampoo destroy remaining");
        /* Invalid create args. */
        uint64_t dummy = 0;
        sh_st_chk(alien_ml_ffi_shampoo_create(s1, 0, 4, 0, 0, 1, &dummy) == RT_FFI_E_INVAL &&
                      alien_ml_ffi_shampoo_create(s1, 4, 4, 1025, 0, 1, &dummy) == RT_FFI_E_INVAL &&
                      alien_ml_ffi_shampoo_create(s1, 4, 4, 0, 2, 2, &dummy) == RT_FFI_E_INVAL &&
                      alien_ml_ffi_shampoo_create(s1, 4, 4, 0, 0, 0, &dummy) == RT_FFI_E_INVAL &&
                      alien_ml_ffi_shampoo_create(s1, 4, 4, 0, 0, 1, NULL) == RT_FFI_E_INVAL,
                  "shampoo invalid create args rejected");
        alien_ml_ffi_free(s1, hw0); alien_ml_ffi_free(s1, hw1);
        alien_ml_ffi_free(s1, hw7); alien_ml_ffi_free(s1, hg);

        /* RMSProp graft parity (2x2 diagonal). */
        float dw_ref[4] = {1.0f, 2.0f, 3.0f, -4.0f};
        float dw_out[4] = {1.0f, 2.0f, 3.0f, -4.0f};
        float dg[4] = {1.5f, 0.0f, 0.0f, -0.75f};
        rt_cuda_shampoo_state_t *rms_ref = NULL;
        uint64_t hrms = 0, hdw = 0, hdg = 0;
        RtFfiShampooOpts ropts = {0.25f, 0.75f, 0.875f, 0.03125f, 0.125f, RT_FFI_SHAMPOO_GRAFT_RMSPROP, 0};
        rt_shampoo_options_t ro_rms = {0.25f, 0.75f, 0.875f, 0.03125f, 0.125f, RT_SHAMPOO_RMSPROP, 0};
        sh_st_chk(rt_shampoo_state_init(&rms_ref, NULL, 2, 2, 0, 0, 1) == RT_SHAMPOO_OK &&
                      alien_ml_ffi_shampoo_create(s1, 2, 2, 0, 0, 1, &hrms) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, dw_out, 4, &hdw) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, dg, 4, &hdg) == RT_FFI_OK &&
                      rt_cpu_shampoo_step(rms_ref, dw_ref, dg, &ro_rms) == RT_SHAMPOO_OK &&
                      alien_ml_ffi_shampoo_step(s1, hrms, hdw, hdg, &ropts) == RT_FFI_OK &&
                      alien_ml_ffi_download_f32(s1, hdw, dw_out, 4, &got) == RT_FFI_OK &&
                      memcmp(dw_out, dw_ref, sizeof(dw_ref)) == 0,
                  "shampoo rmsprop graft bit-exact");
        rt_shampoo_state_destroy(rms_ref);
        sh_st_chk(alien_ml_ffi_shampoo_destroy(s1, hrms) == RT_FFI_OK, "shampoo rmsprop destroy");
        alien_ml_ffi_free(s1, hdw);
        alien_ml_ffi_free(s1, hdg);
    }

    /* 4. Indexed RowwiseAdagrad parity (f32/bf16/f16 + u32/i32 indices) + edge/error paths. */
    {
        enum { Rows = 6, Touched = 4, Cols = 19, N = Rows * Cols, G = Touched * Cols };
        uint32_t ids[Touched] = {5, 1, UINT32_MAX, 3};
        float base[N], gf[G], acc_ref[Rows], acc_out[Rows], wf_ref[N], wf_out[N];
        uint16_t wb_ref[N], wb_out[N], gb[G];
        float lr = 0.125f, eps = 0.00390625f, wd = 0.125f;
        for (unsigned i = 0; i < N; ++i) base[i] = ((int)(i % 19) - 9) * 0.0625f;
        for (unsigned i = 0; i < G; ++i) gf[i] = ((int)(i % 17) - 8) * 0.03125f;
        for (unsigned kind = 0; kind < 3; ++kind) {
            rt_shampoo_dtype_t wt = (rt_shampoo_dtype_t)kind;
            rt_shampoo_dtype_t gt = (rt_shampoo_dtype_t)((kind + 1) % 3);
            int32_t w_dt = wt == RT_SHAMPOO_F32 ? RT_FFI_F32 : (wt == RT_SHAMPOO_BF16 ? RT_FFI_BF16 : RT_FFI_F16);
            int32_t g_dt = gt == RT_SHAMPOO_F32 ? RT_FFI_F32 : (gt == RT_SHAMPOO_BF16 ? RT_FFI_BF16 : RT_FFI_F16);
            for (unsigned i = 0; i < N; ++i) {
                wf_ref[i] = wf_out[i] = base[i];
                wb_ref[i] = wb_out[i] = rt_shampoo_narrow(base[i], wt);
            }
            for (unsigned i = 0; i < G; ++i) gb[i] = rt_shampoo_narrow(gf[i], gt);
            for (unsigned i = 0; i < Rows; ++i) acc_ref[i] = acc_out[i] = 0.25f * (float)i;
            void *w_ref_p = wt == RT_SHAMPOO_F32 ? (void *)wf_ref : (void *)wb_ref;
            const void *g_p = gt == RT_SHAMPOO_F32 ? (const void *)gf : (const void *)gb;
            sh_st_chk(rt_cpu_rowwise_adagrad(w_ref_p, acc_ref, ids, g_p, Rows, Cols, Touched, wt, gt, lr, eps, wd) ==
                          RT_SHAMPOO_OK,
                      "rowwise ref");
            uint64_t hw = 0, ha = 0, hi = 0, hg = 0;
            sh_st_chk(alien_ml_ffi_upload(s1, w_dt, wt == RT_SHAMPOO_F32 ? (const void *)wf_out : (const void *)wb_out,
                                          N, &hw) == RT_FFI_OK &&
                          alien_ml_ffi_upload_f32(s1, acc_out, Rows, &ha) == RT_FFI_OK &&
                          alien_ml_ffi_upload(s1, kind == 1 ? RT_FFI_I32 : RT_FFI_U32, ids, Touched, &hi) == RT_FFI_OK &&
                          alien_ml_ffi_upload(s1, g_dt, g_p, G, &hg) == RT_FFI_OK,
                      "rowwise upload");
            sh_st_chk(alien_ml_ffi_rowwise_adagrad_step(s1, hw, ha, hi, hg, Rows, Cols, Touched, lr, eps, wd) ==
                          RT_FFI_OK,
                      "rowwise ffi step");
            uint64_t wb_got = 0;
            int64_t a_got = 0;
            sh_st_chk(alien_ml_ffi_download(s1, hw, wt == RT_SHAMPOO_F32 ? (void *)wf_out : (void *)wb_out,
                                            wt == RT_SHAMPOO_F32 ? sizeof(wf_out) : sizeof(wb_out), &wb_got) == RT_FFI_OK &&
                          alien_ml_ffi_download_f32(s1, ha, acc_out, Rows, &a_got) == RT_FFI_OK &&
                          memcmp(acc_out, acc_ref, sizeof(acc_ref)) == 0 &&
                          (wt == RT_SHAMPOO_F32 ? memcmp(wf_out, wf_ref, sizeof(wf_ref)) == 0
                                                : memcmp(wb_out, wb_ref, sizeof(wb_ref)) == 0),
                      "rowwise bit-exact parity");
            if (kind == 0) {
                sh_st_chk(alien_ml_ffi_rowwise_adagrad_step(s1, hw, ha, hi, hw, Rows, Cols, Touched, lr, eps, wd) ==
                              RT_FFI_E_INVAL,
                          "rowwise alias rejected");
                sh_st_chk(alien_ml_ffi_rowwise_adagrad_step(s1, hw, ha, hi, hg, Rows, 0, Touched, lr, eps, wd) ==
                              RT_FFI_E_INVAL,
                          "rowwise cols==0 rejected");
                sh_st_chk(alien_ml_ffi_rowwise_adagrad_step(s1, hw, ha, hi, hg, Rows, Cols, Touched, lr, 0.0f, wd) ==
                              RT_FFI_E_INVAL,
                          "rowwise eps==0 rejected");
                sh_st_chk(alien_ml_ffi_rowwise_adagrad_step(s1, hw, ha, hw, hg, Rows, Cols, Touched, lr, eps, wd) ==
                              RT_FFI_E_DTYPE,
                          "rowwise f32 indices rejected");
            }
            alien_ml_ffi_free(s1, hw); alien_ml_ffi_free(s1, ha);
            alien_ml_ffi_free(s1, hi); alien_ml_ffi_free(s1, hg);
        }
        /* count==0 no-op succeeds; rows==0 with count>0 rejected. */
        uint64_t ew = 0, ea = 0, ei = 0, eg = 0, e1 = 0, eg1 = 0;
        uint32_t one_id = 0;
        float z4[4] = {0};
        sh_st_chk(alien_ml_ffi_upload_f32(s1, NULL, 0, &ew) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, NULL, 0, &ea) == RT_FFI_OK &&
                      alien_ml_ffi_upload(s1, RT_FFI_U32, NULL, 0, &ei) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, NULL, 0, &eg) == RT_FFI_OK &&
                      alien_ml_ffi_rowwise_adagrad_step(s1, ew, ea, ei, eg, 0, 4, 0, lr, eps, wd) == RT_FFI_OK,
                  "rowwise count==0 succeeds");
        sh_st_chk(alien_ml_ffi_upload(s1, RT_FFI_U32, &one_id, 1, &e1) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(s1, z4, 4, &eg1) == RT_FFI_OK &&
                      alien_ml_ffi_rowwise_adagrad_step(s1, ew, ea, e1, eg1, 0, 4, 1, lr, eps, wd) == RT_FFI_E_INVAL,
                  "rowwise rows==0 count>0 rejected");
        alien_ml_ffi_free(s1, ew); alien_ml_ffi_free(s1, ea); alien_ml_ffi_free(s1, ei);
        alien_ml_ffi_free(s1, eg); alien_ml_ffi_free(s1, e1); alien_ml_ffi_free(s1, eg1);
    }

    /* 5. Mmap-backed TBE tensor rejected by all optimizer FFI entry points. */
    {
        char mpath[PATH_MAX];
        const char *tmpd = getenv("TMPDIR");
        snprintf(mpath, sizeof(mpath), "%s/rt_ffi_sh_mmap_%d_XXXXXX", (tmpd && tmpd[0] == '/') ? tmpd : "/tmp",
                 (int)getpid());
        int mfd = mkstemp(mpath);
        sh_st_chk(mfd >= 0 && ftruncate(mfd, 16 * (off_t)sizeof(float)) == 0, "mmap temp file");
        if (mfd >= 0) {
            close(mfd);
            char cmd[PATH_MAX + 64], resp[256];
            uint64_t rlen = 0;
            snprintf(cmd, sizeof(cmd), "V1 1 TBE_MMAP_OPEN %s f32 16", mpath);
            unsigned long long hmmap = 0;
            bool opened = alien_ml_ffi_rpc(s1, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rlen) == RT_FFI_OK;
            resp[rlen < sizeof(resp) ? rlen : sizeof(resp) - 1] = '\0';
            sh_st_chk(opened && sscanf(resp, "OK 1 %llu", &hmmap) == 1 && hmmap != 0, "open mmap tensor");
            if (hmmap != 0) {
                float z16[16] = {0};
                uint32_t ids4[4] = {0, 1, 2, 3};
                uint64_t h1 = 0, h2 = 0, h3 = 0, h4 = 0, hi4 = 0, hsh = 0;
                sh_st_chk(alien_ml_ffi_upload_f32(s1, z16, 16, &h1) == RT_FFI_OK &&
                              alien_ml_ffi_upload_f32(s1, z16, 16, &h2) == RT_FFI_OK &&
                              alien_ml_ffi_upload_f32(s1, z16, 16, &h3) == RT_FFI_OK &&
                              alien_ml_ffi_upload_f32(s1, z16, 4, &h4) == RT_FFI_OK &&
                              alien_ml_ffi_upload(s1, RT_FFI_U32, ids4, 4, &hi4) == RT_FFI_OK &&
                              alien_ml_ffi_shampoo_create(s1, 4, 4, 4, 0, 1, &hsh) == RT_FFI_OK,
                          "mmap test aux uploads");
                RtFfiAdamClippyOpts ao = {0.01f, 0.9f, 0.999f, 1e-6f, 0.0f, 1.0f, 0.1f, 0.01f, 1};
                RtFfiShampooOpts so = {0.01f, 0.9f, 0.99f, 1e-4f, 0.0f, RT_FFI_SHAMPOO_GRAFT_ADAM, 0};
                sh_st_chk(alien_ml_ffi_adam_clippy_step(s1, (uint64_t)hmmap, 0, h1, h2, h3, 0, &ao) == RT_FFI_E_INVAL,
                          "adam rejects mmap tensor");
                sh_st_chk(alien_ml_ffi_shampoo_step(s1, hsh, (uint64_t)hmmap, h1, &so) == RT_FFI_E_INVAL,
                          "shampoo rejects mmap tensor");
                sh_st_chk(alien_ml_ffi_rowwise_adagrad_step(s1, (uint64_t)hmmap, h4, hi4, h1, 4, 4, 4, 0.01f, 1e-6f,
                                                            0.0f) == RT_FFI_E_INVAL,
                          "rowwise rejects mmap tensor");
                alien_ml_ffi_shampoo_destroy(s1, hsh);
                alien_ml_ffi_free(s1, (uint64_t)hmmap);
                alien_ml_ffi_free(s1, h1); alien_ml_ffi_free(s1, h2);
                alien_ml_ffi_free(s1, h3); alien_ml_ffi_free(s1, h4); alien_ml_ffi_free(s1, hi4);
            }
            unlink(mpath);
        }
    }

    /* 6. Concurrent multi-thread stress (TSan safe). */
    {
        pthread_t th[4];
        ShStThreadArg args[4];
        for (int t = 0; t < 4; ++t) {
            args[t].st = s1;
            args[t].tid = t;
            args[t].errs = 0;
            pthread_create(&th[t], NULL, sh_st_concurrent_worker, &args[t]);
        }
        int total_errs = 0;
        for (int t = 0; t < 4; ++t) {
            pthread_join(th[t], NULL);
            total_errs += args[t].errs;
        }
        sh_st_chk(total_errs == 0, "4-thread concurrent adam_clippy + shampoo stress");
    }

    /* 7. Auto-cleanup on session destroy + closed session refusal on all 5 functions. */
    {
        uint64_t leaked = 0;
        sh_st_chk(alien_ml_ffi_shampoo_create(s2, 4, 4, 4, 0, 1, &leaked) == RT_FFI_OK && leaked != 0,
                  "create state for session-destroy auto-cleanup");
        RtFfiState *closed_s = s2;
        sh_st_chk(alien_ml_ffi_destroy(s2) == RT_FFI_OK, "destroy s2 cleans up live shampoo state");
        s2 = NULL;
        RtFfiAdamClippyOpts ao = {0.01f, 0.9f, 0.999f, 1e-6f, 0.0f, 1.0f, 0.1f, 0.01f, 1};
        RtFfiShampooOpts so = {0.01f, 0.9f, 0.99f, 1e-4f, 0.0f, RT_FFI_SHAMPOO_GRAFT_ADAM, 0};
        RtFfiAdamClippyV3Opts av3 = {0.01f, 0.9f, 1.0f, 1e-4f, 0.0f, 1.0f, 0.1f, 0.01f, 1,
                                     RT_FFI_ADAM_CLIPPY_FLAG_TENSORWISE, 0};
        uint64_t out_h = 0;
        sh_st_chk(alien_ml_ffi_adam_clippy_step(closed_s, 1, 0, 2, 3, 4, 0, &ao) == RT_FFI_E_CLOSED &&
                      alien_ml_ffi_adam_clippy_v3_step(closed_s, 1, 0, 2, 3, 4, 0, &av3) == RT_FFI_E_CLOSED &&
                      alien_ml_ffi_shampoo_create(closed_s, 4, 4, 4, 0, 1, &out_h) == RT_FFI_E_CLOSED &&
                      alien_ml_ffi_shampoo_step(closed_s, leaked, 1, 2, &so) == RT_FFI_E_CLOSED &&
                      alien_ml_ffi_shampoo_destroy(closed_s, leaked) == RT_FFI_E_CLOSED &&
                      alien_ml_ffi_rowwise_adagrad_step(closed_s, 1, 2, 3, 4, 4, 4, 1, 0.01f, 1e-6f, 0.0f) ==
                          RT_FFI_E_CLOSED,
                  "all 6 functions return RT_FFI_E_CLOSED on destroyed session");
    }

    int64_t active_h = -1;
    sh_st_chk(alien_ml_ffi_stats(s1, &active_h, NULL, NULL) == RT_FFI_OK && active_h == 0,
              "s1 ends with active_handles == 0");
    sh_st_chk(alien_ml_ffi_destroy(s1) == RT_FFI_OK, "destroy s1");

    /* 8. Optional CUDA mock verification (when ALIEN_ML_FFI_SELFTEST_CUDA=1). */
    const char *cuda_env = getenv("ALIEN_ML_FFI_SELFTEST_CUDA");
    if (cuda_env != NULL && strcmp(cuda_env, "1") == 0) {
        RtFfiState *cs = alien_ml_ffi_gpu_create("cuda", 0, 1);
        sh_st_chk(cs != NULL && alien_ml_ffi_gpu_is_cuda(cs) == 1, "cuda mock create session");
        if (cs != NULL) {
            float z16[16] = {0};
            uint32_t ids4[4] = {0, 1, 2, 3};
            uint64_t hw = 0, hg = 0, hm = 0, hv = 0, ha = 0, hi = 0, hsh = 0;
            sh_st_chk(alien_ml_ffi_upload_f32(cs, z16, 16, &hw) == RT_FFI_OK &&
                          alien_ml_ffi_upload_f32(cs, z16, 16, &hg) == RT_FFI_OK &&
                          alien_ml_ffi_upload_f32(cs, z16, 16, &hm) == RT_FFI_OK &&
                          alien_ml_ffi_upload_f32(cs, z16, 16, &hv) == RT_FFI_OK &&
                          alien_ml_ffi_upload_f32(cs, z16, 4, &ha) == RT_FFI_OK &&
                          alien_ml_ffi_upload(cs, RT_FFI_U32, ids4, 4, &hi) == RT_FFI_OK,
                      "cuda mock uploads");
            RtFfiAdamClippyOpts ao = {0.01f, 0.9f, 0.999f, 1e-6f, 0.01f, 1.0f, 0.1f, 0.01f, 1};
            uint64_t syncs = sh_st_syncs(cs);
            sh_st_chk(alien_ml_ffi_adam_clippy_step(cs, hw, 0, hg, hm, hv, 0, &ao) == RT_FFI_OK &&
                          sh_st_syncs(cs) > syncs, "mock AdamClippy completes before a stream switch");
            /* Tensorwise V3 CUDA mock: single-block (N=16 -> 2 launches) and multi-block (N=513 -> 3 launches). */
            RtFfiAdamClippyV3Opts av3 = {0.01f, 0.9f, 1.0f, 1e-6f, 0.01f, 1.0f, 0.1f, 0.01f, 1,
                                         RT_FFI_ADAM_CLIPPY_FLAG_TENSORWISE, 0};
            syncs = sh_st_syncs(cs);
            uint64_t launches = sh_st_launches(cs);
            sh_st_chk(alien_ml_ffi_adam_clippy_v3_step(cs, hw, 0, hg, hm, hv, 0, &av3) == RT_FFI_OK &&
                          sh_st_syncs(cs) > syncs && sh_st_launches(cs) == launches + 2u,
                      "mock AdamClippy V3 tensorwise (1 block, 2 launches) completes");
            {
                float z513[513] = {0};
                uint64_t bw = 0, bg = 0, bm = 0, bv = 0;
                sh_st_chk(alien_ml_ffi_upload_f32(cs, z513, 513, &bw) == RT_FFI_OK &&
                              alien_ml_ffi_upload_f32(cs, z513, 513, &bg) == RT_FFI_OK &&
                              alien_ml_ffi_upload_f32(cs, z513, 513, &bm) == RT_FFI_OK &&
                              alien_ml_ffi_upload_f32(cs, z513, 513, &bv) == RT_FFI_OK,
                          "cuda mock multi-block uploads");
                syncs = sh_st_syncs(cs);
                launches = sh_st_launches(cs);
                sh_st_chk(alien_ml_ffi_adam_clippy_v3_step(cs, bw, 0, bg, bm, bv, 0, &av3) == RT_FFI_OK &&
                              sh_st_syncs(cs) > syncs && sh_st_launches(cs) == launches + 3u,
                          "mock AdamClippy V3 tensorwise (multi-block, 3 launches) completes");
                alien_ml_ffi_free(cs, bw); alien_ml_ffi_free(cs, bg);
                alien_ml_ffi_free(cs, bm); alien_ml_ffi_free(cs, bv);
            }
            syncs = sh_st_syncs(cs);
            sh_st_chk(alien_ml_ffi_rowwise_adagrad_step(cs, hw, ha, hi, hg, 4, 4, 4, 0.01f, 1e-6f, 0.0f) ==
                          RT_FFI_OK && sh_st_syncs(cs) > syncs, "mock RowwiseAdagrad completes before a stream switch");
            syncs = sh_st_syncs(cs);
            sh_st_chk(alien_ml_ffi_shampoo_create(cs, 4, 4, 4, 0, 1, &hsh) == RT_FFI_OK && hsh != 0 &&
                          sh_st_syncs(cs) > syncs, "mock Shampoo initializes before publishing the state handle");
            /* Capture mode must fail closed with RT_FFI_E_UNSUPPORTED (ERR_CAPTURE), even when opts == NULL. */
            sh_st_chk(alien_ml_ffi_cgraph_begin(cs) == RT_FFI_OK, "cuda mock cgraph begin");
            sh_st_chk(alien_ml_ffi_adam_clippy_step(cs, hw, 0, hg, hm, hv, 0, &ao) == RT_FFI_E_UNSUPPORTED &&
                          strstr(alien_ml_ffi_last_error(), "ERR_CAPTURE") != NULL,
                      "cuda mock adam refuses cgraph capture");
            sh_st_chk(alien_ml_ffi_cgraph_begin(cs) == RT_FFI_OK, "cuda mock cgraph begin 2");
            sh_st_chk(alien_ml_ffi_adam_clippy_v3_step(cs, hw, 0, hg, hm, hv, 0, &av3) == RT_FFI_E_UNSUPPORTED &&
                          strstr(alien_ml_ffi_last_error(), "ERR_CAPTURE") != NULL,
                      "cuda mock adam v3 refuses cgraph capture");
            sh_st_chk(alien_ml_ffi_cgraph_begin(cs) == RT_FFI_OK, "cuda mock cgraph begin 3 (NULL opts)");
            sh_st_chk(alien_ml_ffi_adam_clippy_v3_step(cs, hw, 0, hg, hm, hv, 0, NULL) == RT_FFI_E_UNSUPPORTED &&
                          strstr(alien_ml_ffi_last_error(), "ERR_CAPTURE") != NULL,
                      "cuda mock adam v3 NULL opts refuses and aborts cgraph capture");
            int32_t cg_gid = -1;
            sh_st_chk(alien_ml_ffi_cgraph_end(cs, &cg_gid) != RT_FFI_OK,
                      "cuda mock cgraph_end fails after NULL opts capture abort");
            sh_st_chk(alien_ml_ffi_shampoo_destroy(cs, hsh) == RT_FFI_OK, "cuda mock shampoo_destroy");
            alien_ml_ffi_free(cs, hw); alien_ml_ffi_free(cs, hg); alien_ml_ffi_free(cs, hm);
            alien_ml_ffi_free(cs, hv); alien_ml_ffi_free(cs, ha); alien_ml_ffi_free(cs, hi);
            sh_st_chk(alien_ml_ffi_destroy(cs) == RT_FFI_OK, "cuda mock destroy cleans up cu ctx");
        }
    }

    sh_st_chk(g_ffi_shampoo_states_live == 0 && g_ffi_shampoo_states == NULL &&
                  g_ffi_shampoo_cus.len == 0 && g_ffi_shampoo_cus.data == NULL,
              "all shampoo registries empty and freed");
    if (g_sh_st_fail == 0) {
        printf("[PASS] rt_ffi_shampoo selftest\n");
    }
    return g_sh_st_fail;
}
#endif /* ALIEN_ML_HAVE_W4A_LEAVES */
#endif /* ALIEN_ML_RT_FFI_SELFTEST */
#endif /* ALIEN_ML_RT_FFI_SHAMPOO_H */
