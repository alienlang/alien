#ifndef ALIEN_ML_RT_CUDA_VIT_FUSED_H
#define ALIEN_ML_RT_CUDA_VIT_FUSED_H

/* Fused Vision Transformer (ViT-B/16) CUDA thin shell.
 * Pure-CPU validation, workspace sizing, epilogue parsing, BF16 split-K gating,
 * cuBLASLt GEMM cache lookup/LRU eviction, O(K log K) multi-tensor AdamW operand
 * validation & overlap sweep, and kernel/grid planning live in freestanding Typed
 * Alien-S (ext/ml/kernels/rt_vit_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_vit_fused_ptx.h) is emitted by emit_ml_ptx.aln. */

#include <stddef.h>

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_vit_fused_ptx.h"
#endif

#define VT_TOK 197
#define VT_PATCHES 196
#define VT_HID 768
#define VT_QKVW 2304
#define VT_HEADS 12
#define VT_IMGPIX (3 * 224 * 224)
#define VT_F32_ATTN_SMEM (12800u * 4u)
#define VT_F32_BWD_SMEM (19776u * 4u)
#define VT_ERR(code, ...)                                         \
    do {                                                          \
        if (errcode) snprintf(errcode, 64, "%s", (code));         \
        if (errbuf && errsz) snprintf(errbuf, errsz, __VA_ARGS__);\
    } while (0)

enum {
    VT_FN_PATCHIFY_BF16, VT_FN_PATCHIFY_F32, VT_FN_LN_BBB, VT_FN_LN_BFB, VT_FN_LN_FFF,
    VT_FN_EMBED_LN_BBB, VT_FN_EMBED_LN_BFB, VT_FN_EMBED_LN_FFF,
    VT_FN_ATTN_FWD_BF16, VT_FN_ATTN_FWD_F32,
    VT_FN_DELTA_BF16, VT_FN_DELTA_F32, VT_FN_DQ_BF16, VT_FN_DQ_F32,
    VT_FN_ATTN_BWD_BF16, VT_FN_ATTN_BWD_F32,
    VT_FN_LN_BWD_BF16, VT_FN_LN_BWD_F32, VT_FN_PART_REDUCE, VT_FN_COLSUM_BF16, VT_FN_COLSUM_F32,
    VT_FN_EMBED_BWD_BF16, VT_FN_EMBED_BWD_F32,
    VT_FN_TRANSPOSE_BF16, VT_FN_TRANSPOSE_F32, VT_FN_DQ_REDUCE4_F32, VT_FN_ADAMW_MT,
    VT_FN_ATTN_FWD_F32_R32, VT_FN_ATTN_FWD_F32_SPLIT, VT_FN_ATTN_COMBINE_F32,
    VT_FN_BIAS_GELU_F32, VT_FN_DGELU_BGRAD_F32, VT_FN_COUNT
};
_Static_assert(VT_FN_COUNT <= RT_VIT_MAX_FNS, "ViT function table fits the session state");

static const char *const rt_vit_fn_names[VT_FN_COUNT] = {
    "vit_patchify_bf16", "vit_patchify_f32", "vit_ln_bbb", "vit_ln_bfb", "vit_ln_fff",
    "vit_embed_ln_bbb", "vit_embed_ln_bfb", "vit_embed_ln_fff",
    "vit_attn_fwd_bf16", "vit_attn_fwd_f32", "vit_attn_delta_bf16", "vit_attn_delta_f32",
    "vit_dq_finalize_bf16", "vit_dq_finalize_f32", "vit_attn_bwd_bf16", "vit_attn_bwd_f32",
    "vit_ln_bwd_bf16", "vit_ln_bwd_f32", "vit_part_reduce", "vit_colsum_bf16", "vit_colsum_f32",
    "vit_embed_bwd_bf16", "vit_embed_bwd_f32", "vit_transpose_bf16", "vit_transpose_f32",
    "vit_dq_reduce4_f32", "vit_adamw_mt", "vit_attn_fwd_f32_r32", "vit_attn_fwd_f32_split",
    "vit_attn_combine_f32", "vit_bias_gelu_f32", "vit_dgelu_bgrad_f32",
};

/* Pinned flat layouts matching VitSlot / VitArgs / VitPlan / VitGemmKey in rt_vit_leaves.aln. */
typedef struct { int64_t ptr, avail, dt, elem_sz, present, slot_id; } RtVitSlotDesc;
typedef struct { int64_t op, d[11]; } RtVitArgsDesc;
typedef struct { int64_t fn_idx, gx, gy, gz, bx, smem, fn_idx2, gx2, gy2, bx2, aux0, aux1, err_code; } RtVitPlanDesc;
typedef struct { int64_t used, stamp, m, n, k, ta, tb, ep, dt, out_dt, ws; } RtVitGemmKeyDesc;

_Static_assert(sizeof(RtVitSlotDesc) == 48 && offsetof(RtVitSlotDesc, slot_id) == 40, "RtVitSlotDesc must match VitSlot");
_Static_assert(sizeof(RtVitArgsDesc) == 96 && offsetof(RtVitArgsDesc, d) == 8, "RtVitArgsDesc must match VitArgs");
_Static_assert(sizeof(RtVitPlanDesc) == 104 && offsetof(RtVitPlanDesc, fn_idx2) == 48 &&
               offsetof(RtVitPlanDesc, err_code) == 96, "RtVitPlanDesc must match VitPlan");
_Static_assert(sizeof(RtVitGemmKeyDesc) == 88 && offsetof(RtVitGemmKeyDesc, ws) == 80, "RtVitGemmKeyDesc must match VitGemmKey");

#ifndef ALIEN_ML_HAVE_W2F_LEAVES
#error "rt_cuda_vit_fused.h requires -DALIEN_ML_HAVE_W2F_LEAVES and rt_vit_leaves.o"
#endif
extern int64_t vit_as_split_work(int64_t b);
extern int64_t vit_as_attn_work(int64_t bf, int64_t b);
extern int64_t vit_as_epilogue_id(const uint8_t *s, int64_t s_len);
extern int64_t vit_as_bf16_splitk_bad(int64_t out_dt, int64_t sk_ok, int64_t sk, int64_t red_ok, int64_t red);
extern int64_t vit_as_gemm_cache_lookup(const uint8_t *keys, int64_t keys_len, uint8_t *idx, int64_t idx_len,
                                        const uint8_t *key, int64_t key_len);
extern int64_t vit_as_gemm_cache_insert(uint8_t *keys, int64_t keys_len, uint8_t *idx, int64_t idx_len,
                                        const uint8_t *key, int64_t key_len);
extern int64_t vit_as_adamw_validate(const uint8_t *slots, int64_t slots_len, uint8_t *ns_out, int64_t ns_len,
                                     uint8_t *scratch, int64_t scratch_len);
extern int64_t vit_as_plan_op(const uint8_t *args, int64_t args_len, const uint8_t *slots, int64_t slots_len,
                              uint8_t *plan, int64_t plan_len);

static bool rt_vit_load(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vit_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) { VT_ERR("ERR_NO_CUDA", "ViT kernels need a CUDA session"); return false; }
    if (st->cu.is_mock || strncmp(st->sm_arch, "sm_", 3) != 0 || strtoul(st->sm_arch + 3, NULL, 10) < 80) {
        VT_ERR("ERR_UNSUPPORTED", "ViT kernels need real sm_80+ CUDA"); return false;
    }
    if (st->cu.is_capturing) { VT_ERR("ERR_INVALID_ARG", "run VIT_PREPARE before capture"); return false; }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    VT_ERR("ERR_NO_CUDA", "ViT built without generated PTX overlay"); return false;
#else
    CUmodule mod = NULL; CUfunction fn[VT_FN_COUNT];
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_VIT_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) { VT_ERR("ERR_CUDA", "cuModuleLoadDataEx(vit): %d", (int)r); return false; }
    for (int i = 0; i < VT_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, rt_vit_fn_names[i]);
        if (r != CUDA_SUCCESS) { st->cu.cuModuleUnload(mod); VT_ERR("ERR_CUDA", "missing %s", rt_vit_fn_names[i]); return false; }
    }
    typedef CUresult (*SetAttr)(CUfunction, int, int);
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    SetAttr set_attr = NULL; memcpy(&set_attr, &sym, sizeof(set_attr));
    if (!set_attr || set_attr(fn[VT_FN_ATTN_FWD_F32], 8, (int)VT_F32_ATTN_SMEM) != CUDA_SUCCESS ||
        set_attr(fn[VT_FN_ATTN_FWD_F32_R32], 8, (int)VT_F32_ATTN_SMEM) != CUDA_SUCCESS ||
        set_attr(fn[VT_FN_ATTN_FWD_F32_SPLIT], 8, (int)VT_F32_ATTN_SMEM) != CUDA_SUCCESS ||
        set_attr(fn[VT_FN_ATTN_BWD_F32], 8, (int)VT_F32_BWD_SMEM) != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(mod); VT_ERR("ERR_CUDA", "cuFuncSetAttribute(vit smem) failed"); return false;
    }
    memcpy(st->cu.vit_fn, fn, sizeof(fn)); st->cu.vit_mod = mod; return true;
#endif
}

static void rt_vit_gemm_free(RtState *st);
static void rt_cuda_vit_teardown(RtState *st) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.vit_mod) {
        if (st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(st->cu.vit_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->cu.vit_mod);
    }
    st->cu.vit_mod = NULL; memset(st->cu.vit_fn, 0, sizeof(st->cu.vit_fn));
}

static void rt_cuda_vit_chain_teardown(void *opaque) {
    RtState *st = opaque; st->cu.sampling_teardown = st->cu.vit_prior_teardown; st->cu.vit_prior_teardown = NULL;
    rt_cuda_vit_teardown(st); if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
}

static bool rt_vit_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                          unsigned smem, void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.vit_fn[fn], gx, gy, gz, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { rt_cgraph_mark_failed(st); VT_ERR("ERR_CUDA", "%s failed: %d", rt_vit_fn_names[fn], (int)r); return false; }
    st->cuda_launches++; return true;
}

static void rt_vit_pack_arg(const XfArg *x, RtVitSlotDesc *d) {
    memset(d, 0, sizeof(*d));
    if (!x || !x->present) return;
    d->ptr = (int64_t)(uint64_t)x->ptr; d->avail = x->avail; d->dt = (int64_t)x->dt;
    d->elem_sz = (int64_t)(uint64_t)rt_dtype_size(x->dt); d->present = 1; d->slot_id = d->ptr;
}

static bool rt_vit_load_args(RtState *st, char **toks, int first, int n, XfArg *a, RtVitSlotDesc *ds,
                             char *errcode, char *errbuf, size_t errsz) {
    for (int i = 0; i < n; ++i) {
        if (!rt_xf_arg(st, toks[first + i], &a[i], errcode, errbuf, errsz)) return false;
        rt_vit_pack_arg(&a[i], &ds[i]);
    }
    return true;
}

static bool rt_vit_plan(int64_t op, RtVitArgsDesc *ar, const RtVitSlotDesc *ds, int n, RtVitPlanDesc *pl,
                        const char *tag, char *errcode, char *errbuf, size_t errsz) {
    ar->op = op; memset(pl, 0, sizeof(*pl));
    int64_t rc = vit_as_plan_op((const uint8_t *)ar, (int64_t)sizeof(*ar), (const uint8_t *)ds,
                                (int64_t)((size_t)n * sizeof(RtVitSlotDesc)), (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (rc == -2) { VT_ERR("ERR_UNSUPPORTED", "%s: unsupported FP32 epilogue", tag); return false; }
    if (rc != 0) { VT_ERR("ERR_INVALID_ARG", "%s: invalid args, dtype, alignment or overlap", tag); return false; }
    return true;
}

static bool rt_vit_part_reduce(RtState *st, CUdeviceptr part, int nblk, int nq, int n, CUdeviceptr o0,
                               CUdeviceptr o1, CUdeviceptr o2, char *errcode, char *errbuf, size_t errsz) {
    void *rp[] = {&part, &nblk, &nq, &n, &o0, &o1, &o2};
    return rt_xf_launch_after_write(st, rt_vit_launch(st, VT_FN_PART_REDUCE, (unsigned)((n + 255) / 256), (unsigned)nq,
                                                      1u, 256u, 0u, rp, errcode, errbuf, errsz), true);
}

#define VT_MT_MAX 32
typedef struct {
    unsigned long long p[VT_MT_MAX], g[VT_MT_MAX], m[VT_MT_MAX], v[VT_MT_MAX], s[VT_MT_MAX];
    long long n[VT_MT_MAX];
    int first[VT_MT_MAX + 1];
    int count;
} VtAdamwList;

static bool rt_vit_adamw(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    int k = 0; double lr = 0, b1 = 0, b2 = 0, eps = 0, wd = 0; XfArg state;
    if (ntoks < 10 || !rt_xf_arg(st, toks[3], &state, errcode, errbuf, errsz) || !rt_xf_f64(toks[4], &lr) ||
        !rt_xf_f64(toks[5], &b1) || !rt_xf_f64(toks[6], &b2) || !rt_xf_f64(toks[7], &eps) || !rt_xf_f64(toks[8], &wd) ||
        !rt_xf_int(toks[9], 1, VT_MT_MAX, &k) || ntoks != 10 + 6 * k || !(lr >= 0 && lr < 1e3) ||
        !(b1 >= 0 && b1 < 1) || !(b2 >= 0 && b2 < 1) || !(eps > 0 && eps < 1) || !(wd >= 0 && wd < 1e3)) {
        VT_ERR("ERR_PARSE", "VIT_ADAMW: bad args"); return false;
    }
    VtAdamwList L; memset(&L, 0, sizeof(L)); L.count = k;
    RtVitSlotDesc ds[1 + VT_MT_MAX * 5]; uint8_t ns_out[400] = {0}, scratch[(1 + VT_MT_MAX * 5) * 16];
    rt_vit_pack_arg(&state, &ds[0]);
    for (int i = 0; i < k; ++i) {
        XfArg a[5]; int64_t n = 0;
        if (!rt_vit_load_args(st, toks, 10 + 6 * i, 5, a, &ds[1 + i * 5], errcode, errbuf, errsz) ||
            !rt_parse_i64(toks[15 + 6 * i], &n)) { VT_ERR("ERR_PARSE", "VIT_ADAMW: bad tensor %d", i); return false; }
        L.p[i] = a[0].ptr; L.g[i] = a[1].ptr; L.m[i] = a[2].ptr; L.v[i] = a[3].ptr; L.s[i] = rt_xf_p(&a[4]); L.n[i] = n;
        memcpy(ns_out + (size_t)i * 8u, &n, 8);
    }
    int64_t k64 = k; memcpy(ns_out + 392, &k64, 8);
    int64_t blocks = vit_as_adamw_validate((const uint8_t *)ds, (int64_t)((size_t)(1 + k * 5) * sizeof(RtVitSlotDesc)),
                                           ns_out, (int64_t)sizeof(ns_out), scratch, (int64_t)sizeof(scratch));
    if (blocks <= 0) { VT_ERR("ERR_INVALID_ARG", "VIT_ADAMW: invalid tensor, alignment, or overlap"); return false; }
    memcpy(L.first, ns_out + 256, (size_t)(k + 1) * sizeof(int));
    float decay = (float)(1.0 - lr * wd), omb1 = (float)(1.0 - b1), fb2 = (float)b2, omb2 = (float)(1.0 - b2), feps = (float)eps;
    CUdeviceptr ps = state.ptr; void *params[] = {&L, &ps, &decay, &omb1, &fb2, &omb2, &feps};
    return rt_vit_launch(st, VT_FN_ADAMW_MT, (unsigned)blocks, 1u, 1u, 256u, 0u, params, errcode, errbuf, errsz);
}

/* ----------------------------- VIT_GEMM cuBLASLt cache & autotuner ----------------------------- */
#define VT_GEMM_CACHE 512
#define VT_GEMM_HCAP 1024
#define VT_GEMM_CANDS 48
typedef struct {
    int m, n, k, ta, tb, ep, dt, out_dt; int64_t ws;
    RtLtOp op; RtLtLayout first, second, out; RtLtAlgo algo; size_t algo_ws;
    float ms; uint64_t stamp; bool used;
} VtGemmEntry;
typedef struct {
    int32_t head, tail, free_head, inited;
    int32_t prev[VT_GEMM_CACHE], next[VT_GEMM_CACHE], hslot[VT_GEMM_CACHE], htab[VT_GEMM_HCAP];
} RtVitCacheIdx;
_Static_assert(sizeof(RtVitCacheIdx) == 10256 && offsetof(RtVitCacheIdx, prev) == 16 &&
               offsetof(RtVitCacheIdx, next) == 2064 && offsetof(RtVitCacheIdx, hslot) == 4112 &&
               offsetof(RtVitCacheIdx, htab) == 6160, "RtVitCacheIdx layout must match rt_vit_leaves.aln");
typedef struct {
    VtGemmEntry e[VT_GEMM_CACHE];
    RtVitGemmKeyDesc keys[VT_GEMM_CACHE];
    RtVitCacheIdx cache_idx;
    RtLtPreference pref; int64_t pref_ws; uint64_t clock;
} VtGemmCache;

static void rt_vit_destroy_entry(struct RtCublasLt *lt, VtGemmEntry *e) {
    if (!lt || !e) return;
    if (e->out) lt->layout_destroy(e->out);
    if (e->second) lt->layout_destroy(e->second);
    if (e->first) lt->layout_destroy(e->first);
    if (e->op) lt->op_destroy(e->op);
}

static void rt_vit_gemm_free(RtState *st) {
    VtGemmCache *c = (VtGemmCache *)st->cu.vit_gemm;
    if (!c) return;
    struct RtCublasLt *lt = st->cublaslt;
    for (int i = 0; i < VT_GEMM_CACHE && lt; ++i) if (c->e[i].used) rt_vit_destroy_entry(lt, &c->e[i]);
    if (lt && c->pref) lt->pref_destroy(c->pref);
    free(c); st->cu.vit_gemm = NULL;
}

static cublasStatus_t rt_vit_gemm_desc(struct RtCublasLt *lt, VtGemmEntry *e, CUdeviceptr bias, CUdeviceptr aux) {
    cudaDataType_t dt = e->dt == DT_F32 ? CUDA_R_32F : CUDA_R_16BF, odt = e->out_dt == DT_F32 ? CUDA_R_32F : CUDA_R_16BF;
    int32_t tf = e->tb ? CUBLAS_OP_T : CUBLAS_OP_N, ts = e->ta ? CUBLAS_OP_T : CUBLAS_OP_N;
    uint32_t epi = (uint32_t)e->ep; int64_t aux_ld = e->n;
    cublasStatus_t s = lt->op_create(&e->op, CUBLAS_COMPUTE_32F, CUDA_R_32F);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(e->op, RT_LT_DESC_TRANSA, &tf, sizeof(tf));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(e->op, RT_LT_DESC_TRANSB, &ts, sizeof(ts));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(e->op, RT_LT_DESC_EPILOGUE, &epi, sizeof(epi));
    if (s == CUBLAS_STATUS_SUCCESS && bias) s = lt->op_set(e->op, RT_LT_DESC_BIAS_POINTER, &bias, sizeof(bias));
    if (s == CUBLAS_STATUS_SUCCESS && aux) {
        s = lt->op_set(e->op, RT_LT_DESC_AUX_POINTER, &aux, sizeof(aux));
        if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(e->op, RT_LT_DESC_AUX_LD, &aux_ld, sizeof(aux_ld));
    }
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&e->first, dt, e->tb ? e->k : e->n, e->tb ? e->n : e->k, e->tb ? e->k : e->n);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&e->second, dt, e->ta ? e->m : e->k, e->ta ? e->k : e->m, e->ta ? e->m : e->k);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&e->out, odt, e->n, e->m, e->n);
    return s;
}

static cublasStatus_t rt_vit_gemm_bind(struct RtCublasLt *lt, VtGemmEntry *e, CUdeviceptr bias, CUdeviceptr aux) {
    cublasStatus_t s = CUBLAS_STATUS_SUCCESS;
    if (bias) s = lt->op_set(e->op, RT_LT_DESC_BIAS_POINTER, &bias, sizeof(bias));
    if (s == CUBLAS_STATUS_SUCCESS && aux) s = lt->op_set(e->op, RT_LT_DESC_AUX_POINTER, &aux, sizeof(aux));
    return s;
}

static cublasStatus_t rt_vit_gemm_run(RtState *st, VtGemmEntry *e, const RtLtAlgo *algo, size_t algo_ws,
                                      CUdeviceptr a, CUdeviceptr b, CUdeviceptr d, CUdeviceptr ws) {
    struct RtCublasLt *lt = st->cublaslt; const float alpha = 1.0f, beta = 0.0f;
    return lt->matmul(lt->handle, e->op, &alpha, (const void *)(uintptr_t)b, e->first, (const void *)(uintptr_t)a,
                      e->second, &beta, (const void *)(uintptr_t)d, e->out, (void *)(uintptr_t)d, e->out, algo,
                      algo_ws ? (void *)(uintptr_t)ws : NULL, algo_ws, st->cu.stream);
}

static float rt_vit_event_ms(RtState *st, CUevent ev0, CUevent ev1) {
    float ms = 0.f;
    if (st->cu.cuEventRecord(ev1, st->cu.stream) != CUDA_SUCCESS || st->cu.cuEventSynchronize(ev1) != CUDA_SUCCESS ||
        st->cu.cuEventElapsedTime(&ms, ev0, ev1) != CUDA_SUCCESS) return INFINITY;
    return ms;
}

static int64_t (*rt_vit_clock_fn)(void) = NULL;
static int64_t rt_vit_now_ns(void) {
    if (rt_vit_clock_fn) return rt_vit_clock_fn();
    struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec;
}

static float rt_vit_gemm_time(RtState *st, VtGemmEntry *e, const RtLtAlgo *algo, size_t algo_ws, CUdeviceptr a,
                              CUdeviceptr b, CUdeviceptr d, CUdeviceptr ws, CUevent ev0, CUevent ev1, int reps,
                              float bail_ms, int64_t deadline, bool *timed_out) {
    if (timed_out) *timed_out = false;
    if (deadline > 0 && rt_vit_now_ns() >= deadline) { if (timed_out) *timed_out = true; return INFINITY; }
    if (rt_vit_gemm_run(st, e, algo, algo_ws, a, b, d, ws) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    if (bail_ms > 0.f) {
        if (st->cu.cuEventRecord(ev0, st->cu.stream) != CUDA_SUCCESS) return INFINITY;
        if (deadline > 0 && rt_vit_now_ns() >= deadline) { if (timed_out) *timed_out = true; return INFINITY; }
        if (rt_vit_gemm_run(st, e, algo, algo_ws, a, b, d, ws) != CUBLAS_STATUS_SUCCESS) return INFINITY;
        float wms = rt_vit_event_ms(st, ev0, ev1);
        if (deadline > 0 && rt_vit_now_ns() >= deadline) { if (timed_out) *timed_out = true; return INFINITY; }
        if (!(wms <= bail_ms)) return INFINITY;
    } else {
        if (deadline > 0 && rt_vit_now_ns() >= deadline) { if (timed_out) *timed_out = true; return INFINITY; }
        if (rt_vit_gemm_run(st, e, algo, algo_ws, a, b, d, ws) != CUBLAS_STATUS_SUCCESS) return INFINITY;
    }
    bool ok = st->cu.cuEventRecord(ev0, st->cu.stream) == CUDA_SUCCESS;
    for (int r = 0; r < reps && ok; ++r) {
        if (deadline > 0 && rt_vit_now_ns() >= deadline) { if (timed_out) *timed_out = true; return INFINITY; }
        ok = rt_vit_gemm_run(st, e, algo, algo_ws, a, b, d, ws) == CUBLAS_STATUS_SUCCESS;
    }
    if (!ok) return INFINITY;
    float tms = rt_vit_event_ms(st, ev0, ev1);
    return isfinite(tms) ? tms / (float)reps : INFINITY;
}

#define VT_GEMM_SWEEP_MAX 1024
#define VT_GEMM_SWEEP_KEEP 6
#define VT_GEMM_SWEEP_BAIL 1.35f
#define VT_GEMM_SWEEP_MS_DEFAULT 1000L

static void rt_vit_retime_finalists(RtState *st, VtGemmEntry *e, const RtLtAlgo *keep, const size_t *keep_ws,
                                    const float *keep_ms, int nkeep, CUdeviceptr a, CUdeviceptr b, CUdeviceptr d,
                                    CUdeviceptr ws, CUevent ev0, CUevent ev1, int64_t deadline, float *best) {
    bool any_retimed = false, incumbent_valid = isfinite(*best), failed[VT_GEMM_SWEEP_KEEP] = {0};
    float best_rt_ms = INFINITY; RtLtAlgo best_rt_algo; size_t best_rt_ws = 0; memset(&best_rt_algo, 0, sizeof(best_rt_algo));
    for (int q = 0; q < nkeep; ++q) {
        if (deadline > 0 && rt_vit_now_ns() >= deadline) break;
        bool timed_out = false;
        float ms = rt_vit_gemm_time(st, e, &keep[q], keep_ws[q], a, b, d, ws, ev0, ev1, 7, 0.f, deadline, &timed_out);
        if (timed_out) break;
        if (!isfinite(ms)) {
            if (q < VT_GEMM_SWEEP_KEEP) failed[q] = true;
            if (incumbent_valid && memcmp(&keep[q], &e->algo, sizeof(RtLtAlgo)) == 0) {
                if (isfinite(best_rt_ms)) { *best = best_rt_ms; e->algo = best_rt_algo; e->algo_ws = best_rt_ws; }
                else { *best = INFINITY; incumbent_valid = false; memset(&e->algo, 0, sizeof(e->algo)); e->algo_ws = 0; }
            }
            continue;
        }
        any_retimed = true;
        if (ms < best_rt_ms) { best_rt_ms = ms; best_rt_algo = keep[q]; best_rt_ws = keep_ws[q]; }
        if (ms < *best) { *best = ms; e->algo = keep[q]; e->algo_ws = keep_ws[q]; incumbent_valid = true; }
        if (deadline > 0 && rt_vit_now_ns() >= deadline) break;
    }
    if (!any_retimed) {
        for (int q = 0; q < nkeep; ++q) {
            bool is_f = (q < VT_GEMM_SWEEP_KEEP && failed[q]);
            for (int f = 0; !is_f && f < nkeep && f < VT_GEMM_SWEEP_KEEP; ++f)
                if (failed[f] && memcmp(&keep[q], &keep[f], sizeof(RtLtAlgo)) == 0) is_f = true;
            if (!is_f && isfinite(keep_ms[q]) && keep_ms[q] < *best) { *best = keep_ms[q]; e->algo = keep[q]; e->algo_ws = keep_ws[q]; }
        }
    }
}

typedef cublasStatus_t (*VtLtAlgoIdsFn)(RtLtHandle, int, int, int, int, int, int, int, int *, int *);
typedef cublasStatus_t (*VtLtAlgoInitFn)(RtLtHandle, int, int, int, int, int, int, int, RtLtAlgo *);
typedef cublasStatus_t (*VtLtAlgoCapFn)(const RtLtAlgo *, int, void *, size_t, size_t *);

static int32_t rt_vit_algo_splitk(const struct RtCublasLt *lt, const RtLtAlgo *algo, uint32_t *red_out) {
    if (!lt || !lt->algo_cfg_get) return -1;
    int32_t sk = 0; size_t sz = 0;
    if (lt->algo_cfg_get(algo, RT_LT_ALGO_SPLITK_NUM, &sk, sizeof(sk), &sz) != CUBLAS_STATUS_SUCCESS || sz != sizeof(sk)) return -1;
    if (red_out) {
        uint32_t red = 0; sz = 0;
        if (lt->algo_cfg_get(algo, RT_LT_ALGO_REDUCTION_SCHEME, &red, sizeof(red), &sz) != CUBLAS_STATUS_SUCCESS || sz != sizeof(red)) return -1;
        *red_out = red;
    }
    return sk;
}

static bool rt_vit_bf16_bad_splitk(const struct RtCublasLt *lt, const RtLtAlgo *algo, RtDtype out_dt) {
    if (out_dt != DT_BF16) return false;
    int32_t sk = 0; uint32_t red = 0; size_t sz = 0;
    bool sk_ok = lt && lt->algo_cfg_get &&
                 lt->algo_cfg_get(algo, RT_LT_ALGO_SPLITK_NUM, &sk, sizeof(sk), &sz) == CUBLAS_STATUS_SUCCESS && sz == sizeof(sk);
    bool red_ok = sk_ok && sk > 1 &&
                  lt->algo_cfg_get(algo, RT_LT_ALGO_REDUCTION_SCHEME, &red, sizeof(red), &sz) == CUBLAS_STATUS_SUCCESS && sz == sizeof(red);
    return vit_as_bf16_splitk_bad((int64_t)out_dt, sk_ok ? 1 : 0, (int64_t)sk, red_ok ? 1 : 0, (int64_t)red) != 0;
}

static bool rt_vit_force_splitk_test(const VtGemmEntry *e) {
    const char *env = getenv("ALIEN_ML_VIT_FORCE_SPLITK_TEST");
    return env && env[0] == '1' && e->out_dt == DT_BF16 && e->k >= 2048;
}

static void rt_vit_gemm_sweep(RtState *st, VtGemmEntry *e, CUdeviceptr a, CUdeviceptr b, CUdeviceptr d,
                              CUdeviceptr ws, CUevent ev0, CUevent ev1, float *best, bool force_sk) {
    struct RtCublasLt *lt = st->cublaslt; const char *env = getenv("ALIEN_ML_VIT_GEMM_SWEEP");
    if ((e->dt != DT_F32 && e->dt != DT_BF16) || (env && env[0] == '0') || !lt->lib || !lt->algo_check || !lt->algo_cfg_set) return;
    VtLtAlgoIdsFn get_ids = (VtLtAlgoIdsFn)dlsym(lt->lib, "cublasLtMatmulAlgoGetIds");
    VtLtAlgoInitFn init = (VtLtAlgoInitFn)dlsym(lt->lib, "cublasLtMatmulAlgoInit");
    VtLtAlgoCapFn cap = (VtLtAlgoCapFn)dlsym(lt->lib, "cublasLtMatmulAlgoCapGetAttribute");
    if (!get_ids || !init || !cap) return;
    const char *benv = getenv("ALIEN_ML_VIT_GEMM_SWEEP_MS");
    long budget_ms = benv && benv[0] ? strtol(benv, NULL, 10) : VT_GEMM_SWEEP_MS_DEFAULT;
    if (budget_ms <= 0) budget_ms = VT_GEMM_SWEEP_MS_DEFAULT;
    if (budget_ms > 3600000L) budget_ms = 3600000L;
    const int64_t deadline = rt_vit_now_ns() + (int64_t)budget_ms * 1000000LL;
    const int64_t screen_deadline = deadline - (budget_ms >= 750 ? 150000000LL : (int64_t)budget_ms * 200000LL);
    enum { COMPUTE_32F = 68, R_32F = 0, R_16BF = 14, CAP_SPLITK = 0, CAP_RED = 1, CAP_SWZ = 2, CAP_TILES = 6,
           CAP_STAGES = 13, CFG_TILE = 1, CFG_SPLITK = 2, CFG_RED = 3, CFG_SWZ = 4, CFG_STAGES = 6 };
    const int adt = e->dt == DT_F32 ? R_32F : R_16BF, odt = e->out_dt == DT_F32 ? R_32F : R_16BF;
    int ids[128], nids = 0;
    if (get_ids(lt->handle, COMPUTE_32F, R_32F, adt, adt, odt, odt, 128, ids, &nids) != CUBLAS_STATUS_SUCCESS) return;
    if (nids > 128) nids = 128;
    RtLtAlgo keep[VT_GEMM_SWEEP_KEEP]; size_t keep_ws[VT_GEMM_SWEEP_KEEP]; float keep_ms[VT_GEMM_SWEEP_KEEP];
    int nkeep = 0, tried = 0; bool stop = false; float sbest = *best;
    static const int splits[] = {1, 2, 3, 4, 5, 6, 8, 9};
    for (int ii = 0; ii < nids && !stop; ++ii) {
        RtLtAlgo base; if (init(lt->handle, COMPUTE_32F, R_32F, adt, adt, odt, odt, ids[ii], &base) != CUBLAS_STATUS_SUCCESS) continue;
        int tiles[64], stages[64], splitk = 0, swz = 0, ntile = 0, nst = 0; uint32_t red_mask = 0; size_t sz = 0;
        if (cap(&base, CAP_TILES, tiles, sizeof(tiles), &sz) == CUBLAS_STATUS_SUCCESS) ntile = (int)(sz / sizeof(int));
        if (cap(&base, CAP_STAGES, stages, sizeof(stages), &sz) == CUBLAS_STATUS_SUCCESS) nst = (int)(sz / sizeof(int));
        if (ntile > 64) ntile = 64;
        if (nst > 64) nst = 64;
        if (ntile <= 0) { tiles[0] = 0; ntile = 1; }
        if (nst <= 0) { stages[0] = 0; nst = 1; }
        (void)cap(&base, CAP_SPLITK, &splitk, sizeof(splitk), &sz); (void)cap(&base, CAP_SWZ, &swz, sizeof(swz), &sz); (void)cap(&base, CAP_RED, &red_mask, sizeof(red_mask), &sz);
        for (int ti = ntile - 1; ti >= 0 && !stop; --ti)
            for (int g = 0; g < nst && !stop; ++g)
                for (int si = 0; si < 8 && !stop; ++si)
                    for (int sw = 0; sw <= (swz ? 1 : 0) && !stop; ++sw)
                        for (uint32_t red = 1; red <= 2 && !stop; ++red) {
                            if (tried >= VT_GEMM_SWEEP_MAX || rt_vit_now_ns() > screen_deadline) { stop = true; break; }
                            int sk = splits[si];
                            if ((force_sk && sk <= 1) || (sk > 1 && (!splitk || !(red_mask & red))) ||
                                (sk > 1 && e->out_dt == DT_BF16 && red != (uint32_t)RT_LT_RED_COMPUTE_TYPE) || (sk == 1 && red != 1)) continue;
                            uint32_t r2 = sk > 1 ? red : 0u; RtLtAlgo cfg = base; RtLtHeuristic chk; memset(&chk, 0, sizeof(chk));
                            if (lt->algo_cfg_set(&cfg, CFG_TILE, &tiles[ti], sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                                lt->algo_cfg_set(&cfg, CFG_STAGES, &stages[g], sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                                lt->algo_cfg_set(&cfg, CFG_SPLITK, &sk, sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                                lt->algo_cfg_set(&cfg, CFG_SWZ, &sw, sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                                lt->algo_cfg_set(&cfg, CFG_RED, &r2, sizeof(r2)) != CUBLAS_STATUS_SUCCESS) continue;
                            if (rt_vit_now_ns() > screen_deadline) { stop = true; break; }
                            if (lt->algo_check(lt->handle, e->op, e->first, e->second, e->out, e->out, &cfg, &chk) != CUBLAS_STATUS_SUCCESS ||
                                chk.state != CUBLAS_STATUS_SUCCESS || (int64_t)chk.workspace_size > e->ws) continue;
                            if (rt_vit_now_ns() >= screen_deadline) { stop = true; break; }
                            ++tried; bool screen_to = false;
                            float ms = rt_vit_gemm_time(st, e, &cfg, chk.workspace_size, a, b, d, ws, ev0, ev1, 3, VT_GEMM_SWEEP_BAIL * sbest, screen_deadline, &screen_to);
                            if (screen_to) { stop = true; break; }
                            if (!isfinite(ms)) continue;
                            if (ms < sbest) sbest = ms;
                            int at = nkeep < VT_GEMM_SWEEP_KEEP ? nkeep++ : -1;
                            if (at < 0) {
                                int worst = 0; for (int q = 1; q < nkeep; ++q) if (keep_ms[q] > keep_ms[worst]) worst = q;
                                if (ms >= keep_ms[worst]) continue;
                                at = worst;
                            }
                            keep[at] = cfg; keep_ws[at] = chk.workspace_size; keep_ms[at] = ms;
                        }
    }
    for (int i = 0; i < nkeep; ++i)
        for (int j = i + 1; j < nkeep; ++j)
            if (keep_ms[j] < keep_ms[i]) {
                RtLtAlgo ta = keep[i]; keep[i] = keep[j]; keep[j] = ta;
                size_t tw = keep_ws[i]; keep_ws[i] = keep_ws[j]; keep_ws[j] = tw;
                float tm = keep_ms[i]; keep_ms[i] = keep_ms[j]; keep_ms[j] = tm;
            }
    rt_vit_retime_finalists(st, e, keep, keep_ws, keep_ms, nkeep, a, b, d, ws, ev0, ev1, deadline, best);
}

static bool rt_vit_gemm_tune(RtState *st, VtGemmCache *c, VtGemmEntry *e, CUdeviceptr a, CUdeviceptr b,
                             CUdeviceptr d, CUdeviceptr ws, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt; RtLtHeuristic cand[VT_GEMM_CANDS]; int count = 0;
    cublasStatus_t s = lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out, c->pref, VT_GEMM_CANDS, cand, &count);
    CUevent ev0 = NULL, ev1 = NULL;
    if (!st->cu.cuEventCreate || !st->cu.cuEventRecord || !st->cu.cuEventSynchronize || !st->cu.cuEventElapsedTime || !st->cu.cuEventDestroy_v2) {
        VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: CUDA events unavailable"); return false;
    }
    if (s != CUBLAS_STATUS_SUCCESS || count <= 0 || st->cu.cuEventCreate(&ev0, 0) != CUDA_SUCCESS || st->cu.cuEventCreate(&ev1, 0) != CUDA_SUCCESS) {
        if (ev0) st->cu.cuEventDestroy_v2(ev0);
        VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: no cuBLASLt heuristic for %dx%dx%d", e->m, e->n, e->k); return false;
    }
    const bool force_sk = rt_vit_force_splitk_test(e);
    for (int i = 0; i < count; ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || (int64_t)cand[i].workspace_size > e->ws ||
            rt_vit_bf16_bad_splitk(lt, &cand[i].algo, e->out_dt) || (force_sk && rt_vit_algo_splitk(lt, &cand[i].algo, NULL) < 2)) continue;
        for (int r = 0; r < 12; ++r) (void)rt_vit_gemm_run(st, e, &cand[i].algo, cand[i].workspace_size, a, b, d, ws);
        (void)st->cu.cuStreamSynchronize(st->cu.stream); break;
    }
    float best = INFINITY;
    for (int i = 0; i < count; ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || (int64_t)cand[i].workspace_size > e->ws ||
            rt_vit_bf16_bad_splitk(lt, &cand[i].algo, e->out_dt) || (force_sk && rt_vit_algo_splitk(lt, &cand[i].algo, NULL) < 2)) continue;
        float ms = rt_vit_gemm_time(st, e, &cand[i].algo, cand[i].workspace_size, a, b, d, ws, ev0, ev1, 7, 0.f, 0, NULL);
        if (ms < best) { best = ms; e->algo = cand[i].algo; e->algo_ws = cand[i].workspace_size; }
    }
    if (isfinite(best) || force_sk) rt_vit_gemm_sweep(st, e, a, b, d, ws, ev0, ev1, &best, force_sk);
    st->cu.cuEventDestroy_v2(ev0); st->cu.cuEventDestroy_v2(ev1);
    if (!isfinite(best)) { VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: no runnable candidate"); return false; }
    if (force_sk) {
        uint32_t red = 0; int32_t sk = rt_vit_algo_splitk(lt, &e->algo, &red);
        if (sk < 2 || red != (uint32_t)RT_LT_RED_COMPUTE_TYPE) { VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: forced split-K proof failed"); return false; }
        fprintf(stderr, "[VIT_SPLITK_PROOF] M=%d N=%d K=%d splitK=%d red=%u\n", e->m, e->n, e->k, sk, red); fflush(stderr);
    }
    e->ms = best; return true;
}

static VtGemmEntry *rt_vit_gemm_entry(RtState *st, VtGemmEntry key, CUdeviceptr pa, CUdeviceptr pb, CUdeviceptr pd,
                                      CUdeviceptr pbias, CUdeviceptr paux, CUdeviceptr pws,
                                      char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!st->cu.vit_gemm && st->cu.is_capturing) { VT_ERR("ERR_CAPTURE", "VIT_GEMM cold during capture"); return NULL; }
    if (!st->cu.vit_gemm) {
        VtGemmCache *c = (VtGemmCache *)calloc(1, sizeof(VtGemmCache));
        if (!c || lt->pref_create(&c->pref) != CUBLAS_STATUS_SUCCESS) { free(c); VT_ERR("ERR_OOM", "VIT_GEMM cache alloc"); return NULL; }
        st->cu.vit_gemm = c;
    }
    VtGemmCache *c = (VtGemmCache *)st->cu.vit_gemm; c->clock++;
    RtVitGemmKeyDesc kd = {1, (int64_t)c->clock, key.m, key.n, key.k, key.ta, key.tb, key.ep, key.dt, key.out_dt, key.ws};
    int slot = (int)vit_as_gemm_cache_lookup((const uint8_t *)c->keys, (int64_t)sizeof(c->keys),
                                             (uint8_t *)&c->cache_idx, (int64_t)sizeof(c->cache_idx),
                                             (const uint8_t *)&kd, (int64_t)sizeof(kd));
    if (slot >= 0) {
        VtGemmEntry *e = &c->e[slot]; e->stamp = c->clock; c->keys[slot].stamp = (int64_t)c->clock;
        if (rt_vit_gemm_bind(lt, e, pbias, paux) != CUBLAS_STATUS_SUCCESS) { VT_ERR("ERR_CUDA", "VIT_GEMM bind failed"); return NULL; }
        return e;
    }
    if (st->cu.is_capturing) { VT_ERR("ERR_CAPTURE", "VIT_GEMM cold during capture"); return NULL; }
    if (c->pref_ws != key.ws) { uint64_t w = (uint64_t)key.ws; (void)lt->pref_set(c->pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &w, sizeof(w)); c->pref_ws = key.ws; }
    uint32_t red = (key.out_dt == DT_BF16) ? (uint32_t)RT_LT_RED_COMPUTE_TYPE : (uint32_t)RT_LT_RED_ALL;
    (void)lt->pref_set(c->pref, RT_LT_PREF_REDUCTION_SCHEME_MASK, &red, sizeof(red));
    VtGemmEntry tmp = key;
    if (rt_vit_gemm_desc(lt, &tmp, pbias, paux) != CUBLAS_STATUS_SUCCESS || !rt_vit_gemm_tune(st, c, &tmp, pa, pb, pd, pws, errcode, errbuf, errsz)) {
        rt_vit_destroy_entry(lt, &tmp);
        if (!errcode[0]) VT_ERR("ERR_CUDA", "VIT_GEMM descriptor setup failed");
        return NULL;
    }
    int64_t ins = vit_as_gemm_cache_insert((uint8_t *)c->keys, (int64_t)sizeof(c->keys),
                                           (uint8_t *)&c->cache_idx, (int64_t)sizeof(c->cache_idx),
                                           (const uint8_t *)&kd, (int64_t)sizeof(kd));
    if (ins < 0) { rt_vit_destroy_entry(lt, &tmp); VT_ERR("ERR_INTERNAL", "VIT_GEMM cache insert failed"); return NULL; }
    slot = (int)(ins & 0xFFFFFFFFLL);
    if ((ins >> 32) && c->e[slot].used) rt_vit_destroy_entry(lt, &c->e[slot]);
    tmp.used = true; tmp.stamp = c->clock; c->e[slot] = tmp; return &c->e[slot];
}

static bool rt_vit_gemm(RtState *st, char **toks, int ntoks, char *errcode, char *errbuf, size_t errsz) {
    XfArg a[6]; RtVitSlotDesc ds[6]; RtVitArgsDesc ar = {0}; RtVitPlanDesc pl;
    int m = 0, n = 0, k = 0, ta = 0, tb = 0;
    int ep = ntoks == 15 ? (int)vit_as_epilogue_id((const uint8_t *)toks[14], (int64_t)strlen(toks[14])) : 0;
    if (ntoks != 15 || !ep || !rt_vit_load_args(st, toks, 3, 6, a, ds, errcode, errbuf, errsz) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &m) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &n) ||
        !rt_xf_int(toks[11], 1, XF_MAX_DIM, &k) || !rt_xf_int(toks[12], 0, 1, &ta) || !rt_xf_int(toks[13], 0, 1, &tb) || (n & 7)) {
        VT_ERR("ERR_PARSE", "VIT_GEMM: bad args"); return false;
    }
    if (a[0].present && a[0].dt == DT_F32 && (ep == RT_LT_GELU_BIAS || ep == RT_LT_GELU_AUX_BIAS || ep == RT_LT_DGELU_BGRAD)) {
        VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: FP32 GELU/dGELU epilogues disallowed"); return false;
    }
    char lt_err[256] = {0};
    if (!st->cublaslt && !st->cu.is_capturing) (void)rt_cublaslt_init(st, lt_err, sizeof(lt_err));
    if (!st->cublaslt || !st->cublaslt->handle) {
        if (st->cu.is_capturing) VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: cuBLASLt unavailable (initialize it outside CUDA Graph capture)");
        else VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: cuBLASLt unavailable%s%s", lt_err[0] ? ": " : "", lt_err);
        return false;
    }
    ar.d[0] = m; ar.d[1] = n; ar.d[2] = k; ar.d[3] = ta; ar.d[4] = tb; ar.d[5] = ep;
    if (!rt_vit_plan(9, &ar, ds, 6, &pl, "VIT_GEMM", errcode, errbuf, errsz)) return false;
    VtGemmEntry key; memset(&key, 0, sizeof(key));
    key.m = m; key.n = n; key.k = k; key.ta = ta; key.tb = tb; key.ep = ep;
    key.dt = (int)a[0].dt; key.out_dt = (int)a[2].dt; key.ws = pl.aux0;
    VtGemmEntry *e = rt_vit_gemm_entry(st, key, a[0].ptr, a[1].ptr, a[2].ptr, rt_xf_p(&a[3]), rt_xf_p(&a[4]), a[5].ptr, errcode, errbuf, errsz);
    if (!e) return false;
    if (rt_vit_gemm_run(st, e, &e->algo, e->algo_ws, a[0].ptr, a[1].ptr, a[2].ptr, a[5].ptr) != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st); VT_ERR("ERR_CUDA", "VIT_GEMM matmul failed"); return false;
    }
    st->cublas_calls++; return true;
}

/* ----------------------------- unified ViT kernel dispatch ----------------------------- */

static int rt_cuda_vit_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "VIT_", 4) != 0) return 0;
    if (!rt_vit_load(st, errcode, errbuf, errsz)) return -1;
    XfArg a[11]; RtVitSlotDesc ds[11]; RtVitArgsDesc ar = {0}; RtVitPlanDesc pl; CUdeviceptr p[11];
    int m = 0, n = 0, ld = 0, emb = 0; double eps = 0.0; bool ok = false;
    if (strcmp(verb, "VIT_PREPARE") == 0) { ok = ntoks == 3; if (!ok) VT_ERR("ERR_PARSE", "VIT_PREPARE"); }
    else if (strcmp(verb, "VIT_ADAMW") == 0) ok = rt_vit_adamw(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_GEMM") == 0) ok = rt_vit_gemm(st, toks, ntoks, errcode, errbuf, errsz);
    else if (strcmp(verb, "VIT_PATCHIFY") == 0) {
        if (ntoks == 6 && rt_vit_load_args(st, toks, 3, 2, a, ds, errcode, errbuf, errsz) && rt_xf_int(toks[5], 1, 65536, &m)) {
            ar.d[0] = m; if (rt_vit_plan(1, &ar, ds, 2, &pl, verb, errcode, errbuf, errsz)) {
                p[0] = a[0].ptr; p[1] = a[1].ptr; void *pr[] = {&p[0], &p[1], &m};
                ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 1u, 256u, 0u, pr, errcode, errbuf, errsz);
            }
        } else VT_ERR("ERR_PARSE", "VIT_PATCHIFY img out B");
    } else if (strcmp(verb, "VIT_LN") == 0) {
        if (ntoks == 16 && rt_vit_load_args(st, toks, 3, 10, a, ds, errcode, errbuf, errsz) &&
            rt_xf_int(toks[13], 1, XF_MAX_DIM / VT_HID, &m) && rt_xf_f64(toks[14], &eps) && eps > 0.0 && eps < 1.0 && rt_xf_int(toks[15], 0, 1, &emb)) {
            ar.d[0] = m; ar.d[1] = emb; if (rt_vit_plan(2, &ar, ds, 10, &pl, verb, errcode, errbuf, errsz)) {
                for (int i = 0; i < 10; ++i) p[i] = rt_xf_p(&a[i]);
                float fe = (float)eps; void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9], &m, &fe};
                ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 1u, 256u, 0u, pr, errcode, errbuf, errsz);
            }
        } else VT_ERR("ERR_PARSE", "VIT_LN");
    } else if (strcmp(verb, "VIT_ATTN_FWD") == 0) {
        memset(a, 0, sizeof(a)); memset(ds, 0, sizeof(ds));
        if ((ntoks == 7 || ntoks == 8) && rt_vit_load_args(st, toks, 3, 3, a, ds, errcode, errbuf, errsz) &&
            rt_xf_int(toks[6], 1, 65535, &m) && (ntoks == 7 || rt_vit_load_args(st, toks, 7, 1, &a[3], &ds[3], errcode, errbuf, errsz))) {
            ar.d[0] = m; if (rt_vit_plan(3, &ar, ds, 4, &pl, verb, errcode, errbuf, errsz)) {
                for (int i = 0; i < 4; ++i) p[i] = rt_xf_p(&a[i]);
                float sc = a[0].dt == DT_BF16 ? (float)(0.125 * 1.4426950408889634) : 0.125f;
                void *pr[] = {&p[0], &p[1], &p[2], &sc}, *sp[] = {&p[0], &p[1], &p[2], &sc, &p[3]}, *cp[] = {&p[3], &p[1], &p[2], &m};
                ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.gz, (unsigned)pl.bx,
                                   (unsigned)pl.smem, pl.fn_idx2 >= 0 ? sp : pr, errcode, errbuf, errsz);
                if (ok && pl.fn_idx2 >= 0)
                    ok = rt_xf_launch_after_write(st, rt_vit_launch(st, (int)pl.fn_idx2, (unsigned)pl.gx2, 1u, 1u, (unsigned)pl.bx2, 0u, cp, errcode, errbuf, errsz), true);
            }
        } else VT_ERR("ERR_PARSE", "VIT_ATTN_FWD");
    } else if (strcmp(verb, "VIT_TRANSPOSE") == 0) {
        if (ntoks == 7 && rt_vit_load_args(st, toks, 3, 2, a, ds, errcode, errbuf, errsz) &&
            rt_xf_int(toks[5], 1, 65535 * 32, &m) && rt_xf_int(toks[6], 1, 1 << 24, &n)) {
            ar.d[0] = m; ar.d[1] = n; if (rt_vit_plan(4, &ar, ds, 2, &pl, verb, errcode, errbuf, errsz)) {
                p[0] = a[0].ptr; p[1] = a[1].ptr; void *pr[] = {&p[0], &p[1], &m, &n};
                ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 256u, 0u, pr, errcode, errbuf, errsz);
            }
        } else VT_ERR("ERR_PARSE", "VIT_TRANSPOSE");
    } else if (strcmp(verb, "VIT_ATTN_BWD") == 0) {
        if (ntoks == 10 && rt_vit_load_args(st, toks, 3, 6, a, ds, errcode, errbuf, errsz) && rt_xf_int(toks[9], 1, 65535, &m)) {
            ar.d[0] = m; if (rt_vit_plan(5, &ar, ds, 6, &pl, verb, errcode, errbuf, errsz)) {
                for (int i = 0; i < 6; ++i) p[i] = a[i].ptr;
                bool bf = a[0].dt == DT_BF16; CUdeviceptr delta = p[5] + (CUdeviceptr)pl.aux0;
                int rows = m * VT_HEADS * VT_TOK, mi = m * VT_TOK;
                float sl2 = (float)(0.125 * 1.4426950408889634), sc = 0.125f;
                void *dp[] = {&p[1], &p[2], &delta, &rows}, *fp[] = {&p[5], &p[4], &mi, &sc};
                void *bp32[] = {&p[0], &p[2], &p[3], &delta, &p[4], &p[5], &sc}, *bp16[] = {&p[0], &p[2], &p[3], &delta, &p[4], &p[5], &sl2, &sc};
                ok = rt_vit_launch(st, bf ? VT_FN_DELTA_BF16 : VT_FN_DELTA_F32, (unsigned)((rows + 7) / 8), 1u, 1u, 256u, 0u, dp, errcode, errbuf, errsz);
                if (ok && bf) { XfArg av = a[5]; ok = rt_xf_launch_after_write(st, rt_xf_memset0(st, &av, pl.aux1, errcode, errbuf, errsz), true); }
                if (ok) ok = rt_xf_launch_after_write(st, rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.gz, 128u, (unsigned)pl.smem, bf ? bp16 : bp32, errcode, errbuf, errsz), true);
                if (ok) ok = rt_xf_launch_after_write(st, rt_vit_launch(st, (int)pl.fn_idx2, (unsigned)pl.gx2, 1u, 1u, 256u, 0u, fp, errcode, errbuf, errsz), true);
            }
        } else VT_ERR("ERR_PARSE", "VIT_ATTN_BWD");
    } else if (strcmp(verb, "VIT_LN_BWD") == 0) {
        if (ntoks == 15 && rt_vit_load_args(st, toks, 3, 11, a, ds, errcode, errbuf, errsz) && rt_xf_int(toks[14], 1, XF_MAX_DIM / VT_HID, &m)) {
            ar.d[0] = m; if (rt_vit_plan(6, &ar, ds, 11, &pl, verb, errcode, errbuf, errsz)) {
                for (int i = 0; i < 11; ++i) p[i] = rt_xf_p(&a[i]);
                void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[10], &m};
                ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 1u, 256u, 0u, pr, errcode, errbuf, errsz) &&
                     rt_vit_part_reduce(st, p[10], (int)pl.aux0, 3, VT_HID, p[7], p[8], p[9], errcode, errbuf, errsz);
            }
        } else VT_ERR("ERR_PARSE", "VIT_LN_BWD");
    } else if (strcmp(verb, "VIT_COLSUM") == 0) {
        if (ntoks == 9 && rt_vit_load_args(st, toks, 3, 2, a, ds, errcode, errbuf, errsz) &&
            rt_vit_load_args(st, toks, 8, 1, &a[2], &ds[2], errcode, errbuf, errsz) &&
            rt_xf_int(toks[5], 1, 65535 * 64, &m) && rt_xf_int(toks[6], 2, 1 << 20, &n) && rt_xf_int(toks[7], n, 1 << 24, &ld)) {
            ar.d[0] = m; ar.d[1] = n; ar.d[2] = ld; if (rt_vit_plan(7, &ar, ds, 3, &pl, verb, errcode, errbuf, errsz)) {
                p[0] = a[0].ptr; p[1] = a[1].ptr; p[2] = a[2].ptr; void *cp[] = {&p[0], &m, &n, &ld, &p[2]};
                ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 256u, 0u, cp, errcode, errbuf, errsz) &&
                     rt_vit_part_reduce(st, p[2], (int)pl.aux0, 1, n, p[1], 0, 0, errcode, errbuf, errsz);
            }
        } else VT_ERR("ERR_PARSE", "VIT_COLSUM");
    } else if (strcmp(verb, "VIT_EMBED_BWD") == 0) {
        if (ntoks == 8 && rt_vit_load_args(st, toks, 3, 4, a, ds, errcode, errbuf, errsz) && rt_xf_int(toks[7], 1, 65535, &m)) {
            ar.d[0] = m; if (rt_vit_plan(8, &ar, ds, 4, &pl, verb, errcode, errbuf, errsz)) {
                for (int i = 0; i < 4; ++i) p[i] = a[i].ptr;
                void *pr[] = {&p[0], &p[1], &p[2], &p[3], &m};
                ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 1u, 96u, 0u, pr, errcode, errbuf, errsz);
            }
        } else VT_ERR("ERR_PARSE", "VIT_EMBED_BWD");
    } else if (strcmp(verb, "VIT_BIAS_GELU") == 0) {
        if (ntoks == 8 && rt_vit_load_args(st, toks, 3, 3, a, ds, errcode, errbuf, errsz) &&
            rt_xf_int(toks[6], 1, XF_MAX_DIM, &m) && rt_xf_int(toks[7], 4, 1 << 20, &n)) {
            ar.d[0] = m; ar.d[1] = n; if (rt_vit_plan(10, &ar, ds, 3, &pl, verb, errcode, errbuf, errsz)) {
                for (int i = 0; i < 3; ++i) p[i] = a[i].ptr;
                void *pr[] = {&p[0], &p[1], &p[2], &m, &n};
                ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 1u, 256u, 0u, pr, errcode, errbuf, errsz);
            }
        } else VT_ERR("ERR_PARSE", "VIT_BIAS_GELU");
    } else if (strcmp(verb, "VIT_DGELU_BGRAD") == 0) {
        if (ntoks == 10 && rt_vit_load_args(st, toks, 3, 5, a, ds, errcode, errbuf, errsz) &&
            rt_xf_int(toks[8], 1, 65535 * 64, &m) && rt_xf_int(toks[9], 4, 1 << 20, &n)) {
            ar.d[0] = m; ar.d[1] = n; if (rt_vit_plan(11, &ar, ds, 5, &pl, verb, errcode, errbuf, errsz)) {
                for (int i = 0; i < 5; ++i) p[i] = rt_xf_p(&a[i]);
                void *pr[] = {&p[0], &p[1], &p[2], &p[4], &m, &n};
                ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 128u, 0u, pr, errcode, errbuf, errsz) &&
                     rt_vit_part_reduce(st, p[4], (int)pl.aux0, 1, n, p[3], 0, 0, errcode, errbuf, errsz);
            }
        } else VT_ERR("ERR_PARSE", "VIT_DGELU_BGRAD");
    } else {
        VT_ERR("ERR_PARSE", "unknown ViT verb %s", verb);
    }
    return ok ? 1 : -1;
}

#undef VT_ERR
#endif /* ALIEN_ML_RT_CUDA_VIT_FUSED_H */
