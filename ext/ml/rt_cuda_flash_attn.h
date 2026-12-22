#ifndef ALIEN_ML_RT_CUDA_FLASH_ATTN_H
#define ALIEN_ML_RT_CUDA_FLASH_ATTN_H

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4A_LEAVES)
#error "rt_cuda_flash_attn.h requires -DALIEN_ML_HAVE_W4A_LEAVES + rt_cuda_flash_attn_leaves.o on PTX builds"
#endif

/* FlashAttention-2 forward/backward/decode/split-K/TC-GQA8/16 CUDA kernels (thin C11 driver shell).
 * Pure-Alien PTX overlays: rt_cuda_flash_attn_ptx.h, rt_cuda_flash_det.h.
 * Pure-CPU smem tables, shape/slot/overlap validation, forward/backward/Split-K/TC-GQA
 * planning, delta matching, and O(log H) capture handle dedup live in freestanding
 * Typed Alien-S (ext/ml/kernels/rt_cuda_flash_attn_leaves.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_flash_attn_ptx.h"
#endif

#include "rt_cuda_flash_det.h"
#include <stddef.h>

static void rt_cgraph_mark_failed(RtState *st);

typedef struct {
    int b, hq, hkv, sq, sk, d, causal, bshd, accum;
    float scale;
} RtFlashShape;

typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    uint64_t nbytes;
    uint64_t alloc_bytes;
    uint64_t slot_id;
    uint32_t dtype;
    uint32_t flags;
} RtFaSlotDesc;

typedef struct {
    int64_t sm_num, sm_count_sk, sm_count_xf, force_flags;
    int64_t has_gqa8, has_sm90a, q_is_bf16, has_norm;
    uint64_t qkvo_or, qkv_or;
} RtFaFwdIn;

typedef struct {
    int64_t flags, d_idx, groups, tc_ns, sk_ns, sk_di, sk_gi;
    int64_t def_gx, def_gy, def_threads, def_smem;
} RtFaFwdOut;

typedef struct {
    int64_t use_v2, fid, dqi, kvi, groups, rows, atomic_kv, nkv;
    int64_t prep_ctas, delta_ctas, gx, gy, blk, smem, aux0, aux1;
} RtFaBwdOut;

typedef struct {
    uint64_t o_ptr, do_ptr, self_ptr;
    uint32_t ready, dtype, b, hq, sq, pad;
} RtFaDeltaDesc;

enum {
    RT_FLASH_Q, RT_FLASH_K, RT_FLASH_V, RT_FLASH_O, RT_FLASH_DO, RT_FLASH_LSE,
    RT_FLASH_DELTA, RT_FLASH_DQ, RT_FLASH_DK, RT_FLASH_DV, RT_FLASH_NORM, RT_FLASH_NSLOTS
};

enum {
    RT_FLASH_IEEE_FWD, RT_FLASH_IEEE_BWD, RT_FLASH_TRAIN_BWD64, RT_FLASH_TRAIN_BWD128,
    RT_FLASH_TRAIN_BSHD64, RT_FLASH_TRAIN_BSHD128, RT_FLASH_TRAIN_PREP,
    RT_FLASH_TRAIN_FWD64, RT_FLASH_TRAIN_FWD128, RT_FLASH_TRAIN_FWDB64, RT_FLASH_TRAIN_FWDB128, RT_FLASH_TRAIN_NFN
};

enum {
    RT_FLASH_DET_DQ_F32, RT_FLASH_DET_DQ64, RT_FLASH_DET_DQ128, RT_FLASH_DET_DQB64, RT_FLASH_DET_DQB128,
    RT_FLASH_DET_KV64, RT_FLASH_DET_KV128, RT_FLASH_DET_KVB64, RT_FLASH_DET_KVB128, RT_FLASH_DET_NFN
};

static const char *const RT_FLASH_TRAIN_FN[RT_FLASH_TRAIN_NFN] = {
    "flash_ieee_fwd_f32_d64", "flash_ieee_bwd_f32_d64", "flash_train_bwd_bf16_d64", "flash_train_bwd_bf16_d128",
    "flash_train_bwd_bf16_bshd_d64", "flash_train_bwd_bf16_bshd_d128", "flash_train_prep_bf16",
    "flash_train_fwd_bf16_d64", "flash_train_fwd_bf16_d128", "flash_train_fwd_bf16_bshd_d64",
    "flash_train_fwd_bf16_bshd_d128"};

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static const char *const RT_FLASH_DET_FN[RT_FLASH_DET_NFN] = {
    "flash_det_dq_f32_d64", "flash_det_dq_bf16_d64", "flash_det_dq_bf16_d128", "flash_det_dq_bf16_bshd_d64",
    "flash_det_dq_bf16_bshd_d128", "flash_det_kv_bf16_d64", "flash_det_kv_bf16_d128", "flash_det_kv_bf16_bshd_d64",
    "flash_det_kv_bf16_bshd_d128"};
#endif

_Static_assert(RT_FLASH_NSLOTS == 11 && RT_FLASH_DET_NFN <= RT_FLASH_DET_MAX_FNS, "FlashAttention slot/fn count");
_Static_assert(sizeof(RtFlashShape) == 40 && offsetof(RtFlashShape, d) == 20 &&
               offsetof(RtFlashShape, scale) == 36, "RtFlashShape layout mismatch");
_Static_assert(sizeof(RtFaSlotDesc) == 48 && offsetof(RtFaSlotDesc, slot_id) == 32 &&
               offsetof(RtFaSlotDesc, flags) == 44, "RtFaSlotDesc layout mismatch");
_Static_assert(sizeof(RtFaFwdIn) == 80 && offsetof(RtFaFwdIn, q_is_bf16) == 48 &&
               offsetof(RtFaFwdIn, qkv_or) == 72, "RtFaFwdIn layout mismatch");
_Static_assert(sizeof(RtFaFwdOut) == 88 && offsetof(RtFaFwdOut, tc_ns) == 24 &&
               offsetof(RtFaFwdOut, def_smem) == 80, "RtFaFwdOut layout mismatch");
_Static_assert(sizeof(RtFaBwdOut) == 128 && offsetof(RtFaBwdOut, prep_ctas) == 64 &&
               offsetof(RtFaBwdOut, aux1) == 120, "RtFaBwdOut layout mismatch");
_Static_assert(sizeof(RtFaDeltaDesc) == 48 && offsetof(RtFaDeltaDesc, ready) == 24 &&
               offsetof(RtFaDeltaDesc, sq) == 40, "RtFaDeltaDesc layout mismatch");

#ifdef ALIEN_ML_HAVE_W4A_LEAVES
extern int64_t w4a_fa_train_smem(int64_t fn);
extern int64_t w4a_fa_f32_smem(int64_t d);
extern int64_t w4a_fa_det_smem(int64_t fn);
extern int64_t w4a_fa_writes(int64_t bwd, int64_t slot);
extern int64_t w4a_fa_parse_sm(const uint8_t *s, int64_t n);
extern int64_t w4a_fa_validate_shape(const uint8_t *sh, int64_t slen);
extern int64_t w4a_fa_validate_slots(const uint8_t *sh, int64_t slen, const uint8_t *slots, int64_t tlen, int64_t mf);
extern int64_t w4a_fa_plan_fwd(const uint8_t *sh, int64_t slen, const uint8_t *in, int64_t ilen, uint8_t *out, int64_t olen);
extern int64_t w4a_fa_plan_bwd(const uint8_t *sh, int64_t slen, int64_t flags, uint8_t *out, int64_t olen);
extern int64_t w4a_fa_splitk_scratch(int64_t ns, int64_t bhkv_g_d, uint8_t *io, int64_t iolen);
extern int64_t w4a_fa_delta_matches(const uint8_t *pair, int64_t plen);
extern int64_t w4a_fa_capture_compact(uint8_t *buf, int64_t blen, int64_t n);
extern int64_t w4a_fa_capture_plan(const uint8_t *ex, int64_t elen, const uint8_t *inc, int64_t ilen, uint8_t *meta, int64_t mlen);
extern int64_t w4a_fa_capture_append(uint8_t *buf, int64_t blen, int64_t cur_n, const uint8_t *inc, int64_t ilen);

static inline int rt_flash_train_smem(int fn) { return (int)w4a_fa_train_smem((int64_t)fn); }
static inline int rt_cuda_flash_f32_smem(int d) { return (int)w4a_fa_f32_smem((int64_t)d); }
static inline int rt_flash_det_smem(int fn) { return (int)w4a_fa_det_smem((int64_t)fn); }
static inline bool rt_cuda_flash_writes(bool bwd, int slot) { return w4a_fa_writes(bwd ? 1 : 0, (int64_t)slot) != 0; }

static inline int64_t rt_fa_sm_num(const RtState *st) {
    return w4a_fa_parse_sm((const uint8_t *)st->sm_arch, (int64_t)strnlen(st->sm_arch, sizeof(st->sm_arch)));
}

static void rt_flash_sm90a_free_cb(void *vp_st, void *vp_ctx) {
    RtState *st = (RtState *)vp_st;
    RtSm90WgmmaState *ws = (RtSm90WgmmaState *)vp_ctx;
    if (!ws) return;
    if (st && st->is_cuda && st->cu.loaded) rt_cuda_sm90a_wgmma_free(st, ws);
    else if (ws->cu_lib) dlclose(ws->cu_lib);
    free(ws);
}

static void rt_flash_sm90a_prepare(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || rt_cuda_capture_state(st) != 0) return;
    if (st->cu.sm90a_wgmma != NULL || st->cu.sm90a_tried) return;
    st->cu.sm90a_tried = true;
    if (strcmp(st->sm_arch, "sm_90") != 0) return;
    RtSm90WgmmaState *ws = (RtSm90WgmmaState *)calloc(1, sizeof(*ws));
    if (!ws) return;
    char eb[256] = {0};
    if (!rt_cuda_sm90a_wgmma_init(st, ws, eb, sizeof(eb)) || !ws->has_sm90a) {
        rt_cuda_sm90a_wgmma_free(st, ws); free(ws); return;
    }
    st->cu.sm90a_wgmma = ws;
    st->cu.sm90a_wgmma_free = rt_flash_sm90a_free_cb;
}

static inline CUresult (*rt_fa_get_set_attr(const RtState *st))(CUfunction, int, int) {
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    if (sym) memcpy(&set_attr, &sym, sizeof(set_attr));
    else set_attr = st->cu.cuFuncSetAttribute;
    return set_attr;
}

static bool rt_splitk_prepare(RtState *st, char *errcode, char *errbuf, size_t errsz);

static bool rt_cuda_flash_prepare(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.flash.mod) {
        if (!st->cu.sm90a_wgmma && !st->cu.sm90a_tried) rt_flash_sm90a_prepare(st);
        (void)rt_fa4_sm100_prepare(st);
        return true;
    }
    if (!st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_NO_CUDA"); snprintf(errbuf, errsz, "FlashAttention requires a CUDA session"); return false;
    }
    if (st->cu.is_mock || rt_fa_sm_num(st) < 80) {
        strcpy(errcode, "ERR_UNSUPPORTED"); snprintf(errbuf, errsz, "FlashAttention requires a physical sm_80 or later device"); return false;
    }
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "run FLASH_ATTN_PREPARE before CUDA Graph capture"); return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    strcpy(errcode, "ERR_NO_CUDA"); snprintf(errbuf, errsz, "FlashAttention built without generated PTX overlay"); return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_FLASH_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "cuModuleLoadDataEx(FlashAttention) failed: %d", r); return false;
    }
    const char *dtypes[] = {"f32", "bf16"};
    const int dims[] = {32, 64, 128};
    char name[64];
    for (int t = 0; t < 2; ++t) {
        snprintf(name, sizeof(name), "s3_flash_delta_%s", dtypes[t]);
        if ((r = st->cu.cuModuleGetFunction(&st->cu.flash.delta[t], mod, name)) != CUDA_SUCCESS) goto load_failed;
        for (int d = 0; d < 3; ++d) {
            const char *prefix[] = {"flash_fwd_", "flash_decode_", "s3_flash_dq_", "s3_flash_dkv_"};
            const char *dsep[] = {"_d", "_d", "_", "_"};
            CUfunction *fn[] = {&st->cu.flash.fwd[t][d], &st->cu.flash.decode[t][d], &st->cu.flash.dq[t][d], &st->cu.flash.dkv[t][d]};
            for (int k = 0; k < 4; ++k) {
                snprintf(name, sizeof(name), "%s%s%s%d", prefix[k], dtypes[t], dsep[k], dims[d]);
                if ((r = st->cu.cuModuleGetFunction(fn[k], mod, name)) != CUDA_SUCCESS) goto load_failed;
            }
        }
    }
    CUresult (*set_attr)(CUfunction, int, int) = rt_fa_get_set_attr(st);
    for (int d = 0; d < 3; ++d) {
        int bytes = rt_cuda_flash_f32_smem(dims[d]);
        if (bytes <= 49152) continue;
        r = set_attr ? set_attr(st->cu.flash.fwd[0][d], 8, bytes) : (CUresult)801;
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod); memset(&st->cu.flash, 0, sizeof(st->cu.flash));
            strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "cuFuncSetAttribute(flash_fwd_f32_d%d, %d B shared) failed: %d", dims[d], bytes, r);
            return false;
        }
    }
    for (int i = 0; i < RT_FLASH_TRAIN_NFN; ++i) {
        CUfunction fn = NULL;
        r = st->cu.cuModuleGetFunction(&fn, mod, RT_FLASH_TRAIN_FN[i]);
        if (r == CUDA_SUCCESS && rt_flash_train_smem(i) > 49152)
            r = set_attr ? set_attr(fn, 8, rt_flash_train_smem(i)) : (CUresult)801;
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod); memset(&st->cu.flash, 0, sizeof(st->cu.flash));
            strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "FlashAttention training kernel %s setup failed: %d", RT_FLASH_TRAIN_FN[i], r);
            return false;
        }
    }
    st->cu.flash.mod = mod;
    if (!st->cu.flash.bwd_v2_mod && RT_FLASH_BWD_V2_PTX[0] != '\0') {
        CUmodule vm = NULL; CUfunction vf0 = NULL, vf1 = NULL;
        if (st->cu.cuModuleLoadDataEx(&vm, RT_FLASH_BWD_V2_PTX, 0, NULL, NULL) == CUDA_SUCCESS && vm &&
            st->cu.cuModuleGetFunction(&vf0, vm, "flash_train_bwd_bf16_d128_v2") == CUDA_SUCCESS &&
            st->cu.cuModuleGetFunction(&vf1, vm, "flash_train_bwd_bf16_bshd_d128_v2") == CUDA_SUCCESS &&
            set_attr && set_attr(vf0, 8, RT_FLASH_BWD_V2_SMEM) == CUDA_SUCCESS &&
            set_attr(vf1, 8, RT_FLASH_BWD_V2_SMEM) == CUDA_SUCCESS) {
            st->cu.flash.bwd_v2_mod = vm; st->cu.flash.bwd_v2_fn[0] = vf0; st->cu.flash.bwd_v2_fn[1] = vf1;
        } else if (vm && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(vm);
    }
    { char ec[32] = {0}, eb[256] = {0}; rt_splitk_prepare(st, ec, eb, sizeof(eb)); }
    rt_flash_sm90a_prepare(st);
    (void)rt_flash_b128_ensure_bf16(st);
    (void)rt_fa4_sm100_prepare(st);
    return true;
load_failed:
    st->cu.cuModuleUnload(mod); memset(&st->cu.flash, 0, sizeof(st->cu.flash));
    strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", name, r);
    return false;
#endif
}

static bool rt_cuda_flash_launch(RtState *st, CUfunction fn, const char *phase,
                                 unsigned int gx, unsigned int gy, unsigned int threads, unsigned int smem,
                                 void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1, threads, 1, 1, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "FlashAttention %s launch failed: %d", phase, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_splitk_prepare(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.splitk.mod) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "run FLASH_ATTN_PREPARE before CUDA Graph capture"); return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    strcpy(errcode, "ERR_NO_CUDA"); snprintf(errbuf, errsz, "FlashAttention split-K built without generated PTX overlay"); return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_FLASH_SPLITK_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "cuModuleLoadDataEx(splitk) failed: %d", (int)r); return false;
    }
    const int dims[] = {64, 128}, gs[] = {1, 2, 4};
    char name[80];
    for (int di = 0; di < 2; ++di) {
        for (int gi = 0; gi < 3; ++gi) {
            snprintf(name, sizeof(name), "flash_decode_splitk_bf16_d%d_g%d", dims[di], gs[gi]);
            if ((r = st->cu.cuModuleGetFunction(&st->cu.splitk.p1[di][gi], mod, name)) != CUDA_SUCCESS) goto fail;
            snprintf(name, sizeof(name), "flash_decode_splitk_reduce_bf16_d%d_g%d", dims[di], gs[gi]);
            if ((r = st->cu.cuModuleGetFunction(&st->cu.splitk.p2[di][gi], mod, name)) != CUDA_SUCCESS) goto fail;
        }
    }
    st->cu.splitk.mod = mod;
    int sm_count = st->cu.xform_sm_count > 0 ? st->cu.xform_sm_count : 0;
    if (sm_count <= 0 && st->cu.cuDeviceGetAttribute) (void)st->cu.cuDeviceGetAttribute(&sm_count, 16, st->cu.dev);
    st->cu.splitk.sm_count = sm_count > 0 ? sm_count : 108;
    if (st->cu.cuModuleLoadDataEx(&st->cu.splitk.gqa8_mod, RT_CUDA_FLASH_TC_GQA8_PTX, 0, NULL, NULL) == CUDA_SUCCESS &&
        st->cu.splitk.gqa8_mod) {
        if (st->cu.cuModuleGetFunction(&st->cu.splitk.gqa8_p1, st->cu.splitk.gqa8_mod, "flash_decode_tc_gqa8_d128_bf16") != CUDA_SUCCESS ||
            st->cu.cuModuleGetFunction(&st->cu.splitk.gqa8_p2, st->cu.splitk.gqa8_mod, "flash_decode_tc_gqa8_reduce_d128_bf16") != CUDA_SUCCESS ||
            st->cu.cuModuleGetFunction(&st->cu.splitk.gqa16_p1, st->cu.splitk.gqa8_mod, "flash_decode_tc_gqa16_d128_bf16") != CUDA_SUCCESS ||
            !st->cu.splitk.gqa16_p1) {
            st->cu.cuModuleUnload(st->cu.splitk.gqa8_mod);
            st->cu.splitk.gqa8_mod = NULL; st->cu.splitk.gqa8_p1 = st->cu.splitk.gqa8_p2 = st->cu.splitk.gqa16_p1 = NULL;
        }
    }
    return true;
fail:
    strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "splitk function resolution failed: %d", (int)r);
    st->cu.cuModuleUnload(mod); memset(&st->cu.splitk, 0, sizeof(st->cu.splitk));
    return false;
#endif
}

static bool rt_splitk_ensure_scratch(RtState *st, int ns, int B, int Hkv, int G, int D,
                                     char *errcode, char *errbuf, size_t errsz) {
    uint64_t io[4] = { (uint64_t)st->cu.splitk.scratch_O_bytes, (uint64_t)st->cu.splitk.scratch_meta_bytes, 0, 0 };
    int64_t bkv_gd = (((int64_t)B * (int64_t)Hkv) << 32) | (((int64_t)G & 0xffffLL) << 16) | ((int64_t)D & 0xffffLL);
    int64_t rc = w4a_fa_splitk_scratch((int64_t)ns, bkv_gd, (uint8_t *)io, (int64_t)sizeof(io));
    if (rc < 0) { strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "splitk scratch exceeds 256 MiB"); return false; }
    if (rc == 0) return true;
    if (st->cu.is_capturing || st->cu.splitk.used_in_cgraph) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "splitk scratch realloc blocked (capture/graph safety)"); return false;
    }
    size_t alloc_O = (size_t)io[2], alloc_M = (size_t)io[3];
    st->cu.splitk.scratch_O_bytes = st->cu.splitk.scratch_meta_bytes = 0;
    if (st->cu.splitk.scratch_O) { st->cu.cuMemFree_v2(st->cu.splitk.scratch_O); st->cu.splitk.scratch_O = 0; }
    if (st->cu.splitk.scratch_M) { st->cu.cuMemFree_v2(st->cu.splitk.scratch_M); st->cu.splitk.scratch_M = 0; }
    if (st->cu.splitk.scratch_S) { st->cu.cuMemFree_v2(st->cu.splitk.scratch_S); st->cu.splitk.scratch_S = 0; }
    CUresult r = st->cu.cuMemAlloc_v2(&st->cu.splitk.scratch_O, alloc_O);
    if (r == CUDA_SUCCESS) r = st->cu.cuMemAlloc_v2(&st->cu.splitk.scratch_M, alloc_M);
    if (r == CUDA_SUCCESS) r = st->cu.cuMemAlloc_v2(&st->cu.splitk.scratch_S, alloc_M);
    if (r != CUDA_SUCCESS) {
        if (st->cu.splitk.scratch_O) { st->cu.cuMemFree_v2(st->cu.splitk.scratch_O); st->cu.splitk.scratch_O = 0; }
        if (st->cu.splitk.scratch_M) { st->cu.cuMemFree_v2(st->cu.splitk.scratch_M); st->cu.splitk.scratch_M = 0; }
        if (st->cu.splitk.scratch_S) { st->cu.cuMemFree_v2(st->cu.splitk.scratch_S); st->cu.splitk.scratch_S = 0; }
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "splitk scratch alloc failed: %d", (int)r); return false;
    }
    st->cu.splitk.scratch_O_bytes = alloc_O;
    st->cu.splitk.scratch_meta_bytes = alloc_M;
    return true;
}

static bool rt_cuda_flash_fwd(RtState *st, RtSlot *const *s, RtFlashShape shape,
                              char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.splitk.force_gqa8_tc == 0) {
        const char *fg = getenv("ALIEN_ML_FORCE_GQA8_TC"), *sp = getenv("ALIEN_ML_FA_GQA_DECODE");
        st->cu.splitk.force_gqa8_tc = (int8_t)(1 | ((fg && strcmp(fg, "1") == 0) ? 2 : 0) | ((sp && strcmp(sp, "1") == 0) ? 4 : 0));
    }
    uint64_t qkv_or = (uint64_t)s[RT_FLASH_Q]->dev_ptr | (uint64_t)s[RT_FLASH_K]->dev_ptr | (uint64_t)s[RT_FLASH_V]->dev_ptr;
    RtFaFwdIn fin = {
        rt_fa_sm_num(st), st->cu.splitk.sm_count, st->cu.xform_sm_count, st->cu.splitk.force_gqa8_tc,
        st->cu.splitk.gqa8_mod ? 1 : 0, st->cu.sm90a_wgmma ? 1 : 0,
        s[RT_FLASH_Q]->dtype == DT_BF16 ? 1 : 0, s[RT_FLASH_NORM] ? 1 : 0,
        qkv_or | (uint64_t)s[RT_FLASH_O]->dev_ptr, qkv_or
    };
    RtFaFwdOut fo = {0};
    (void)w4a_fa_plan_fwd((const uint8_t *)&shape, (int64_t)sizeof(shape),
                          (const uint8_t *)&fin, (int64_t)sizeof(fin), (uint8_t *)&fo, (int64_t)sizeof(fo));
    int t = (int)((fo.flags >> 1) & 1), d = (int)fo.d_idx, groups = (int)fo.groups;
    bool decode = (fo.flags & 1) != 0;

    if ((fo.flags & 4) && rt_splitk_prepare(st, errcode, errbuf, errsz) &&
        st->cu.splitk.gqa8_mod && st->cu.splitk.gqa8_p1 && st->cu.splitk.gqa8_p2) {
        CUfunction fn_p1 = (groups == 16) ? st->cu.splitk.gqa16_p1 : st->cu.splitk.gqa8_p1;
        if (fn_p1) {
            int ns = (int)fo.tc_ns;
            if (ns > 1 && !rt_splitk_ensure_scratch(st, ns, shape.b, shape.hkv, groups, 128, errcode, errbuf, errsz)) {
                if (errcode) errcode[0] = '\0';
                if (errbuf && errsz > 0) errbuf[0] = '\0';
                ns = 1;
            }
            unsigned int sk_u = (unsigned int)shape.sk, ns_u = (unsigned int)ns;
            CUdeviceptr so = ns > 1 ? st->cu.splitk.scratch_O : 0;
            CUdeviceptr sm = ns > 1 ? st->cu.splitk.scratch_M : 0;
            CUdeviceptr sl = ns > 1 ? st->cu.splitk.scratch_S : 0;
            void *a1[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr,
                          &s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_LSE]->dev_ptr, &so, &sm, &sl, &sk_u, &ns_u, &shape.scale};
            CUresult r = st->cu.cuLaunchKernel(fn_p1, ns_u, (unsigned)(shape.b * shape.hkv), 1, 64, 1, 1, 0, st->cu.stream, a1, NULL);
            if (r != CUDA_SUCCESS) {
                if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
                strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "tc_gqa%d p1 launch: %d", groups, (int)r); return false;
            }
            if (ns > 1) {
                void *a2[] = {&so, &sm, &sl, &s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_LSE]->dev_ptr, &ns_u};
                r = st->cu.cuLaunchKernel(st->cu.splitk.gqa8_p2, (unsigned)(shape.b * shape.hq), 1, 1, 128, 1, 1, 0, st->cu.stream, a2, NULL);
                if (r != CUDA_SUCCESS) {
                    if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
                    strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "tc_gqa%d p2 launch: %d", groups, (int)r); return false;
                }
                if (st->cu.is_capturing) st->cu.splitk.used_in_cgraph = true;
                st->cuda_launches += 2;
            } else st->cuda_launches += 1;
            if (groups == 16) st->cu.splitk.gqa16_launches++;
            return true;
        }
    }
    if ((fo.flags & 8) && rt_splitk_prepare(st, errcode, errbuf, errsz) &&
        rt_splitk_ensure_scratch(st, (int)fo.sk_ns, shape.b, shape.hkv, groups, shape.d, errcode, errbuf, errsz)) {
        int ns = (int)fo.sk_ns;
        void *a1[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr,
                      &st->cu.splitk.scratch_O, &st->cu.splitk.scratch_M, &st->cu.splitk.scratch_S,
                      &shape.sk, &shape.hq, &ns, &shape.scale};
        CUresult r = st->cu.cuLaunchKernel(st->cu.splitk.p1[fo.sk_di][fo.sk_gi], (unsigned)ns,
                                           (unsigned)(shape.b * shape.hkv), 1, 256, 1, 1, 0, st->cu.stream, a1, NULL);
        if (r != CUDA_SUCCESS) {
            if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
            strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "splitk p1 launch: %d", (int)r); return false;
        }
        CUdeviceptr lse_ptr = s[RT_FLASH_LSE]->dev_ptr;
        void *a2[] = {&st->cu.splitk.scratch_O, &st->cu.splitk.scratch_M, &st->cu.splitk.scratch_S,
                      &s[RT_FLASH_O]->dev_ptr, &lse_ptr, &ns, &shape.hq};
        r = st->cu.cuLaunchKernel(st->cu.splitk.p2[fo.sk_di][fo.sk_gi], (unsigned)(shape.b * shape.hq),
                                  1, 1, 256, 1, 1, 0, st->cu.stream, a2, NULL);
        if (r != CUDA_SUCCESS) {
            if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
            strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "splitk p2 launch: %d", (int)r); return false;
        }
        if (st->cu.is_capturing) st->cu.splitk.used_in_cgraph = true;
        st->cuda_launches += 2;
        return true;
    }
    if (fo.flags & 16) {
        CUresult r90 = rt_cuda_sm90a_dense_bshd_attn_fwd(
            st, (const RtSm90WgmmaState *)st->cu.sm90a_wgmma, s[RT_FLASH_Q]->dev_ptr, s[RT_FLASH_K]->dev_ptr,
            s[RT_FLASH_V]->dev_ptr, s[RT_FLASH_O]->dev_ptr, s[RT_FLASH_LSE]->dev_ptr,
            s[RT_FLASH_NORM] ? s[RT_FLASH_NORM]->dev_ptr : 0,
            shape.b, shape.sq, shape.sk, shape.hq, shape.hkv, shape.scale, shape.causal);
        if (r90 == CUDA_SUCCESS) { st->cuda_launches++; return true; }
        if (st->cu.is_capturing && r90 != RT_SM90_CUDA_INELIGIBLE) {
            rt_cgraph_mark_failed(st); strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "FlashAttention sm90a forward launch failed during capture: %d", (int)r90); return false;
        }
    }
    if (fo.flags & 32) {
        int rc = rt_flash_b128_try_gqa_decode(st, s[RT_FLASH_Q]->dev_ptr, s[RT_FLASH_K]->dev_ptr, s[RT_FLASH_V]->dev_ptr,
                                              s[RT_FLASH_O]->dev_ptr, s[RT_FLASH_LSE]->dev_ptr, shape.b, shape.hq, shape.hkv,
                                              shape.sk, shape.d, shape.scale, shape.causal, shape.bshd, errcode, errbuf, errsz);
        if (rc != 0) return rc > 0;
    }
    if (fo.flags & 64) {
        int rc = rt_flash_b128_try_bf16_fwd(st, s[RT_FLASH_Q]->dev_ptr, s[RT_FLASH_K]->dev_ptr, s[RT_FLASH_V]->dev_ptr,
                                            s[RT_FLASH_O]->dev_ptr, s[RT_FLASH_LSE]->dev_ptr, (CUdeviceptr)0,
                                            shape.b, shape.hq, shape.hkv, shape.sq, shape.sk, shape.d,
                                            shape.scale, shape.causal, shape.bshd, errcode, errbuf, errsz);
        if (rc != 0) return rc > 0;
    }
    CUfunction fn = decode ? st->cu.flash.decode[t][d] : st->cu.flash.fwd[t][d];
    CUdeviceptr norm = s[RT_FLASH_NORM] ? s[RT_FLASH_NORM]->dev_ptr : 0;
    void *params[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr,
                      &s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_LSE]->dev_ptr, &shape.sq, &shape.sk,
                      &shape.hq, &groups, &shape.scale, &shape.causal, &norm, &shape.bshd};
    return rt_cuda_flash_launch(st, fn, "forward", (unsigned)fo.def_gx, (unsigned)fo.def_gy,
                                (unsigned)fo.def_threads, (unsigned)fo.def_smem, params, errcode, errbuf, errsz);
}

static void rt_flash_record_delta(RtSlot *ds, RtDtype dt, RtFlashShape shape, const RtSlot *o, const RtSlot *dout) {
    ds->flash_delta_ready = shape.bshd ? 2u : 1u;
    ds->flash_delta_dtype = dt; ds->flash_delta_b = shape.b; ds->flash_delta_hq = shape.hq; ds->flash_delta_sq = shape.sq;
    ds->flash_delta_o_ptr = (uint64_t)o->dev_ptr; ds->flash_delta_do_ptr = (uint64_t)dout->dev_ptr;
    ds->flash_delta_self_ptr = (uint64_t)ds->dev_ptr;
}

static bool rt_flash_delta_matches(const RtSlot *ds, RtDtype dt, RtFlashShape shape, const RtSlot *o, const RtSlot *dout) {
    RtFaDeltaDesc pair[2] = {
        { ds->flash_delta_o_ptr, ds->flash_delta_do_ptr, ds->flash_delta_self_ptr,
          (uint32_t)ds->flash_delta_ready, (uint32_t)ds->flash_delta_dtype,
          (uint32_t)ds->flash_delta_b, (uint32_t)ds->flash_delta_hq, (uint32_t)ds->flash_delta_sq, 0u },
        { (uint64_t)o->dev_ptr, (uint64_t)dout->dev_ptr, (uint64_t)ds->dev_ptr,
          shape.bshd ? 2u : 1u, (uint32_t)dt, (uint32_t)shape.b, (uint32_t)shape.hq, (uint32_t)shape.sq, 0u }
    };
    return w4a_fa_delta_matches((const uint8_t *)pair, (int64_t)sizeof(pair)) != 0;
}

static bool rt_cuda_flash_bwd(RtState *st, RtSlot *const *s, RtFlashShape shape,
                              char *errcode, char *errbuf, size_t errsz) {
    RtFaBwdOut bo = {0};
    (void)w4a_fa_plan_bwd((const uint8_t *)&shape, (int64_t)sizeof(shape), 0, (uint8_t *)&bo, (int64_t)sizeof(bo));
    int t = s[RT_FLASH_Q]->dtype == DT_BF16, d = shape.d == 32 ? 0 : (shape.d == 64 ? 1 : 2);
    int groups = (int)bo.groups, rows = (int)bo.rows;
    unsigned q_tiles = (unsigned)(bo.aux0 >> 32), kv_tiles = (unsigned)(bo.aux0 & 0xffffffffLL);
    unsigned q_heads = (unsigned)(bo.aux1 >> 32), kv_heads = (unsigned)(bo.aux1 & 0xffffffffLL);
    void *dp[] = {&s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr, &rows, &shape.d};
    void *qp[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr,
                  &s[RT_FLASH_NORM]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr, &s[RT_FLASH_DQ]->dev_ptr,
                  &shape.sq, &shape.sk, &shape.hq, &groups, &shape.scale, &shape.causal};
    void *kp[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr,
                  &s[RT_FLASH_NORM]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr, &s[RT_FLASH_DK]->dev_ptr, &s[RT_FLASH_DV]->dev_ptr,
                  &shape.sq, &shape.sk, &shape.hq, &groups, &shape.scale, &shape.causal};
    s[RT_FLASH_DELTA]->flash_delta_ready = 0;
    if (!rt_cuda_flash_launch(st, st->cu.flash.delta[t], "delta", (unsigned)bo.delta_ctas, 1, 128, 0, dp, errcode, errbuf, errsz))
        return false;
    if (rt_cuda_flash_launch(st, st->cu.flash.dq[t][d], "dQ", q_heads * q_tiles, 1, 128, 0, qp, errcode, errbuf, errsz) &&
        rt_cuda_flash_launch(st, st->cu.flash.dkv[t][d], "dK/dV", kv_heads * kv_tiles, 1, 128, 0, kp, errcode, errbuf, errsz)) {
        rt_flash_record_delta(s[RT_FLASH_DELTA], s[RT_FLASH_Q]->dtype, shape, s[RT_FLASH_O], s[RT_FLASH_DO]);
        return true;
    }
    if (st->cu.is_capturing) rt_cgraph_mark_failed(st); else st->poisoned = true;
    return false;
}

static bool rt_flash_train_fn(RtState *st, int fn, CUfunction *out, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.flash.mod && st->cu.cuModuleGetFunction(out, st->cu.flash.mod, RT_FLASH_TRAIN_FN[fn]) == CUDA_SUCCESS && *out)
        return true;
    rt_cgraph_mark_failed(st);
    strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed", RT_FLASH_TRAIN_FN[fn]);
    return false;
}

static bool rt_flash_det_fn(RtState *st, int fn, CUfunction *out, char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)st; (void)fn; (void)out;
    strcpy(errcode, "ERR_NO_CUDA"); snprintf(errbuf, errsz, "deterministic FlashAttention backward built without generated PTX overlay");
    return false;
#else
    if (st->cu.flash.det_mod && st->cu.flash.det_fn[fn]) { *out = st->cu.flash.det_fn[fn]; return true; }
    if (st->cu.is_capturing || !st->cu.flash.mod) {
        rt_cgraph_mark_failed(st); strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "deterministic FlashAttention backward not loaded yet: run it once under SET_DETERMINISTIC 1 before CGRAPH_BEGIN");
        return false;
    }
    CUresult (*set_attr)(CUfunction, int, int) = rt_fa_get_set_attr(st);
    CUmodule mod = NULL; CUfunction fns[RT_FLASH_DET_NFN] = {0};
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_FLASH_DET_PTX, 0, NULL, NULL);
    int i = 0;
    for (; r == CUDA_SUCCESS && mod && i < RT_FLASH_DET_NFN; ++i) {
        r = st->cu.cuModuleGetFunction(&fns[i], mod, RT_FLASH_DET_FN[i]);
        if (r == CUDA_SUCCESS && rt_flash_det_smem(i) > 49152)
            r = set_attr ? set_attr(fns[i], 8, rt_flash_det_smem(i)) : (CUresult)801;
    }
    if (r != CUDA_SUCCESS || !mod) {
        if (mod) st->cu.cuModuleUnload(mod);
        strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "deterministic FlashAttention backward setup failed (%s): %d",
                                              i > 0 ? RT_FLASH_DET_FN[i - 1] : "module load", (int)r);
        return false;
    }
    st->cu.flash.det_mod = mod; memcpy(st->cu.flash.det_fn, fns, sizeof(fns)); *out = fns[fn];
    return true;
#endif
}

static bool rt_flash_zero(RtState *st, const RtSlot *slot, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.cuMemsetD32Async && st->cu.cuMemsetD32Async(slot->dev_ptr, 0u, (size_t)slot->numel, st->cu.stream) == CUDA_SUCCESS)
        return true;
    rt_cgraph_mark_failed(st); strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "FlashAttention gradient memset failed");
    return false;
}

static bool rt_cuda_flash_ieee_fwd(RtState *st, RtSlot *const *s, RtFlashShape shape,
                                   char *errcode, char *errbuf, size_t errsz) {
    CUfunction fn = NULL;
    if (!rt_flash_train_fn(st, RT_FLASH_IEEE_FWD, &fn, errcode, errbuf, errsz)) return false;
    int groups = shape.hq / shape.hkv;
    void *params[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr,
                      &s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_LSE]->dev_ptr, &s[RT_FLASH_NORM]->dev_ptr,
                      &shape.sq, &shape.sk, &shape.hq, &groups, &shape.scale, &shape.causal};
    return rt_cuda_flash_launch(st, fn, "IEEE forward", (unsigned)(shape.b * shape.hq),
                                ((unsigned)shape.sq + 63) / 64, 128, (unsigned)rt_flash_train_smem(RT_FLASH_IEEE_FWD),
                                params, errcode, errbuf, errsz);
}

static bool rt_cuda_flash_train_fwd(RtState *st, RtSlot *const *s, RtFlashShape shape,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (shape.bshd && shape.d == 128 && shape.sq >= 128 && (!shape.causal || shape.sq == shape.sk) && st->cu.sm90a_wgmma) {
        CUresult r90 = rt_cuda_sm90a_dense_bshd_attn_fwd(
            st, (const RtSm90WgmmaState *)st->cu.sm90a_wgmma, s[RT_FLASH_Q]->dev_ptr, s[RT_FLASH_K]->dev_ptr,
            s[RT_FLASH_V]->dev_ptr, s[RT_FLASH_O]->dev_ptr, s[RT_FLASH_LSE]->dev_ptr, s[RT_FLASH_NORM]->dev_ptr,
            shape.b, shape.sq, shape.sk, shape.hq, shape.hkv, shape.scale, shape.causal);
        if (r90 == CUDA_SUCCESS) { st->cuda_launches++; return true; }
        if (st->cu.is_capturing && r90 != RT_SM90_CUDA_INELIGIBLE) {
            rt_cgraph_mark_failed(st); strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "FlashAttention sm90a training forward launch failed during capture: %d", (int)r90); return false;
        }
    }
    if (shape.d == 128 && shape.sq >= 128) {
        int rc = rt_flash_b128_try_bf16_fwd(st, s[RT_FLASH_Q]->dev_ptr, s[RT_FLASH_K]->dev_ptr, s[RT_FLASH_V]->dev_ptr,
                                            s[RT_FLASH_O]->dev_ptr, s[RT_FLASH_LSE]->dev_ptr, s[RT_FLASH_NORM]->dev_ptr,
                                            shape.b, shape.hq, shape.hkv, shape.sq, shape.sk, shape.d,
                                            shape.scale, shape.causal, shape.bshd, errcode, errbuf, errsz);
        if (rc != 0) return rc > 0;
    }
    int fid = shape.bshd ? (shape.d == 128 ? RT_FLASH_TRAIN_FWDB128 : RT_FLASH_TRAIN_FWDB64)
                         : (shape.d == 128 ? RT_FLASH_TRAIN_FWD128 : RT_FLASH_TRAIN_FWD64);
    CUfunction fn = NULL;
    if (!rt_flash_train_fn(st, fid, &fn, errcode, errbuf, errsz)) return false;
    int groups = shape.hq / shape.hkv;
    void *params[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr,
                      &s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_LSE]->dev_ptr, &s[RT_FLASH_NORM]->dev_ptr,
                      &shape.sq, &shape.sk, &shape.hq, &groups, &shape.scale, &shape.causal};
    return rt_cuda_flash_launch(st, fn, "training forward", ((unsigned)shape.sq + 63) / 64,
                                (unsigned)(shape.b * shape.hq), 128, (unsigned)rt_flash_train_smem(fid),
                                params, errcode, errbuf, errsz);
}

static bool rt_cuda_flash_train_bwd_det(RtState *st, RtSlot *const *s, RtFlashShape shape, bool ieee,
                                        char *errcode, char *errbuf, size_t errsz) {
    RtFaBwdOut bo = {0};
    (void)w4a_fa_plan_bwd((const uint8_t *)&shape, (int64_t)sizeof(shape), (ieee ? 1 : 0) | 2, (uint8_t *)&bo, (int64_t)sizeof(bo));
    int dqi = (int)bo.dqi, kvi = (int)bo.kvi, groups = (int)bo.groups, rows = (int)bo.rows;
    CUfunction dqf = NULL, kvf = NULL, prep = NULL;
    if (!rt_flash_det_fn(st, dqi, &dqf, errcode, errbuf, errsz) ||
        (ieee && !rt_flash_train_fn(st, RT_FLASH_IEEE_BWD, &kvf, errcode, errbuf, errsz)) ||
        (!ieee && !rt_flash_det_fn(st, kvi, &kvf, errcode, errbuf, errsz)) ||
        (!ieee && !shape.accum && !rt_flash_train_fn(st, RT_FLASH_TRAIN_PREP, &prep, errcode, errbuf, errsz)))
        return false;
    long long nkv = 0;
    void *dp[] = {&s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr, &rows, &shape.d};
    void *pp[] = {&s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr,
                  &s[RT_FLASH_DQ]->dev_ptr, &s[RT_FLASH_DK]->dev_ptr, &s[RT_FLASH_DV]->dev_ptr, &rows, &shape.d, &nkv};
    void *kp[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr,
                  &s[RT_FLASH_NORM]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr, &s[RT_FLASH_DK]->dev_ptr, &s[RT_FLASH_DV]->dev_ptr,
                  &shape.sq, &shape.sk, &shape.hq, &groups, &shape.scale, &shape.causal};
    void *ip[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr,
                  &s[RT_FLASH_NORM]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr, &s[RT_FLASH_DQ]->dev_ptr,
                  &s[RT_FLASH_DK]->dev_ptr, &s[RT_FLASH_DV]->dev_ptr, &shape.sq, &shape.sk, &shape.hq, &groups, &shape.scale, &shape.causal};
    void *qp[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr,
                  &s[RT_FLASH_NORM]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr, &s[RT_FLASH_DQ]->dev_ptr,
                  &shape.sq, &shape.sk, &shape.hq, &groups, &shape.scale, &shape.causal};
    unsigned q_tiles = (unsigned)(bo.aux0 >> 32), k_tiles = (unsigned)(bo.aux0 & 0xffffffffLL);
    unsigned q_heads = (unsigned)(bo.aux1 >> 32), kv_gx = (unsigned)(bo.aux1 & 0xffffffffLL);
    if (!shape.accum) s[RT_FLASH_DELTA]->flash_delta_ready = 0;
    bool ok = true, wrote = false;
    if (ieee) {
        ok = rt_cuda_flash_launch(st, st->cu.flash.delta[0], "delta", (unsigned)bo.delta_ctas, 1, 128, 0, dp, errcode, errbuf, errsz);
        if (ok) wrote = true;
        ok = ok && rt_flash_zero(st, s[RT_FLASH_DQ], errcode, errbuf, errsz) &&
             rt_cuda_flash_launch(st, kvf, "IEEE backward", kv_gx, k_tiles, 128, (unsigned)rt_flash_train_smem(RT_FLASH_IEEE_BWD), ip, errcode, errbuf, errsz);
    } else {
        if (!shape.accum) {
            ok = rt_cuda_flash_launch(st, prep, "fused backward prologue", (unsigned)bo.prep_ctas, 1, 256, 0, pp, errcode, errbuf, errsz);
            if (ok) wrote = true;
        }
        if (ok) {
            ok = rt_cuda_flash_launch(st, kvf, "deterministic dK / dV", kv_gx, k_tiles, 128, (unsigned)rt_flash_det_smem(kvi), kp, errcode, errbuf, errsz);
            if (ok) wrote = true;
        }
    }
    ok = ok && rt_cuda_flash_launch(st, dqf, "deterministic dQ", q_tiles, q_heads, 128, (unsigned)rt_flash_det_smem(dqi), qp, errcode, errbuf, errsz);
    if (ok) st->cu.flash.det_launches++;
    if (ok && !shape.accum) rt_flash_record_delta(s[RT_FLASH_DELTA], s[RT_FLASH_Q]->dtype, shape, s[RT_FLASH_O], s[RT_FLASH_DO]);
    if (!ok && wrote && !st->cu.is_capturing) st->poisoned = true;
    return ok;
}

static bool rt_cuda_flash_train_bwd(RtState *st, RtSlot *const *s, RtFlashShape shape, bool ieee,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (shape.accum && !rt_flash_delta_matches(s[RT_FLASH_DELTA], s[RT_FLASH_Q]->dtype, shape, s[RT_FLASH_O], s[RT_FLASH_DO])) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FLASH_ATTN_TRAIN_BWD accum/bshd_accum requires delta initialized by a prior non-accum backward with matching layout, dtype, shape, O and dO");
        return false;
    }
    if (st->deterministic) return rt_cuda_flash_train_bwd_det(st, s, shape, ieee, errcode, errbuf, errsz);
    const char *v2_env = getenv("ALIEN_ML_FLASH_BWD_V2");
    bool v2_ok = !(v2_env && strcmp(v2_env, "0") == 0) &&
                 ((((uint64_t)s[RT_FLASH_Q]->dev_ptr | (uint64_t)s[RT_FLASH_K]->dev_ptr |
                    (uint64_t)s[RT_FLASH_V]->dev_ptr | (uint64_t)s[RT_FLASH_DO]->dev_ptr) & 15ULL) == 0ULL) &&
                 ((((uint64_t)s[RT_FLASH_DK]->dev_ptr | (uint64_t)s[RT_FLASH_DV]->dev_ptr) & 7ULL) == 0ULL) &&
                 st->cu.flash.bwd_v2_fn[shape.bshd ? 1 : 0] != NULL;
    RtFaBwdOut bo = {0};
    (void)w4a_fa_plan_bwd((const uint8_t *)&shape, (int64_t)sizeof(shape), (ieee ? 1 : 0) | (v2_ok ? 4 : 0),
                          (uint8_t *)&bo, (int64_t)sizeof(bo));
    CUfunction fn = bo.use_v2 ? st->cu.flash.bwd_v2_fn[shape.bshd ? 1 : 0] : NULL, prep = NULL;
    if ((!bo.use_v2 && !rt_flash_train_fn(st, (int)bo.fid, &fn, errcode, errbuf, errsz)) ||
        (!ieee && !shape.accum && !rt_flash_train_fn(st, RT_FLASH_TRAIN_PREP, &prep, errcode, errbuf, errsz))) return false;
    int groups = (int)bo.groups, rows = (int)bo.rows;
    long long nkv = (long long)bo.nkv;
    void *dp[] = {&s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr, &rows, &shape.d};
    void *pp[] = {&s[RT_FLASH_O]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr,
                  &s[RT_FLASH_DQ]->dev_ptr, &s[RT_FLASH_DK]->dev_ptr, &s[RT_FLASH_DV]->dev_ptr, &rows, &shape.d, &nkv};
    void *params[] = {&s[RT_FLASH_Q]->dev_ptr, &s[RT_FLASH_K]->dev_ptr, &s[RT_FLASH_V]->dev_ptr, &s[RT_FLASH_DO]->dev_ptr,
                      &s[RT_FLASH_NORM]->dev_ptr, &s[RT_FLASH_DELTA]->dev_ptr, &s[RT_FLASH_DQ]->dev_ptr,
                      &s[RT_FLASH_DK]->dev_ptr, &s[RT_FLASH_DV]->dev_ptr, &shape.sq, &shape.sk, &shape.hq, &groups, &shape.scale, &shape.causal};
    if (!shape.accum) s[RT_FLASH_DELTA]->flash_delta_ready = 0;
    bool ok = true;
    if (ieee)
        ok = rt_cuda_flash_launch(st, st->cu.flash.delta[0], "delta", (unsigned)bo.delta_ctas, 1, 128, 0, dp, errcode, errbuf, errsz) &&
             rt_flash_zero(st, s[RT_FLASH_DQ], errcode, errbuf, errsz);
    else if (shape.accum) {
        if (bo.atomic_kv)
            ok = rt_flash_zero(st, s[RT_FLASH_DK], errcode, errbuf, errsz) && rt_flash_zero(st, s[RT_FLASH_DV], errcode, errbuf, errsz);
    } else
        ok = rt_cuda_flash_launch(st, prep, "fused backward prologue", (unsigned)bo.prep_ctas, 1, 256, 0, pp, errcode, errbuf, errsz);
    if (ok && !ieee && shape.d == 128) {
        int rc = rt_fa4_sm100_try_bf16_bwd(
            st, s[RT_FLASH_Q]->dev_ptr, s[RT_FLASH_K]->dev_ptr, s[RT_FLASH_V]->dev_ptr, s[RT_FLASH_DO]->dev_ptr,
            s[RT_FLASH_NORM]->dev_ptr, s[RT_FLASH_DELTA]->dev_ptr, s[RT_FLASH_DQ]->dev_ptr, s[RT_FLASH_DK]->dev_ptr,
            s[RT_FLASH_DV]->dev_ptr, shape.b, shape.hq, shape.hkv, shape.sq, shape.sk, shape.d,
            shape.scale, shape.causal, shape.bshd, errcode, errbuf, errsz);
        if (rc != 0) {
            if (rc > 0 && !shape.accum) rt_flash_record_delta(s[RT_FLASH_DELTA], s[RT_FLASH_Q]->dtype, shape, s[RT_FLASH_O], s[RT_FLASH_DO]);
            if (rc < 0 && !st->cu.is_capturing) st->poisoned = true;
            return rc > 0;
        }
    }
    unsigned smem = bo.use_v2 ? (unsigned)RT_FLASH_BWD_V2_SMEM : (unsigned)bo.smem;
    ok = ok && rt_cuda_flash_launch(st, fn, ieee ? "IEEE backward" : "fused backward", (unsigned)bo.gx,
                                    (unsigned)bo.gy, (unsigned)bo.blk, smem, params, errcode, errbuf, errsz);
    if (ok && bo.use_v2) st->cu.flash.bwd_v2_launches++;
    if (ok && !shape.accum) rt_flash_record_delta(s[RT_FLASH_DELTA], s[RT_FLASH_Q]->dtype, shape, s[RT_FLASH_O], s[RT_FLASH_DO]);
    if (!ok && !st->cu.is_capturing) st->poisoned = true;
    return ok;
}

static bool rt_cuda_flash_shape(char **args, RtFlashShape *shape, char *errcode, char *errbuf, size_t errsz) {
    char *end = NULL;
    shape->scale = strtof(args[6], &end);
    if (!rt_parse_int(args[0], &shape->b) || !rt_parse_int(args[1], &shape->hq) ||
        !rt_parse_int(args[2], &shape->hkv) || !rt_parse_int(args[3], &shape->sq) ||
        !rt_parse_int(args[4], &shape->sk) || !rt_parse_int(args[5], &shape->d) ||
        !rt_parse_int(args[7], &shape->causal) || end == args[6] || *end != '\0') {
        strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "expected B Hq Hkv Sq Sk D scale causal"); return false;
    }
    if (w4a_fa_validate_shape((const uint8_t *)shape, (int64_t)sizeof(*shape)) == 0) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "invalid FlashAttention shape, scale or causal flag"); return false;
    }
    return true;
}

static bool rt_cuda_flash_capture_slots(RtState *st, const uint64_t *handles, int count,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (!st->cu.is_capturing || count <= 0) return true;
    RtCudaGraph *cg = &st->cgraphs[st->cu.capturing_gid];
    static const uint64_t z = 0;
    /* Compact duplicates in-place only when n >= 2 * flash_sorted_n (guaranteed amortized O(log U) per handle;
     * otherwise double capacity in O(log U) total doublings without repeated compaction thrash). */
    if (cg->flash_handles && cg->n_flash_handles > 0 &&
        cg->flash_handle_capacity - cg->n_flash_handles < (size_t)count &&
        cg->n_flash_handles >= 2u * cg->flash_sorted_n) {
        int64_t u = w4a_fa_capture_compact((uint8_t *)cg->flash_handles,
                                           (int64_t)(cg->flash_handle_capacity * 8u), (int64_t)cg->n_flash_handles);
        if (u >= 0) { cg->n_flash_handles = (size_t)u; cg->flash_sorted_n = (size_t)u; }
    }
    uint64_t meta[4] = { (uint64_t)cg->flash_handle_capacity, 0, 0, 0 };
    int64_t rc = w4a_fa_capture_plan((const uint8_t *)(cg->flash_handles ? cg->flash_handles : &z),
                                     (int64_t)(cg->n_flash_handles * 8u), (const uint8_t *)handles,
                                     (int64_t)((size_t)count * 8u), (uint8_t *)meta, (int64_t)sizeof(meta));
    if (rc < 0) {
        rt_cgraph_mark_failed(st); strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "FlashAttention graph handle table size overflow"); return false;
    }
    if (rc == 0) return true;
    if (rc == 2) {
        uint64_t *refs = (uint64_t *)realloc(cg->flash_handles, (size_t)meta[3]);
        if (!refs) {
            rt_cgraph_mark_failed(st); strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "cannot record FlashAttention graph handles"); return false;
        }
        cg->flash_handles = refs; cg->flash_handle_capacity = (size_t)meta[2];
    }
    int64_t nn = w4a_fa_capture_append((uint8_t *)cg->flash_handles, (int64_t)(cg->flash_handle_capacity * 8u),
                                       (int64_t)cg->n_flash_handles, (const uint8_t *)handles, (int64_t)((size_t)count * 8u));
    if (nn < 0) { rt_cgraph_mark_failed(st); strcpy(errcode, "ERR_OOM"); snprintf(errbuf, errsz, "FlashAttention graph handle append failed"); return false; }
    cg->n_flash_handles = (size_t)nn;
    return true;
}

static bool rt_cuda_flash_validate_graph_slots(RtState *st, const RtCudaGraph *cg,
                                               char *errcode, char *errbuf, size_t errsz) {
    for (size_t i = 0; i < cg->n_flash_handles; ++i) {
        if (!rt_lookup_handle(st, cg->flash_handles[i])) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "captured FlashAttention slot has been freed or donated"); return false;
        }
    }
    return true;
}

RT_NOINLINE static int rt_cuda_flash_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                  char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "FLASH_ATTN_PREPARE") == 0) {
        if (ntoks == 3) return rt_cuda_flash_prepare(st, errcode, errbuf, errsz) ? 1 : -1;
        strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FLASH_ATTN_PREPARE takes no arguments"); return -1;
    }
    bool ieee_fwd = strcmp(verb, "FLASH_ATTN_IEEE_FWD") == 0, ieee_bwd = strcmp(verb, "FLASH_ATTN_IEEE_BWD") == 0;
    bool train_bwd = strcmp(verb, "FLASH_ATTN_TRAIN_BWD") == 0, train_fwd = strcmp(verb, "FLASH_ATTN_TRAIN_FWD") == 0;
    bool training = ieee_fwd || ieee_bwd || train_bwd || train_fwd;
    bool bwd = strcmp(verb, "FLASH_ATTN_BWD") == 0 || ieee_bwd || train_bwd;
    if (!bwd && !ieee_fwd && !train_fwd && strcmp(verb, "FLASH_ATTN_FWD") != 0) return 0;

    static const int fwd_roles[] = {RT_FLASH_Q, RT_FLASH_K, RT_FLASH_V, RT_FLASH_O, RT_FLASH_LSE, RT_FLASH_NORM};
    static const int bwd_roles[] = {RT_FLASH_Q, RT_FLASH_K, RT_FLASH_V, RT_FLASH_O, RT_FLASH_DO,
                                    RT_FLASH_NORM, RT_FLASH_DELTA, RT_FLASH_DQ, RT_FLASH_DK, RT_FLASH_DV};
    static const char *const role_names[] = {"Q", "K", "V", "O", "dO", "LSE", "delta", "dQ", "dK", "dV", "norm"};
    const int *roles = bwd ? bwd_roles : fwd_roles;
    int nslots = bwd ? 10 : 6, required = 3 + nslots + 8;
    bool bshd_ok = (!bwd && !training) || train_bwd || train_fwd;
    bool accum = train_bwd && ntoks == required + 1 &&
                 (strcmp(toks[required], "accum") == 0 || strcmp(toks[required], "bshd_accum") == 0);
    bool bshd = bshd_ok && ntoks == required + 1 &&
                (strcmp(toks[required], "bshd") == 0 || strcmp(toks[required], "layout=bshd") == 0 ||
                 (train_bwd && strcmp(toks[required], "bshd_accum") == 0));
    if (ntoks != required && !bshd && !accum) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "%s expects %d slot handles and 8 shape/scale arguments%s", verb, nslots,
                 train_bwd ? ", optionally followed by bshd, accum (reuses delta and accumulates dQ in-place), or bshd_accum"
                           : (bshd_ok ? ", optionally followed by bshd" : ""));
        return -1;
    }
    if (!st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_NO_CUDA"); snprintf(errbuf, errsz, "FlashAttention requires a CUDA session"); return -1;
    }
    RtFlashShape shape = {.bshd = bshd, .accum = accum};
    if (!rt_cuda_flash_shape(toks + 3 + nslots, &shape, errcode, errbuf, errsz)) return -1;
    RtSlot *s[RT_FLASH_NSLOTS] = {0};
    RtFaSlotDesc sd[RT_FLASH_NSLOTS];
    memset(sd, 0, sizeof(sd));
    uint64_t handles[RT_FLASH_NSLOTS];
    for (int i = 0; i < nslots; ++i) {
        if (!rt_parse_u64(toks[3 + i], &handles[i])) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "invalid FlashAttention slot argument %d", i + 1); return -1;
        }
        int role = roles[i];
        if (!bwd && role == RT_FLASH_NORM && handles[i] == 0) continue;
        s[role] = rt_lookup_handle(st, handles[i]);
        if (!s[role]) {
            strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale FlashAttention slot argument %d", i + 1); return -1;
        }
        sd[role] = (RtFaSlotDesc){ (uint64_t)s[role]->dev_ptr, s[role]->numel, (uint64_t)s[role]->nbytes,
                                   (uint64_t)s[role]->alloc_bytes, (uint64_t)(uintptr_t)s[role],
                                   (uint32_t)s[role]->dtype, 1u | (s[role]->is_cuda ? 2u : 0u) };
    }
    int64_t mf = (bwd ? 1 : 0) | (training ? 2 : 0) | (ieee_fwd ? 4 : 0) | (ieee_bwd ? 8 : 0) |
                 (train_fwd ? 16 : 0) | (train_bwd ? 32 : 0) | (st->deterministic ? 64 : 0);
    int64_t vrc = w4a_fa_validate_slots((const uint8_t *)&shape, (int64_t)sizeof(shape),
                                        (const uint8_t *)sd, (int64_t)sizeof(sd), mf);
    if (vrc != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        if (vrc == -1) {
            bool bf16_v = train_bwd || train_fwd;
            snprintf(errbuf, errsz, "%s needs %s tensors, head dim %s, a norm slot, Sq == Sk when causal and at most 65535 * 64 rows",
                     verb, bf16_v ? "bf16" : "f32", bf16_v ? "64 or 128" : "64");
        } else if (vrc == -2) {
            snprintf(errbuf, errsz, "FlashAttention requires f32 or bf16 queries");
        } else {
            int64_t e = -vrc;
            if ((e & 0x20000) != 0)
                snprintf(errbuf, errsz, "FlashAttention slots %s and %s alias a writable slot",
                         role_names[(e >> 8) & 15], role_names[e & 15]);
            else
                snprintf(errbuf, errsz, "FlashAttention slot %s has incorrect device, dtype, alignment or element count",
                         role_names[e & 15]);
        }
        return -1;
    }
    if (!rt_cuda_flash_prepare(st, errcode, errbuf, errsz) ||
        !rt_cuda_flash_capture_slots(st, handles, nslots, errcode, errbuf, errsz)) return -1;
    for (int i = 0; i < RT_FLASH_NSLOTS; ++i)
        if (s[i] && i != RT_FLASH_DELTA && rt_cuda_flash_writes(bwd, i)) s[i]->flash_delta_ready = 0;
    bool ok = training ? (ieee_fwd    ? rt_cuda_flash_ieee_fwd(st, s, shape, errcode, errbuf, errsz)
                          : train_fwd ? rt_cuda_flash_train_fwd(st, s, shape, errcode, errbuf, errsz)
                                      : rt_cuda_flash_train_bwd(st, s, shape, ieee_bwd, errcode, errbuf, errsz))
                       : bwd ? rt_cuda_flash_bwd(st, s, shape, errcode, errbuf, errsz)
                             : rt_cuda_flash_fwd(st, s, shape, errcode, errbuf, errsz);
    return ok ? 1 : -1;
}
#else
static inline bool rt_fa_no_cuda(char *errcode, char *errbuf, size_t errsz) {
    if (errcode) strcpy(errcode, "ERR_NO_CUDA");
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "FlashAttention requires -DALIEN_ML_HAVE_W4A_LEAVES + rt_cuda_flash_attn_leaves.o");
    return false;
}
static inline void rt_flash_sm90a_prepare(RtState *st) { (void)st; }
static inline bool rt_cuda_flash_fwd(RtState *st, RtSlot *const *s, RtFlashShape sh, char *ec, char *eb, size_t es) {
    (void)st; (void)s; (void)sh; return rt_fa_no_cuda(ec, eb, es);
}
static inline bool rt_cuda_flash_train_fwd(RtState *st, RtSlot *const *s, RtFlashShape sh, char *ec, char *eb, size_t es) {
    (void)st; (void)s; (void)sh; return rt_fa_no_cuda(ec, eb, es);
}
static inline bool rt_cuda_flash_capture_slots(RtState *st, const uint64_t *h, int n, char *ec, char *eb, size_t es) {
    (void)h;
    if (!st || !st->cu.is_capturing || n <= 0) return true;
    return rt_fa_no_cuda(ec, eb, es);
}
static inline bool rt_cuda_flash_validate_graph_slots(RtState *st, const RtCudaGraph *cg, char *ec, char *eb, size_t es) {
    (void)st; (void)cg; return rt_fa_no_cuda(ec, eb, es);
}
static inline int rt_cuda_flash_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                             char *errcode, char *errbuf, size_t errsz) {
    (void)st; (void)toks; (void)ntoks;
    if (strncmp(verb, "FLASH_ATTN_", 11) != 0) return 0;
    (void)rt_fa_no_cuda(errcode, errbuf, errsz);
    return -1;
}
#endif

#endif /* ALIEN_ML_RT_CUDA_FLASH_ATTN_H */
