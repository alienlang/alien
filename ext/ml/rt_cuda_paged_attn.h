#ifndef ALIEN_ML_RT_CUDA_PAGED_ATTN_H
#define ALIEN_ML_RT_CUDA_PAGED_ATTN_H

/* -------------------------------------------------------------------------
 * vLLM-class PagedAttention Decode + Fused Paged KV-Cache Write (PTX 7.0)
 *
 * Unified physical paged KV pool layout (per K and V):
 *     cache[num_blocks, H_kv, block_size, D]       (f32 or bf16)
 * Logical -> physical mapping per sequence via
 *     block_tables[B, max_blocks_per_seq]  (i32 physical block ids)
 *     context_lens[B]                      (i32 tokens already in the cache)
 *
 * Kernels (all stream-ordered, zero host sync, CUDA-Graph-capture-safe):
 *   1. alien_paged_kv_write  (static PTX): scatters K_new/V_new [T, H_kv, D]
 *      into the paged pool through slot_mapping[T] (slot = block*bs + offset,
 *      negative slot = padding token, skipped) in ONE launch, 16B per thread.
 *   2. Generated, lazily JIT'd FlashDecoding split-KV PagedAttention decode kernels. One CTA
 *      (4 warps) per (kv-partition, kv_head x q-head-chunk, sequence); all query heads of a GQA
 *      group share every K/V byte loaded from HBM; warps own 16-token blocks round-robin; online
 *      base-2 softmax (ex2.approx) with f32 state; branch-free cross-warp merge.
 *      - bf16: alien_paged_attn_decode_bf16_mma_d<D> -- tensor cores (mma.sync.m16n8k16, f32
 *        accumulate) for both QK^T and P.V, up to 8 query heads per CTA, P split into bf16 hi+lo
 *        so the P.V product keeps ~f32 precision; K/Q/V fragments come straight from coalesced
 *        16-byte loads via a permuted reduction index + prmt.
 *      - f32: alien_paged_attn_decode_f32_d<D>_g<GC> -- CUDA cores (exact f32 FMA), each half-warp
 *        owns one token row, QK^T reduced with a transposing recursive-halving butterfly.
 *   3. alien_paged_attn_reduce_<dt> (static PTX): log-sum-exp merge of the
 *      split-KV partitions (only launched when >1 partition is possible).
 *
 * CUDA Graph safety: grid dimensions depend only on static shapes
 * (B, H, max_blocks_per_seq); the real per-sequence context lengths are read
 * on-device, so a captured decode step can be replayed for growing
 * context_lens / slot_mapping (updated in place via COPY_INTO) without
 * re-capture. Eager launches use per-stream scratch reclaimed deterministically
 * on STREAM_FREE (and at teardown); captured graphs allocate graph- and
 * capture-stream-private scratch tracked in cg->private_ws and deferred in
 * O(1) chunk-splicing during capture, or freed directly in O(count) outside
 * capture on CGRAPH_FREE, capture abort, or shutdown so replays never alias or UAF.
 *
 * RPC verbs (rt_cuda_paged_attn_try_dispatch):
 *   PAGED_KV_WRITE k_new v_new k_cache v_cache slot_mapping H_kv D block_size
 *   ROPE_PAGED_KV_WRITE qkv q_out k_cache v_cache cos sin pos slot_mapping T H_q H_kv D ld block_size interleaved
 *       Rotate Q/K from packed Q|K|V rows and scatter K/V using device positions and slots.
 *   PAGED_ATTN_DECODE out q k_cache v_cache block_tables context_lens
 *                     B H_q H_kv D block_size max_blocks_per_seq scale [part_blocks]
 *   PAGED_ATTN_PLAN f32|bf16 B H_q H_kv D max_blocks_per_seq [part_blocks]
 *                     -> "gc nc part_blocks num_parts ws_bytes ctas"
 * ------------------------------------------------------------------------- */

#include <stdarg.h>
#include <stdint.h>

#ifndef RT_PA_GEN_ONLY
#include "rt_common.h"
#endif
#ifndef ALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES
#error "ext/ml/rt_cuda_paged_attn.h requires -DALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES and rt_w10_paged_mla_leaves.o"
#endif

#define RT_PA_BLOCK 16
#define RT_PA_NW 4
#define RT_PA_THREADS (RT_PA_NW * 32)
#define RT_PA_NVAR 16
#define RT_PA_MAX_PARTS 1024   /* reduce kernel stages one weight per partition in 4 KiB smem */

extern int64_t w10_pm_pa_variant_idx(int64_t, int64_t, int64_t);
extern int64_t w10_pm_pa_kernel_name(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_pm_pa_ws_find(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_pm_pa_classify_verb(const uint8_t *, int64_t);
extern int64_t w10_pm_pa_make_plan(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                   uint8_t *, int64_t);
extern int64_t w10_pm_pa_write_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_pm_pa_decode_plan(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w10_pm_pa_rope_plan(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);

/* ---------------------------------------------------------------------------
 * Static PTX: fused paged KV write + split-KV partition reduce (f32 / bf16 out)
 * ------------------------------------------------------------------------- */
/* Pure-Alien PTX emitted into build-time overlay rt_cuda_paged_attn_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_paged_attn.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_paged_attn_ptx.h"
#endif

/* ---------------------------------------------------------------------------
 * PTX text builder
 * ------------------------------------------------------------------------- */
typedef struct {
    char *p;
    size_t n;
    size_t cap;
    bool oom;
} RtPaBuf;

/* Variant index: dt (0=f32,1=bf16) x D (64,128) x GC (1,2,4,8). */
static inline int rt_pa_variant_idx(int bf16, int D, int GC) {
    return (int)w10_pm_pa_variant_idx(bf16, D, GC);
}

static inline void rt_pa_kernel_name(char *out, size_t sz, int bf16, int D, int GC) {
    if (!out || sz == 0) return;
    if (w10_pm_pa_kernel_name(bf16, D, GC, (uint8_t *)out, (int64_t)sz) < 0) out[0] = '\0';
}

static inline bool rt_pa_copy_overlay(RtPaBuf *b, int vi, bool with_header) {
#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_RT_PTX_CODEC_H)
    if (vi < 0 || vi >= RT_PA_NVAR || !RT_PA_DEC_PTX[vi]) return false;
    const char *src = RT_PA_DEC_PTX[vi];
    if ((unsigned char)src[0] == 0x7fu) return false; /* fail closed on packed LZMA blobs */
    if (!with_header) {
        for (int nl = 0; nl < 3 && *src; ) {
            if (*src++ == '\n') ++nl;
        }
        while (*src == '\n') ++src;
    }
    size_t len = strlen(src);
    char *np = (char *)realloc(b->p, b->n + len + 1u);
    if (!np) { b->oom = true; return false; }
    memcpy(np + b->n, src, len + 1u);
    b->p = np;
    b->n += len;
    b->cap = b->n + 1u;
    return true;
#else
    (void)b; (void)vi; (void)with_header;
    return false;
#endif
}

static inline bool rt_pa_gen_decode_ptx(RtPaBuf *b, int bf16, int D, int GC, bool with_header) {
    if (!(D == 64 || D == 128) || !(GC == 1 || GC == 2 || GC == 4 || GC == 8) || (D == 128 && GC > 4)) return false;
    return rt_pa_copy_overlay(b, rt_pa_variant_idx(bf16, D, GC), with_header);
}

static inline bool rt_pa_gen_decode_mma_ptx(RtPaBuf *b, int D, bool with_header) {
    if (!(D == 64 || D == 128)) return false;
    return rt_pa_copy_overlay(b, rt_pa_variant_idx(1, D, 8), with_header);
}

#ifndef RT_PA_GEN_ONLY

/* ---------------------------------------------------------------------------
 * Runtime state (owned through st->cu.paged_attn, torn down by rt_cuda_shutdown)
 * ------------------------------------------------------------------------- */
typedef struct {
    CUstream stream;
    CUdeviceptr ws;
    size_t ws_bytes;
} RtPaStreamWs;

typedef struct {
    CUmodule base_mod;
    CUfunction fn_kv_write;
    CUfunction fn_rope_write;
    CUfunction fn_reduce_f32;
    CUfunction fn_reduce_bf16;
    CUmodule dec_mod[RT_PA_NVAR];
    CUfunction dec_fn[RT_PA_NVAR];
    RtPaStreamWs sws[RT_MAX_STREAMS + 4];
    int n_sws;
    int num_sms;
} RtPagedAttnState;

typedef struct {
    int G, GC, NC, PB, NP, _pad;
    size_t ws_bytes;
    uint64_t ctas;
} RtPagedAttnPlan;

typedef struct {
    int64_t dt, numel;
    uint64_t ptr;
} RtPaSlotDesc;

typedef struct {
    int64_t ntok, cpr, nslots, gx;
} RtPaWritePlan;

typedef struct {
    int64_t g, gc, nc, pb, np, nblocks, bf16, dec_threads, grid_y;
    uint64_t ws_bytes, mp_off, lp_off;
} RtPaDecodePlan;

typedef struct {
    int64_t nslots, np, flags, gx, threads;
} RtPaRopePlan;

#define PA_F(T, f, o) (offsetof(T, f) == (o))
_Static_assert(RT_PA_BLOCK == 16 && RT_PA_NW == 4 && RT_PA_THREADS == 128 && RT_PA_NVAR == 16 &&
                   RT_PA_MAX_PARTS == 1024 && DT_F32 == 0 && DT_I32 == 2 && DT_BF16 == 8 && sizeof(int) == 4 &&
                   sizeof(size_t) == 8,
               "W10 PA constants/dtype pin");
_Static_assert(sizeof(RtPagedAttnPlan) == 40 && PA_F(RtPagedAttnPlan, G, 0) && PA_F(RtPagedAttnPlan, GC, 4) &&
                   PA_F(RtPagedAttnPlan, NC, 8) && PA_F(RtPagedAttnPlan, PB, 12) && PA_F(RtPagedAttnPlan, NP, 16) &&
                   PA_F(RtPagedAttnPlan, _pad, 20) && PA_F(RtPagedAttnPlan, ws_bytes, 24) &&
                   PA_F(RtPagedAttnPlan, ctas, 32) && sizeof(RtPaStreamWs) == 24 && PA_F(RtPaStreamWs, stream, 0) &&
                   PA_F(RtPaStreamWs, ws, 8) && PA_F(RtPaStreamWs, ws_bytes, 16) && sizeof(RtPaSlotDesc) == 24 &&
                   PA_F(RtPaSlotDesc, dt, 0) && PA_F(RtPaSlotDesc, numel, 8) && PA_F(RtPaSlotDesc, ptr, 16),
               "W10 PA Plan/Ws/Slot ABI pin");
_Static_assert(sizeof(RtPaWritePlan) == 32 && PA_F(RtPaWritePlan, ntok, 0) && PA_F(RtPaWritePlan, cpr, 8) &&
                   PA_F(RtPaWritePlan, nslots, 16) && PA_F(RtPaWritePlan, gx, 24) && sizeof(RtPaDecodePlan) == 96 &&
                   PA_F(RtPaDecodePlan, g, 0) && PA_F(RtPaDecodePlan, gc, 8) && PA_F(RtPaDecodePlan, nc, 16) &&
                   PA_F(RtPaDecodePlan, pb, 24) && PA_F(RtPaDecodePlan, np, 32) && PA_F(RtPaDecodePlan, nblocks, 40) &&
                   PA_F(RtPaDecodePlan, bf16, 48) && PA_F(RtPaDecodePlan, dec_threads, 56) &&
                   PA_F(RtPaDecodePlan, grid_y, 64) && PA_F(RtPaDecodePlan, ws_bytes, 72) &&
                   PA_F(RtPaDecodePlan, mp_off, 80) && PA_F(RtPaDecodePlan, lp_off, 88) && sizeof(RtPaRopePlan) == 40 &&
                   PA_F(RtPaRopePlan, nslots, 0) && PA_F(RtPaRopePlan, np, 8) && PA_F(RtPaRopePlan, flags, 16) &&
                   PA_F(RtPaRopePlan, gx, 24) && PA_F(RtPaRopePlan, threads, 32),
               "W10 PA Write/Decode/Rope ABI pin");
#undef PA_F

static void rt_cuda_paged_attn_teardown(RtState *st) {
    RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
    if (!pa) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded) {
        for (int i = 0; i < RT_PA_NVAR; ++i) {
            if (pa->dec_mod[i]) {
                if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(pa->dec_mod[i]);
                else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)pa->dec_mod[i]);
            }
        }
        if (pa->base_mod) {
            if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(pa->base_mod);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)pa->base_mod);
        }
        if (st->cu.cuMemFree_v2 && !cap_blocked) {
            for (int s = 0; s < pa->n_sws; ++s) {
                if (pa->sws[s].ws) st->cu.cuMemFree_v2(pa->sws[s].ws);
            }
        }
    }
    free(pa);
    st->cu.paged_attn = NULL;
}

static void rt_pa_set_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
}

static int rt_pa_query_sms(RtState *st) {
    int sms = 0;
    if (st->is_cuda && st->cu.loaded && st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&sms, 16 /* CU_DEVICE_ATTRIBUTE_MULTIPROCESSOR_COUNT */, st->cu.dev) == CUDA_SUCCESS &&
        sms > 0 && sms < 4096) {
        return sms;
    }
    return 108;
}

static RtPagedAttnState *rt_pa_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded) {
        rt_pa_set_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "CUDA not initialized");
        return NULL;
    }
    RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
    if (pa && pa->base_mod) return pa;
    if (st->cu.is_capturing) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "paged attention module must be loaded before CGRAPH_BEGIN (run one eager step first)");
        return NULL;
    }
    if (!pa) {
        pa = (RtPagedAttnState *)calloc(1, sizeof(*pa));
        if (!pa) { rt_pa_set_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention state alloc failed"); return NULL; }
        st->cu.paged_attn = pa;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_pa_set_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "paged_attn: built without generated PTX overlay");
    return NULL;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_PAGED_ATTN_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(paged_attn) failed: %d", r);
        return NULL;
    }
    bool ok = true;
    ok = ok && st->cu.cuModuleGetFunction(&pa->fn_kv_write, mod, "alien_paged_kv_write") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&pa->fn_rope_write, mod, "alien_rope_paged_kv_write") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&pa->fn_reduce_f32, mod, "alien_paged_attn_reduce_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&pa->fn_reduce_bf16, mod, "alien_paged_attn_reduce_bf16") == CUDA_SUCCESS;
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        rt_pa_set_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(paged_attn) failed");
        return NULL;
    }
    pa->base_mod = mod;
    pa->num_sms = rt_pa_query_sms(st);
    return pa;
#endif
}

static CUfunction rt_pa_ensure_decode(RtState *st, RtPagedAttnState *pa, int bf16, int D, int GC,
                                      char *errcode, char *errbuf, size_t errsz) {
    int vi = rt_pa_variant_idx(bf16, D, GC);
    if (vi < 0 || vi >= RT_PA_NVAR) { rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad paged attn variant"); return NULL; }
    if (pa->dec_fn[vi]) return pa->dec_fn[vi];
    if (st->cu.is_capturing) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "paged attention decode variant must be JIT-compiled before CGRAPH_BEGIN (run one eager step first)");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_pa_set_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "paged_attn decode: built without generated PTX overlay");
    return NULL;
#else
    if (!RT_PA_DEC_PTX[vi]) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "unsupported paged attention decode variant");
        return NULL;
    }
    char jit_log[2048];
    jit_log[0] = '\0';
    CUjit_option opts[2] = { 5 /* CU_JIT_ERROR_LOG_BUFFER */, 6 /* CU_JIT_ERROR_LOG_BUFFER_SIZE_BYTES */ };
    void *vals[2] = { jit_log, (void *)(uintptr_t)sizeof(jit_log) };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_PA_DEC_PTX[vi], 2, opts, vals);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "paged attn JIT failed: %d %.160s", r, jit_log);
        return NULL;
    }
    char name[96];
    rt_pa_kernel_name(name, sizeof(name), bf16, D, GC);
    CUfunction fn = NULL;
    if (st->cu.cuModuleGetFunction(&fn, mod, name) != CUDA_SUCCESS || !fn) {
        st->cu.cuModuleUnload(mod);
        rt_pa_set_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(paged attn decode) failed");
        return NULL;
    }
    pa->dec_mod[vi] = mod;
    pa->dec_fn[vi] = fn;
    return fn;
#endif
}

/* Deterministic STREAM_FREE hook: immediately releases eager scratch owned by a destroyed stream. */
static CUresult rt_cuda_paged_attn_on_stream_free(RtState *st, CUstream stream) {
    if (!st || !stream || !st->cu.paged_attn) return CUDA_SUCCESS;
    RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
    CUresult first_err = CUDA_SUCCESS;
    int s = 0;
    while ((s = (int)w10_pm_pa_ws_find((const uint8_t *)pa->sws, (int64_t)sizeof(pa->sws),
                                       pa->n_sws, s, (int64_t)(uintptr_t)stream, 0)) >= 0) {
        if (pa->sws[s].ws && st->cu.loaded && st->cu.cuMemFree_v2) {
            CUresult r = st->cu.cuMemFree_v2(pa->sws[s].ws);
            if (r != CUDA_SUCCESS) {
                st->poisoned = true;
                if (first_err == CUDA_SUCCESS) first_err = r;
            }
        }
        pa->sws[s] = pa->sws[--pa->n_sws];
    }
    return first_err;
}

static bool rt_pa_reclaim_dead_streams(RtState *st, RtPagedAttnState *pa) {
    for (int s = 0; s < pa->n_sws;) {
        RtPaStreamWs *sw = &pa->sws[s];
        if (rt_stream_is_live(st, sw->stream)) {
            ++s;
            continue;
        }
        CUdeviceptr p = sw->ws;
        *sw = pa->sws[--pa->n_sws];
        if (p && st->cu.cuMemFree_v2(p) != CUDA_SUCCESS) return false;
    }
    return true;
}

/* Per-stream eager scratch + per-(graph, capture_stream) capture scratch (zero aliasing). */
static CUdeviceptr rt_pa_ensure_ws(RtState *st, RtPagedAttnState *pa, size_t need,
                                   char *errcode, char *errbuf, size_t errsz) {
    int64_t cur_s = (int64_t)(uintptr_t)st->cu.stream;
    if (st->cu.is_capturing) {
        int gid = st->cu.capturing_gid;
        if (gid == 0) {
            int idx = (int)w10_pm_pa_ws_find((const uint8_t *)pa->sws, (int64_t)sizeof(pa->sws),
                                             pa->n_sws, 0, cur_s, (int64_t)need);
            if (idx >= 0 && pa->sws[idx].ws) return pa->sws[idx].ws;
        }
        CUdeviceptr ptr = (gid > 0 && gid < RT_MAX_CGRAPHS)
            ? rt_cg_capture_stream_ws(st, gid, &st->cgraphs[gid].paged_attn_ws, st->cu.stream, need) : 0;
        if (!ptr) {
            rt_pa_set_err(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM",
                          errbuf, errsz, "paged attention graph workspace unavailable");
        }
        return ptr;
    }
    int idx = (int)w10_pm_pa_ws_find((const uint8_t *)pa->sws, (int64_t)sizeof(pa->sws), pa->n_sws, 0, cur_s, 0);
    RtPaStreamWs *sw = (idx >= 0) ? &pa->sws[idx] : NULL;
    if (!sw) {
        if (!rt_pa_reclaim_dead_streams(st, pa)) {
            st->poisoned = true;
            rt_pa_set_err(errcode, "ERR_CUDA", errbuf, errsz, "paged attention workspace release failed");
            return 0;
        }
        if ((size_t)pa->n_sws >= sizeof(pa->sws) / sizeof(pa->sws[0])) {
            rt_pa_set_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention per-stream workspace table full");
            return 0;
        }
        sw = &pa->sws[pa->n_sws++];
        *sw = (RtPaStreamWs){ .stream = st->cu.stream };
    }
    if (sw->ws && need <= sw->ws_bytes) return sw->ws;
    if (sw->ws) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS || st->cu.cuMemFree_v2(sw->ws) != CUDA_SUCCESS) {
            st->poisoned = true;
            rt_pa_set_err(errcode, "ERR_CUDA", errbuf, errsz, "paged attention workspace release failed");
            return 0;
        }
        sw->ws = 0;
        sw->ws_bytes = 0;
    }
    size_t alloc = rt_cg_ws_capacity(need);
    CUdeviceptr ptr = 0;
    if (st->cu.cuMemAlloc_v2(&ptr, alloc) != CUDA_SUCCESS || !ptr) {
        alloc = need;
        if (st->cu.cuMemAlloc_v2(&ptr, alloc) != CUDA_SUCCESS || !ptr) {
            rt_pa_set_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention workspace cuMemAlloc failed");
            return 0;
        }
    }
    sw->ws = ptr;
    sw->ws_bytes = alloc;
    return ptr;
}

/* Static-shape launch plan (independent of the runtime context_lens => graph-safe). */
static bool rt_pa_make_plan(int bf16, int B, int Hq, int Hkv, int D, int mbps, int num_sms, int pb_override,
                            RtPagedAttnPlan *pl) {
    if (!pl) return false;
    return w10_pm_pa_make_plan(bf16, B, Hq, Hkv, D, mbps, num_sms, pb_override,
                               (uint8_t *)pl, (int64_t)sizeof(*pl)) == 0;
}

/* ---------------------------------------------------------------------------
 * C wrappers (pure validation/planning delegated to Typed Alien-S w10_pm_pa_* leaves)
 * ------------------------------------------------------------------------- */
static bool rt_pa_pack_slots(RtSlot *const *ss, int n, RtPaSlotDesc *out) {
    for (int i = 0; i < n; ++i) {
        if (!ss[i] || !ss[i]->is_cuda) return false;
        out[i] = (RtPaSlotDesc){ ss[i]->dtype, ss[i]->numel, (uint64_t)ss[i]->dev_ptr };
    }
    return true;
}

static bool rt_paged_kv_write(RtState *st, RtSlot *kn, RtSlot *vn, RtSlot *kc, RtSlot *vc, RtSlot *slots,
                              int Hkv, int D, int bs, char *errcode, char *errbuf, size_t errsz) {
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    RtSlot *ss[5] = { kn, vn, kc, vc, slots };
    RtPaSlotDesc sd[5];
    if (!rt_pa_pack_slots(ss, 5, sd)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: bad handle");
        return false;
    }
    RtPaWritePlan wp;
    int64_t rc = w10_pm_pa_write_plan((const uint8_t *)sd, (int64_t)sizeof(sd), Hkv, D, bs, pa->num_sms,
                                      (uint8_t *)&wp, (int64_t)sizeof(wp));
    if (rc != 0) {
        static const char *const kMsg[] = {
            "PAGED_KV_WRITE: k/v new + caches must share f32|bf16 dtype, slot_mapping must be i32",
            "PAGED_KV_WRITE: bad H_kv/D/block_size (D*elem must be 16B multiple)",
            "PAGED_KV_WRITE: shape mismatch",
            "PAGED_KV_WRITE: new K/V, slots, and K/V pools must not overlap",
            "PAGED_KV_WRITE: slot_mapping too short or sizes overflow",
            "PAGED_KV_WRITE: K/V buffers must be 16-byte aligned and slots 4-byte aligned",
        };
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      (rc <= -1 && rc >= -6) ? kMsg[-rc - 1] : "PAGED_KV_WRITE: bad plan");
        return false;
    }
    if (wp.ntok == 0) return true;
    uint32_t u_ntok = (uint32_t)wp.ntok, u_hkv = (uint32_t)Hkv, u_cpr = (uint32_t)wp.cpr;
    uint32_t u_bs = (uint32_t)bs, u_nslots = (uint32_t)wp.nslots;
    CUdeviceptr p0 = kn->dev_ptr, p1 = vn->dev_ptr, p2 = kc->dev_ptr, p3 = vc->dev_ptr, p4 = slots->dev_ptr;
    void *params[10] = { &p0, &p1, &p2, &p3, &p4, &u_ntok, &u_hkv, &u_cpr, &u_bs, &u_nslots };
    CUresult r = st->cu.cuLaunchKernel(pa->fn_kv_write, (unsigned int)wp.gx, 1u, 1u, 256u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "PAGED_KV_WRITE launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_paged_attn_decode(RtState *st, RtSlot *out, RtSlot *q, RtSlot *kc, RtSlot *vc,
                                 RtSlot *bt, RtSlot *cl, int B, int Hq, int Hkv, int D, int bs,
                                 int mbps, float scale, int pb_override,
                                 char *errcode, char *errbuf, size_t errsz) {
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    RtSlot *ss[6] = { out, q, kc, vc, bt, cl };
    RtPaSlotDesc sd[6];
    if (!rt_pa_pack_slots(ss, 6, sd)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: bad handle");
        return false;
    }
    uint32_t sbits = 0;
    memcpy(&sbits, &scale, sizeof(sbits));
    int64_t dims[9] = { B, Hq, Hkv, D, bs, mbps, pb_override, pa->num_sms, (int64_t)sbits };
    RtPaDecodePlan dp;
    int64_t rc = w10_pm_pa_decode_plan((const uint8_t *)sd, (int64_t)sizeof(sd),
                                       (const uint8_t *)dims, (int64_t)sizeof(dims),
                                       (uint8_t *)&dp, (int64_t)sizeof(dp));
    if (rc != 0) {
        static const char *const kMsg[] = {
            "PAGED_ATTN_DECODE: out/q/caches must share f32|bf16 dtype; block_tables/context_lens must be i32",
            "PAGED_ATTN_DECODE: requires block_size=16, D in {64,128}, H_q % H_kv == 0, B/mbps > 0",
            "PAGED_ATTN_DECODE: shape mismatch",
            "PAGED_ATTN_DECODE: out must not overlap q or the KV pools / tables",
            "PAGED_ATTN_DECODE: q/k_cache/v_cache must be 16-byte aligned",
            "PAGED_ATTN_DECODE: sizes overflow 32-bit indexing",
            "PAGED_ATTN_DECODE: bad plan",
            "PAGED_ATTN_DECODE: grid too large",
        };
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      (rc <= -1 && rc >= -8) ? kMsg[-rc - 1] : "PAGED_ATTN_DECODE: bad plan");
        return false;
    }
    CUfunction fn = rt_pa_ensure_decode(st, pa, (int)dp.bf16, D, (int)dp.gc, errcode, errbuf, errsz);
    if (!fn) return false;
    CUdeviceptr tmp = 0, mp = 0, lp = 0;
    if (dp.np > 1) {
        tmp = rt_pa_ensure_ws(st, pa, (size_t)dp.ws_bytes, errcode, errbuf, errsz);
        if (!tmp) return false;
        mp = tmp + (CUdeviceptr)dp.mp_off;
        lp = tmp + (CUdeviceptr)dp.lp_off;
    }
    uint32_t u_hq = (uint32_t)Hq, u_hkv = (uint32_t)Hkv, u_g = (uint32_t)dp.g, u_nc = (uint32_t)dp.nc;
    uint32_t u_mbps = (uint32_t)mbps, u_nb = (uint32_t)dp.nblocks, u_pb = (uint32_t)dp.pb, u_np = (uint32_t)dp.np;
    float sl2 = scale * 1.4426950408889634f;
    if (!isfinite(sl2)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: scale out of range");
        return false;
    }
    CUdeviceptr p_out = out->dev_ptr, p_q = q->dev_ptr, p_kc = kc->dev_ptr, p_vc = vc->dev_ptr;
    CUdeviceptr p_bt = bt->dev_ptr, p_cl = cl->dev_ptr;
    void *params[18] = { &p_out, &p_q, &p_kc, &p_vc, &p_bt, &p_cl, &tmp, &mp, &lp,
                         &u_hq, &u_hkv, &u_g, &u_nc, &u_mbps, &u_nb, &u_pb, &u_np, &sl2 };
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)dp.np, (unsigned int)dp.grid_y, (unsigned int)B,
                                       (unsigned int)dp.dec_threads, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "PAGED_ATTN_DECODE launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    if (dp.np > 1) {
        uint32_t u_d = (uint32_t)D;
        void *rparams[10] = { &p_out, &tmp, &mp, &lp, &p_cl, &u_hq, &u_d, &u_np, &u_pb, &u_mbps };
        r = st->cu.cuLaunchKernel(dp.bf16 ? pa->fn_reduce_bf16 : pa->fn_reduce_f32, (unsigned int)Hq, (unsigned int)B, 1u,
                                  256u, 1u, 1u, 0, st->cu.stream, rparams, NULL);
        if (r != CUDA_SUCCESS) {
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "PAGED_ATTN reduce launch failed: %d", r);
            return false;
        }
        st->cuda_launches++;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * RPC dispatcher. Returns 1 = handled OK, -1 = handled ERROR, 0 = unknown verb.
 * ------------------------------------------------------------------------- */
static bool rt_pa_parse_ints(char **toks, int off, int n, int *out) {
    for (int i = 0; i < n; ++i)
        if (!rt_parse_int(toks[off + i], &out[i])) return false;
    return true;
}

static void rt_pa_resolve_slots(RtState *st, char **toks, int n, RtSlot **out) {
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        out[i] = rt_parse_u64(toks[3 + i], &h) ? rt_lookup_handle(st, h) : NULL;
    }
}

static inline int64_t rt_pa_bounded_len(const char *s, int64_t cap) {
    int64_t n = 0;
    while (n < cap && s[n]) ++n;
    return n;
}

/* ROPE_PAGED_KV_WRITE qkv q_out k_cache v_cache cos sin pos slot_mapping T Hq Hkv D ld block_size interleaved
 * Row-major qkv packs [Q|K|V] per token with stride ld; paged pools are [page,Hkv,block_size,D].
 * pos is device i32, a singleton or one value per token. Invalid positions produce NaN in Q/K;
 * invalid slots skip K/V but still write Q. Valid destinations must be unique across tokens. */
static bool rt_pa_rope_write(RtState *st, char **toks, int ntoks,
                             char *errcode, char *errbuf, size_t errsz) {
    int iv[7];
    if (ntoks != 18 || !rt_pa_parse_ints(toks, 11, 7, iv)) {
        rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "ROPE_PAGED_KV_WRITE expects eight tensors and T Hq Hkv D ld block_size interleaved");
        return false;
    }
    int64_t dims[7] = { iv[0], iv[1], iv[2], iv[3], iv[4], iv[5], iv[6] };
    RtPaSlotDesc sd[8] = {{ -1, 0, 0 }};
    RtPaRopePlan rp;
    if (w10_pm_pa_rope_plan((const uint8_t *)sd, (int64_t)sizeof(sd),
                            (const uint8_t *)dims, (int64_t)sizeof(dims),
                            (uint8_t *)&rp, (int64_t)sizeof(rp)) == -1) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad shape/layout");
        return false;
    }
    RtSlot *a[8];
    for (int i = 0; i < 8; ++i) {
        uint64_t h = 0;
        a[i] = rt_parse_u64(toks[3 + i], &h) ? rt_lookup_handle(st, h) : NULL;
        if (!a[i] || !a[i]->is_cuda || !a[i]->dev_ptr) {
            rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad CUDA handle");
            return false;
        }
        sd[i] = (RtPaSlotDesc){ a[i]->dtype, a[i]->numel, (uint64_t)a[i]->dev_ptr };
    }
    int64_t rc = w10_pm_pa_rope_plan((const uint8_t *)sd, (int64_t)sizeof(sd),
                                     (const uint8_t *)dims, (int64_t)sizeof(dims),
                                     (uint8_t *)&rp, (int64_t)sizeof(rp));
    if (rc != 0) {
        static const char *const kMsg[] = {
            "ROPE_PAGED_KV_WRITE: bad shape/layout",
            "ROPE_PAGED_KV_WRITE: bad CUDA handle",
            "ROPE_PAGED_KV_WRITE: bad dtype or tensor size",
            "ROPE_PAGED_KV_WRITE: output overlaps another tensor",
        };
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      (rc <= -1 && rc >= -4) ? kMsg[-rc - 1] : "ROPE_PAGED_KV_WRITE: bad plan");
        return false;
    }
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    unsigned uslots = (unsigned)rp.nslots, upos = (unsigned)rp.np, flags = (unsigned)rp.flags;
    void *params[] = {&a[0]->dev_ptr, &a[1]->dev_ptr, &a[2]->dev_ptr, &a[3]->dev_ptr,
                      &a[4]->dev_ptr, &a[5]->dev_ptr, &a[6]->dev_ptr, &a[7]->dev_ptr,
                      &iv[1], &iv[2], &iv[3], &iv[4], &iv[5], &uslots, &upos, &flags};
    CUresult r = st->cu.cuLaunchKernel(pa->fn_rope_write, (unsigned)rp.gx, 1u, 1u,
                                       (unsigned)rp.threads, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "ROPE_PAGED_KV_WRITE launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static int rt_cuda_paged_attn_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                           char *payload, size_t payload_sz,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (verb[0] != 'P' && verb[0] != 'R') return 0;
    int64_t vid = w10_pm_pa_classify_verb((const uint8_t *)verb, rt_pa_bounded_len(verb, 32));
    if (vid <= 0) return 0;
    payload[0] = '\0';
    if (vid == 1) return rt_pa_rope_write(st, toks, ntoks, errcode, errbuf, errsz) ? 1 : -1;
    int v[7] = { 0 };
    RtSlot *s[6];
    if (vid == 2) {
        if (ntoks != 11 || !rt_pa_parse_ints(toks, 8, 3, v)) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                          "PAGED_KV_WRITE expects k_new v_new k_cache v_cache slot_mapping H_kv D block_size");
            return -1;
        }
        rt_pa_resolve_slots(st, toks, 5, s);
        return rt_paged_kv_write(st, s[0], s[1], s[2], s[3], s[4], v[0], v[1], v[2],
                                 errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 3) {
        if ((ntoks != 16 && ntoks != 17) || !rt_pa_parse_ints(toks, 9, 6, v)) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                          "PAGED_ATTN_DECODE expects out q k_cache v_cache block_tables context_lens B H_q H_kv D block_size max_blocks scale [part_blocks]");
            return -1;
        }
        char *end = NULL;
        double sv = strtod(toks[15], &end);
        if (!end || end == toks[15] || *end != '\0') {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE: bad scale");
            return -1;
        }
        if (ntoks == 17 && !rt_parse_int(toks[16], &v[6])) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE: bad part_blocks");
            return -1;
        }
        rt_pa_resolve_slots(st, toks, 6, s);
        return rt_paged_attn_decode(st, s[0], s[1], s[2], s[3], s[4], s[5],
                                    v[0], v[1], v[2], v[3], v[4], v[5], (float)sv, v[6],
                                    errcode, errbuf, errsz) ? 1 : -1;
    }
    if ((ntoks != 9 && ntoks != 10) ||
        (strcmp(toks[3], "f32") != 0 && strcmp(toks[3], "bf16") != 0) ||
        !rt_pa_parse_ints(toks, 4, 5, v) ||
        (ntoks == 10 && !rt_parse_int(toks[9], &v[5])) || v[5] < 0) {
        rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_PLAN expects f32|bf16 B H_q H_kv D max_blocks [part_blocks]");
        return -1;
    }
    RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
    int sms = (pa && pa->num_sms > 0) ? pa->num_sms : rt_pa_query_sms(st);
    RtPagedAttnPlan pl;
    if (!rt_pa_make_plan(strcmp(toks[3], "bf16") == 0, v[0], v[1], v[2], v[3], v[4], sms, v[5], &pl)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_PLAN: bad shape");
        return -1;
    }
    snprintf(payload, payload_sz, "%d %d %d %d %zu %" PRIu64, pl.GC, pl.NC, pl.PB, pl.NP, pl.ws_bytes, pl.ctas);
    return 1;
}

#endif /* RT_PA_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_PAGED_ATTN_H */
