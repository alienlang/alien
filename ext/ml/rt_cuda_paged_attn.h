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

#ifndef RT_PA_GEN_ONLY
#include "rt_common.h"
#endif

#define RT_PA_BLOCK 16
#define RT_PA_NW 4
#define RT_PA_THREADS (RT_PA_NW * 32)
#define RT_PA_NVAR 16
#define RT_PA_MAX_PARTS 1024   /* reduce kernel stages one weight per partition in 4 KiB smem */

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

static int rt_pa_log2i(int x) {
    if (x <= 1) return 0;
    int l = 0;
    while (l < 30 && (1u << l) < (unsigned)x) ++l;
    return l;
}

/* Variant index: dt (0=f32,1=bf16) x D (64,128) x GC (1,2,4,8). */
static int rt_pa_variant_idx(int bf16, int D, int GC) {
    return ((bf16 ? 2 : 0) + (D == 128 ? 1 : 0)) * 4 + rt_pa_log2i(GC);
}

static inline void rt_pa_kernel_name(char *out, size_t sz, int bf16, int D, int GC) {
    if (bf16 && GC == 8) snprintf(out, sz, "alien_paged_attn_decode_bf16_mma_d%d", D);
    else snprintf(out, sz, "alien_paged_attn_decode_%s_d%d_g%d", bf16 ? "bf16" : "f32", D, GC);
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
    int G, GC, NC, PB, NP;
    size_t ws_bytes;
    uint64_t ctas;
} RtPagedAttnPlan;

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
    for (int s = 0; s < pa->n_sws;) {
        if (pa->sws[s].stream != stream) {
            ++s;
            continue;
        }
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
    if (st->cu.is_capturing) {
        int gid = st->cu.capturing_gid;
        if (gid == 0) {
            for (int s = 0; s < pa->n_sws; ++s) {
                if (pa->sws[s].stream == st->cu.stream && pa->sws[s].ws && pa->sws[s].ws_bytes >= need)
                    return pa->sws[s].ws;
            }
        }
        CUdeviceptr ptr = (gid > 0 && gid < RT_MAX_CGRAPHS)
            ? rt_cg_capture_stream_ws(st, gid, &st->cgraphs[gid].paged_attn_ws, st->cu.stream, need) : 0;
        if (!ptr) {
            rt_pa_set_err(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM",
                          errbuf, errsz, "paged attention graph workspace unavailable");
        }
        return ptr;
    }
    RtPaStreamWs *sw = NULL;
    for (int s = 0; s < pa->n_sws; ++s) {
        if (pa->sws[s].stream == st->cu.stream) { sw = &pa->sws[s]; break; }
    }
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

static int rt_pa_next_pow2(int x) {
    int p = 1;
    while (p < x) p <<= 1;
    return p;
}

/* Static-shape launch plan (independent of the runtime context_lens => graph-safe). */
static bool rt_pa_make_plan(int bf16, int B, int Hq, int Hkv, int D, int mbps, int num_sms, int pb_override,
                            RtPagedAttnPlan *pl) {
    if (B <= 0 || B > 65535 || Hq <= 0 || Hkv <= 0 || Hkv > 65535 || mbps <= 0 || (Hq % Hkv) != 0 ||
        !(D == 64 || D == 128) || pb_override < 0 || num_sms <= 0) return false;
    /* same 32-bit indexing bounds the kernels rely on (q/out rows, block tables, context clamp) */
    if ((int64_t)B * Hq * D > (int64_t)INT32_MAX || (int64_t)B * mbps > (int64_t)INT32_MAX ||
        (int64_t)mbps * RT_PA_BLOCK > (int64_t)INT32_MAX) return false;
    int G = Hq / Hkv;
    /* bf16: tensor-core kernel, always 8 query heads per CTA (MMA N = 8);
     * f32: CUDA-core kernel, GC = next_pow2(G) capped by the register budget. */
    int gcmax = bf16 ? 8 : ((D == 128) ? 4 : 8);
    int GC = bf16 ? 8 : rt_pa_next_pow2(G < gcmax ? G : gcmax);
    int NC = (G + GC - 1) / GC;
    int64_t units = (int64_t)B * Hkv * NC;
    int PB;
    if (pb_override > 0) {
        PB = pb_override;
    } else if (units >= (int64_t)(bf16 ? 4 : 2) * num_sms || mbps <= 8) {
        PB = mbps;
    } else if (bf16 && D == 128) {
        /* 2-warp D-split (64 threads, 1.5 KB SMEM, <=80 regs -> 12 CTAs/SM = 1,296 CTAs/wave on A100):
         * target 1 full 10-12 CTA/SM wave (1,024 CTAs on B*Hkv=8/32/64) for maximum HBM2e saturation. */
        int64_t wave = (int64_t)10 * num_sms;
        int64_t np_want = wave / units;
        if (np_want < 1) np_want = 1;
        int64_t pb = (mbps + np_want - 1) / np_want;
        if (pb < 8) pb = 8;
        PB = (int)pb;
    } else if (bf16) {
        int64_t wave = (int64_t)5 * num_sms;
        int64_t np_want = wave / units;
        if (np_want < 1 || (units * np_want * 10 < wave * 8 && mbps >= 64)) {
            np_want = (2 * wave) / units;
        }
        if (np_want < 1) np_want = 1;
        int64_t pb = (mbps + np_want - 1) / np_want;
        if (pb < 8) pb = 8;
        pb = (pb + RT_PA_NW - 1) / RT_PA_NW * RT_PA_NW;
        PB = (int)pb;
    } else {
        int64_t target = (int64_t)4 * num_sms;
        int64_t np_want = (target + units - 1) / units;
        int64_t pb = (mbps + np_want - 1) / np_want;
        if (pb < 8) pb = 8;
        pb = (pb + RT_PA_NW - 1) / RT_PA_NW * RT_PA_NW;
        PB = (int)pb;
    }
    if (PB > mbps) PB = mbps;
    if (((int64_t)mbps + PB - 1) / PB > RT_PA_MAX_PARTS) PB = (int)(((int64_t)mbps + RT_PA_MAX_PARTS - 1) / RT_PA_MAX_PARTS);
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
static bool rt_pa_overlap(const RtSlot *a, int64_t na, const RtSlot *b, int64_t nb) {
    if (!a || !b || na <= 0 || nb <= 0) return false;
    uint64_t ab = (uint64_t)na * (uint64_t)rt_dtype_size(a->dtype);
    uint64_t bb = (uint64_t)nb * (uint64_t)rt_dtype_size(b->dtype);
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    return (a0 <= b0) ? ((b0 - a0) < ab) : ((a0 - b0) < bb);
}

static bool rt_paged_kv_write(RtState *st, RtSlot *kn, RtSlot *vn, RtSlot *kc, RtSlot *vc, RtSlot *slots,
                              int Hkv, int D, int bs, char *errcode, char *errbuf, size_t errsz) {
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    if (!kn || !vn || !kc || !vc || !slots ||
        !kn->is_cuda || !vn->is_cuda || !kc->is_cuda || !vc->is_cuda || !slots->is_cuda) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: bad handle");
        return false;
    }
    if (kn->dtype != kc->dtype || vn->dtype != kc->dtype || vc->dtype != kc->dtype ||
        (kc->dtype != DT_F32 && kc->dtype != DT_BF16) || slots->dtype != DT_I32) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "PAGED_KV_WRITE: k/v new + caches must share f32|bf16 dtype, slot_mapping must be i32");
        return false;
    }
    size_t es = rt_dtype_size(kc->dtype);
    if (Hkv <= 0 || D <= 0 || bs <= 0 || Hkv > 65536 || D > 65536 || bs > 65536 || ((size_t)D * es) % 16u != 0) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: bad H_kv/D/block_size (D*elem must be 16B multiple)");
        return false;
    }
    int64_t row = (int64_t)Hkv * D;
    int64_t tile = row * bs;
    if (kn->numel % row != 0 || vn->numel != kn->numel || kc->numel % tile != 0 || vc->numel != kc->numel) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: shape mismatch");
        return false;
    }
    int64_t ntok = kn->numel / row;
    int64_t nblocks = kc->numel / tile;
    int64_t cpr = (int64_t)D * (int64_t)es / 16;
    if (kn->dev_ptr == kc->dev_ptr || kn->dev_ptr == vc->dev_ptr || vn->dev_ptr == kc->dev_ptr ||
        vn->dev_ptr == vc->dev_ptr || kc->dev_ptr == vc->dev_ptr ||
        rt_pa_overlap(kc, kc->numel, kn, kn->numel) || rt_pa_overlap(kc, kc->numel, vn, vn->numel) ||
        rt_pa_overlap(kc, kc->numel, slots, ntok) || rt_pa_overlap(vc, vc->numel, kn, kn->numel) ||
        rt_pa_overlap(vc, vc->numel, vn, vn->numel) || rt_pa_overlap(vc, vc->numel, slots, ntok) ||
        rt_pa_overlap(kc, kc->numel, vc, vc->numel)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: new K/V, slots, and K/V pools must not overlap");
        return false;
    }
    if (slots->numel < ntok || ntok * Hkv * cpr > (int64_t)INT32_MAX ||
        nblocks * Hkv > (int64_t)INT32_MAX || nblocks * bs > (int64_t)INT32_MAX) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: slot_mapping too short or sizes overflow");
        return false;
    }
    if (ntok == 0) return true;
    if ((((uint64_t)kn->dev_ptr | (uint64_t)vn->dev_ptr | (uint64_t)kc->dev_ptr | (uint64_t)vc->dev_ptr) & 15u) != 0 ||
        ((uint64_t)slots->dev_ptr & 3u) != 0) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: K/V buffers must be 16-byte aligned and slots 4-byte aligned");
        return false;
    }
    uint32_t u_ntok = (uint32_t)ntok, u_hkv = (uint32_t)Hkv, u_cpr = (uint32_t)cpr, u_bs = (uint32_t)bs;
    uint32_t u_nslots = (uint32_t)(nblocks * bs);
    CUdeviceptr p0 = kn->dev_ptr, p1 = vn->dev_ptr, p2 = kc->dev_ptr, p3 = vc->dev_ptr, p4 = slots->dev_ptr;
    void *params[10] = { &p0, &p1, &p2, &p3, &p4, &u_ntok, &u_hkv, &u_cpr, &u_bs, &u_nslots };
    uint64_t total = (uint64_t)ntok * (uint64_t)Hkv * (uint64_t)cpr;
    uint64_t gx = (total + 255u) / 256u;
    uint64_t gmax = (uint64_t)pa->num_sms * 32u;
    if (gx > gmax) gx = gmax;
    CUresult r = st->cu.cuLaunchKernel(pa->fn_kv_write, (unsigned int)gx, 1u, 1u, 256u, 1u, 1u, 0,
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
    if (!out || !q || !kc || !vc || !bt || !cl ||
        !out->is_cuda || !q->is_cuda || !kc->is_cuda || !vc->is_cuda || !bt->is_cuda || !cl->is_cuda) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: bad handle");
        return false;
    }
    if (q->dtype != kc->dtype || vc->dtype != kc->dtype || out->dtype != kc->dtype ||
        (kc->dtype != DT_F32 && kc->dtype != DT_BF16) || bt->dtype != DT_I32 || cl->dtype != DT_I32) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "PAGED_ATTN_DECODE: out/q/caches must share f32|bf16 dtype; block_tables/context_lens must be i32");
        return false;
    }
    if (bs != RT_PA_BLOCK || !(D == 64 || D == 128) || B <= 0 || B > 65535 || Hkv <= 0 || Hq <= 0 ||
        (Hq % Hkv) != 0 || mbps <= 0 || pb_override < 0 || !isfinite(scale)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "PAGED_ATTN_DECODE: requires block_size=16, D in {64,128}, H_q % H_kv == 0, B/mbps > 0");
        return false;
    }
    int64_t qn = (int64_t)B * Hq * D;
    int64_t tile = (int64_t)Hkv * RT_PA_BLOCK * D;
    if (q->numel != qn || out->numel != qn || kc->numel % tile != 0 || kc->numel == 0 || vc->numel != kc->numel ||
        bt->numel < (int64_t)B * mbps || cl->numel < B) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: shape mismatch");
        return false;
    }
    if (rt_pa_overlap(out, qn, q, qn) || rt_pa_overlap(out, qn, kc, kc->numel) ||
        rt_pa_overlap(out, qn, vc, vc->numel) || rt_pa_overlap(out, qn, bt, (int64_t)B * mbps) ||
        rt_pa_overlap(out, qn, cl, B)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: out must not overlap q or the KV pools / tables");
        return false;
    }
    if ((((uint64_t)q->dev_ptr | (uint64_t)kc->dev_ptr | (uint64_t)vc->dev_ptr) & 15u) != 0 ||
        ((uint64_t)out->dev_ptr & ((uint64_t)rt_dtype_size(out->dtype) - 1u)) != 0 ||
        (((uint64_t)bt->dev_ptr | (uint64_t)cl->dev_ptr) & 3u) != 0) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: q/k_cache/v_cache must be 16-byte aligned");
        return false;
    }
    int64_t nblocks = kc->numel / tile;
    if (nblocks * Hkv > (int64_t)INT32_MAX || (int64_t)B * mbps > (int64_t)INT32_MAX ||
        (int64_t)mbps * RT_PA_BLOCK > (int64_t)INT32_MAX || qn > (int64_t)INT32_MAX) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: sizes overflow 32-bit indexing");
        return false;
    }
    RtPagedAttnPlan pl;
    int bf16 = (kc->dtype == DT_BF16) ? 1 : 0;
    if (!rt_pa_make_plan(bf16, B, Hq, Hkv, D, mbps, pa->num_sms, pb_override, &pl)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: bad plan");
        return false;
    }
    if ((int64_t)Hkv * pl.NC > 65535 || (int64_t)B * Hq * pl.NP * (D + 2) > (int64_t)INT32_MAX) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: grid too large");
        return false;
    }
    CUfunction fn = rt_pa_ensure_decode(st, pa, bf16, D, pl.GC, errcode, errbuf, errsz);
    if (!fn) return false;
    CUdeviceptr tmp = 0, mp = 0, lp = 0;
    if (pl.NP > 1) {
        tmp = rt_pa_ensure_ws(st, pa, pl.ws_bytes, errcode, errbuf, errsz);
        if (!tmp) return false;
        size_t nml = (size_t)B * (size_t)Hq * (size_t)pl.NP;
        mp = tmp + (CUdeviceptr)(nml * (size_t)D * 4u);
        lp = mp + (CUdeviceptr)(nml * 4u);
    }
    uint32_t u_hq = (uint32_t)Hq, u_hkv = (uint32_t)Hkv, u_g = (uint32_t)pl.G, u_nc = (uint32_t)pl.NC;
    uint32_t u_mbps = (uint32_t)mbps, u_nb = (uint32_t)nblocks, u_pb = (uint32_t)pl.PB, u_np = (uint32_t)pl.NP;
    float sl2 = scale * 1.4426950408889634f;
    if (!isfinite(sl2)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: scale out of range");
        return false;
    }
    CUdeviceptr p_out = out->dev_ptr, p_q = q->dev_ptr, p_kc = kc->dev_ptr, p_vc = vc->dev_ptr;
    CUdeviceptr p_bt = bt->dev_ptr, p_cl = cl->dev_ptr;
    void *params[18] = { &p_out, &p_q, &p_kc, &p_vc, &p_bt, &p_cl, &tmp, &mp, &lp,
                         &u_hq, &u_hkv, &u_g, &u_nc, &u_mbps, &u_nb, &u_pb, &u_np, &sl2 };
    unsigned int dec_threads = (bf16 && D == 128) ? 64u : (unsigned int)RT_PA_THREADS;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)pl.NP, (unsigned int)(Hkv * pl.NC), (unsigned int)B,
                                       dec_threads, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "PAGED_ATTN_DECODE launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    if (pl.NP > 1) {
        uint32_t u_d = (uint32_t)D;
        void *rparams[10] = { &p_out, &tmp, &mp, &lp, &p_cl, &u_hq, &u_d, &u_np, &u_pb, &u_mbps };
        r = st->cu.cuLaunchKernel(bf16 ? pa->fn_reduce_bf16 : pa->fn_reduce_f32, (unsigned int)Hq, (unsigned int)B, 1u,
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
static RtSlot *rt_pa_slot(RtState *st, const char *tok) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return NULL;
    return rt_lookup_handle(st, h);
}

/* ROPE_PAGED_KV_WRITE qkv q_out k_cache v_cache cos sin pos slot_mapping T Hq Hkv D ld block_size interleaved
 * Row-major qkv packs [Q|K|V] per token with stride ld; paged pools are [page,Hkv,block_size,D].
 * pos is device i32, a singleton or one value per token. Invalid positions produce NaN in Q/K;
 * invalid slots skip K/V but still write Q. Valid destinations must be unique across tokens. */
static bool rt_pa_rope_write(RtState *st, char **toks, int ntoks,
                             char *errcode, char *errbuf, size_t errsz) {
    int t, hq, hkv, d, ld, bs, inter;
    if (ntoks != 18 || !rt_parse_int(toks[11], &t) || !rt_parse_int(toks[12], &hq) ||
        !rt_parse_int(toks[13], &hkv) || !rt_parse_int(toks[14], &d) || !rt_parse_int(toks[15], &ld) ||
        !rt_parse_int(toks[16], &bs) || !rt_parse_int(toks[17], &inter)) {
        rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "ROPE_PAGED_KV_WRITE expects eight tensors and T Hq Hkv D ld block_size interleaved");
        return false;
    }
    if (t < 1 || hq < 1 || hq > 65536 || hkv < 1 || hkv > 65536 || hq % hkv != 0 ||
        d < 2 || d > 512 || d % 2 != 0 || ld < (hq + 2 * hkv) * d || bs < 1 || bs > 65536 ||
        (inter != 0 && inter != 1) || (int64_t)t * (hq + hkv) > INT_MAX) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad shape/layout");
        return false;
    }
    RtSlot *a[8];
    for (int i = 0; i < 8; ++i) {
        a[i] = rt_pa_slot(st, toks[3 + i]);
        if (!a[i] || !a[i]->is_cuda || !a[i]->dev_ptr) {
            rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad CUDA handle");
            return false;
        }
    }
    RtDtype dt = a[0]->dtype;
    int64_t pool_row = (int64_t)hkv * d, page = pool_row * bs;
    int64_t nslots = a[2]->numel / pool_row, np = a[4]->numel / (d / 2);
    int64_t qkv_need = (int64_t)(t - 1) * ld + (hq + 2 * hkv) * d, qo_need = (int64_t)t * hq * d;
    if ((dt != DT_F32 && dt != DT_BF16) || a[1]->dtype != dt || a[2]->dtype != dt || a[3]->dtype != dt ||
        a[4]->dtype != DT_F32 || a[5]->dtype != DT_F32 || a[6]->dtype != DT_I32 || a[7]->dtype != DT_I32 ||
        a[0]->numel < qkv_need || a[1]->numel < qo_need ||
        a[2]->numel % page != 0 || a[3]->numel != a[2]->numel || nslots < 1 || nslots > INT_MAX ||
        np < 1 || np > INT_MAX || a[4]->numel % (d / 2) != 0 || a[5]->numel != a[4]->numel ||
        (a[6]->numel != 1 && a[6]->numel < t) || a[7]->numel < t) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad dtype or tensor size");
        return false;
    }
    {
        const int64_t ext[8] = {qkv_need, qo_need, a[2]->numel, a[3]->numel, a[4]->numel, a[5]->numel,
                                a[6]->numel == 1 ? 1 : t, t};
        for (int i = 1; i <= 3; ++i) {
            for (int j = 0; j < 8; ++j) {
                if (i != j && rt_pa_overlap(a[i], ext[i], a[j], ext[j])) {
                    rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: output overlaps another tensor");
                    return false;
                }
            }
        }
    }
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    unsigned flags = (dt == DT_BF16 ? 1u : 0u) | (inter ? 2u : 0u) | (a[6]->numel == 1 ? 4u : 0u);
    unsigned uslots = (unsigned)nslots, upos = (unsigned)np;
    void *params[] = {&a[0]->dev_ptr, &a[1]->dev_ptr, &a[2]->dev_ptr, &a[3]->dev_ptr,
                      &a[4]->dev_ptr, &a[5]->dev_ptr, &a[6]->dev_ptr, &a[7]->dev_ptr,
                      &hq, &hkv, &d, &ld, &bs, &uslots, &upos, &flags};
    unsigned threads = ((unsigned)(d / 2) + 31u) & ~31u;
    CUresult r = st->cu.cuLaunchKernel(pa->fn_rope_write, (unsigned)(t * (hq + hkv)), 1u, 1u,
                                       threads, 1u, 1u, 0u, st->cu.stream, params, NULL);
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
    bool rope_write = strcmp(verb, "ROPE_PAGED_KV_WRITE") == 0;
    if (!rope_write && strncmp(verb, "PAGED_", 6) != 0) return 0;
    payload[0] = '\0';
    if (rope_write) return rt_pa_rope_write(st, toks, ntoks, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "PAGED_KV_WRITE") == 0) {
        int Hkv = 0, D = 0, bs = 0;
        if (ntoks != 11 || !rt_parse_int(toks[8], &Hkv) || !rt_parse_int(toks[9], &D) || !rt_parse_int(toks[10], &bs)) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                          "PAGED_KV_WRITE expects k_new v_new k_cache v_cache slot_mapping H_kv D block_size");
            return -1;
        }
        return rt_paged_kv_write(st, rt_pa_slot(st, toks[3]), rt_pa_slot(st, toks[4]), rt_pa_slot(st, toks[5]),
                                 rt_pa_slot(st, toks[6]), rt_pa_slot(st, toks[7]), Hkv, D, bs,
                                 errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "PAGED_ATTN_DECODE") == 0) {
        int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0, mbps = 0, pbo = 0;
        float scale = 0.0f;
        if ((ntoks != 16 && ntoks != 17) ||
            !rt_parse_int(toks[9], &B) || !rt_parse_int(toks[10], &Hq) || !rt_parse_int(toks[11], &Hkv) ||
            !rt_parse_int(toks[12], &D) || !rt_parse_int(toks[13], &bs) || !rt_parse_int(toks[14], &mbps)) {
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
        scale = (float)sv;
        if (ntoks == 17 && !rt_parse_int(toks[16], &pbo)) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE: bad part_blocks");
            return -1;
        }
        return rt_paged_attn_decode(st, rt_pa_slot(st, toks[3]), rt_pa_slot(st, toks[4]), rt_pa_slot(st, toks[5]),
                                    rt_pa_slot(st, toks[6]), rt_pa_slot(st, toks[7]), rt_pa_slot(st, toks[8]),
                                    B, Hq, Hkv, D, bs, mbps, scale, pbo, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "PAGED_ATTN_PLAN") == 0) {
        int B = 0, Hq = 0, Hkv = 0, D = 0, mbps = 0, pbo = 0, bf16 = 0;
        if ((ntoks != 9 && ntoks != 10) ||
            (strcmp(toks[3], "f32") != 0 && strcmp(toks[3], "bf16") != 0) ||
            !rt_parse_int(toks[4], &B) || !rt_parse_int(toks[5], &Hq) ||
            !rt_parse_int(toks[6], &Hkv) || !rt_parse_int(toks[7], &D) || !rt_parse_int(toks[8], &mbps) ||
            (ntoks == 10 && !rt_parse_int(toks[9], &pbo)) || pbo < 0) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_PLAN expects f32|bf16 B H_q H_kv D max_blocks [part_blocks]");
            return -1;
        }
        bf16 = (strcmp(toks[3], "bf16") == 0);
        RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
        int sms = (pa && pa->num_sms > 0) ? pa->num_sms : rt_pa_query_sms(st);
        RtPagedAttnPlan pl;
        if (!rt_pa_make_plan(bf16, B, Hq, Hkv, D, mbps, sms, pbo, &pl)) {
            rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_PLAN: bad shape");
            return -1;
        }
        snprintf(payload, payload_sz, "%d %d %d %d %zu %" PRIu64, pl.GC, pl.NC, pl.PB, pl.NP, pl.ws_bytes, pl.ctas);
        return 1;
    }
    return 0;
}

#endif /* RT_PA_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_PAGED_ATTN_H */
