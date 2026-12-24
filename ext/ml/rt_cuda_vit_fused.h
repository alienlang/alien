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

#ifndef ALIEN_ML_HAVE_C8A_LEAVES
#error "rt_cuda_vit_fused.h requires -DALIEN_ML_HAVE_C8A_LEAVES and rt_c8a_vit_flux_leaves.o"
#endif
typedef struct {
    int64_t v[8];
} C8aVitIo8;
typedef struct {
    int64_t v[16];
} C8aVitIo16;
typedef struct {
    int64_t ti, g, si, sw, red, ntile, nst, swz_max, splitk, red_mask, flags;
} C8aVitSweepSt;
typedef struct {
    uint32_t best_bits, best_rt_bits;
    uint64_t e_algo_ws, best_rt_ws, failed_mask, flags;
    int64_t nkeep, q;
    uint32_t ms_bits, pad0;
    uint64_t r[8];
} C8aVitRetimeSt;
_Static_assert(sizeof(RtLtAlgo) == 64 && sizeof(size_t) == 8 && sizeof(float) == 4 &&
               sizeof(C8aVitIo8) == 64 && sizeof(C8aVitIo16) == 128 && sizeof(C8aVitSweepSt) == 88 &&
               sizeof(C8aVitRetimeSt) == 128 && offsetof(C8aVitRetimeSt, r) == 64 &&
               RT_LT_GELU_BIAS == 36 && RT_LT_GELU_AUX_BIAS == 164 && RT_LT_DGELU_BGRAD == 208 &&
               RT_LT_RED_COMPUTE_TYPE == 2,
               "Wave C8A ViT leaf ABI layouts");
extern int64_t c8a_vit_match_verb(const uint8_t *verb, int64_t v_len, int64_t ntoks, uint8_t *out, int64_t out_len);
extern int64_t c8a_vit_fp32_epi_bad(int64_t present, int64_t dt, int64_t ep);
extern int64_t c8a_vit_gemm_cand_ok(int64_t state, int64_t ws_sz, int64_t max_ws, int64_t bad_sk, int64_t force_sk, int64_t sk);
extern int64_t c8a_vit_sweep_budget(uint8_t *io, int64_t io_len);
extern int64_t c8a_vit_sweep_next(uint8_t *st, int64_t st_len, uint8_t *out, int64_t out_len);
extern int64_t c8a_vit_sweep_keep_insert(uint8_t *keep_algos, int64_t ka_len, uint8_t *keep_ws, int64_t kw_len,
                                         uint8_t *keep_ms, int64_t km_len, const uint8_t *cand_algo, int64_t ca_len,
                                         uint8_t *io, int64_t io_len);
extern int64_t c8a_vit_sweep_keep_sort(uint8_t *keep_algos, int64_t ka_len, uint8_t *keep_ws, int64_t kw_len,
                                       uint8_t *keep_ms, int64_t km_len, int64_t nkeep);
extern int64_t c8a_vit_retime_step(int64_t action, uint8_t *st, int64_t st_len, const uint8_t *keep_algos, int64_t ka_len,
                                   const uint8_t *keep_ws, int64_t kw_len, const uint8_t *keep_ms, int64_t km_len,
                                   uint8_t *e_algo, int64_t ea_len);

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
_Static_assert(VT_GEMM_SWEEP_KEEP == 6, "c8a_vit_sweep_keep_* and c8a_vit_retime_step hard-code six finalists");
#define VT_GEMM_SWEEP_BAIL 1.35f
#define VT_GEMM_SWEEP_MS_DEFAULT 1000L

static inline uint32_t rt_vit_f2u(float f) {
    uint32_t u = 0;
    memcpy(&u, &f, 4u);
    return u;
}
static inline float rt_vit_u2f(uint32_t u) {
    float f = 0.f;
    memcpy(&f, &u, 4u);
    return f;
}

static void rt_vit_retime_finalists(RtState *st, VtGemmEntry *e, const RtLtAlgo *keep, const size_t *keep_ws,
                                    const float *keep_ms, int nkeep, CUdeviceptr a, CUdeviceptr b, CUdeviceptr d,
                                    CUdeviceptr ws, CUevent ev0, CUevent ev1, int64_t deadline, float *best) {
    C8aVitRetimeSt rs = {.best_bits = rt_vit_f2u(*best), .best_rt_bits = 0x7f800000u,
                         .e_algo_ws = (uint64_t)e->algo_ws, .flags = isfinite(*best) ? 2u : 0u, .nkeep = nkeep};
    int64_t kal = (int64_t)(sizeof(RtLtAlgo) * (size_t)nkeep), kwl = (int64_t)(sizeof(size_t) * (size_t)nkeep);
    int64_t kml = (int64_t)(sizeof(float) * (size_t)nkeep);
    for (int q = 0; q < nkeep; ++q) {
        if (deadline > 0 && rt_vit_now_ns() >= deadline) break;
        bool timed_out = false;
        float ms = rt_vit_gemm_time(st, e, &keep[q], keep_ws[q], a, b, d, ws, ev0, ev1, 7, 0.f, deadline, &timed_out);
        if (timed_out) break;
        rs.q = q;
        rs.ms_bits = rt_vit_f2u(ms);
        (void)c8a_vit_retime_step(0, (uint8_t *)&rs, (int64_t)sizeof(rs), (const uint8_t *)keep, kal,
                                  (const uint8_t *)keep_ws, kwl, (const uint8_t *)keep_ms, kml,
                                  (uint8_t *)&e->algo, (int64_t)sizeof(e->algo));
        if (deadline > 0 && rt_vit_now_ns() >= deadline) break;
    }
    (void)c8a_vit_retime_step(1, (uint8_t *)&rs, (int64_t)sizeof(rs), (const uint8_t *)keep, kal,
                              (const uint8_t *)keep_ws, kwl, (const uint8_t *)keep_ms, kml,
                              (uint8_t *)&e->algo, (int64_t)sizeof(e->algo));
    *best = rt_vit_u2f(rs.best_bits);
    e->algo_ws = (size_t)rs.e_algo_ws;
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
    C8aVitIo8 bio = {{(benv && benv[0]) ? 1 : 0, (benv && benv[0]) ? (int64_t)strtol(benv, NULL, 10) : 0, rt_vit_now_ns(), 0, 0, 0, 0, 0}};
    (void)c8a_vit_sweep_budget((uint8_t *)&bio, (int64_t)sizeof(bio));
    const int64_t deadline = bio.v[4], screen_deadline = bio.v[5];
    enum { COMPUTE_32F = 68, R_32F = 0, R_16BF = 14, CAP_SPLITK = 0, CAP_RED = 1, CAP_SWZ = 2, CAP_TILES = 6,
           CAP_STAGES = 13, CFG_TILE = 1, CFG_SPLITK = 2, CFG_RED = 3, CFG_SWZ = 4, CFG_STAGES = 6 };
    const int adt = e->dt == DT_F32 ? R_32F : R_16BF, odt = e->out_dt == DT_F32 ? R_32F : R_16BF;
    int ids[128], nids = 0;
    if (get_ids(lt->handle, COMPUTE_32F, R_32F, adt, adt, odt, odt, 128, ids, &nids) != CUBLAS_STATUS_SUCCESS) return;
    if (nids > 128) nids = 128;
    RtLtAlgo keep[VT_GEMM_SWEEP_KEEP]; size_t keep_ws[VT_GEMM_SWEEP_KEEP]; float keep_ms[VT_GEMM_SWEEP_KEEP];
    C8aVitIo8 kio = {{0, (int64_t)rt_vit_f2u(*best), 0, 0, 0, 0, 0, 0}};
    int tried = 0;
    bool stop = false;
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
        C8aVitSweepSt sst = {ntile - 1, 0, 0, 0, 1, ntile, nst, swz ? 1 : 0, splitk, (int64_t)red_mask,
                             (force_sk ? 1 : 0) | (e->out_dt == DT_BF16 ? 2 : 0)};
        C8aVitIo8 tup = {0};
        while (!stop) {
            if (tried >= VT_GEMM_SWEEP_MAX || rt_vit_now_ns() > screen_deadline) {
                stop = true;
                break;
            }
            if (!c8a_vit_sweep_next((uint8_t *)&sst, (int64_t)sizeof(sst), (uint8_t *)&tup, (int64_t)sizeof(tup))) break;
            int ti = (int)tup.v[0], g = (int)tup.v[1], sk = (int)tup.v[2], sw = (int)tup.v[3];
            uint32_t r2 = (uint32_t)tup.v[4];
            RtLtAlgo cfg = base;
            RtLtHeuristic chk;
            memset(&chk, 0, sizeof(chk));
            if (lt->algo_cfg_set(&cfg, CFG_TILE, &tiles[ti], sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                lt->algo_cfg_set(&cfg, CFG_STAGES, &stages[g], sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                lt->algo_cfg_set(&cfg, CFG_SPLITK, &sk, sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                lt->algo_cfg_set(&cfg, CFG_SWZ, &sw, sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                lt->algo_cfg_set(&cfg, CFG_RED, &r2, sizeof(r2)) != CUBLAS_STATUS_SUCCESS) continue;
            if (rt_vit_now_ns() > screen_deadline) {
                stop = true;
                break;
            }
            if (lt->algo_check(lt->handle, e->op, e->first, e->second, e->out, e->out, &cfg, &chk) != CUBLAS_STATUS_SUCCESS ||
                chk.state != CUBLAS_STATUS_SUCCESS || (int64_t)chk.workspace_size > e->ws) continue;
            if (rt_vit_now_ns() >= screen_deadline) {
                stop = true;
                break;
            }
            ++tried;
            bool screen_to = false;
            float ms = rt_vit_gemm_time(st, e, &cfg, chk.workspace_size, a, b, d, ws, ev0, ev1, 3,
                                        VT_GEMM_SWEEP_BAIL * rt_vit_u2f((uint32_t)kio.v[1]), screen_deadline, &screen_to);
            if (screen_to) {
                stop = true;
                break;
            }
            kio.v[2] = (int64_t)chk.workspace_size;
            kio.v[3] = (int64_t)rt_vit_f2u(ms);
            (void)c8a_vit_sweep_keep_insert((uint8_t *)keep, (int64_t)sizeof(keep), (uint8_t *)keep_ws, (int64_t)sizeof(keep_ws),
                                            (uint8_t *)keep_ms, (int64_t)sizeof(keep_ms), (const uint8_t *)&cfg, (int64_t)sizeof(cfg),
                                            (uint8_t *)&kio, (int64_t)sizeof(kio));
        }
    }
    int nkeep = (int)kio.v[0];
    (void)c8a_vit_sweep_keep_sort((uint8_t *)keep, (int64_t)sizeof(keep), (uint8_t *)keep_ws, (int64_t)sizeof(keep_ws),
                                  (uint8_t *)keep_ms, (int64_t)sizeof(keep_ms), nkeep);
    rt_vit_retime_finalists(st, e, keep, keep_ws, keep_ms, nkeep, a, b, d, ws, ev0, ev1, deadline, best);
}

static bool rt_vit_candidate(const struct RtCublasLt *lt, const VtGemmEntry *e, const RtLtHeuristic *h, bool force) {
    if (h->state != CUBLAS_STATUS_SUCCESS || h->workspace_size > (size_t)e->ws) return false;
    if (rt_vit_bf16_bad_splitk(lt, &h->algo, e->out_dt)) return false;
    return c8a_vit_gemm_cand_ok(h->state, h->workspace_size, e->ws, 0, force,
                                force ? rt_vit_algo_splitk(lt, &h->algo, NULL) : 2);
}

static bool rt_vit_gemm_tune(RtState *st, VtGemmCache *c, VtGemmEntry *e, CUdeviceptr a, CUdeviceptr b,
                             CUdeviceptr d, CUdeviceptr ws, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt; RtLtHeuristic cand[VT_GEMM_CANDS]; int count = 0;
    cublasStatus_t s = lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out, c->pref, VT_GEMM_CANDS, cand, &count);
    CUevent ev0 = NULL, ev1 = NULL;
    if (!st->cu.cuEventCreate || !st->cu.cuEventRecord || !st->cu.cuEventSynchronize || !st->cu.cuEventElapsedTime || !st->cu.cuEventDestroy_v2) {
        VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: CUDA events unavailable"); return false;
    }
    if (s != CUBLAS_STATUS_SUCCESS || count <= 0 || count > VT_GEMM_CANDS || st->cu.cuEventCreate(&ev0, 0) != CUDA_SUCCESS || st->cu.cuEventCreate(&ev1, 0) != CUDA_SUCCESS) {
        if (ev0) st->cu.cuEventDestroy_v2(ev0);
        VT_ERR("ERR_UNSUPPORTED", "VIT_GEMM: no cuBLASLt heuristic for %dx%dx%d", e->m, e->n, e->k); return false;
    }
    const bool force_sk = rt_vit_force_splitk_test(e);
    for (int i = 0; i < count; ++i) {
        if (!rt_vit_candidate(lt, e, &cand[i], force_sk)) continue;
        for (int r = 0; r < 12; ++r) (void)rt_vit_gemm_run(st, e, &cand[i].algo, cand[i].workspace_size, a, b, d, ws);
        (void)st->cu.cuStreamSynchronize(st->cu.stream); break;
    }
    float best = INFINITY;
    for (int i = 0; i < count; ++i) {
        if (!rt_vit_candidate(lt, e, &cand[i], force_sk)) continue;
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
    int ep = ntoks == 15 ? (int)vit_as_epilogue_id((const uint8_t *)toks[14], (int64_t)strnlen(toks[14], 16)) : 0;
    if (ntoks != 15 || !ep || !rt_vit_load_args(st, toks, 3, 6, a, ds, errcode, errbuf, errsz) ||
        !rt_xf_int(toks[9], 1, XF_MAX_DIM, &m) || !rt_xf_int(toks[10], 1, XF_MAX_DIM, &n) ||
        !rt_xf_int(toks[11], 1, XF_MAX_DIM, &k) || !rt_xf_int(toks[12], 0, 1, &ta) || !rt_xf_int(toks[13], 0, 1, &tb) || (n & 7)) {
        VT_ERR("ERR_PARSE", "VIT_GEMM: bad args"); return false;
    }
    if (c8a_vit_fp32_epi_bad(a[0].present ? 1 : 0, (int64_t)a[0].dt, ep)) {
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
    C8aVitIo16 vm = {0};
    int64_t mr = c8a_vit_match_verb((const uint8_t *)verb, (int64_t)strnlen(verb, 32), (int64_t)ntoks, (uint8_t *)&vm, (int64_t)sizeof(vm));
    if (mr == 0) return 0;
    if (!rt_vit_load(st, errcode, errbuf, errsz)) return -1;
    if (mr < 0) {
        VT_ERR("ERR_PARSE", "unknown ViT verb %s", verb);
        return -1;
    }
    int vi = (int)vm.v[0], pop = (int)vm.v[1], ns = (int)vm.v[2], ioff = (int)vm.v[4], ni = (int)vm.v[5], fl = (int)vm.v[13];
    bool arity_ok = vm.v[3] != 0;
    if (vi == 0) {
        if (!arity_ok)
            VT_ERR("ERR_PARSE", "VIT_PREPARE");
        return arity_ok ? 1 : -1;
    }
    if (vi == 1) return rt_vit_adamw(st, toks, ntoks, errcode, errbuf, errsz) ? 1 : -1;
    if (vi == 2) return rt_vit_gemm(st, toks, ntoks, errcode, errbuf, errsz) ? 1 : -1;
    XfArg a[11] = {0};
    RtVitSlotDesc ds[11] = {0};
    RtVitArgsDesc ar = {0};
    RtVitPlanDesc pl;
    CUdeviceptr p[11] = {0};
    int iv[3] = {0}, emb = 0;
    double eps = 0.0;
    int load_n = (vi == 9) ? 2 : ns;
    if (!arity_ok || !rt_vit_load_args(st, toks, 3, load_n, a, ds, errcode, errbuf, errsz) ||
        (vi == 9 && !rt_vit_load_args(st, toks, 8, 1, &a[2], &ds[2], errcode, errbuf, errsz))) goto parse_error;
    for (int i = 0; i < ni; ++i) {
        int lo = (fl & 2) && i == 2 ? iv[1] : (int)vm.v[6 + i * 2];
        if (!rt_xf_int(toks[ioff + i], lo, (int)vm.v[7 + i * 2], &iv[i])) goto parse_error;
        ar.d[i] = iv[i];
    }
    if ((vi == 5 && ntoks == 8 && !rt_vit_load_args(st, toks, 7, 1, &a[3], &ds[3], errcode, errbuf, errsz)) ||
        ((fl & 1) && (!rt_xf_f64(toks[14], &eps) || !(eps > 0.0 && eps < 1.0) || !rt_xf_int(toks[15], 0, 1, &emb)))) {
parse_error:
        VT_ERR("ERR_PARSE", "%s", vi == 3 ? "VIT_PATCHIFY img out B" : verb);
        return -1;
    }
    if (fl & 1) ar.d[1] = emb;
    if (!rt_vit_plan(pop, &ar, ds, vi == 5 ? 4 : ns, &pl, verb, errcode, errbuf, errsz)) return -1;
    for (int i = 0; i < 11; ++i)
        p[i] = rt_xf_p(&a[i]);
    if (fl & 4) {
        void *pr[8];
        int np = 0;
        for (int i = 0; i < ns; ++i)
            pr[np++] = &p[i];
        for (int i = 0; i < ni; ++i)
            pr[np++] = &iv[i];
        return rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)(vi == 6 ? pl.gy : 1), 1u, (unsigned)vm.v[12], 0u, pr, errcode, errbuf, errsz) ? 1 : -1;
    }
    bool ok = false;
    switch (vi) {
        case 4: {
            float fe = (float)eps;
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9], &iv[0], &fe};
            ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 1u, 256u, 0u, pr, errcode, errbuf, errsz);
            break;
        }
        case 5: {
            float sc = a[0].dt == DT_BF16 ? (float)(0.125 * 1.4426950408889634) : 0.125f;
            void *pr[] = {&p[0], &p[1], &p[2], &sc}, *sp[] = {&p[0], &p[1], &p[2], &sc, &p[3]}, *cp[] = {&p[3], &p[1], &p[2], &iv[0]};
            ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.gz, (unsigned)pl.bx,
                               (unsigned)pl.smem, pl.fn_idx2 >= 0 ? sp : pr, errcode, errbuf, errsz);
            if (ok && pl.fn_idx2 >= 0)
                ok = rt_xf_launch_after_write(st, rt_vit_launch(st, (int)pl.fn_idx2, (unsigned)pl.gx2, 1u, 1u, (unsigned)pl.bx2, 0u, cp, errcode, errbuf, errsz), true);
            break;
        }
        case 7: {
            bool bf = a[0].dt == DT_BF16;
            CUdeviceptr delta = p[5] + (CUdeviceptr)pl.aux0;
            int rows = iv[0] * VT_HEADS * VT_TOK, mi = iv[0] * VT_TOK;
            float sl2 = (float)(0.125 * 1.4426950408889634), sc = 0.125f;
            void *dp[] = {&p[1], &p[2], &delta, &rows}, *fp[] = {&p[5], &p[4], &mi, &sc};
            void *bp32[] = {&p[0], &p[2], &p[3], &delta, &p[4], &p[5], &sc}, *bp16[] = {&p[0], &p[2], &p[3], &delta, &p[4], &p[5], &sl2, &sc};
            ok = rt_vit_launch(st, bf ? VT_FN_DELTA_BF16 : VT_FN_DELTA_F32, (unsigned)((rows + 7) / 8), 1u, 1u, 256u, 0u, dp, errcode, errbuf, errsz);
            if (ok && bf) {
                XfArg av = a[5];
                ok = rt_xf_launch_after_write(st, rt_xf_memset0(st, &av, pl.aux1, errcode, errbuf, errsz), true);
            }
            if (ok) ok = rt_xf_launch_after_write(st, rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, (unsigned)pl.gz, 128u, (unsigned)pl.smem, bf ? bp16 : bp32, errcode, errbuf, errsz), true);
            if (ok) ok = rt_xf_launch_after_write(st, rt_vit_launch(st, (int)pl.fn_idx2, (unsigned)pl.gx2, 1u, 1u, 256u, 0u, fp, errcode, errbuf, errsz), true);
            break;
        }
        case 8: {
            void *pr[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[10], &iv[0]};
            ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, 1u, 1u, 256u, 0u, pr, errcode, errbuf, errsz) &&
                 rt_vit_part_reduce(st, p[10], (int)pl.aux0, 3, VT_HID, p[7], p[8], p[9], errcode, errbuf, errsz);
            break;
        }
        case 9: {
            void *cp[] = {&p[0], &iv[0], &iv[1], &iv[2], &p[2]};
            ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 256u, 0u, cp, errcode, errbuf, errsz) &&
                 rt_vit_part_reduce(st, p[2], (int)pl.aux0, 1, iv[1], p[1], 0, 0, errcode, errbuf, errsz);
            break;
        }
        default: {
            void *pr[] = {&p[0], &p[1], &p[2], &p[4], &iv[0], &iv[1]};
            ok = rt_vit_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.gy, 1u, 128u, 0u, pr, errcode, errbuf, errsz) &&
                 rt_vit_part_reduce(st, p[4], (int)pl.aux0, 1, iv[1], p[3], 0, 0, errcode, errbuf, errsz);
            break;
        }
    }
    return ok ? 1 : -1;
}

#undef VT_ERR
#endif /* ALIEN_ML_RT_CUDA_VIT_FUSED_H */
