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
#endif

#define RT_KVQ_BLOCK 16
#define RT_KVQ_NW 4
#define RT_KVQ_THREADS (RT_KVQ_NW * 32)
#define RT_KVQ_NVAR 40
#define RT_KVQ_MAX_PARTS 1024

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

static int rt_kvq_log2i(int x) {
    if (x <= 1) return 0;
    int l = 0;
    while (l < 30 && (1u << l) < (unsigned)x) ++l;
    return l;
}

/* Variant index:
 *   bf16 MMA (0..7):  ((is_fp8 << 2) | (sc_f16 << 1) | (D == 128 ? 1 : 0))
 *   f32 CUDA (8..39): 8 + (((is_fp8 << 2) | (sc_f16 << 1) | (D == 128 ? 1 : 0)) * 4 + log2(GC)) */
static int rt_kvq_variant_idx(int is_fp8, int out_bf16, int sc_f16, int D, int GC) {
    int base = ((is_fp8 ? 1 : 0) << 2) | ((sc_f16 ? 1 : 0) << 1) | (D == 128 ? 1 : 0);
    if (out_bf16) return base;
    return 8 + base * 4 + rt_kvq_log2i(GC);
}

static inline void rt_kvq_kernel_name(char *out, size_t sz, int is_fp8, int out_bf16, int sc_f16, int D, int GC) {
    const char *qm = is_fp8 ? "fp8" : "int8";
    const char *sm = sc_f16 ? "sf16" : "sf32";
    if (out_bf16) {
        snprintf(out, sz, "alien_kvq_decode_%s_bf16_%s_mma_d%d", qm, sm, D);
    } else {
        snprintf(out, sz, "alien_kvq_decode_%s_f32_%s_d%d_g%d", qm, sm, D, GC);
    }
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
    int G, GC, NC, PB, NP;
    size_t ws_bytes;
    uint64_t ctas;
} RtKvqPlan;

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
    char jit_log[2048];
    jit_log[0] = '\0';
    CUjit_option opts[2] = { 5, 6 };
    void *vals[2] = { jit_log, (void *)(uintptr_t)sizeof(jit_log) };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_KV_QUANT_PTX, 2, opts, vals);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(kv_quant) failed: %d %.160s", r, jit_log);
        return NULL;
    }
    bool ok = true;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_w_int8_d64, mod, "alien_paged_kv_write_int8_d64") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_w_int8_d128, mod, "alien_paged_kv_write_int8_d128") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_w_fp8_d64, mod, "alien_paged_kv_write_fp8_d64") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_w_fp8_d128, mod, "alien_paged_kv_write_fp8_d128") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_reduce_f32, mod, "alien_kvq_reduce_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_reduce_bf16, mod, "alien_kvq_reduce_bf16") == CUDA_SUCCESS;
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
    char jit_log[2048];
    jit_log[0] = '\0';
    CUjit_option opts[2] = { 5, 6 };
    void *vals[2] = { jit_log, (void *)(uintptr_t)sizeof(jit_log) };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_KVQ_DEC_PTX[vi], 2, opts, vals);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "kv_quant decode JIT failed: %d %.160s", r, jit_log);
        return NULL;
    }
    char name[96];
    rt_kvq_kernel_name(name, sizeof(name), is_fp8, out_bf16, sc_f16, D, GC);
    CUfunction fn = NULL;
    if (st->cu.cuModuleGetFunction(&fn, mod, name) != CUDA_SUCCESS || !fn) {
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

static int rt_kvq_next_pow2(int x) {
    int p = 1;
    while (p < x) p <<= 1;
    return p;
}

static bool rt_kvq_make_plan(int out_bf16, int B, int Hq, int Hkv, int D, int mbps, int num_sms, int pb_override,
                             RtKvqPlan *pl) {
    if (B <= 0 || B > 65535 || Hq <= 0 || Hkv <= 0 || Hkv > 65535 || mbps <= 0 || (Hq % Hkv) != 0 ||
        !(D == 64 || D == 128) || pb_override < 0 || num_sms <= 0) return false;
    if ((int64_t)B * Hq > (int64_t)INT32_MAX || (int64_t)B * mbps > (int64_t)INT32_MAX ||
        (int64_t)mbps * RT_KVQ_BLOCK > (int64_t)INT32_MAX) return false;
    int G = Hq / Hkv;
    int gcmax = out_bf16 ? 8 : ((D == 128) ? 4 : 8);
    int GC = out_bf16 ? 8 : rt_kvq_next_pow2(G < gcmax ? G : gcmax);
    int64_t nc64 = ((int64_t)G + (int64_t)GC - 1) / (int64_t)GC;
    if (nc64 <= 0 || (int64_t)Hkv * nc64 > 65535) return false;
    int NC = (int)nc64;
    int64_t units = (int64_t)B * (int64_t)Hkv * (int64_t)NC;
    int PB;
    if (pb_override > 0) {
        PB = pb_override;
    } else if (units >= (int64_t)(out_bf16 ? 4 : 3) * num_sms || mbps <= 8) {
        PB = mbps;
    } else if (out_bf16 && D == 128) {
        /* 2-warp D-split (64 threads, 3.5 KB SMEM, <=64 regs -> 16 CTAs/SM = 32 warps/SM on A100!):
         * 10*num_sms hits exact 1,024-CTA single-wave saturation with low Stage-2 reduce overhead. */
        int64_t wave = (int64_t)10 * num_sms;
        int64_t np_want = wave / units;
        if (np_want < 1) np_want = 1;
        int64_t pb = (mbps + np_want - 1) / np_want;
        int64_t min_pb = (units <= 16 && mbps <= 128) ? 4 : 8;
        if (pb < min_pb) pb = min_pb;
        PB = (int)pb;
    } else {
        int64_t wave = (int64_t)(out_bf16 ? 5 : 3) * num_sms;
        int64_t np_want = wave / units;
        if (np_want < 1 || (units * np_want * 10 < wave * 8 && mbps >= 64)) {
            np_want = (2 * wave) / units;
        }
        if (np_want < 1) np_want = 1;
        int64_t pb = (mbps + np_want - 1) / np_want;
        int64_t min_pb = 8;
        if (pb < min_pb) pb = min_pb;
        pb = (pb + RT_KVQ_NW - 1) / RT_KVQ_NW * RT_KVQ_NW;
        PB = (int)pb;
    }
    if (PB > mbps) PB = mbps;
    if (((int64_t)mbps + PB - 1) / PB > RT_KVQ_MAX_PARTS) {
        PB = (int)(((int64_t)mbps + RT_KVQ_MAX_PARTS - 1) / RT_KVQ_MAX_PARTS);
    }
    int NP = (int)(((int64_t)mbps + PB - 1) / PB);
    if (NP == 1) PB = mbps;
    pl->G = G;
    pl->GC = GC;
    pl->NC = NC;
    pl->PB = PB;
    pl->NP = NP;
    pl->ws_bytes = (NP > 1) ? (size_t)B * (size_t)Hq * (size_t)NP * ((size_t)D + 2u) * 4u : 0;
    pl->ctas = (uint64_t)units * (uint64_t)NP;
    return true;
}

/* ---------------------------------------------------------------------------
 * C wrappers
 * ------------------------------------------------------------------------- */
static bool rt_paged_kv_write_quant(RtState *st, int is_fp8, RtSlot *kn, RtSlot *vn,
                                    RtSlot *kc, RtSlot *vc, RtSlot *ks, RtSlot *vs, RtSlot *slots,
                                    int Hkv, int D, int bs,
                                    char *errcode, char *errbuf, size_t errsz) {
    const char *vname = is_fp8 ? "PAGED_KV_WRITE_FP8" : "PAGED_KV_WRITE_INT8";
    RtKvQuantState *kv = rt_kvq_ensure(st, errcode, errbuf, errsz);
    if (!kv) return false;
    if (!kn || !vn || !kc || !vc || !ks || !vs || !slots ||
        !kn->is_cuda || !vn->is_cuda || !kc->is_cuda || !vc->is_cuda ||
        !ks->is_cuda || !vs->is_cuda || !slots->is_cuda) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: bad handle");
        return false;
    }
    if (kn->dtype != vn->dtype || (kn->dtype != DT_F32 && kn->dtype != DT_BF16) ||
        kc->dtype != DT_U8 || vc->dtype != DT_U8 ||
        ks->dtype != vs->dtype || (ks->dtype != DT_F16 && ks->dtype != DT_F32) ||
        slots->dtype != DT_I32) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "%s: k/v_new must be f32|bf16, k/v_cache u8, k/v_scales f16|f32, slot_mapping i32", vname);
        }
        return false;
    }
    if (Hkv <= 0 || !(D == 64 || D == 128) || bs <= 0 || Hkv > 65536 || bs > 65536) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: requires D in {64,128}, H_kv/bs > 0");
        return false;
    }
    int64_t row = (int64_t)Hkv * D;
    int64_t tile = row * bs;
    int64_t sc_tile = (int64_t)Hkv * bs;
    if (kn->numel % row != 0 || vn->numel != kn->numel || kc->numel % tile != 0 || vc->numel != kc->numel) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: KV shape mismatch");
        return false;
    }
    int64_t ntok = kn->numel / row;
    int64_t nblocks = kc->numel / tile;
    if (ks->numel != nblocks * sc_tile || vs->numel != nblocks * sc_tile) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: scale shape mismatch (need num_blocks*H_kv*block_size)");
        return false;
    }
    if (kn->dev_ptr == kc->dev_ptr || kn->dev_ptr == vc->dev_ptr ||
        kn->dev_ptr == ks->dev_ptr || kn->dev_ptr == vs->dev_ptr ||
        vn->dev_ptr == kc->dev_ptr || vn->dev_ptr == vc->dev_ptr ||
        vn->dev_ptr == ks->dev_ptr || vn->dev_ptr == vs->dev_ptr ||
        slots->dev_ptr == kc->dev_ptr || slots->dev_ptr == vc->dev_ptr ||
        slots->dev_ptr == ks->dev_ptr || slots->dev_ptr == vs->dev_ptr ||
        kc->dev_ptr == vc->dev_ptr || ks->dev_ptr == vs->dev_ptr ||
        ks->dev_ptr == kc->dev_ptr || ks->dev_ptr == vc->dev_ptr ||
        vs->dev_ptr == kc->dev_ptr || vs->dev_ptr == vc->dev_ptr) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: input/cache/scale/slot buffers must be distinct");
        return false;
    }
    if (slots->numel < ntok || ntok * Hkv > (int64_t)INT32_MAX ||
        nblocks * Hkv > (int64_t)INT32_MAX || nblocks * bs > (int64_t)INT32_MAX) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: slot_mapping too short or sizes overflow");
        return false;
    }
    if (ntok == 0) return true;
    uint32_t u_ntok = (uint32_t)ntok, u_hkv = (uint32_t)Hkv, u_bs = (uint32_t)bs;
    uint32_t u_nslots = (uint32_t)(nblocks * bs);
    uint32_t u_in_bf16 = (kn->dtype == DT_BF16) ? 1u : 0u;
    uint32_t u_sc_f16 = (ks->dtype == DT_F16) ? 1u : 0u;
    CUdeviceptr p0 = kn->dev_ptr, p1 = vn->dev_ptr, p2 = kc->dev_ptr, p3 = vc->dev_ptr;
    CUdeviceptr p4 = ks->dev_ptr, p5 = vs->dev_ptr, p6 = slots->dev_ptr;
    void *params[13] = { &p0, &p1, &p2, &p3, &p4, &p5, &p6,
                         &u_ntok, &u_hkv, &u_bs, &u_nslots, &u_in_bf16, &u_sc_f16 };
    CUfunction fn = is_fp8 ? ((D == 128) ? kv->fn_w_fp8_d128 : kv->fn_w_fp8_d64)
                           : ((D == 128) ? kv->fn_w_int8_d128 : kv->fn_w_int8_d64);
    uint64_t total_warps = (uint64_t)ntok * (uint64_t)Hkv;
    uint64_t gx = (total_warps + 3u) / 4u;
    uint64_t gmax = (uint64_t)kv->num_sms * 32u;
    if (gx > gmax) gx = gmax;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)gx, 1u, 1u, 128u, 1u, 1u, 0,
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
    if (!out || !q || !kc || !vc || !ks || !vs || !bt || !cl ||
        !out->is_cuda || !q->is_cuda || !kc->is_cuda || !vc->is_cuda ||
        !ks->is_cuda || !vs->is_cuda || !bt->is_cuda || !cl->is_cuda) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad handle");
        return false;
    }
    if (q->dtype != out->dtype || (q->dtype != DT_F32 && q->dtype != DT_BF16) ||
        kc->dtype != DT_U8 || vc->dtype != DT_U8 ||
        ks->dtype != vs->dtype || (ks->dtype != DT_F16 && ks->dtype != DT_F32) ||
        bt->dtype != DT_I32 || cl->dtype != DT_I32) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "%s: out/q must share f32|bf16; k/v_cache u8; k/v_scales f16|f32; tables/lens i32", vname);
        }
        return false;
    }
    if (bs != RT_KVQ_BLOCK || !(D == 64 || D == 128) || B <= 0 || B > 65535 || Hkv <= 0 || Hq <= 0 ||
        (Hq % Hkv) != 0 || mbps <= 0 || pb_override < 0 || window_size < 0 || !isfinite(scale)) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                       "PAGED_ATTN_DECODE_{INT8,FP8}: requires block_size=16, D in {64,128}, H_q%H_kv==0, window>=0");
        return false;
    }
    if (out->dev_ptr == q->dev_ptr || out->dev_ptr == kc->dev_ptr || out->dev_ptr == vc->dev_ptr ||
        out->dev_ptr == ks->dev_ptr || out->dev_ptr == vs->dev_ptr || out->dev_ptr == bt->dev_ptr ||
        out->dev_ptr == cl->dev_ptr) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: out must not alias an input");
        return false;
    }
    int64_t qn = (int64_t)B * Hq * D;
    int64_t tile = (int64_t)Hkv * RT_KVQ_BLOCK * D;
    int64_t sc_tile = (int64_t)Hkv * RT_KVQ_BLOCK;
    if (q->numel != qn || out->numel != qn || kc->numel % tile != 0 || kc->numel == 0 || vc->numel != kc->numel ||
        bt->numel < (int64_t)B * mbps || cl->numel < B) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: shape mismatch");
        return false;
    }
    int64_t nblocks = kc->numel / tile;
    if (ks->numel != nblocks * sc_tile || vs->numel != nblocks * sc_tile) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: scale shape mismatch");
        return false;
    }
    if (nblocks * Hkv > (int64_t)INT32_MAX || (int64_t)B * mbps > (int64_t)INT32_MAX ||
        (int64_t)mbps * RT_KVQ_BLOCK > (int64_t)INT32_MAX) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: sizes overflow 32-bit block/seq indexing");
        return false;
    }
    int out_bf16 = (q->dtype == DT_BF16) ? 1 : 0;
    int sc_f16 = (ks->dtype == DT_F16) ? 1 : 0;
    RtKvqPlan pl;
    if (!rt_kvq_make_plan(out_bf16, B, Hq, Hkv, D, mbps, kv->num_sms, pb_override, &pl)) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad plan");
        return false;
    }
    if ((int64_t)Hkv * pl.NC > 65535) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: grid too large");
        return false;
    }
    CUfunction fn = rt_kvq_ensure_decode(st, kv, is_fp8, out_bf16, sc_f16, D, pl.GC, errcode, errbuf, errsz);
    if (!fn) return false;
    CUdeviceptr tmp = 0, mp = 0, lp = 0;
    if (pl.NP > 1) {
        tmp = rt_kvq_ensure_ws(st, kv, pl.ws_bytes, errcode, errbuf, errsz);
        if (!tmp) return false;
        size_t nml = (size_t)B * (size_t)Hq * (size_t)pl.NP;
        mp = tmp + (CUdeviceptr)(nml * (size_t)D * 4u);
        lp = mp + (CUdeviceptr)(nml * 4u);
    }
    uint32_t u_hq = (uint32_t)Hq, u_hkv = (uint32_t)Hkv, u_g = (uint32_t)pl.G, u_nc = (uint32_t)pl.NC;
    uint32_t u_mbps = (uint32_t)mbps, u_nb = (uint32_t)nblocks, u_pb = (uint32_t)pl.PB, u_np = (uint32_t)pl.NP;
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
    unsigned int dec_threads = (out_bf16 && D == 128) ? 64u : (unsigned int)RT_KVQ_THREADS;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)pl.NP, (unsigned int)(Hkv * pl.NC), (unsigned int)B,
                                       dec_threads, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", vname, r);
        return false;
    }
    st->cuda_launches++;
    if (pl.NP > 1) {
        uint32_t u_d = (uint32_t)D;
        void *rparams[11] = { &p_out, &tmp, &mp, &lp, &p_cl, &u_hq, &u_d, &u_np, &u_pb, &u_mbps, &u_win };
        r = st->cu.cuLaunchKernel(out_bf16 ? kv->fn_reduce_bf16 : kv->fn_reduce_f32, (unsigned int)Hq, (unsigned int)B, 1u,
                                  256u, 1u, 1u, 0, st->cu.stream, rparams, NULL);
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
static RtSlot *rt_kvq_slot(RtState *st, const char *tok) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return NULL;
    return rt_lookup_handle(st, h);
}

static int rt_cuda_kv_quant_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t payload_sz,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "PAGED_", 6) != 0) return 0;
    payload[0] = '\0';
    if (strcmp(verb, "PAGED_KV_WRITE_INT8") == 0 || strcmp(verb, "PAGED_KV_WRITE_FP8") == 0) {
        int is_fp8 = (strcmp(verb, "PAGED_KV_WRITE_FP8") == 0) ? 1 : 0;
        int Hkv = 0, D = 0, bs = 0;
        if (ntoks != 13 || !rt_parse_int(toks[10], &Hkv) || !rt_parse_int(toks[11], &D) || !rt_parse_int(toks[12], &bs)) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                           "PAGED_KV_WRITE_{INT8,FP8} expects k_new v_new k_cache v_cache k_scales v_scales slot_mapping H_kv D block_size");
            return -1;
        }
        return rt_paged_kv_write_quant(st, is_fp8,
                                       rt_kvq_slot(st, toks[3]), rt_kvq_slot(st, toks[4]),
                                       rt_kvq_slot(st, toks[5]), rt_kvq_slot(st, toks[6]),
                                       rt_kvq_slot(st, toks[7]), rt_kvq_slot(st, toks[8]),
                                       rt_kvq_slot(st, toks[9]),
                                       Hkv, D, bs, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "PAGED_ATTN_DECODE_INT8") == 0 || strcmp(verb, "PAGED_ATTN_DECODE_FP8") == 0) {
        int is_fp8 = (strcmp(verb, "PAGED_ATTN_DECODE_FP8") == 0) ? 1 : 0;
        int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0, mbps = 0, pbo = 0, win = 0;
        float scale = 0.0f;
        if ((ntoks < 18 || ntoks > 20) ||
            !rt_parse_int(toks[11], &B) || !rt_parse_int(toks[12], &Hq) || !rt_parse_int(toks[13], &Hkv) ||
            !rt_parse_int(toks[14], &D) || !rt_parse_int(toks[15], &bs) || !rt_parse_int(toks[16], &mbps)) {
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
        scale = (float)sv;
        if (ntoks >= 19 && !rt_parse_int(toks[18], &pbo)) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad part_blocks");
            return -1;
        }
        if (ntoks >= 20 && !rt_parse_int(toks[19], &win)) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad window_size");
            return -1;
        }
        return rt_paged_attn_decode_quant(st, is_fp8,
                                          rt_kvq_slot(st, toks[3]), rt_kvq_slot(st, toks[4]),
                                          rt_kvq_slot(st, toks[5]), rt_kvq_slot(st, toks[6]),
                                          rt_kvq_slot(st, toks[7]), rt_kvq_slot(st, toks[8]),
                                          rt_kvq_slot(st, toks[9]), rt_kvq_slot(st, toks[10]),
                                          B, Hq, Hkv, D, bs, mbps, scale, pbo, win,
                                          errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "PAGED_KV_QUANT_PLAN") == 0) {
        int B = 0, Hq = 0, Hkv = 0, D = 0, mbps = 0, pbo = 0;
        if ((ntoks != 10 && ntoks != 11) ||
            (strcmp(toks[3], "int8") != 0 && strcmp(toks[3], "fp8") != 0) ||
            (strcmp(toks[4], "f32") != 0 && strcmp(toks[4], "bf16") != 0) ||
            !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &Hq) ||
            !rt_parse_int(toks[7], &Hkv) || !rt_parse_int(toks[8], &D) || !rt_parse_int(toks[9], &mbps) ||
            (ntoks == 11 && !rt_parse_int(toks[10], &pbo)) || pbo < 0) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                           "PAGED_KV_QUANT_PLAN expects int8|fp8 f32|bf16 B H_q H_kv D max_blocks [part_blocks]");
            return -1;
        }
        int out_bf16 = (strcmp(toks[4], "bf16") == 0);
        RtKvQuantState *kv = (RtKvQuantState *)st->cu.kv_quant;
        int sms = (kv && kv->num_sms > 0) ? kv->num_sms : rt_kvq_query_sms(st);
        RtKvqPlan pl;
        if (!rt_kvq_make_plan(out_bf16, B, Hq, Hkv, D, mbps, sms, pbo, &pl)) {
            rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_QUANT_PLAN: bad shape");
            return -1;
        }
        snprintf(payload, payload_sz, "%d %d %d %d %zu %" PRIu64, pl.GC, pl.NC, pl.PB, pl.NP, pl.ws_bytes, pl.ctas);
        return 1;
    }
    return 0;
}

#endif /* RT_KVQ_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_KV_QUANT_H */
