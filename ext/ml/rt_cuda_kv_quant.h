#ifndef ALIEN_ML_RT_CUDA_KV_QUANT_H
#define ALIEN_ML_RT_CUDA_KV_QUANT_H

/* -------------------------------------------------------------------------
 * INT8 & OCP FP8-E4M3FN KV-Cache Compression for PagedAttention (PTX 7.1)
 *
 * Halves KV-cache VRAM & HBM decode bandwidth (~2x context length, 128K on 80GB):
 *   k_cache, v_cache : [num_blocks, H_kv, block_size, D]  (u8: signed int8 or OCP fp8_e4m3fn)
 *   k_scales, v_scales: [num_blocks, H_kv, block_size]    (f16 or f32 per-token per-head scale)
 *   block_tables     : [B, max_blocks_per_seq]            (i32 physical block ids)
 *   context_lens     : [B]                                (i32 cached token count)
 *
 * All kernels are stream-ordered, zero-host-sync, 0-spill on sm_80 & sm_90,
 * 64-bit byte-offset safe (for multi-GB 128K pools), and CUDA-Graph-capture-safe.
 *
 * Kernels:
 *   1. alien_paged_kv_write_{int8,fp8}_d{64,128} (static PTX):
 *      Fused dynamic per-token/per-head quantization of K_new/V_new [T, H_kv, D]
 *      (bf16 or f32) directly into paged u8 blocks + f16/f32 scales in ONE launch.
 *      FP8 uses bit-exact IEEE/OCP E4M3FN (round-to-nearest-even, subnormals, +-448 clamp)
 *      in software PTX on sm_80 and sm_90.
 *   2. Generated, lazily JIT'd FlashDecoding split-KV PagedAttention decode kernels:
 *      - bf16 Q/O: alien_kvq_decode_{int8,fp8}_bf16_{sf16,sf32}_mma_d{64,128}
 *        Tensor cores (mma.sync.m16n8k16, f32 accumulate) with fused on-the-fly
 *        INT8/FP8 -> BF16 dequantization, per-token k_scale factored after QK^T MMA,
 *        per-token v_scale factored into P (bf16 hi+lo) before P.V MMA, and
 *        causal / sliding-window block skipping.
 *      - f32 Q/O: alien_kvq_decode_{int8,fp8}_f32_{sf16,sf32}_d{64,128}_g<GC>
 *        CUDA-core exact f32 FMA with on-the-fly INT8/FP8 -> f32 dequantization.
 *   3. alien_kvq_reduce_{f32,bf16} (static PTX):
 *      Log-sum-exp merge of active split-KV partitions (sliding-window aware).
 *
 * RPC verbs (rt_cuda_kv_quant_try_dispatch):
 *   PAGED_KV_WRITE_INT8 k_new v_new k_cache v_cache k_scales v_scales slot_mapping H_kv D block_size
 *   PAGED_KV_WRITE_FP8  k_new v_new k_cache v_cache k_scales v_scales slot_mapping H_kv D block_size
 *   PAGED_ATTN_DECODE_INT8 out q k_cache v_cache k_scales v_scales block_tables context_lens
 *                          B H_q H_kv D block_size max_blocks scale [part_blocks] [window_size]
 *   PAGED_ATTN_DECODE_FP8  out q k_cache v_cache k_scales v_scales block_tables context_lens
 *                          B H_q H_kv D block_size max_blocks scale [part_blocks] [window_size]
 *   PAGED_KV_QUANT_PLAN int8|fp8 f32|bf16 B H_q H_kv D max_blocks [part_blocks]
 *                       -> "gc nc part_blocks num_parts ws_bytes ctas"
 * ------------------------------------------------------------------------- */

#include <stdarg.h>

#ifndef RT_KVQ_GEN_ONLY
#include "rt_common.h"
#ifndef ALIEN_ML_HAVE_CUDA_KV_LEAVES
#error "ext/ml/rt_cuda_kv_quant.h requires -DALIEN_ML_HAVE_CUDA_KV_LEAVES + rt_cuda_kv_leaves.o"
#endif
#endif

#define RT_KVQ_BLOCK 16
#define RT_KVQ_NW 4
#define RT_KVQ_THREADS (RT_KVQ_NW * 32)
#define RT_KVQ_NVAR 40
#define RT_KVQ_MAX_PARTS 1024

#ifdef ALIEN_ML_HAVE_CUDA_KV_LEAVES
extern int64_t kv_as_kvq_log2i(int64_t);
extern int64_t kv_as_kvq_variant_idx(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t kv_as_kvq_kernel_name(int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t kv_as_kvq_classify_verb(const uint8_t *, int64_t);
extern int64_t kv_as_kvq_make_plan(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                   uint8_t *, int64_t);
extern int64_t kv_as_kvq_write_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t kv_as_kvq_decode_plan(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
#endif

/* ---------------------------------------------------------------------------
 * Static PTX: fused quantized paged KV writes (INT8 & FP8-E4M3FN, D=64 & 128)
 * + sliding-window-aware split-KV partition reduce (f32 & bf16 out)
 * ------------------------------------------------------------------------- */

/* Pure-Alien PTX overlay (rt_cuda_kv_quant_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_kv_quant.aln;
 * 6 base + 36 decode = 42 entry kernels, PTX 7.4 sm_80, 0 .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_kv_quant_ptx.h"
#endif

typedef struct {
    char *p;
    size_t n;
    size_t cap;
    bool oom;
} RtKvqBuf;

static inline int rt_kvq_log2i(int x) {
#ifdef ALIEN_ML_HAVE_CUDA_KV_LEAVES
    return (int)kv_as_kvq_log2i((int64_t)x);
#else
    if (x <= 1) return 0;
    int l = 0;
    while (l < 30 && (1u << l) < (unsigned)x) ++l;
    return l;
#endif
}

/* Variant index: bf16 MMA (0..7) = ((is_fp8<<2)|(sc_f16<<1)|(D==128)); f32 CUDA (8..39) = 8 + base*4 + log2(GC). */
static int rt_kvq_variant_idx(int is_fp8, int out_bf16, int sc_f16, int D, int GC) {
#ifdef ALIEN_ML_HAVE_CUDA_KV_LEAVES
    return (int)kv_as_kvq_variant_idx(is_fp8, out_bf16, sc_f16, D, GC);
#else
    int base = ((is_fp8 ? 1 : 0) << 2) | ((sc_f16 ? 1 : 0) << 1) | (D == 128 ? 1 : 0);
    return out_bf16 ? base : 8 + base * 4 + rt_kvq_log2i(GC);
#endif
}

static inline bool rt_kvq_kernel_name(char *out, size_t sz, int is_fp8, int out_bf16, int sc_f16, int D, int GC) {
#ifdef ALIEN_ML_HAVE_CUDA_KV_LEAVES
    if (!out || sz == 0 ||
        kv_as_kvq_kernel_name(is_fp8, out_bf16, sc_f16, D, GC, (uint8_t *)out, (int64_t)sz) < 0) {
        if (out && sz > 0) out[0] = '\0';
        return false;
    }
    return true;
#else
    const char *qm = is_fp8 ? "fp8" : "int8", *sm = sc_f16 ? "sf16" : "sf32";
    int n = out_bf16 ? snprintf(out, sz, "alien_kvq_decode_%s_bf16_%s_mma_d%d", qm, sm, D)
                     : snprintf(out, sz, "alien_kvq_decode_%s_f32_%s_d%d_g%d", qm, sm, D, GC);
    return n >= 0 && (size_t)n < sz;
#endif
}

static inline bool rt_kvq_copy_overlay(RtKvqBuf *b, int vi, bool with_header) {
#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_RT_PTX_CODEC_H)
    if (vi < 0 || vi >= RT_KVQ_NVAR || !RT_KVQ_DEC_PTX[vi]) return false;
    const char *src = RT_KVQ_DEC_PTX[vi];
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

static inline bool rt_kvq_gen_decode_mma_ptx(RtKvqBuf *b, int is_fp8, int sc_f16, int D, bool with_header) {
    if (!(D == 64 || D == 128)) return false;
    return rt_kvq_copy_overlay(b, rt_kvq_variant_idx(is_fp8, 1, sc_f16, D, 8), with_header);
}

static inline bool rt_kvq_gen_decode_f32_ptx(RtKvqBuf *b, int is_fp8, int sc_f16, int D, int GC, bool with_header) {
    if (!(D == 64 || D == 128) || !(GC == 1 || GC == 2 || GC == 4 || GC == 8) || (D == 128 && GC > 4)) return false;
    return rt_kvq_copy_overlay(b, rt_kvq_variant_idx(is_fp8, 0, sc_f16, D, GC), with_header);
}

#ifndef RT_KVQ_GEN_ONLY

/* ---------------------------------------------------------------------------
 * Runtime state (owned through st->cu.kv_quant, torn down by rt_cuda_shutdown)
 * ------------------------------------------------------------------------- */
/* An eager split-KV buffer belongs to one stream and is never captured. */
typedef struct {
    CUstream stream;
    CUdeviceptr ws;
    size_t ws_bytes;
} RtKvqStreamWs;

typedef struct {
    CUmodule base_mod;
    CUfunction fn_w_int8_d64;
    CUfunction fn_w_int8_d128;
    CUfunction fn_w_fp8_d64;
    CUfunction fn_w_fp8_d128;
    CUfunction fn_reduce_f32;
    CUfunction fn_reduce_bf16;
    CUmodule dec_mod[RT_KVQ_NVAR];
    CUfunction dec_fn[RT_KVQ_NVAR];
    RtKvqStreamWs sws[RT_MAX_STREAMS + 4];
    int n_sws;
    int num_sms;
} RtKvQuantState;

typedef struct {
    int32_t G, GC, NC, PB, NP, _pad;
    uint64_t ws_bytes, ctas;
} RtKvqPlan;

typedef struct {
    int64_t dt, numel;
    uint64_t ptr;
} RtKvqSlotDesc;

typedef struct {
    int64_t ntok, nblocks, nslots, in_bf16, sc_f16, gx;
} RtKvqWritePlan;

typedef struct {
    int64_t g, gc, nc, pb, np, nblocks, out_bf16, sc_f16, dec_threads, grid_y;
    uint64_t ws_bytes, mp_off, lp_off;
} RtKvqDecodePlan;

#define KVQ_F(T, f, o) (offsetof(T, f) == (o))
_Static_assert(RT_KVQ_BLOCK == 16 && RT_KVQ_NW == 4 && RT_KVQ_THREADS == 128 && RT_KVQ_NVAR == 40 &&
                   RT_KVQ_MAX_PARTS == 1024 && DT_F32 == 0 && DT_I32 == 2 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9,
               "W9B KVQ constants/dtype pin");
_Static_assert(sizeof(RtKvqPlan) == 40 && KVQ_F(RtKvqPlan, G, 0) && KVQ_F(RtKvqPlan, GC, 4) &&
                   KVQ_F(RtKvqPlan, NC, 8) && KVQ_F(RtKvqPlan, PB, 12) && KVQ_F(RtKvqPlan, NP, 16) &&
                   KVQ_F(RtKvqPlan, _pad, 20) && KVQ_F(RtKvqPlan, ws_bytes, 24) && KVQ_F(RtKvqPlan, ctas, 32) &&
                   sizeof(RtKvqSlotDesc) == 24 && KVQ_F(RtKvqSlotDesc, dt, 0) && KVQ_F(RtKvqSlotDesc, numel, 8) &&
                   KVQ_F(RtKvqSlotDesc, ptr, 16) && sizeof(RtKvqWritePlan) == 48 && KVQ_F(RtKvqWritePlan, ntok, 0) &&
                   KVQ_F(RtKvqWritePlan, nblocks, 8) && KVQ_F(RtKvqWritePlan, nslots, 16) &&
                   KVQ_F(RtKvqWritePlan, in_bf16, 24) && KVQ_F(RtKvqWritePlan, sc_f16, 32) &&
                   KVQ_F(RtKvqWritePlan, gx, 40),
               "W9B KVQ Plan/Slot/Write ABI pin");
_Static_assert(sizeof(RtKvqDecodePlan) == 104 && KVQ_F(RtKvqDecodePlan, g, 0) && KVQ_F(RtKvqDecodePlan, gc, 8) &&
                   KVQ_F(RtKvqDecodePlan, nc, 16) && KVQ_F(RtKvqDecodePlan, pb, 24) && KVQ_F(RtKvqDecodePlan, np, 32) &&
                   KVQ_F(RtKvqDecodePlan, nblocks, 40) && KVQ_F(RtKvqDecodePlan, out_bf16, 48) &&
                   KVQ_F(RtKvqDecodePlan, sc_f16, 56) && KVQ_F(RtKvqDecodePlan, dec_threads, 64) &&
                   KVQ_F(RtKvqDecodePlan, grid_y, 72) && KVQ_F(RtKvqDecodePlan, ws_bytes, 80) &&
                   KVQ_F(RtKvqDecodePlan, mp_off, 88) && KVQ_F(RtKvqDecodePlan, lp_off, 96),
               "W9B RtKvqDecodePlan ABI pin");
#undef KVQ_F

static void rt_cuda_kv_quant_teardown(RtState *st) {
    RtKvQuantState *kv = (RtKvQuantState *)st->cu.kv_quant;
    if (!kv) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded) {
        for (int i = 0; i < RT_KVQ_NVAR; ++i) {
            if (kv->dec_mod[i]) {
                if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(kv->dec_mod[i]);
                else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)kv->dec_mod[i]);
            }
        }
        if (kv->base_mod) {
            if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(kv->base_mod);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)kv->base_mod);
        }
        if (st->cu.cuMemFree_v2 && !cap_blocked) {
            for (int s = 0; s < kv->n_sws; ++s) {
                if (kv->sws[s].ws) st->cu.cuMemFree_v2(kv->sws[s].ws);
            }
        }
    }
    free(kv);
    st->cu.kv_quant = NULL;
}

static void rt_kvq_set_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
}

static int rt_kvq_query_sms(RtState *st) {
    int sms = 0;
    if (st->is_cuda && st->cu.loaded && st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev) == CUDA_SUCCESS &&
        sms > 0 && sms < 4096) {
        return sms;
    }
    return 108;
}

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static CUmodule rt_kvq_load_mod(RtState *st, const char *ptx, const char *tag,
                                char *errcode, char *errbuf, size_t errsz) {
    char jit_log[2048];
    jit_log[0] = '\0';
    CUjit_option opts[2] = { 5, 6 };
    void *vals[2] = { jit_log, (void *)(uintptr_t)sizeof(jit_log) };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, ptx, 2, opts, vals);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s failed: %d %.160s", tag, r, jit_log);
        return NULL;
    }
    return mod;
}
#endif

static RtKvQuantState *rt_kvq_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded) {
        rt_kvq_set_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "CUDA not initialized");
        return NULL;
    }
    RtKvQuantState *kv = (RtKvQuantState *)st->cu.kv_quant;
    if (kv && kv->base_mod) return kv;
    if (st->cu.is_capturing) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                       "kv_quant module must be loaded before CGRAPH_BEGIN (run one eager step first)");
        return NULL;
    }
    if (!kv) {
        kv = (RtKvQuantState *)calloc(1, sizeof(*kv));
        if (!kv) { rt_kvq_set_err(errcode, "ERR_OOM", errbuf, errsz, "kv_quant state alloc failed"); return NULL; }
        st->cu.kv_quant = kv;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_kvq_set_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "kv_quant: built without generated PTX overlay");
    return NULL;
#else
    CUmodule mod = rt_kvq_load_mod(st, RT_CUDA_KV_QUANT_PTX, "cuModuleLoadDataEx(kv_quant)", errcode, errbuf, errsz);
    if (!mod) return NULL;
    bool ok = st->cu.cuModuleGetFunction(&kv->fn_w_int8_d64, mod, "alien_paged_kv_write_int8_d64") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&kv->fn_w_int8_d128, mod, "alien_paged_kv_write_int8_d128") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&kv->fn_w_fp8_d64, mod, "alien_paged_kv_write_fp8_d64") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&kv->fn_w_fp8_d128, mod, "alien_paged_kv_write_fp8_d128") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&kv->fn_reduce_f32, mod, "alien_kvq_reduce_f32") == CUDA_SUCCESS &&
              st->cu.cuModuleGetFunction(&kv->fn_reduce_bf16, mod, "alien_kvq_reduce_bf16") == CUDA_SUCCESS;
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        rt_kvq_set_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(kv_quant) failed");
        return NULL;
    }
    kv->base_mod = mod;
    kv->num_sms = rt_kvq_query_sms(st);
    return kv;
#endif
}

static CUfunction rt_kvq_ensure_decode(RtState *st, RtKvQuantState *kv, int is_fp8, int out_bf16,
                                       int sc_f16, int D, int GC,
                                       char *errcode, char *errbuf, size_t errsz) {
    int vi = rt_kvq_variant_idx(is_fp8, out_bf16, sc_f16, D, GC);
    if (vi < 0 || vi >= RT_KVQ_NVAR) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad kv_quant decode variant");
        return NULL;
    }
    if (kv->dec_fn[vi]) return kv->dec_fn[vi];
    if (st->cu.is_capturing) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                       "kv_quant decode variant must be JIT-compiled before CGRAPH_BEGIN (run one eager step first)");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_kvq_set_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "kv_quant decode: built without generated PTX overlay");
    return NULL;
#else
    if (!RT_KVQ_DEC_PTX[vi]) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "unsupported kv_quant decode variant");
        return NULL;
    }
    CUmodule mod = rt_kvq_load_mod(st, RT_KVQ_DEC_PTX[vi], "kv_quant decode JIT", errcode, errbuf, errsz);
    if (!mod) return NULL;
    char name[96];
    CUfunction fn = NULL;
    if (!rt_kvq_kernel_name(name, sizeof(name), is_fp8, out_bf16, sc_f16, D, GC) ||
        st->cu.cuModuleGetFunction(&fn, mod, name) != CUDA_SUCCESS || !fn) {
        st->cu.cuModuleUnload(mod);
        rt_kvq_set_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(kv_quant decode) failed");
        return NULL;
    }
    kv->dec_mod[vi] = mod;
    kv->dec_fn[vi] = fn;
    return fn;
#endif
}

/* Deterministic STREAM_FREE hook: immediately releases eager scratch owned by a destroyed stream. */
static CUresult rt_cuda_kv_quant_on_stream_free(RtState *st, CUstream stream) {
    if (!st || !stream || !st->cu.kv_quant) return CUDA_SUCCESS;
    RtKvQuantState *kv = (RtKvQuantState *)st->cu.kv_quant;
    CUresult first_err = CUDA_SUCCESS;
    for (int s = 0; s < kv->n_sws;) {
        if (kv->sws[s].stream != stream) {
            ++s;
            continue;
        }
        if (kv->sws[s].ws && st->cu.loaded && st->cu.cuMemFree_v2) {
            CUresult r = st->cu.cuMemFree_v2(kv->sws[s].ws);
            if (r != CUDA_SUCCESS) {
                st->poisoned = true;
                if (first_err == CUDA_SUCCESS) first_err = r;
            }
        }
        kv->sws[s] = kv->sws[--kv->n_sws];
    }
    return first_err;
}

/* Fallback reclamation for any dead stream whose eager storage was not yet released. */
static bool rt_kvq_reclaim_dead_streams(RtState *st, RtKvQuantState *kv) {
    for (int s = 0; s < kv->n_sws;) {
        RtKvqStreamWs *sw = &kv->sws[s];
        if (rt_stream_is_live(st, sw->stream)) {
            ++s;
            continue;
        }
        CUdeviceptr p = sw->ws;
        *sw = kv->sws[--kv->n_sws];
        if (p && st->cu.cuMemFree_v2(p) != CUDA_SUCCESS) return false;
    }
    return true;
}

/* Per-stream eager scratch + per-(graph, capture_stream) capture scratch (zero aliasing). */
static CUdeviceptr rt_kvq_ensure_ws(RtState *st, RtKvQuantState *kv, size_t need,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        int gid = st->cu.capturing_gid;
        if (gid == 0) {
            for (int s = 0; s < kv->n_sws; ++s) {
                if (kv->sws[s].stream == st->cu.stream && kv->sws[s].ws && kv->sws[s].ws_bytes >= need)
                    return kv->sws[s].ws;
            }
        }
        CUdeviceptr ptr = (gid > 0 && gid < RT_MAX_CGRAPHS)
            ? rt_cg_capture_stream_ws(st, gid, &st->cgraphs[gid].kv_quant_ws, st->cu.stream, need) : 0;
        if (!ptr) {
            rt_kvq_set_err(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM",
                           errbuf, errsz, "kv_quant graph workspace unavailable");
        }
        return ptr;
    }
    RtKvqStreamWs *sw = NULL;
    for (int s = 0; s < kv->n_sws; ++s) {
        if (kv->sws[s].stream == st->cu.stream) { sw = &kv->sws[s]; break; }
    }
    if (!sw) {
        if (!rt_kvq_reclaim_dead_streams(st, kv)) {
            st->poisoned = true;
            rt_kvq_set_err(errcode, "ERR_CUDA", errbuf, errsz, "kv_quant workspace release failed");
            return 0;
        }
        if ((size_t)kv->n_sws >= sizeof(kv->sws) / sizeof(kv->sws[0])) {
            rt_kvq_set_err(errcode, "ERR_OOM", errbuf, errsz, "kv_quant per-stream workspace table full");
            return 0;
        }
        sw = &kv->sws[kv->n_sws++];
        *sw = (RtKvqStreamWs){ .stream = st->cu.stream };
    }
    if (sw->ws && need <= sw->ws_bytes) return sw->ws;
    if (sw->ws) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS || st->cu.cuMemFree_v2(sw->ws) != CUDA_SUCCESS) {
            st->poisoned = true;
            rt_kvq_set_err(errcode, "ERR_CUDA", errbuf, errsz, "kv_quant workspace release failed");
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
            rt_kvq_set_err(errcode, "ERR_OOM", errbuf, errsz, "kv_quant workspace cuMemAlloc failed");
            return 0;
        }
    }
    sw->ws = ptr;
    sw->ws_bytes = alloc;
    return ptr;
}

static bool rt_kvq_make_plan(int out_bf16, int B, int Hq, int Hkv, int D, int mbps, int num_sms, int pb_override,
                             RtKvqPlan *pl) {
    if (!pl) return false;
    return kv_as_kvq_make_plan(out_bf16, B, Hq, Hkv, D, mbps, num_sms, pb_override,
                               (uint8_t *)pl, (int64_t)sizeof(*pl)) == 0;
}

/* ---------------------------------------------------------------------------
 * C wrappers (pure validation/planning delegated to Typed Alien-S kv_as_* leaves)
 * ------------------------------------------------------------------------- */
static bool rt_kvq_pack_slots(RtSlot *const *ss, int n, RtKvqSlotDesc *out) {
    for (int i = 0; i < n; ++i) {
        if (!ss[i] || !ss[i]->is_cuda) return false;
        out[i] = (RtKvqSlotDesc){ ss[i]->dtype, ss[i]->numel, (uint64_t)ss[i]->dev_ptr };
    }
    return true;
}

static bool rt_paged_kv_write_quant(RtState *st, int is_fp8, RtSlot *kn, RtSlot *vn,
                                    RtSlot *kc, RtSlot *vc, RtSlot *ks, RtSlot *vs, RtSlot *slots,
                                    int Hkv, int D, int bs,
                                    char *errcode, char *errbuf, size_t errsz) {
    const char *vname = is_fp8 ? "PAGED_KV_WRITE_FP8" : "PAGED_KV_WRITE_INT8";
    RtKvQuantState *kv = rt_kvq_ensure(st, errcode, errbuf, errsz);
    if (!kv) return false;
    RtSlot *ss[7] = { kn, vn, kc, vc, ks, vs, slots };
    RtKvqSlotDesc sd[7];
    if (!rt_kvq_pack_slots(ss, 7, sd)) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: bad handle");
        return false;
    }
    RtKvqWritePlan wp;
    int64_t rc = kv_as_kvq_write_plan((const uint8_t *)sd, (int64_t)sizeof(sd), Hkv, D, bs, kv->num_sms,
                                      (uint8_t *)&wp, (int64_t)sizeof(wp));
    if (rc != 0) {
        if (rc == -1) {
            if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
            if (errbuf && errsz > 0)
                snprintf(errbuf, errsz, "%s: k/v_new must be f32|bf16, k/v_cache u8, k/v_scales f16|f32, slot_mapping i32", vname);
        } else {
            static const char *const kMsg[] = {
                "PAGED_KV_WRITE_{INT8,FP8}: requires D in {64,128}, H_kv/bs > 0",
                "PAGED_KV_WRITE_{INT8,FP8}: KV shape mismatch",
                "PAGED_KV_WRITE_{INT8,FP8}: scale shape mismatch (need num_blocks*H_kv*block_size)",
                "PAGED_KV_WRITE_{INT8,FP8}: input/cache/scale/slot buffers must be distinct",
                "PAGED_KV_WRITE_{INT8,FP8}: slot_mapping too short or sizes overflow",
            };
            rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           (rc <= -2 && rc >= -6) ? kMsg[-rc - 2] : "PAGED_KV_WRITE_{INT8,FP8}: bad plan");
        }
        return false;
    }
    if (wp.ntok == 0) return true;
    uint32_t u_ntok = (uint32_t)wp.ntok, u_hkv = (uint32_t)Hkv, u_bs = (uint32_t)bs;
    uint32_t u_nslots = (uint32_t)wp.nslots, u_in_bf16 = (uint32_t)wp.in_bf16, u_sc_f16 = (uint32_t)wp.sc_f16;
    CUdeviceptr p0 = kn->dev_ptr, p1 = vn->dev_ptr, p2 = kc->dev_ptr, p3 = vc->dev_ptr;
    CUdeviceptr p4 = ks->dev_ptr, p5 = vs->dev_ptr, p6 = slots->dev_ptr;
    void *params[13] = { &p0, &p1, &p2, &p3, &p4, &p5, &p6,
                         &u_ntok, &u_hkv, &u_bs, &u_nslots, &u_in_bf16, &u_sc_f16 };
    CUfunction fn = is_fp8 ? ((D == 128) ? kv->fn_w_fp8_d128 : kv->fn_w_fp8_d64)
                           : ((D == 128) ? kv->fn_w_int8_d128 : kv->fn_w_int8_d64);
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)wp.gx, 1u, 1u, 128u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", vname, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_paged_attn_decode_quant(RtState *st, int is_fp8, RtSlot *out, RtSlot *q,
                                       RtSlot *kc, RtSlot *vc, RtSlot *ks, RtSlot *vs,
                                       RtSlot *bt, RtSlot *cl, int B, int Hq, int Hkv, int D, int bs,
                                       int mbps, float scale, int pb_override, int window_size,
                                       char *errcode, char *errbuf, size_t errsz) {
    const char *vname = is_fp8 ? "PAGED_ATTN_DECODE_FP8" : "PAGED_ATTN_DECODE_INT8";
    RtKvQuantState *kv = rt_kvq_ensure(st, errcode, errbuf, errsz);
    if (!kv) return false;
    RtSlot *ss[8] = { out, q, kc, vc, ks, vs, bt, cl };
    RtKvqSlotDesc sd[8];
    if (!rt_kvq_pack_slots(ss, 8, sd)) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad handle");
        return false;
    }
    uint32_t sbits = 0;
    memcpy(&sbits, &scale, sizeof(sbits));
    int64_t dims[10] = { B, Hq, Hkv, D, bs, mbps, pb_override, window_size, kv->num_sms, (int64_t)sbits };
    RtKvqDecodePlan dp;
    int64_t rc = kv_as_kvq_decode_plan((const uint8_t *)sd, (int64_t)sizeof(sd),
                                       (const uint8_t *)dims, (int64_t)sizeof(dims), (uint8_t *)&dp, (int64_t)sizeof(dp));
    if (rc != 0) {
        if (rc == -1) {
            if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
            if (errbuf && errsz > 0)
                snprintf(errbuf, errsz, "%s: out/q must share f32|bf16; k/v_cache u8; k/v_scales f16|f32; tables/lens i32", vname);
        } else {
            static const char *const kMsg[] = {
                "PAGED_ATTN_DECODE_{INT8,FP8}: requires block_size=16, D in {64,128}, H_q%H_kv==0, window>=0",
                "PAGED_ATTN_DECODE_{INT8,FP8}: out must not alias an input",
                "PAGED_ATTN_DECODE_{INT8,FP8}: shape mismatch",
                "PAGED_ATTN_DECODE_{INT8,FP8}: scale shape mismatch",
                "PAGED_ATTN_DECODE_{INT8,FP8}: sizes overflow 32-bit block/seq indexing",
                "PAGED_ATTN_DECODE_{INT8,FP8}: bad plan",
            };
            rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           (rc <= -2 && rc >= -7) ? kMsg[-rc - 2] : "PAGED_ATTN_DECODE_{INT8,FP8}: bad plan");
        }
        return false;
    }
    CUfunction fn = rt_kvq_ensure_decode(st, kv, is_fp8, (int)dp.out_bf16, (int)dp.sc_f16, D, (int)dp.gc,
                                         errcode, errbuf, errsz);
    if (!fn) return false;
    CUdeviceptr tmp = 0, mp = 0, lp = 0;
    if (dp.np > 1) {
        tmp = rt_kvq_ensure_ws(st, kv, (size_t)dp.ws_bytes, errcode, errbuf, errsz);
        if (!tmp) return false;
        mp = tmp + (CUdeviceptr)dp.mp_off;
        lp = tmp + (CUdeviceptr)dp.lp_off;
    }
    uint32_t u_hq = (uint32_t)Hq, u_hkv = (uint32_t)Hkv, u_g = (uint32_t)dp.g, u_nc = (uint32_t)dp.nc;
    uint32_t u_mbps = (uint32_t)mbps, u_nb = (uint32_t)dp.nblocks, u_pb = (uint32_t)dp.pb, u_np = (uint32_t)dp.np;
    uint32_t u_win = (uint32_t)window_size;
    float sl2 = scale * 1.4426950408889634f;
    if (!isfinite(sl2)) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: scale out of range");
        return false;
    }
    CUdeviceptr p_out = out->dev_ptr, p_q = q->dev_ptr, p_kc = kc->dev_ptr, p_vc = vc->dev_ptr;
    CUdeviceptr p_ks = ks->dev_ptr, p_vs = vs->dev_ptr, p_bt = bt->dev_ptr, p_cl = cl->dev_ptr;
    void *params[21] = { &p_out, &p_q, &p_kc, &p_vc, &p_ks, &p_vs, &p_bt, &p_cl, &tmp, &mp, &lp,
                         &u_hq, &u_hkv, &u_g, &u_nc, &u_mbps, &u_nb, &u_pb, &u_np, &u_win, &sl2 };
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)dp.np, (unsigned int)dp.grid_y, (unsigned int)B,
                                       (unsigned int)dp.dec_threads, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", vname, r);
        return false;
    }
    st->cuda_launches++;
    if (dp.np > 1) {
        uint32_t u_d = (uint32_t)D;
        void *rparams[11] = { &p_out, &tmp, &mp, &lp, &p_cl, &u_hq, &u_d, &u_np, &u_pb, &u_mbps, &u_win };
        r = st->cu.cuLaunchKernel(dp.out_bf16 ? kv->fn_reduce_bf16 : kv->fn_reduce_f32,
                                  (unsigned int)Hq, (unsigned int)B, 1u, 256u, 1u, 1u, 0, st->cu.stream, rparams, NULL);
        if (r != CUDA_SUCCESS) {
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s reduce launch failed: %d", vname, r);
            return false;
        }
        st->cuda_launches++;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * RPC dispatcher. Returns 1 = handled OK, -1 = handled ERROR, 0 = unknown verb.
 * ------------------------------------------------------------------------- */
static bool rt_kvq_parse_ints(char **toks, int off, int n, int *out) {
    for (int i = 0; i < n; ++i)
        if (!rt_parse_int(toks[off + i], &out[i])) return false;
    return true;
}

static void rt_kvq_resolve_slots(RtState *st, char **toks, int n, RtSlot **out) {
    for (int i = 0; i < n; ++i) {
        uint64_t h = 0;
        out[i] = rt_parse_u64(toks[3 + i], &h) ? rt_lookup_handle(st, h) : NULL;
    }
}

static inline int64_t rt_kvq_bounded_len(const char *s, int64_t cap) {
    int64_t n = 0;
    while (n < cap && s[n]) ++n;
    return n;
}

static int rt_cuda_kv_quant_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t payload_sz,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "PAGED_", 6) != 0) return 0;
    int64_t vid = kv_as_kvq_classify_verb((const uint8_t *)verb, rt_kvq_bounded_len(verb, 32));
    if (vid <= 0) return 0;
    payload[0] = '\0';
    int v[8] = { 0 };
    RtSlot *s[8];
    if (vid == 1 || vid == 2) {
        if (ntoks != 13 || !rt_kvq_parse_ints(toks, 10, 3, v)) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                           "PAGED_KV_WRITE_{INT8,FP8} expects k_new v_new k_cache v_cache k_scales v_scales slot_mapping H_kv D block_size");
            return -1;
        }
        rt_kvq_resolve_slots(st, toks, 7, s);
        return rt_paged_kv_write_quant(st, vid == 2 ? 1 : 0, s[0], s[1], s[2], s[3], s[4], s[5], s[6],
                                       v[0], v[1], v[2], errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 3 || vid == 4) {
        if ((ntoks < 18 || ntoks > 20) || !rt_kvq_parse_ints(toks, 11, 6, v)) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                           "PAGED_ATTN_DECODE_{INT8,FP8} expects out q k_cache v_cache k_scales v_scales block_tables context_lens B H_q H_kv D block_size max_blocks scale [part_blocks] [window_size]");
            return -1;
        }
        char *end = NULL;
        double sv = strtod(toks[17], &end);
        if (!end || end == toks[17] || *end != '\0') {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad scale");
            return -1;
        }
        if (ntoks >= 19 && !rt_parse_int(toks[18], &v[6])) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad part_blocks");
            return -1;
        }
        if (ntoks >= 20 && !rt_parse_int(toks[19], &v[7])) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad window_size");
            return -1;
        }
        rt_kvq_resolve_slots(st, toks, 8, s);
        return rt_paged_attn_decode_quant(st, vid == 4 ? 1 : 0, s[0], s[1], s[2], s[3], s[4], s[5], s[6], s[7],
                                          v[0], v[1], v[2], v[3], v[4], v[5], (float)sv, v[6], v[7],
                                          errcode, errbuf, errsz) ? 1 : -1;
    }
    if ((ntoks != 10 && ntoks != 11) || (strcmp(toks[3], "int8") != 0 && strcmp(toks[3], "fp8") != 0) ||
        (strcmp(toks[4], "f32") != 0 && strcmp(toks[4], "bf16") != 0) || !rt_kvq_parse_ints(toks, 5, 5, v) ||
        (ntoks == 11 && !rt_parse_int(toks[10], &v[5])) || v[5] < 0) {
        rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                       "PAGED_KV_QUANT_PLAN expects int8|fp8 f32|bf16 B H_q H_kv D max_blocks [part_blocks]");
        return -1;
    }
    RtKvQuantState *kv = (RtKvQuantState *)st->cu.kv_quant;
    int sms = (kv && kv->num_sms > 0) ? kv->num_sms : rt_kvq_query_sms(st);
    RtKvqPlan pl;
    if (!rt_kvq_make_plan(strcmp(toks[4], "bf16") == 0, v[0], v[1], v[2], v[3], v[4], sms, v[5], &pl)) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_QUANT_PLAN: bad shape");
        return -1;
    }
    snprintf(payload, payload_sz, "%d %d %d %d %" PRIu64 " %" PRIu64, pl.GC, pl.NC, pl.PB, pl.NP, pl.ws_bytes, pl.ctas);
    return 1;
}

#endif /* RT_KVQ_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_KV_QUANT_H */
