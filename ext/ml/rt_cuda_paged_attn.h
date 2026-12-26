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
extern int64_t w10_pm_pa_ptx_slice(const uint8_t *, int64_t, int64_t);
extern int64_t w10_pm_pa_decode_var_idx(int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_pm_pa_ws_find(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w10_pm_pa_classify_verb(const uint8_t *, int64_t);
extern int64_t w10_pm_pa_make_plan(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                   uint8_t *, int64_t);
extern int64_t w10_pm_pa_write_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_pm_pa_decode_plan(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w10_pm_pa_rope_plan(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w10_pm_pa_ensure_gate(int64_t, int64_t, int64_t);
extern int64_t w10_pm_pa_ws_action(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                   int64_t, uint8_t *, int64_t);
extern int64_t w10_pm_pa_bind_decode(uint8_t *, int64_t, int64_t, int64_t);
extern int64_t w10_pm_pa_dispatch_spec(int64_t, int64_t, const uint8_t *, int64_t);
extern int64_t w10_pm_pa_fmt_plan(const uint8_t *, int64_t, uint8_t *, int64_t);

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_paged_attn_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_paged_attn.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_paged_attn_ptx.h"
#define RT_PA_HAVE_PTX 1
static inline const char *rt_pa_base_ptx(void) { return RT_CUDA_PAGED_ATTN_PTX; }
static inline const char *rt_pa_dec_ptx(int vi) { return (vi >= 0 && vi < RT_PA_NVAR) ? RT_PA_DEC_PTX[vi] : NULL; }
#else
#define RT_PA_HAVE_PTX 0
static inline const char *rt_pa_base_ptx(void) { return NULL; }
static inline const char *rt_pa_dec_ptx(int vi) { (void)vi; return NULL; }
#endif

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
    if (out && sz && w10_pm_pa_kernel_name(bf16, D, GC, (uint8_t *)out, (int64_t)sz) < 0) out[0] = '\0';
}

static inline bool rt_pa_copy_overlay(RtPaBuf *b, int vi, bool with_header) {
#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_RT_PTX_CODEC_H)
    const char *src = rt_pa_dec_ptx(vi);
    if (!b || !src) return false;
    size_t slen = strlen(src);
    int64_t off = w10_pm_pa_ptx_slice((const uint8_t *)src, (int64_t)slen, with_header ? 1 : 0);
    if (off < 0 || (size_t)off > slen) return false;
    size_t len = slen - (size_t)off;
    char *np = (char *)realloc(b->p, b->n + len + 1u);
    if (!np) {
        b->oom = true;
        return false;
    }
    memcpy(np + b->n, src + off, len + 1u);
    b->p = np;
    b->n += len;
    b->cap = b->n + 1u;
    return true;
#else
    (void)b;
    (void)vi;
    (void)with_header;
    return false;
#endif
}

static inline bool rt_pa_gen_decode_ptx(RtPaBuf *b, int bf16, int D, int GC, bool with_header) {
    int vi = (int)w10_pm_pa_decode_var_idx(bf16, D, GC, 0);
    return vi >= 0 && rt_pa_copy_overlay(b, vi, with_header);
}

static inline bool rt_pa_gen_decode_mma_ptx(RtPaBuf *b, int D, bool with_header) {
    int vi = (int)w10_pm_pa_decode_var_idx(1, D, 8, 1);
    return vi >= 0 && rt_pa_copy_overlay(b, vi, with_header);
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
    uint32_t gx, gy, gz, bx, argc, pad;
    uint64_t a[18];
} RtPaStep;

typedef struct {
    int64_t nsteps, bf16, gc;
    uint64_t ws_bytes, mp_off, lp_off;
    RtPaStep step[2];
} RtPaExec;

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
_Static_assert(sizeof(RtPaStep) == 168 && PA_F(RtPaStep, gx, 0) && PA_F(RtPaStep, gy, 4) && PA_F(RtPaStep, gz, 8) &&
                   PA_F(RtPaStep, bx, 12) && PA_F(RtPaStep, argc, 16) && PA_F(RtPaStep, a, 24) &&
                   sizeof(RtPaExec) == 384 && PA_F(RtPaExec, nsteps, 0) && PA_F(RtPaExec, bf16, 8) &&
                   PA_F(RtPaExec, gc, 16) && PA_F(RtPaExec, ws_bytes, 24) && PA_F(RtPaExec, mp_off, 32) &&
                   PA_F(RtPaExec, lp_off, 40) && PA_F(RtPaExec, step, 48),
               "W10 PA Exec/Step ABI pin");
#undef PA_F

static bool rt_pa_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}

static bool rt_pa_err_rc(int64_t rc, const char *const *msgs, int64_t n, const char *def,
                         char *errcode, char *errbuf, size_t errsz) {
    return rt_pa_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, (rc <= -1 && rc >= -n) ? msgs[-rc - 1] : def);
}

static void rt_pa_unload_mod(RtState *st, CUmodule mod, bool cap_blocked) {
    if (!mod) return;
    if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
    else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)mod);
}

static void rt_cuda_paged_attn_teardown(RtState *st) {
    RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
    if (!pa) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded) {
        for (int i = 0; i < RT_PA_NVAR; ++i) rt_pa_unload_mod(st, pa->dec_mod[i], cap_blocked);
        rt_pa_unload_mod(st, pa->base_mod, cap_blocked);
        if (st->cu.cuMemFree_v2 && !cap_blocked) {
            for (int s = 0; s < pa->n_sws; ++s) {
                if (pa->sws[s].ws) st->cu.cuMemFree_v2(pa->sws[s].ws);
            }
        }
    }
    free(pa);
    st->cu.paged_attn = NULL;
}

static int rt_pa_query_sms(RtState *st) {
    int sms = 0;
    if (st->is_cuda && st->cu.loaded && st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&sms, 16 /* CU_DEVICE_ATTRIBUTE_MULTIPROCESSOR_COUNT */, st->cu.dev) ==
            CUDA_SUCCESS && sms > 0 && sms < 4096) {
        return sms;
    }
    return 108;
}

static void rt_pa_ensure_err(int64_t rc, char *errcode, char *errbuf, size_t errsz) {
    static const char *const kMsg[7] = {
        "CUDA not initialized",
        "paged attention module must be loaded before CGRAPH_BEGIN (run one eager step first)",
        "paged_attn: built without generated PTX overlay",
        "bad paged attn variant",
        "paged attention decode variant must be JIT-compiled before CGRAPH_BEGIN (run one eager step first)",
        "paged_attn decode: built without generated PTX overlay",
        "unsupported paged attention decode variant",
    };
    const char *code = (rc == -1 || rc == -3 || rc == -6) ? "ERR_NO_CUDA" : "ERR_INVALID_ARG";
    int64_t idx = (rc <= -1 && rc >= -7) ? (-rc - 1) : 3;
    (void)rt_pa_err(errcode, code, errbuf, errsz, kMsg[idx]);
}

static CUmodule rt_pa_load_mod(RtState *st, const char *ptx, bool jit, const char *const *names,
                               CUfunction **dst, int nfns, char *errcode, char *errbuf, size_t errsz) {
    if (!ptx) return NULL;
    char jit_log[2048] = {0};
    CUjit_option opts[2] = { 5 /* CU_JIT_ERROR_LOG_BUFFER */, 6 /* CU_JIT_ERROR_LOG_BUFFER_SIZE_BYTES */ };
    void *vals[2] = { jit_log, (void *)(uintptr_t)sizeof(jit_log) };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, ptx, jit ? 2u : 0u, jit ? opts : NULL, jit ? vals : NULL);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) {
            if (jit) snprintf(errbuf, errsz, "paged attn JIT failed: %d %.160s", r, jit_log);
            else snprintf(errbuf, errsz, "cuModuleLoadDataEx(paged_attn) failed: %d", r);
        }
        return NULL;
    }
    for (int i = 0; i < nfns; ++i) {
        if (st->cu.cuModuleGetFunction(dst[i], mod, names[i]) != CUDA_SUCCESS || !*dst[i]) {
            st->cu.cuModuleUnload(mod);
            (void)rt_pa_err(errcode, "ERR_CUDA", errbuf, errsz,
                            jit ? "cuModuleGetFunction(paged attn decode) failed"
                                : "cuModuleGetFunction(paged_attn) failed");
            return NULL;
        }
    }
    return mod;
}

static RtPagedAttnState *rt_pa_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
    int64_t fl = ((st->is_cuda && st->cu.loaded) ? 1 : 0) | ((pa && pa->base_mod) ? 2 : 0) |
                 (st->cu.is_capturing ? 4 : 0) | (RT_PA_HAVE_PTX ? 8 : 0);
    int64_t gate = w10_pm_pa_ensure_gate(0, fl, 0);
    if (gate == 1) return pa;
    if (gate < 0) {
        rt_pa_ensure_err(gate, errcode, errbuf, errsz);
        return NULL;
    }
    if (!pa) {
        pa = (RtPagedAttnState *)calloc(1, sizeof(*pa));
        if (!pa) {
            (void)rt_pa_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention state alloc failed");
            return NULL;
        }
        st->cu.paged_attn = pa;
    }
    static const char *const kNames[4] = {
        "alien_paged_kv_write", "alien_rope_paged_kv_write",
        "alien_paged_attn_reduce_f32", "alien_paged_attn_reduce_bf16",
    };
    CUfunction *dst[4] = { &pa->fn_kv_write, &pa->fn_rope_write, &pa->fn_reduce_f32, &pa->fn_reduce_bf16 };
    CUmodule mod = rt_pa_load_mod(st, rt_pa_base_ptx(), false, kNames, dst, 4, errcode, errbuf, errsz);
    if (!mod) return NULL;
    pa->base_mod = mod;
    pa->num_sms = rt_pa_query_sms(st);
    return pa;
}

static CUfunction rt_pa_ensure_decode(RtState *st, RtPagedAttnState *pa, int bf16, int D, int GC,
                                      char *errcode, char *errbuf, size_t errsz) {
    int vi = rt_pa_variant_idx(bf16, D, GC);
    const char *ptx = rt_pa_dec_ptx(vi);
    int64_t fl = ((vi >= 0 && vi < RT_PA_NVAR && pa->dec_fn[vi]) ? 1 : 0) |
                 (st->cu.is_capturing ? 2 : 0) | (RT_PA_HAVE_PTX ? 4 : 0) | (ptx ? 8 : 0);
    int64_t gate = w10_pm_pa_ensure_gate(1, fl, vi);
    if (gate == 1) return pa->dec_fn[vi];
    if (gate < 0) {
        rt_pa_ensure_err(gate, errcode, errbuf, errsz);
        return NULL;
    }
    char name[96];
    rt_pa_kernel_name(name, sizeof(name), bf16, D, GC);
    const char *pname = name;
    CUfunction fn = NULL, *pfn = &fn;
    CUmodule mod = rt_pa_load_mod(st, ptx, true, &pname, &pfn, 1, errcode, errbuf, errsz);
    if (!mod) return NULL;
    pa->dec_mod[vi] = mod;
    pa->dec_fn[vi] = fn;
    return fn;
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
    int64_t idx = -1, cap = (int64_t)(sizeof(pa->sws) / sizeof(pa->sws[0]));
    int64_t act = w10_pm_pa_ws_action((const uint8_t *)pa->sws, (int64_t)sizeof(pa->sws), pa->n_sws, cap,
                                      (st->cu.is_capturing ? 1 : 0) | (st->poisoned ? 2 : 0), st->cu.capturing_gid,
                                      RT_MAX_CGRAPHS, (int64_t)(uintptr_t)st->cu.stream, (int64_t)need,
                                      (uint8_t *)&idx, (int64_t)sizeof(idx));
    if (act < 0) {
        (void)rt_pa_err(errcode, act == -2 ? "ERR_SESSION_POISONED" : "ERR_OOM",
                        errbuf, errsz, "paged attention graph workspace unavailable");
        return 0;
    }
    if (act == 1 && idx >= 0 && idx < pa->n_sws) return pa->sws[idx].ws;
    if (act == 2) {
        int gid = st->cu.capturing_gid;
        CUdeviceptr ptr = rt_cg_capture_stream_ws(st, gid, &st->cgraphs[gid].paged_attn_ws, st->cu.stream, need);
        if (!ptr) {
            (void)rt_pa_err(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM",
                            errbuf, errsz, "paged attention graph workspace unavailable");
        }
        return ptr;
    }
    RtPaStreamWs *sw = NULL;
    if (act == 5) {
        if (!rt_pa_reclaim_dead_streams(st, pa)) {
            st->poisoned = true;
            (void)rt_pa_err(errcode, "ERR_CUDA", errbuf, errsz, "paged attention workspace release failed");
            return 0;
        }
        if ((int64_t)pa->n_sws >= cap) {
            (void)rt_pa_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention per-stream workspace table full");
            return 0;
        }
        sw = &pa->sws[pa->n_sws++];
        *sw = (RtPaStreamWs){ .stream = st->cu.stream };
    } else if (idx >= 0 && idx < pa->n_sws) {
        sw = &pa->sws[idx];
        if (act == 3) {
            if (rt_cuda_sync(st) != CUDA_SUCCESS || st->cu.cuMemFree_v2(sw->ws) != CUDA_SUCCESS) {
                st->poisoned = true;
                (void)rt_pa_err(errcode, "ERR_CUDA", errbuf, errsz, "paged attention workspace release failed");
                return 0;
            }
            sw->ws = 0;
            sw->ws_bytes = 0;
        }
    } else {
        (void)rt_pa_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention graph workspace unavailable");
        return 0;
    }
    size_t alloc = rt_cg_ws_capacity(need);
    CUdeviceptr ptr = 0;
    if ((st->cu.cuMemAlloc_v2(&ptr, alloc) != CUDA_SUCCESS || !ptr) &&
        (st->cu.cuMemAlloc_v2(&ptr, alloc = need) != CUDA_SUCCESS || !ptr)) {
        (void)rt_pa_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention workspace cuMemAlloc failed");
        return 0;
    }
    sw->ws = ptr;
    sw->ws_bytes = alloc;
    return ptr;
}

/* Static-shape launch plan (independent of the runtime context_lens => graph-safe). */
static bool rt_pa_make_plan(int bf16, int B, int Hq, int Hkv, int D, int mbps, int num_sms, int pb_override,
                            RtPagedAttnPlan *pl) {
    return pl && w10_pm_pa_make_plan(bf16, B, Hq, Hkv, D, mbps, num_sms, pb_override,
                                     (uint8_t *)pl, (int64_t)sizeof(*pl)) == 0;
}

/* ---------------------------------------------------------------------------
 * C wrappers (validation, planning & launch-arg packing in Typed Alien-S)
 * ------------------------------------------------------------------------- */
static bool rt_pa_pack_slots(RtSlot *const *ss, int n, RtPaSlotDesc *out) {
    for (int i = 0; i < n; ++i) {
        if (!ss[i] || !ss[i]->is_cuda) return false;
        out[i] = (RtPaSlotDesc){ ss[i]->dtype, ss[i]->numel, (uint64_t)ss[i]->dev_ptr };
    }
    return true;
}

static bool rt_pa_launch(RtState *st, CUfunction fn, const RtPaStep *S, bool mark_cg,
                         const char *tag, char *errcode, char *errbuf, size_t errsz) {
    void *p[18];
    for (uint32_t i = 0; i < S->argc && i < 18u; ++i) p[i] = (void *)&S->a[i];
    CUresult r = st->cu.cuLaunchKernel(fn, S->gx, S->gy, S->gz, S->bx, 1u, 1u, 0u, st->cu.stream, p, NULL);
    if (r != CUDA_SUCCESS) {
        if (mark_cg) rt_cgraph_mark_failed(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", tag, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_paged_kv_write(RtState *st, RtSlot *kn, RtSlot *vn, RtSlot *kc, RtSlot *vc, RtSlot *slots,
                              int Hkv, int D, int bs, char *errcode, char *errbuf, size_t errsz) {
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    RtSlot *ss[5] = { kn, vn, kc, vc, slots };
    RtPaSlotDesc sd[5];
    if (!rt_pa_pack_slots(ss, 5, sd))
        return rt_pa_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: bad handle");
    RtPaExec ex;
    int64_t rc = w10_pm_pa_write_plan((const uint8_t *)sd, (int64_t)sizeof(sd), Hkv, D, bs, pa->num_sms,
                                      (uint8_t *)&ex, (int64_t)sizeof(ex));
    if (rc != 0) {
        static const char *const kMsg[6] = {
            "PAGED_KV_WRITE: k/v new + caches must share f32|bf16 dtype, slot_mapping must be i32",
            "PAGED_KV_WRITE: bad H_kv/D/block_size (D*elem must be 16B multiple)",
            "PAGED_KV_WRITE: shape mismatch",
            "PAGED_KV_WRITE: new K/V, slots, and K/V pools must not overlap",
            "PAGED_KV_WRITE: slot_mapping too short or sizes overflow",
            "PAGED_KV_WRITE: K/V buffers must be 16-byte aligned and slots 4-byte aligned",
        };
        return rt_pa_err_rc(rc, kMsg, 6, "PAGED_KV_WRITE: bad plan", errcode, errbuf, errsz);
    }
    return ex.nsteps == 0 || rt_pa_launch(st, pa->fn_kv_write, &ex.step[0], false,
                                          "PAGED_KV_WRITE", errcode, errbuf, errsz);
}

static bool rt_paged_attn_decode(RtState *st, RtSlot *out, RtSlot *q, RtSlot *kc, RtSlot *vc,
                                 RtSlot *bt, RtSlot *cl, int B, int Hq, int Hkv, int D, int bs,
                                 int mbps, float scale, int pb_override,
                                 char *errcode, char *errbuf, size_t errsz) {
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    RtSlot *ss[6] = { out, q, kc, vc, bt, cl };
    RtPaSlotDesc sd[6];
    if (!rt_pa_pack_slots(ss, 6, sd))
        return rt_pa_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: bad handle");
    uint32_t sbits = 0;
    memcpy(&sbits, &scale, sizeof(sbits));
    int64_t dims[9] = { B, Hq, Hkv, D, bs, mbps, pb_override, pa->num_sms, (int64_t)sbits };
    RtPaExec ex;
    int64_t rc = w10_pm_pa_decode_plan((const uint8_t *)sd, (int64_t)sizeof(sd),
                                       (const uint8_t *)dims, (int64_t)sizeof(dims),
                                       (uint8_t *)&ex, (int64_t)sizeof(ex));
    if (rc != 0) {
        static const char *const kMsg[8] = {
            "PAGED_ATTN_DECODE: out/q/caches must share f32|bf16 dtype; block_tables/context_lens must be i32",
            "PAGED_ATTN_DECODE: requires block_size=16, D in {64,128}, H_q % H_kv == 0, B/mbps > 0",
            "PAGED_ATTN_DECODE: shape mismatch",
            "PAGED_ATTN_DECODE: out must not overlap q or the KV pools / tables",
            "PAGED_ATTN_DECODE: q/k_cache/v_cache must be 16-byte aligned",
            "PAGED_ATTN_DECODE: sizes overflow 32-bit indexing",
            "PAGED_ATTN_DECODE: bad plan",
            "PAGED_ATTN_DECODE: grid too large",
        };
        return rt_pa_err_rc(rc, kMsg, 8, "PAGED_ATTN_DECODE: bad plan", errcode, errbuf, errsz);
    }
    CUfunction fn = rt_pa_ensure_decode(st, pa, (int)ex.bf16, D, (int)ex.gc, errcode, errbuf, errsz);
    if (!fn) return false;
    CUdeviceptr tmp = (ex.nsteps > 1) ? rt_pa_ensure_ws(st, pa, (size_t)ex.ws_bytes, errcode, errbuf, errsz) : 0;
    if (ex.nsteps > 1 && !tmp) return false;
    float sl2 = scale * 1.4426950408889634f;
    uint32_t sl2_bits = 0;
    memcpy(&sl2_bits, &sl2, sizeof(sl2_bits));
    int64_t brc = w10_pm_pa_bind_decode((uint8_t *)&ex, (int64_t)sizeof(ex), (int64_t)tmp, (int64_t)sl2_bits);
    if (brc != 0)
        return rt_pa_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                         brc == -2 ? "PAGED_ATTN_DECODE: scale out of range" : "PAGED_ATTN_DECODE: bad plan");
    if (!rt_pa_launch(st, fn, &ex.step[0], false, "PAGED_ATTN_DECODE", errcode, errbuf, errsz)) return false;
    return ex.nsteps <= 1 || rt_pa_launch(st, ex.bf16 ? pa->fn_reduce_bf16 : pa->fn_reduce_f32, &ex.step[1], false,
                                          "PAGED_ATTN reduce", errcode, errbuf, errsz);
}

/* ROPE_PAGED_KV_WRITE qkv q_out k_cache v_cache cos sin pos slot_mapping T Hq Hkv D ld block_size interleaved
 * Row-major qkv packs [Q|K|V] per token with stride ld; paged pools are [page,Hkv,block_size,D].
 * pos is device i32, a singleton or one value per token. Invalid positions produce NaN in Q/K;
 * invalid slots skip K/V but still write Q. Valid destinations must be unique across tokens. */
static bool rt_pa_rope_write(RtState *st, char **toks, const int *iv,
                             char *errcode, char *errbuf, size_t errsz) {
    int64_t dims[7] = { iv[0], iv[1], iv[2], iv[3], iv[4], iv[5], iv[6] };
    RtPaSlotDesc sd[8] = {{ -1, 0, 0 }};
    RtPaExec ex;
    if (w10_pm_pa_rope_plan((const uint8_t *)sd, (int64_t)sizeof(sd),
                            (const uint8_t *)dims, (int64_t)sizeof(dims),
                            (uint8_t *)&ex, (int64_t)sizeof(ex)) == -1)
        return rt_pa_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad shape/layout");
    for (int i = 0; i < 8; ++i) {
        uint64_t h = 0;
        RtSlot *a = rt_parse_u64(toks[3 + i], &h) ? rt_lookup_handle(st, h) : NULL;
        if (!a || !a->is_cuda || !a->dev_ptr)
            return rt_pa_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad CUDA handle");
        sd[i] = (RtPaSlotDesc){ a->dtype, a->numel, (uint64_t)a->dev_ptr };
    }
    int64_t rc = w10_pm_pa_rope_plan((const uint8_t *)sd, (int64_t)sizeof(sd),
                                     (const uint8_t *)dims, (int64_t)sizeof(dims),
                                     (uint8_t *)&ex, (int64_t)sizeof(ex));
    if (rc != 0) {
        static const char *const kMsg[4] = {
            "ROPE_PAGED_KV_WRITE: bad shape/layout",
            "ROPE_PAGED_KV_WRITE: bad CUDA handle",
            "ROPE_PAGED_KV_WRITE: bad dtype or tensor size",
            "ROPE_PAGED_KV_WRITE: output overlaps another tensor",
        };
        return rt_pa_err_rc(rc, kMsg, 4, "ROPE_PAGED_KV_WRITE: bad plan", errcode, errbuf, errsz);
    }
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    return pa && rt_pa_launch(st, pa->fn_rope_write, &ex.step[0], true,
                              "ROPE_PAGED_KV_WRITE", errcode, errbuf, errsz);
}

/* ---------------------------------------------------------------------------
 * RPC dispatcher. Returns 1 = handled OK, -1 = handled ERROR, 0 = unknown verb.
 * ------------------------------------------------------------------------- */
static int rt_cuda_paged_attn_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                           char *payload, size_t payload_sz,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (verb[0] != 'P' && verb[0] != 'R') return 0;
    int64_t vid = w10_pm_pa_classify_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 32u));
    if (vid <= 0) return 0;
    payload[0] = '\0';
    const char *t3 = (ntoks > 3) ? toks[3] : NULL;
    int64_t spec = w10_pm_pa_dispatch_spec(vid, ntoks, (const uint8_t *)t3, t3 ? (int64_t)strnlen(t3, 8u) : 0);
    int v[7] = { 0 };
    bool ok = (spec > 0);
    int nh = 0, ni = 0, ioff = 0;
    bool has_opt = false;
    int is_bf16 = 0;
    if (ok) {
        uint64_t us = (uint64_t)spec;
        nh = (int)((us >> 4) & 15u);
        ni = (int)((us >> 8) & 15u);
        ioff = (int)((us >> 12) & 15u);
        has_opt = ((us >> 16) & 1u) != 0u;
        is_bf16 = (int)((us >> 17) & 1u);
        for (int i = 0; ok && i < ni; ++i) ok = rt_parse_int(toks[ioff + i], &v[i]);
    }
    if (!ok) {
        static const char *const kUsage[4] = {
            "ROPE_PAGED_KV_WRITE expects eight tensors and T Hq Hkv D ld block_size interleaved",
            "PAGED_KV_WRITE expects k_new v_new k_cache v_cache slot_mapping H_kv D block_size",
            ("PAGED_ATTN_DECODE expects out q k_cache v_cache block_tables context_lens"
             " B H_q H_kv D block_size max_blocks scale [part_blocks]"),
            "PAGED_ATTN_PLAN expects f32|bf16 B H_q H_kv D max_blocks [part_blocks]",
        };
        (void)rt_pa_err(errcode, "ERR_PARSE", errbuf, errsz, kUsage[vid - 1]);
        return -1;
    }
    if (vid == 1) return rt_pa_rope_write(st, toks, v, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 2 || vid == 3) {
        double sv = 0.0;
        if (vid == 3) {
            char *end = NULL;
            sv = strtod(toks[15], &end);
            if (!end || end == toks[15] || *end != '\0') {
                (void)rt_pa_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE: bad scale");
                return -1;
            }
            if (has_opt && !rt_parse_int(toks[16], &v[6])) {
                (void)rt_pa_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE: bad part_blocks");
                return -1;
            }
        }
        RtSlot *s[6] = { NULL };
        for (int i = 0; i < nh; ++i) {
            uint64_t h = 0;
            s[i] = rt_parse_u64(toks[3 + i], &h) ? rt_lookup_handle(st, h) : NULL;
        }
        return (vid == 2
            ? rt_paged_kv_write(st, s[0], s[1], s[2], s[3], s[4], v[0], v[1], v[2], errcode, errbuf, errsz)
            : rt_paged_attn_decode(st, s[0], s[1], s[2], s[3], s[4], s[5], v[0], v[1], v[2], v[3], v[4], v[5],
                                   (float)sv, v[6], errcode, errbuf, errsz)) ? 1 : -1;
    }
    if ((has_opt && !rt_parse_int(toks[9], &v[5])) || v[5] < 0) {
        (void)rt_pa_err(errcode, "ERR_PARSE", errbuf, errsz,
                        "PAGED_ATTN_PLAN expects f32|bf16 B H_q H_kv D max_blocks [part_blocks]");
        return -1;
    }
    RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
    int sms = (pa && pa->num_sms > 0) ? pa->num_sms : rt_pa_query_sms(st);
    RtPagedAttnPlan pl;
    if (!rt_pa_make_plan(is_bf16, v[0], v[1], v[2], v[3], v[4], sms, v[5], &pl)) {
        (void)rt_pa_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_PLAN: bad shape");
        return -1;
    }
    (void)w10_pm_pa_fmt_plan((const uint8_t *)&pl, (int64_t)sizeof(pl), (uint8_t *)payload, (int64_t)payload_sz);
    return 1;
}

#endif /* RT_PA_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_PAGED_ATTN_H */
