#ifndef ALIEN_ML_RT_CUDA_FLUX_H
#define ALIEN_ML_RT_CUDA_FLUX_H

/* -------------------------------------------------------------------------
 * FLUX.1 rectified-flow MMDiT + AutoencoderKL decoder CUDA thin shell (Wave 5)
 *
 * Pure-CPU validation, overflow-checked bounds/alignment/aliasing checks,
 * complete 8-bit RGB PNG encoding (IHDR/IDAT/IEND + zlib + CRC32 + Adler32),
 * BF16 bit-rounding, cuBLASLt plan-cache lookup/LRU eviction, and kernel/grid
 * planning live in freestanding Typed Alien-S (ext/ml/kernels/rt_flux_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_flux_ptx.h) is emitted by emit_ml_ptx.aln.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_flux_ptx.h"
#endif

#define RT_FLX_ERR(code, ...) do { snprintf(errcode, 64, "%s", (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_FLX_LN_MOD, RT_FLX_QKNORM_ROPE, RT_FLX_QKNORM_ROPE_INPLACE, RT_FLX_BHSD_TO_TOK, RT_FLX_EW, RT_FLX_EULER,
    RT_FLX_UNPACK, RT_FLX_GN_STATS, RT_FLX_GN_FINALIZE, RT_FLX_GN_APPLY, RT_FLX_CONV, RT_FLX_CONV64, RT_FLX_UPSAMPLE,
    RT_FLX_SOFTMAX, RT_FLX_CONV_OUT, RT_FLX_WREORDER, RT_FLX_COMPARE, RT_FLX_PAD_ZERO, RT_FLX_NFN
};

#define RT_FLX_PLANS 160
#define RT_FLX_HCAP 512
#define RT_FLX_CONV_SMEM (4 * 16384)
#define RT_FLX_ATTN_BM128_SMEM (5 * 16384)
#define RT_FLX_ATTN_BM64_SMEM (4 * 16384)

/* Pinned flat layouts matching FlxSlot / FlxArgs / FlxPlan / FlxPlanKey / RtFlxCacheIdx in rt_flux_leaves.aln. */
typedef struct { int64_t dev_ptr, numel, off, dtype, elem_sz, present, slot_id; } RtFlxSlotDesc;
typedef struct { int64_t op, d[15]; } RtFlxArgsDesc;
typedef struct {
    int64_t fn_idx, gx, gy, bx, smem, scratch_bytes, pad_gx, aux0, aux1, aux2, aux3, aux4, err_code;
} RtFlxPlanDesc;
typedef struct { int64_t used, m, n, k, ep, wt, cdt, lda, ldb, ldc; } RtFlxPlanKey;
typedef struct {
    int32_t head, tail, free_head, inited;
    int32_t prev[RT_FLX_PLANS], next[RT_FLX_PLANS], hslot[RT_FLX_PLANS], htab[RT_FLX_HCAP];
} RtFlxCacheIdx;

_Static_assert(sizeof(RtFlxSlotDesc) == 56 && offsetof(RtFlxSlotDesc, slot_id) == 48, "RtFlxSlotDesc must match FlxSlot");
_Static_assert(sizeof(RtFlxArgsDesc) == 128 && offsetof(RtFlxArgsDesc, d) == 8, "RtFlxArgsDesc must match FlxArgs");
_Static_assert(sizeof(RtFlxPlanDesc) == 104 && offsetof(RtFlxPlanDesc, scratch_bytes) == 40 &&
               offsetof(RtFlxPlanDesc, err_code) == 96, "RtFlxPlanDesc must match FlxPlan");
_Static_assert(sizeof(RtFlxPlanKey) == 80 && offsetof(RtFlxPlanKey, ldc) == 72, "RtFlxPlanKey must match FlxPlanKey");
_Static_assert(sizeof(RtFlxCacheIdx) == 3984 && offsetof(RtFlxCacheIdx, prev) == 16 &&
               offsetof(RtFlxCacheIdx, next) == 656 && offsetof(RtFlxCacheIdx, hslot) == 1296 &&
               offsetof(RtFlxCacheIdx, htab) == 1936, "RtFlxCacheIdx layout must match rt_flux_leaves.aln");

#ifndef ALIEN_ML_HAVE_W2F_LEAVES
#error "rt_cuda_flux.h requires -DALIEN_ML_HAVE_W2F_LEAVES and rt_flux_leaves.o"
#endif
extern int64_t flx_as_cache_lookup(const uint8_t *keys, int64_t keys_len, uint8_t *idx, int64_t idx_len,
                                   const uint8_t *key, int64_t key_len);
extern int64_t flx_as_cache_insert(uint8_t *keys, int64_t keys_len, uint8_t *idx, int64_t idx_len,
                                   const uint8_t *key, int64_t key_len);
extern int64_t flx_as_plan_op(const uint8_t *args, int64_t args_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *plan, int64_t plan_len);

typedef struct { RtLtOp op; RtLtLayout la, lb, lc; RtLtAlgo algo; size_t ws; } RtFlxPlanBody;

typedef struct {
    CUmodule mod, attn_mod;
    CUfunction fn[RT_FLX_NFN];
    CUfunction attn_fn_bm128, attn_fn_bm64;
    RtFlxPlanKey keys[RT_FLX_PLANS];
    RtFlxPlanBody body[RT_FLX_PLANS];
    RtFlxCacheIdx cache_idx;
    CUdeviceptr scratch;
    size_t scratch_bytes;
} RtFlxState;

typedef struct { RtSlot *s; uint64_t h, off; } RtFlxPtr;

static CUdeviceptr rt_flx_dev(const RtFlxPtr *p) {
    return p->s ? p->s->dev_ptr + (CUdeviceptr)(p->off * rt_dtype_size(p->s->dtype)) : 0;
}

static bool rt_flx_raw_ptr(RtState *st, const char *tok, RtFlxPtr *p, RtFlxSlotDesc *d) {
    char buf[64]; const char *plus = strchr(tok, '+');
    memset(p, 0, sizeof(*p)); memset(d, 0, sizeof(*d));
    if (strlen(tok) >= sizeof(buf)) return false;
    if (plus) {
        memcpy(buf, tok, (size_t)(plus - tok)); buf[plus - tok] = '\0';
        if (!rt_parse_u64(buf, &p->h) || !rt_parse_u64(plus + 1, &p->off) || p->h == 0) return false;
    } else if (!rt_parse_u64(tok, &p->h)) {
        return false;
    }
    if (p->h == 0) return true;
    p->s = rt_lookup_handle(st, p->h);
    if (!p->s || !p->s->is_cuda || !p->s->dev_ptr) return false;
    d->dev_ptr = (int64_t)(uint64_t)rt_flx_dev(p);
    d->numel = p->s->numel;
    d->off = (int64_t)p->off;
    d->dtype = (int64_t)p->s->dtype;
    d->elem_sz = (int64_t)(uint64_t)rt_dtype_size(p->s->dtype);
    d->present = 1;
    d->slot_id = (int64_t)(uintptr_t)p->s;
    return true;
}

static bool rt_flx_load_idx(RtState *st, char **a, const int *idx, int n, RtFlxPtr *ps, RtFlxSlotDesc *ds) {
    for (int i = 0; i < n; ++i) if (!rt_flx_raw_ptr(st, a[idx[i]], &ps[i], &ds[i])) return false;
    return true;
}

static bool rt_flx_ptr(RtState *st, const char *tok, bool optional, int dt, uint64_t need, RtFlxPtr *p) {
    RtFlxSlotDesc d;
    if (!rt_flx_raw_ptr(st, tok, p, &d)) return false;
    if (!p->s) return optional;
    if (dt >= 0 && (int)p->s->dtype != dt) return false;
    if (dt < 0 && p->s->dtype != DT_F32 && p->s->dtype != DT_BF16 && p->s->dtype != DT_U8) return false;
    return p->off <= (uint64_t)p->s->numel && need <= (uint64_t)p->s->numel - p->off;
}

static bool rt_flx_dims(char **a, int n, int64_t *out, int64_t lo, int64_t hi) {
    for (int i = 0; i < n; ++i) {
        int64_t v = 0; if (!rt_parse_i64(a[i], &v) || v < lo || v > hi) return false;
        out[i] = v;
    }
    return true;
}

static bool rt_flx_float(const char *s, double *out) {
    char *end = NULL; *out = strtod(s, &end);
    return end && end != s && *end == '\0' && isfinite(*out);
}

static bool rt_flx_capture(RtState *st, const RtFlxPtr *ps, int n, char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[16]; int c = 0;
    for (int i = 0; i < n && c < 16; ++i) if (ps[i].s) hs[c++] = ps[i].h;
    return rt_cuda_flash_capture_slots(st, hs, c, errcode, errbuf, errsz);
}

static bool rt_flx_plan(int64_t op, RtFlxArgsDesc *ar, const RtFlxSlotDesc *ds, int nslots, RtFlxPlanDesc *pl,
                        const char *tag, char *errcode, char *errbuf, size_t errsz) {
    ar->op = op; memset(pl, 0, sizeof(*pl));
    if (flx_as_plan_op((const uint8_t *)ar, (int64_t)sizeof(*ar), (const uint8_t *)ds,
                       (int64_t)((size_t)nslots * sizeof(RtFlxSlotDesc)), (uint8_t *)pl, (int64_t)sizeof(*pl)) != 0) {
        RT_FLX_ERR("ERR_INVALID_ARG", "%s: invalid args, dtype, bounds, alignment or alias", tag);
        return false;
    }
    return true;
}

static void rt_flx_destroy_body(struct RtCublasLt *lt, RtFlxPlanBody *b) {
    if (!lt || !b) return;
    if (b->lc) lt->layout_destroy(b->lc);
    if (b->lb) lt->layout_destroy(b->lb);
    if (b->la) lt->layout_destroy(b->la);
    if (b->op) lt->op_destroy(b->op);
}

static void rt_flx_teardown(void *vst) {
    RtState *st = (RtState *)vst; RtFlxState *fx = (RtFlxState *)st->cu.flux;
    if (!fx) return;
    struct RtCublasLt *lt = st->cublaslt;
    for (int i = 0; i < RT_FLX_PLANS && lt; ++i) rt_flx_destroy_body(lt, &fx->body[i]);
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool cu_ok = st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cu_ok && fx->scratch && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(fx->scratch);
    if (fx->attn_mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(fx->attn_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)fx->attn_mod);
    }
    if (fx->mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(fx->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)fx->mod);
    }
    free(fx); st->cu.flux = NULL; st->cu.flux_teardown = NULL;
}

static bool rt_flx_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.flux && ((RtFlxState *)st->cu.flux)->mod && st->cublaslt) return true;
    if (!rt_l3_supported(st)) { RT_FLX_ERR("ERR_UNSUPPORTED", "FX kernels require sm_80+ CUDA"); return false; }
    if (st->cu.is_capturing) { RT_FLX_ERR("ERR_CAPTURE", "run FX_PREPARE before capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_flx_teardown; RT_FLX_ERR("ERR_NO_CUDA", "FX built without generated PTX overlay"); return false;
#else
    static const char *const names[RT_FLX_NFN] = {
        "fx_ln_mod", "fx_qknorm_rope", "fx_qknorm_rope_inplace", "fx_bhsd_to_tok", "fx_ew", "fx_euler", "fx_unpack",
        "fx_gn_stats", "fx_gn_finalize", "fx_gn_apply", "fx_conv_igemm", "fx_conv_igemm_bk64", "fx_upsample2x",
        "fx_softmax_rows", "fx_conv_out_rgb", "fx_wreorder", "fx_compare", "fx_pad_zero"};
    RtFlxState *fx = (RtFlxState *)calloc(1, sizeof(*fx));
    if (!fx) { RT_FLX_ERR("ERR_OOM", "FX state alloc failed"); return false; }
    CUresult r = st->cu.cuModuleLoadDataEx(&fx->mod, RT_FLUX_PTX, 0, NULL, NULL);
    for (int i = 0; r == CUDA_SUCCESS && i < RT_FLX_NFN; ++i) r = st->cu.cuModuleGetFunction(&fx->fn[i], fx->mod, names[i]);
    if (r != CUDA_SUCCESS) { if (fx->mod) st->cu.cuModuleUnload(fx->mod); free(fx); RT_FLX_ERR("ERR_CUDA", "FX PTX load: %d", r); return false; }
    typedef CUresult (*RtFlxSetAttr)(CUfunction, int, int);
    RtFlxSetAttr set_attr = NULL;
    if (st->cu.dl_handle) { void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute"); memcpy(&set_attr, &sym, sizeof(set_attr)); }
    if (!set_attr || set_attr(fx->fn[RT_FLX_CONV], 8, RT_FLX_CONV_SMEM) != CUDA_SUCCESS ||
        set_attr(fx->fn[RT_FLX_CONV64], 8, RT_FLX_CONV_SMEM) != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(fx->mod); free(fx); RT_FLX_ERR("ERR_UNSUPPORTED", "FX conv needs 64 KiB smem"); return false;
    }
    (void)set_attr(fx->fn[RT_FLX_CONV], 9, 100); (void)set_attr(fx->fn[RT_FLX_CONV64], 9, 100);
    r = st->cu.cuModuleLoadDataEx(&fx->attn_mod, RT_FLUX_ATTN_PTX, 0, NULL, NULL);
    if (r == CUDA_SUCCESS) r = st->cu.cuModuleGetFunction(&fx->attn_fn_bm128, fx->attn_mod, "fx_flash_fwd_tok_bm128_d128");
    if (r == CUDA_SUCCESS) r = st->cu.cuModuleGetFunction(&fx->attn_fn_bm64, fx->attn_mod, "fx_flash_fwd_tok_bm64_d128");
    if (r != CUDA_SUCCESS || set_attr(fx->attn_fn_bm128, 8, RT_FLX_ATTN_BM128_SMEM) != CUDA_SUCCESS ||
        set_attr(fx->attn_fn_bm64, 8, RT_FLX_ATTN_BM64_SMEM) != CUDA_SUCCESS) {
        if (fx->attn_mod) st->cu.cuModuleUnload(fx->attn_mod);
        st->cu.cuModuleUnload(fx->mod);
        free(fx);
        RT_FLX_ERR("ERR_CUDA", "FX D=128 FA2 PTX load: %d", r); return false;
    }
    (void)set_attr(fx->attn_fn_bm128, 9, 100); (void)set_attr(fx->attn_fn_bm64, 9, 100);
    st->cu.flux = fx; st->cu.flux_teardown = rt_flx_teardown;
    if (!st->cublaslt && !rt_cublaslt_init(st, errbuf, errsz)) { rt_flx_teardown(st); strcpy(errcode, "ERR_CUDA"); return false; }
    if (!rt_cu_aux_ensure(st, errcode, errbuf, errsz)) { rt_flx_teardown(st); return false; }
    CUstream saved = st->cu.stream; st->cu.stream = st->cu.aux_stream;
    RtLtStreamWs *aux_ws = rt_lt_stream_ws(st, errcode, errbuf, errsz); st->cu.stream = saved;
    if (!aux_ws) { rt_flx_teardown(st); return false; }
    return true;
#endif
}

static int rt_flx_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem, void **params,
                         char *errcode, char *errbuf, size_t errsz) {
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    CUresult r = st->cu.cuLaunchKernel(fx->fn[fn], gx, gy, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_FLX_ERR("ERR_CUDA", "FX kernel %d launch failed: %d", fn, r); return -1; }
    st->cuda_launches++; return 1;
}

static bool rt_flx_scratch(RtState *st, size_t bytes, char *errcode, char *errbuf, size_t errsz) {
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    if (fx->scratch_bytes >= bytes) return true;
    if (st->cu.is_capturing) { RT_FLX_ERR("ERR_CAPTURE", "FX scratch cold (%zu B)", bytes); return false; }
    size_t cap = bytes < ((size_t)1 << 20) ? ((size_t)1 << 20) : bytes; CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, cap) != CUDA_SUCCESS) { RT_FLX_ERR("ERR_OOM", "FX scratch alloc failed"); return false; }
    if (fx->scratch) { (void)rt_cuda_sync(st); st->cu.cuMemFree_v2(fx->scratch); }
    fx->scratch = p; fx->scratch_bytes = cap; st->cuda_allocs++; return true;
}

static cublasStatus_t rt_flx_matmul(RtState *st, RtLtStreamWs *sw, const RtFlxPlanBody *b, const RtLtAlgo *algo, size_t ws,
                                    CUdeviceptr a, CUdeviceptr bptr, CUdeviceptr c) {
    struct RtCublasLt *lt = st->cublaslt; const float alpha = 1.0f, beta = 0.0f;
    return lt->matmul(lt->handle, b->op, &alpha, (const void *)(uintptr_t)bptr, b->la, (const void *)(uintptr_t)a, b->lb,
                      &beta, (void *)(uintptr_t)c, b->lc, (void *)(uintptr_t)c, b->lc, algo,
                      (void *)(uintptr_t)sw->workspace, ws, st->cu.stream);
}

static float rt_flx_time_algo(RtState *st, RtLtStreamWs *sw, const RtFlxPlanBody *b, const RtLtHeuristic *h,
                              CUdeviceptr a, CUdeviceptr bptr, CUdeviceptr c) {
    CudaApi *cu = &st->cu; float ms = INFINITY;
    for (int i = 0; i < 2; ++i) if (rt_flx_matmul(st, sw, b, &h->algo, h->workspace_size, a, bptr, c) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    if (cu->cuEventRecord(cu->ev_start, cu->stream) != CUDA_SUCCESS) return INFINITY;
    for (int i = 0; i < 5; ++i) if (rt_flx_matmul(st, sw, b, &h->algo, h->workspace_size, a, bptr, c) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    if (cu->cuEventRecord(cu->ev_stop, cu->stream) != CUDA_SUCCESS || cu->cuEventSynchronize(cu->ev_stop) != CUDA_SUCCESS ||
        cu->cuEventElapsedTime(&ms, cu->ev_start, cu->ev_stop) != CUDA_SUCCESS) return INFINITY;
    return ms;
}

static int rt_flx_plan_make(RtState *st, RtLtStreamWs *sw, const RtFlxPlanKey *key, CUdeviceptr a, CUdeviceptr b, CUdeviceptr c,
                            CUdeviceptr bias, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt; RtFlxState *fx = (RtFlxState *)st->cu.flux;
    RtFlxPlanBody pb; memset(&pb, 0, sizeof(pb));
    int32_t ta = key->wt ? CUBLAS_OP_T : CUBLAS_OP_N, tb = CUBLAS_OP_N;
    uint32_t ep = key->ep == 0 ? RT_LT_NONE : (key->ep == 1 ? RT_LT_BIAS : RT_LT_GELU_BIAS);
    cudaDataType_t cdt = key->cdt == DT_F32 ? CUDA_R_32F : CUDA_R_16BF; void *bp = (void *)(uintptr_t)bias;
    cublasStatus_t s = lt->op_create(&pb.op, CUBLAS_COMPUTE_32F, CUDA_R_32F);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(pb.op, RT_LT_DESC_TRANSA, &ta, sizeof(ta));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(pb.op, RT_LT_DESC_TRANSB, &tb, sizeof(tb));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(pb.op, RT_LT_DESC_EPILOGUE, &ep, sizeof(ep));
    if (s == CUBLAS_STATUS_SUCCESS && bias) s = lt->op_set(pb.op, RT_LT_DESC_BIAS_POINTER, &bp, sizeof(bp));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&pb.la, CUDA_R_16BF, key->wt ? (uint64_t)key->k : (uint64_t)key->n, key->wt ? (uint64_t)key->n : (uint64_t)key->k, key->ldb);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&pb.lb, CUDA_R_16BF, (uint64_t)key->k, (uint64_t)key->m, key->lda);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&pb.lc, cdt, (uint64_t)key->n, (uint64_t)key->m, key->ldc);
    RtLtHeuristic cand[48]; int count = 0;
    RtLtPreference pref = rt_gemm_fp32_reduction() ? lt->pref : (lt->pref16 ? lt->pref16 : lt->pref);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->heuristic(lt->handle, pb.op, pb.la, pb.lb, pb.lc, pb.lc, pref, 48, cand, &count);
    int best = -1; float best_ms = INFINITY, score[48];
    bool tune = !st->cu.is_capturing && st->cu.has_batch_events && (double)key->m * key->n * key->k >= 1.0e8;
    for (int i = 0; i < count; ++i) score[i] = INFINITY;
    if (tune && s == CUBLAS_STATUS_SUCCESS) {
        if (st->cu.aux_forked && st->cu.cuStreamSynchronize) {
            if (st->cu.aux_saved_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_saved_stream);
            if (st->cu.aux_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_stream);
        }
        for (int i = 0; i < count; ++i) {
            if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
            for (int w = 0; w < 16; ++w) (void)rt_flx_matmul(st, sw, &pb, &cand[i].algo, cand[i].workspace_size, a, b, c);
            (void)st->cu.cuStreamSynchronize(st->cu.stream); break;
        }
        for (int i = 0; i < count; ++i)
            if (cand[i].state == CUBLAS_STATUS_SUCCESS && cand[i].workspace_size <= RT_LT_WORKSPACE_BYTES)
                score[i] = rt_flx_time_algo(st, sw, &pb, &cand[i], a, b, c);
        for (int i = count - 1; i >= 0; --i) {
            if (!isfinite(score[i])) continue;
            float r = rt_flx_time_algo(st, sw, &pb, &cand[i], a, b, c);
            score[i] = isfinite(r) ? (score[i] + r) : INFINITY;
        }
    }
    for (int i = 0; s == CUBLAS_STATUS_SUCCESS && i < count; ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
        if (!tune) { best = i; break; }
        if (best < 0 || score[i] < best_ms) { best = i; best_ms = score[i]; }
    }
    if (best < 0) {
        rt_flx_destroy_body(lt, &pb);
        RT_FLX_ERR("ERR_UNSUPPORTED", "no cuBLASLt plan for FX_GEMM %lldx%lldx%lld", (long long)key->m, (long long)key->n, (long long)key->k);
        return -1;
    }
    pb.algo = cand[best].algo; pb.ws = cand[best].workspace_size;
    int64_t ins = flx_as_cache_insert((uint8_t *)fx->keys, (int64_t)sizeof(fx->keys), (uint8_t *)&fx->cache_idx,
                                      (int64_t)sizeof(fx->cache_idx), (const uint8_t *)key, (int64_t)sizeof(*key));
    if (ins < 0) { rt_flx_destroy_body(lt, &pb); RT_FLX_ERR("ERR_INTERNAL", "FX_GEMM cache insert failed"); return -1; }
    int slot = (int)(ins & 0xFFFFFFFFLL);
    if (ins >> 32) rt_flx_destroy_body(lt, &fx->body[slot]);
    fx->body[slot] = pb;
    return slot;
}

static int rt_flx_gemm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int si[4] = {1, 3, 5, 6};
    RtFlxState *fx = (RtFlxState *)st->cu.flux; RtFlxPtr ps[4]; RtFlxSlotDesc ds[4]; RtFlxArgsDesc ar = {0}; RtFlxPlanDesc pl;
    int ep = strcmp(a[0], "none") == 0 ? 0 : strcmp(a[0], "bias") == 0 ? 1 : strcmp(a[0], "gelu_bias") == 0 ? 2 : -1;
    int64_t d[7];
    if (ep < 0 || !rt_flx_dims(a + 2, 1, &d[0], 1, INT32_MAX) || !rt_flx_dims(a + 4, 1, &d[1], 1, INT32_MAX) ||
        !rt_flx_dims(a + 7, 1, &d[2], 1, INT32_MAX) || !rt_flx_dims(a + 8, 4, &d[3], 0, INT32_MAX) ||
        !rt_flx_load_idx(st, a, si, 4, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_GEMM: bad args"); return -1; }
    ar.d[0] = ep; for (int i = 0; i < 7; ++i) ar.d[1 + i] = d[i];
    if (!rt_flx_plan(1, &ar, ds, 4, &pl, "FX_GEMM", errcode, errbuf, errsz)) return -1;
    RtLtStreamWs *sw = rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!sw) return -1;
    RtFlxPlanKey key = {0, d[3], d[4], d[5], ep, d[6], pl.aux0, d[0], d[1], d[2]};
    CUdeviceptr pa = rt_flx_dev(&ps[0]), pb = rt_flx_dev(&ps[1]), pbi = rt_flx_dev(&ps[2]), pc = rt_flx_dev(&ps[3]);
    int idx = (int)flx_as_cache_lookup((const uint8_t *)fx->keys, (int64_t)sizeof(fx->keys), (uint8_t *)&fx->cache_idx,
                                       (int64_t)sizeof(fx->cache_idx), (const uint8_t *)&key, (int64_t)sizeof(key));
    if (idx < 0) {
        if (st->cu.is_capturing) { RT_FLX_ERR("ERR_CAPTURE", "FX_GEMM shape cold during capture"); return -1; }
        idx = rt_flx_plan_make(st, sw, &key, pa, pb, pc, pbi, errcode, errbuf, errsz);
        if (idx < 0) return -1;
    }
    if (!rt_flx_capture(st, ps, 4, errcode, errbuf, errsz)) return -1;
    RtFlxPlanBody *b = &fx->body[idx]; void *bp = (void *)(uintptr_t)pbi;
    cublasStatus_t s = pbi ? st->cublaslt->op_set(b->op, RT_LT_DESC_BIAS_POINTER, &bp, sizeof(bp)) : CUBLAS_STATUS_SUCCESS;
    if (s == CUBLAS_STATUS_SUCCESS) s = rt_flx_matmul(st, sw, b, &b->algo, b->ws, pa, pb, pc);
    if (s != CUBLAS_STATUS_SUCCESS) { RT_FLX_ERR("ERR_CUDA", "FX_GEMM matmul failed: %d", s); return -1; }
    st->cublas_calls++; return 1;
}

static int rt_flx_ln_mod(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int si[6] = {0, 2, 4, 5, 6, 7};
    RtFlxPtr ps[6]; RtFlxSlotDesc ds[6]; RtFlxArgsDesc ar = {0}; RtFlxPlanDesc pl; double eps = 0.0;
    if (!rt_flx_dims(a + 1, 1, &ar.d[0], 1, INT32_MAX) || !rt_flx_dims(a + 3, 1, &ar.d[1], 0, INT32_MAX) ||
        !rt_flx_dims(a + 8, 1, &ar.d[2], 0, INT32_MAX) || !rt_flx_dims(a + 9, 2, &ar.d[3], 1, 1 << 24) ||
        !rt_flx_float(a[11], &eps) || eps < 0.0 || !isfinite((float)eps) || !rt_flx_load_idx(st, a, si, 6, ps, ds)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_LN_MOD: bad args"); return -1;
    }
    if (!rt_flx_plan(2, &ar, ds, 6, &pl, "FX_LN_MOD", errcode, errbuf, errsz) ||
        !rt_flx_capture(st, ps, 6, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[6]; for (int i = 0; i < 6; ++i) p[i] = rt_flx_dev(&ps[i]);
    uint32_t ux = (uint32_t)ar.d[0], uy = (uint32_t)ar.d[1], uo = (uint32_t)ar.d[2], uD = (uint32_t)ar.d[4]; float fe = (float)eps;
    void *params[] = {&p[0], &ux, &p[1], &uy, &p[2], &p[3], &p[4], &p[5], &uo, &uD, &fe};
    return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.bx, 0u, params, errcode, errbuf, errsz);
}

static int rt_flx_qknorm_rope_inplace(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int si[5] = {0, 2, 3, 4, 5};
    RtFlxPtr ps[5]; RtFlxSlotDesc ds[5]; RtFlxArgsDesc ar = {0}; RtFlxPlanDesc pl; double eps = 0.0;
    if (!rt_flx_dims(a + 1, 1, &ar.d[0], 1, INT32_MAX) || !rt_flx_dims(a + 6, 4, &ar.d[1], 0, 1 << 22) ||
        !rt_flx_float(a[10], &eps) || eps < 0.0 || !isfinite((float)eps) || !rt_flx_load_idx(st, a, si, 5, ps, ds)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_QKNORM_ROPE_INPLACE: bad args"); return -1;
    }
    if (!rt_flx_plan(3, &ar, ds, 5, &pl, "FX_QKNORM_ROPE_INPLACE", errcode, errbuf, errsz) ||
        !rt_flx_capture(st, ps, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[5]; for (int i = 0; i < 5; ++i) p[i] = rt_flx_dev(&ps[i]);
    uint32_t uld = (uint32_t)ar.d[0], uT = (uint32_t)ar.d[1], uH = (uint32_t)ar.d[2], us0 = (uint32_t)ar.d[4]; float fe = (float)eps;
    void *params[] = {&p[0], &uld, &p[1], &p[2], &p[3], &p[4], &uT, &uH, &us0, &fe};
    return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.bx, 0u, params, errcode, errbuf, errsz);
}

static int rt_flx_qknorm_rope(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int si[8] = {0, 2, 3, 4, 5, 6, 7, 8};
    RtFlxPtr ps[8]; RtFlxSlotDesc ds[8]; RtFlxArgsDesc ar = {0}; RtFlxPlanDesc pl; double eps = 0.0;
    if (!rt_flx_dims(a + 1, 1, &ar.d[0], 1, INT32_MAX) || !rt_flx_dims(a + 9, 4, &ar.d[1], 0, 1 << 22) ||
        !rt_flx_float(a[13], &eps) || eps < 0.0 || !isfinite((float)eps) || !rt_flx_load_idx(st, a, si, 8, ps, ds)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_QKNORM_ROPE: bad args"); return -1;
    }
    if (!rt_flx_plan(4, &ar, ds, 8, &pl, "FX_QKNORM_ROPE", errcode, errbuf, errsz) ||
        !rt_flx_capture(st, ps, 8, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p[8]; for (int i = 0; i < 8; ++i) p[i] = rt_flx_dev(&ps[i]);
    uint32_t uld = (uint32_t)ar.d[0], uT = (uint32_t)ar.d[1], uH = (uint32_t)ar.d[2], uS = (uint32_t)ar.d[3], us0 = (uint32_t)ar.d[4]; float fe = (float)eps;
    void *params[] = {&p[0], &uld, &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &uT, &uH, &uS, &us0, &fe};
    return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.bx, 0u, params, errcode, errbuf, errsz);
}

static int rt_flx_gn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int si[4] = {0, 1, 2, 3};
    RtFlxPtr ps[4]; RtFlxSlotDesc ds[4]; RtFlxArgsDesc ar = {0}; RtFlxPlanDesc pl; double eps = 0.0;
    if (!rt_flx_dims(a + 4, 3, &ar.d[0], 1, 1 << 26) || !rt_flx_dims(a + 7, 2, &ar.d[3], 0, 1) ||
        !rt_flx_float(a[9], &eps) || eps < 0.0 || !isfinite((float)eps) || !rt_flx_load_idx(st, a, si, 4, ps, ds)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_GN: bad args"); return -1;
    }
    if (!rt_flx_plan(9, &ar, ds, 4, &pl, "FX_GN", errcode, errbuf, errsz) ||
        !rt_flx_scratch(st, (size_t)pl.scratch_bytes, errcode, errbuf, errsz) ||
        !rt_flx_capture(st, ps, 4, errcode, errbuf, errsz)) return -1;
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    CUdeviceptr px = rt_flx_dev(&ps[0]), po = rt_flx_dev(&ps[1]), pg = rt_flx_dev(&ps[2]), pb = rt_flx_dev(&ps[3]);
    uint32_t uP = (uint32_t)ar.d[0], uW = (uint32_t)ar.d[1], uC = (uint32_t)ar.d[2], upad = (uint32_t)ar.d[3], usilu = (uint32_t)ar.d[4];
    uint32_t rpb = (uint32_t)pl.aux0, nblk = (uint32_t)pl.aux1, uH = (uint32_t)pl.aux2; float fe = (float)eps;
    CUdeviceptr part = fx->scratch, stats = fx->scratch + (CUdeviceptr)nblk * 96 * sizeof(float);
    void *p1[] = {&px, &uP, &uC, &rpb, &part}, *p2[] = {&part, &nblk, &stats, &fe}, *pp[] = {&po, &uH, &uW, &uC};
    void *p3[] = {&px, &uP, &uW, &uC, &stats, &pg, &pb, &po, &upad, &usilu};
    if (rt_flx_launch(st, RT_FLX_GN_STATS, nblk, 1u, 256u, 0u, p1, errcode, errbuf, errsz) < 0 ||
        rt_flx_launch(st, RT_FLX_GN_FINALIZE, 32u, 1u, 256u, 0u, p2, errcode, errbuf, errsz) < 0 ||
        (upad && rt_flx_launch(st, RT_FLX_PAD_ZERO, (unsigned)pl.pad_gx, 1u, 256u, 0u, pp, errcode, errbuf, errsz) < 0)) return -1;
    return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, 0u, p3, errcode, errbuf, errsz);
}

static int rt_flx_attn_launch(RtState *st, const RtFlxPlanDesc *pl, CUdeviceptr pq, CUdeviceptr pk, CUdeviceptr pv,
                              CUdeviceptr po, uint32_t uldo, uint32_t uldqkv, uint32_t uS, float fsc,
                              char *errcode, char *errbuf, size_t errsz) {
    void *params[] = {&pq, &pk, &pv, &po, &uldo, &uldqkv, &uS, &fsc};
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    CUfunction fn = pl->aux0 ? fx->attn_fn_bm128 : fx->attn_fn_bm64;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned)pl->gx, (unsigned)pl->gy, 1u, (unsigned)pl->bx, 1u, 1u,
                                       (unsigned)pl->smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { RT_FLX_ERR("ERR_CUDA", "FX_ATTN launch failed: %d", (int)r); return -1; }
    st->cuda_launches++; return 1;
}

static int rt_flx_attn_qkv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    static const int si[2] = {0, 2};
    RtFlxPtr ps[2]; RtFlxSlotDesc ds[2]; RtFlxArgsDesc ar = {0}; RtFlxPlanDesc pl; double sc = 0.0;
    if (!rt_flx_dims(a + 1, 1, &ar.d[0], 1, INT32_MAX) || !rt_flx_dims(a + 3, 3, &ar.d[1], 1, 16777215) ||
        !rt_flx_float(a[6], &sc) || !(sc > 0.0) || !isfinite((float)sc) || !((float)sc > 0.0f) ||
        !isfinite((float)sc * 1.4426950408889634f) || !rt_flx_load_idx(st, a, si, 2, ps, ds)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_ATTN_QKV: bad args"); return -1;
    }
    if (!rt_flx_plan(16, &ar, ds, 2, &pl, "FX_ATTN_QKV", errcode, errbuf, errsz) ||
        !rt_flx_capture(st, ps, 2, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pq = rt_flx_dev(&ps[0]); uint64_t hb = (uint64_t)pl.aux1;
    return rt_flx_attn_launch(st, &pl, pq, pq + hb, pq + 2u * hb, rt_flx_dev(&ps[1]),
                              (uint32_t)ar.d[1], (uint32_t)ar.d[0], (uint32_t)ar.d[3], (float)sc, errcode, errbuf, errsz);
}

static float rt_flx_bf16_round(float x) { return rt_bf16_to_f32(rt_f32_to_bf16(x)); }

static bool rt_flx_upload_sync(RtState *st, CUdeviceptr dst, const void *src, size_t bytes) {
    return st->cu.cuMemcpyHtoDAsync_v2(dst, src, bytes, st->cu.stream) == CUDA_SUCCESS &&
           st->cu.cuStreamSynchronize(st->cu.stream) == CUDA_SUCCESS;
}

static uint8_t *rt_flx_png_encode(const uint8_t *rgb, uint32_t w, uint32_t h, size_t *len) {
    return rt_png_encode_rgb(rgb, w, h, len);
}

static int rt_flx_compare(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int64_t n = 0; RtFlxPtr A, B;
    if (!rt_flx_dims(a + 2, 1, &n, 1, INT64_MAX / 8) || !rt_flx_ptr(st, a[0], false, -1, (uint64_t)n, &A) ||
        !rt_flx_ptr(st, a[1], false, -1, (uint64_t)n, &B) || st->cu.is_capturing) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_COMPARE: bad args"); return -1;
    }
    const uint32_t nb = 512;
    if (!rt_flx_scratch(st, nb * 6 * sizeof(double), errcode, errbuf, errsz)) return -1;
    RtFlxState *fx = (RtFlxState *)st->cu.flux;
    CUdeviceptr pa = rt_flx_dev(&A), pb = rt_flx_dev(&B), part = fx->scratch;
    uint32_t da = A.s->dtype == DT_F32 ? 0u : (A.s->dtype == DT_BF16 ? 1u : 2u);
    uint32_t db = B.s->dtype == DT_F32 ? 0u : (B.s->dtype == DT_BF16 ? 1u : 2u);
    uint64_t un = (uint64_t)n; void *params[] = {&pa, &da, &pb, &db, &un, &part};
    if (rt_flx_launch(st, RT_FLX_COMPARE, nb, 1u, 256u, 0u, params, errcode, errbuf, errsz) < 0) return -1;
    double host[512 * 6], acc[6] = {0};
    if (st->cu.cuMemcpyDtoHAsync_v2(host, part, sizeof(host), st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) { RT_FLX_ERR("ERR_CUDA", "FX_COMPARE readback"); return -1; }
    for (uint32_t b = 0; b < nb; ++b)
        for (int k = 0; k < 6; ++k) acc[k] = k == 2 ? fmax(acc[k], host[b * 6 + k]) : acc[k] + host[b * 6 + k];
    double rel = acc[5] > 0.0 ? sqrt(acc[0] / acc[5]) : sqrt(acc[0]);
    double cosv = acc[4] > 0.0 && acc[5] > 0.0 ? acc[3] / sqrt(acc[4] * acc[5]) : (acc[0] == 0.0 ? 1.0 : 0.0);
    double mse = acc[0] / (double)n, mad = acc[1] / (double)n, psnr = mse > 0.0 ? 10.0 * log10(255.0 * 255.0 / mse) : 999.0;
    snprintf(payload, psz,
             "n=%" PRId64 " rel_l2=%.6e cos=%.9f mean_abs=%.6e max_abs=%.6e psnr255=%.3f rel_l2_e9=%.0f cos_e9=%.0f "
             "mean_abs_e9=%.0f max_abs_e9=%.0f psnr255_e6=%.0f",
             n, rel, cosv, mad, acc[2], psnr, rel * 1e9, cosv * 1e9, mad * 1e9, acc[2] * 1e9, psnr * 1e6);
    return 1;
}

static int rt_flx_tproj(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    double sg = 0.0; RtFlxPtr O;
    if (!rt_flx_float(a[1], &sg) || !rt_flx_ptr(st, a[0], false, DT_BF16, 256, &O) || st->cu.is_capturing) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_TPROJ: bad args"); return -1;
    }
    volatile float t0 = (float)sg * 1000.0f, t1 = rt_flx_bf16_round(t0) * (1.0f / 1000.0f);
    float t = rt_flx_bf16_round(rt_flx_bf16_round(t1) * 1000.0f); uint16_t out[256];
    for (int i = 0; i < 128; ++i) {
        volatile float ex = (float)(-9.210340371976184 * (double)(float)i), ex2 = ex / 128.0f;
        volatile float arg = t * (float)exp((double)ex2);
        float c = rt_flx_bf16_round((float)cos((double)arg)), s = rt_flx_bf16_round((float)sin((double)arg));
        uint32_t uc = 0, us = 0; memcpy(&uc, &c, 4); memcpy(&us, &s, 4);
        out[i] = (uint16_t)(uc >> 16); out[128 + i] = (uint16_t)(us >> 16);
    }
    if (!rt_flx_upload_sync(st, rt_flx_dev(&O), out, sizeof(out))) { RT_FLX_ERR("ERR_CUDA", "FX_TPROJ upload"); return -1; }
    return 1;
}

static int rt_flx_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[3]; RtFlxPtr C, S;
    if (!rt_flx_dims(a + 2, 3, d, 0, 1 << 14) || d[1] < 1 || d[2] < 1 || st->cu.is_capturing) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_ROPE_TABLE: bad args"); return -1;
    }
    uint64_t n = (uint64_t)(d[0] + d[1] * d[2]);
    if (!rt_flx_ptr(st, a[0], false, DT_F32, n * 128, &C) || !rt_flx_ptr(st, a[1], false, DT_F32, n * 128, &S)) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_ROPE_TABLE: bad tables"); return -1;
    }
    float *hc = (float *)malloc(n * 128 * 4u), *hs = (float *)malloc(n * 128 * 4u);
    static const int axes[3] = {16, 56, 56};
    for (uint64_t p = 0; hc && hs && p < n; ++p) {
        double pos[3] = {0.0, 0.0, 0.0};
        if (p >= (uint64_t)d[0]) { pos[1] = (double)((p - (uint64_t)d[0]) / (uint64_t)d[2]); pos[2] = (double)((p - (uint64_t)d[0]) % (uint64_t)d[2]); }
        int col = 0;
        for (int ax = 0; ax < 3; ++ax) {
            for (int i = 0; i < axes[ax] / 2; ++i) {
                double f = 1.0 / pow(10000.0, (double)(2 * i) / (double)axes[ax]);
                float c = (float)cos(pos[ax] * f), s = (float)sin(pos[ax] * f);
                hc[p * 128 + col] = hc[p * 128 + col + 1] = c; hs[p * 128 + col] = hs[p * 128 + col + 1] = s; col += 2;
            }
        }
    }
    bool ok = hc && hs && rt_flx_upload_sync(st, rt_flx_dev(&C), hc, n * 128 * 4u) && rt_flx_upload_sync(st, rt_flx_dev(&S), hs, n * 128 * 4u);
    free(hc); free(hs);
    if (!ok) { RT_FLX_ERR("ERR_CUDA", "FX_ROPE_TABLE upload failed"); return -1; }
    return 1;
}

static int rt_flx_save_png(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int64_t d[2]; RtFlxPtr R;
    if (!rt_flx_dims(a + 1, 2, d, 1, 1 << 15) || !rt_flx_ptr(st, a[0], false, DT_U8, (uint64_t)d[0] * d[1] * 3, &R) || st->cu.is_capturing) {
        RT_FLX_ERR("ERR_INVALID_ARG", "FX_SAVE_PNG: bad args"); return -1;
    }
    size_t n = (size_t)d[0] * (size_t)d[1] * 3u, len = 0;
    uint8_t *rgb = (uint8_t *)malloc(n), *png = NULL;
    bool ok = rgb && st->cu.cuMemcpyDtoHAsync_v2(rgb, rt_flx_dev(&R), n, st->cu.stream) == CUDA_SUCCESS &&
              st->cu.cuStreamSynchronize(st->cu.stream) == CUDA_SUCCESS;
    if (ok) png = rt_flx_png_encode(rgb, (uint32_t)d[1], (uint32_t)d[0], &len);
    free(rgb);
    if (!png) { RT_FLX_ERR("ERR_CUDA", "FX_SAVE_PNG readback/encode failed"); return -1; }
    RtPathRef ref; const char *code = NULL, *msg = NULL; char tmp[NAME_MAX + 1];
    ok = rt_pg_resolve(st, a[3], true, &ref, &code, &msg);
    if (ok) {
        int fd = rt_pg_create_tmp(&ref, (unsigned long long)rt_fast_now_ns(), tmp, sizeof(tmp)); size_t off = 0;
        while (fd >= 0 && off < len) {
            ssize_t w = write(fd, png + off, len - off);
            if (w < 0 && errno == EINTR) continue;
            if (w <= 0) break;
            off += (size_t)w;
        }
        bool wrote = fd >= 0 && off == len && fsync(fd) == 0;
        if (fd >= 0) close(fd);
        if (fd >= 0 && !wrote) unlinkat(ref.dirfd, tmp, 0);
        code = "ERR_IO"; msg = fd < 0 ? "cannot create PNG temp" : "PNG write failed";
        ok = wrote && rt_pg_commit_tmp(&ref, tmp, &msg); rt_pg_release(&ref);
    }
    free(png);
    if (!ok) { RT_FLX_ERR(code ? code : "ERR_IO", "FX_SAVE_PNG: %s", msg ? msg : "failed"); return -1; }
    return 1;
}

static int rt_flx_run_dev(RtState *st, int vi, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtFlxPtr ps[5]; RtFlxSlotDesc ds[5]; RtFlxArgsDesc ar = {0}; RtFlxPlanDesc pl; double f0 = 0.0, f1 = 0.0;
    switch (vi) {
        case 4: {
            static const int si[2] = {0, 1};
            if (!rt_flx_dims(a + 2, 3, ar.d, 1, INT32_MAX) || !rt_flx_load_idx(st, a, si, 2, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_BHSD_TO_TOK"); return -1; }
            if (!rt_flx_plan(5, &ar, ds, 2, &pl, "FX_BHSD_TO_TOK", errcode, errbuf, errsz) || !rt_flx_capture(st, ps, 2, errcode, errbuf, errsz)) return -1;
            CUdeviceptr po = rt_flx_dev(&ps[0]), pt = rt_flx_dev(&ps[1]); uint32_t u0 = (uint32_t)ar.d[0], u1 = (uint32_t)ar.d[1], u2 = (uint32_t)ar.d[2];
            void *p[] = {&po, &pt, &u0, &u1, &u2}; return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, 0u, p, errcode, errbuf, errsz);
        }
        case 5: {
            static const int si[3] = {1, 2, 3};
            if (!rt_flx_dims(a, 1, &ar.d[0], 0, 2) || !rt_flx_dims(a + 4, 2, &ar.d[1], 0, INT64_MAX / 4) || !rt_flx_load_idx(st, a, si, 3, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_EW"); return -1; }
            if (!rt_flx_plan(6, &ar, ds, 3, &pl, "FX_EW", errcode, errbuf, errsz) || !rt_flx_capture(st, ps, 3, errcode, errbuf, errsz)) return -1;
            CUdeviceptr pa = rt_flx_dev(&ps[0]), pb = rt_flx_dev(&ps[1]), py = rt_flx_dev(&ps[2]);
            uint32_t op = (uint32_t)ar.d[0]; uint64_t n8 = (uint64_t)pl.aux0, bc = (uint64_t)ar.d[2];
            void *p[] = {&op, &pa, &pb, &py, &n8, &bc}; return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, 0u, p, errcode, errbuf, errsz);
        }
        case 6: {
            static const int si[2] = {0, 1};
            if (!rt_flx_dims(a + 2, 1, &ar.d[0], 8, INT64_MAX / 4) || !rt_flx_float(a[3], &f0) || !rt_flx_float(a[4], &f1) || !rt_flx_load_idx(st, a, si, 2, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_EULER"); return -1; }
            if (!rt_flx_plan(7, &ar, ds, 2, &pl, "FX_EULER", errcode, errbuf, errsz) || !rt_flx_capture(st, ps, 2, errcode, errbuf, errsz)) return -1;
            CUdeviceptr p0 = rt_flx_dev(&ps[0]), p1 = rt_flx_dev(&ps[1]); uint64_t n8 = (uint64_t)pl.aux0; float dt = (float)f1 - (float)f0;
            void *p[] = {&p0, &p1, &n8, &dt}; return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, 0u, p, errcode, errbuf, errsz);
        }
        case 7: {
            static const int si[2] = {0, 1};
            if (!rt_flx_dims(a + 2, 3, ar.d, 2, 1 << 14) || !rt_flx_float(a[5], &f0) || f0 == 0.0 || !rt_flx_float(a[6], &f1) || !rt_flx_load_idx(st, a, si, 2, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_UNPACK"); return -1; }
            if (!rt_flx_plan(8, &ar, ds, 2, &pl, "FX_UNPACK", errcode, errbuf, errsz) || !rt_flx_capture(st, ps, 2, errcode, errbuf, errsz)) return -1;
            CUdeviceptr p0 = rt_flx_dev(&ps[0]), p1 = rt_flx_dev(&ps[1]); uint32_t u0 = (uint32_t)ar.d[0], u1 = (uint32_t)ar.d[1], u2 = (uint32_t)ar.d[2];
            float inv = 1.0f / (float)f0, sh = (float)f1; void *p[] = {&p0, &p1, &u0, &u1, &u2, &inv, &sh};
            return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, 0u, p, errcode, errbuf, errsz);
        }
        case 9: {
            static const int si[5] = {0, 1, 2, 3, 4};
            if (!rt_flx_dims(a + 5, 5, ar.d, 1, 1 << 20) || !rt_flx_load_idx(st, a, si, 5, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_CONV"); return -1; }
            if (!rt_flx_plan(10, &ar, ds, 5, &pl, "FX_CONV", errcode, errbuf, errsz) || !rt_flx_capture(st, ps, 5, errcode, errbuf, errsz)) return -1;
            CUdeviceptr p0 = rt_flx_dev(&ps[0]), p1 = rt_flx_dev(&ps[1]), p2 = rt_flx_dev(&ps[2]), p3 = rt_flx_dev(&ps[3]), p4 = rt_flx_dev(&ps[4]);
            uint32_t mv = (uint32_t)pl.aux0, pit = (uint32_t)pl.aux1, uW = (uint32_t)ar.d[1], uCi = (uint32_t)ar.d[2], uCo = (uint32_t)ar.d[3], ut = (uint32_t)ar.d[4];
            void *p[] = {&p0, &p1, &p2, &p3, &p4, &mv, &pit, &uW, &uCi, &uCo, &ut};
            return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, 128u, (unsigned)pl.smem, p, errcode, errbuf, errsz);
        }
        case 10: {
            static const int si[2] = {0, 1};
            if (!rt_flx_dims(a + 2, 3, ar.d, 1, 1 << 16) || !rt_flx_load_idx(st, a, si, 2, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_UPSAMPLE"); return -1; }
            if (!rt_flx_plan(11, &ar, ds, 2, &pl, "FX_UPSAMPLE", errcode, errbuf, errsz) || !rt_flx_capture(st, ps, 2, errcode, errbuf, errsz)) return -1;
            CUdeviceptr p0 = rt_flx_dev(&ps[0]), p1 = rt_flx_dev(&ps[1]); uint32_t uH = (uint32_t)ar.d[0], uW = (uint32_t)ar.d[1], uC = (uint32_t)ar.d[2], h2 = 2u * uH, w2 = 2u * uW;
            void *pp[] = {&p1, &h2, &w2, &uC}, *p[] = {&p0, &p1, &uH, &uW, &uC};
            if (rt_flx_launch(st, RT_FLX_PAD_ZERO, (unsigned)pl.pad_gx, 1u, 256u, 0u, pp, errcode, errbuf, errsz) < 0) return -1;
            return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, 0u, p, errcode, errbuf, errsz);
        }
        case 11: {
            static const int si[2] = {0, 1};
            if (!rt_flx_dims(a + 2, 2, ar.d, 1, 1 << 24) || !rt_flx_float(a[4], &f0) || !(f0 > 0.0) || !isfinite((float)f0) ||
                !((float)f0 > 0.0f) || !isfinite((float)f0 * 1.4426950408889634f) || !rt_flx_load_idx(st, a, si, 2, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_SOFTMAX"); return -1; }
            if (!rt_flx_plan(12, &ar, ds, 2, &pl, "FX_SOFTMAX", errcode, errbuf, errsz) || !rt_flx_capture(st, ps, 2, errcode, errbuf, errsz)) return -1;
            CUdeviceptr p0 = rt_flx_dev(&ps[0]), p1 = rt_flx_dev(&ps[1]); uint32_t uc = (uint32_t)ar.d[1]; float fs = (float)f0;
            void *p[] = {&p0, &p1, &uc, &fs}; return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, 0u, p, errcode, errbuf, errsz);
        }
        case 12: {
            static const int si[5] = {0, 1, 2, 3, 4};
            if (!rt_flx_dims(a + 5, 3, ar.d, 1, 1 << 16) || !rt_flx_load_idx(st, a, si, 5, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_CONV_OUT"); return -1; }
            if (!rt_flx_plan(13, &ar, ds, 5, &pl, "FX_CONV_OUT", errcode, errbuf, errsz) || !rt_flx_capture(st, ps, 5, errcode, errbuf, errsz)) return -1;
            CUdeviceptr p0 = rt_flx_dev(&ps[0]), p1 = rt_flx_dev(&ps[1]), p2 = rt_flx_dev(&ps[2]), p3 = rt_flx_dev(&ps[3]), p4 = rt_flx_dev(&ps[4]);
            uint32_t uH = (uint32_t)ar.d[0], uW = (uint32_t)ar.d[1], uC = (uint32_t)ar.d[2];
            void *p[] = {&p0, &p1, &p2, &p3, &p4, &uH, &uW, &uC}; return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, 0u, p, errcode, errbuf, errsz);
        }
        case 13: {
            static const int si[2] = {0, 1};
            if (!rt_flx_dims(a + 2, 4, ar.d, 1, 1 << 16) || !rt_flx_load_idx(st, a, si, 2, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_WREORDER"); return -1; }
            if (!rt_flx_plan(14, &ar, ds, 2, &pl, "FX_WREORDER", errcode, errbuf, errsz)) return -1;
            CUdeviceptr p0 = rt_flx_dev(&ps[0]), p1 = rt_flx_dev(&ps[1]);
            uint32_t u[4] = {(uint32_t)ar.d[0], (uint32_t)ar.d[1], (uint32_t)ar.d[2], (uint32_t)ar.d[3]};
            void *p[] = {&p0, &p1, &u[0], &u[1], &u[2], &u[3]}; return rt_flx_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 256u, 0u, p, errcode, errbuf, errsz);
        }
        case 18: {
            static const int si[4] = {0, 1, 2, 3};
            if (!rt_flx_dims(a + 4, 3, &ar.d[1], 1, 16777215) || !rt_flx_float(a[7], &f0) || !(f0 > 0.0) || !isfinite((float)f0) ||
                !((float)f0 > 0.0f) || !isfinite((float)f0 * 1.4426950408889634f) || !rt_flx_load_idx(st, a, si, 4, ps, ds)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_ATTN_TOK"); return -1; }
            if (!rt_flx_plan(15, &ar, ds, 4, &pl, "FX_ATTN_TOK", errcode, errbuf, errsz) || !rt_flx_capture(st, ps, 4, errcode, errbuf, errsz)) return -1;
            return rt_flx_attn_launch(st, &pl, rt_flx_dev(&ps[0]), rt_flx_dev(&ps[1]), rt_flx_dev(&ps[2]), rt_flx_dev(&ps[3]),
                                      (uint32_t)ar.d[1], 128u, (uint32_t)ar.d[3], (float)f0, errcode, errbuf, errsz);
        }
        default: return -1;
    }
}

static int rt_cuda_flux_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t psz,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "FX_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"FX_PREPARE", 0}, {"FX_GEMM", 12}, {"FX_LN_MOD", 12}, {"FX_QKNORM_ROPE", 14}, {"FX_BHSD_TO_TOK", 5},
        {"FX_EW", 6}, {"FX_EULER", 5}, {"FX_UNPACK", 7}, {"FX_GN", 10}, {"FX_CONV", 10}, {"FX_UPSAMPLE", 5},
        {"FX_SOFTMAX", 5}, {"FX_CONV_OUT", 8}, {"FX_WREORDER", 6}, {"FX_COMPARE", 3}, {"FX_TPROJ", 2},
        {"FX_ROPE_TABLE", 5}, {"FX_SAVE_PNG", 4}, {"FX_ATTN_TOK", 8}, {"FX_QKNORM_ROPE_INPLACE", 11},
        {"FX_ATTN_QKV", 7}, {"FX_STREAM_FORK", 0}, {"FX_STREAM_USE", 1}, {"FX_STREAM_JOIN", 0},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) if (strcmp(verb, verbs[i].name) == 0) vi = i;
    if (vi < 0) { RT_FLX_ERR("ERR_PARSE", "unknown FX verb"); return -1; }
    if (ntoks != 3 + verbs[vi].nargs) { RT_FLX_ERR("ERR_PARSE", "%s expects %d args", verb, verbs[vi].nargs); return -1; }
    if (!rt_flx_ensure(st, errcode, errbuf, errsz)) return -1;
    char **a = toks + 3;
    switch (vi) {
        case 0: return 1;
        case 1: return rt_flx_gemm(st, a, errcode, errbuf, errsz);
        case 2: return rt_flx_ln_mod(st, a, errcode, errbuf, errsz);
        case 3: return rt_flx_qknorm_rope(st, a, errcode, errbuf, errsz);
        case 8: return rt_flx_gn(st, a, errcode, errbuf, errsz);
        case 14: return rt_flx_compare(st, a, payload, psz, errcode, errbuf, errsz);
        case 15: return rt_flx_tproj(st, a, errcode, errbuf, errsz);
        case 16: return rt_flx_rope_table(st, a, errcode, errbuf, errsz);
        case 17: return rt_flx_save_png(st, a, errcode, errbuf, errsz);
        case 19: return rt_flx_qknorm_rope_inplace(st, a, errcode, errbuf, errsz);
        case 20: return rt_flx_attn_qkv(st, a, errcode, errbuf, errsz);
        case 21: return rt_cu_aux_fork(st, errcode, errbuf, errsz) ? 1 : -1;
        case 22: { int64_t w = 0; if (!rt_flx_dims(a, 1, &w, 0, 1)) { RT_FLX_ERR("ERR_INVALID_ARG", "FX_STREAM_USE"); return -1; } return rt_cu_aux_use(st, (int)w, errcode, errbuf, errsz) ? 1 : -1; }
        case 23: return rt_cu_aux_join(st, errcode, errbuf, errsz) ? 1 : -1;
        default: return rt_flx_run_dev(st, vi, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_FLUX_H */
