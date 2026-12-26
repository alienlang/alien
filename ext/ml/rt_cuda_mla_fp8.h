#ifndef ALIEN_ML_RT_CUDA_MLA_FP8_H
#define ALIEN_ML_RT_CUDA_MLA_FP8_H

/* -------------------------------------------------------------------------
 * FP8-E4M3 compressed latent MLA KV cache, materialized-KV MLA prefill attention, tiled graph all-reduces and
 * tensor-core grouped W4A16 MoE kernels (Wave 6 frontier turbo). lib/ml/deepseek_r1_tp8.aln (DeepSeek-V3 / R1 and
 * Kimi-K2) and lib/ml/llama4_maverick_tp8.aln drive them as opt-in engine modes.
 *
 * FP8 latent cache. The MLA cache row [RMSNorm(c_kv) (512) | RoPE(k_pe) (64)] is 1,152 bytes in bf16. The FP8 cache
 * stores the 512 c_kv values as E4M3 codes (OCP "fn": bias 7, subnormals, max 448) with one f32 per-token scale and
 * keeps k_pe in bf16: 512 + 4 + 128 = 644 bytes per token and layer (1.79x smaller). The scale is a power of two
 * 2^e, e = the smallest exponent with amax / 2^e <= 448 (clamped to [-100, 7]), so code * scale is exact in f32 and in
 * bf16: decoding reproduces the quantized value bit for bit, and the attention kernels see exactly what a bf16 cache
 * holding the dequantized rows would hold. Codes round to nearest even (software encode: sm_80 has no FP8 converts).
 * A cache of nslots tokens (nslots % 16 == 0) is one byte region (a u8 slot, or an i32 slot that XFORM_ZERO can
 * clear): codes [nslots, 512] | scales f32 [nslots] | k_pe bf16 [nslots, 64] (the cache's rotated halves layout).
 *
 * RPC verbs (rt_cuda_mla_try_dispatch). Launch verbs are stream-ordered and CUDA-Graph capturable once MLA_PREPARE has
 * run. Every slot is dtype-, bounds- and 16-byte-alignment-checked with overflow-checked products, and outputs may not
 * alias inputs or each other.
 *   MLA_PREPARE                                     loads this module and the DeepSeek module (split combine)
 *   MLA_FP8_KV_WRITE qkva qnw kvnw cos sin pos slots qa_out cache T rq P eps
 *       DS_MLA_PREP's contract writing an FP8 cache row (bf16 RMSNorm(c_kv) -> E4M3 + scale, RoPE(k_pe) -> bf16)
 *   MLA_FP8_ATTN_DECODE qlat q cos sin cache bt rowseq rowlen part_o|0 part_ml|0 out T H mbps nseq P chunk nsplit scale
 *       DS_MLA_ATTN's contract over an FP8 cache on tensor cores: each 64-position tile is decoded once into shared
 *       memory as exact bf16, then S = Q K^T and O += P V run as mma.sync m16n8k16 with the 16 heads of a group as M
 *       (P split into bf16 hi + lo, f32 accumulation, ds_mla_combine for splits); 102,848 bytes of dynamic smem
 *   MLA_FP8_ATTN_DECODE_SIMT (same arguments)       the SIMT reference: c_kv decoded in registers, the scale folded
 *       into the decode multiply; 8-head groups when H <= 8, else 16. Equals DS_MLA_ATTN bit for bit on dequantized rows
 *   MLA_ATTN_DECODE_TC (same arguments, bf16 [nslots, 576] cache)   the tensor-core kernel over a bf16 latent cache
 *   MLA_KV_GATHER cache fmt bt nbt npos ckv kpe     positions [0, npos) of one sequence -> contiguous bf16 c_kv / k_pe
 *       (fmt 0: bf16 576-wide cache, 1: FP8 region, decoded exactly)
 *   MLA_PREFILL_ATTN q kn vn kpe cos sin out T H npos p0 P scale
 *       causal prefill attention on materialized keys / values (K_h = [c_kv W_UK_h^T | k_pe], V_h = c_kv W_UV_h^T,
 *       built by two GEMMs per chunk): mma.sync m16n8k16 with qk dim 192 / v dim 128, P split into bf16 hi + lo;
 *       320 multiply-adds per (row, key, head) instead of the absorbed form's 1,088
 *   MLA_MOE_GU_MMA x packed_gu scales_gu ids offs pairs inter T I D E K
 *   MLA_MOE_DN_MMA inter packed_dn scales_dn ids wts offs pairs dtmp out T D I E K
 *       Q3's grouped W4A16 expert contracts (E <= 512) on tensor cores: W4T words are mma B fragments as stored, each
 *       expert's weights stream once per 32-token pass (the SIMT kernels re-stream them every 4 tokens)
 *   MLA_COPY_I32 src src_off dst dst_off n          bounds-checked i32 range copy (per-chunk routing records)
 *   MLA_AR_TILED pg seq src dst numel tile         (capture only) ceil(numel / tile) captured all-reduces, so a
 *       prefill chunk's multi-MiB partial sums take the host-SHM two-shot kernel tile by tile instead of NCCL
 *
 * Pure-Alien PTX overlay (rt_cuda_mla_fp8_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_mla_fp8.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error                                                                                                                 \
    "rt_cuda_mla_fp8.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_mla_fp8_ptx.h"
#endif

enum {
    RT_MX_FN_PREP8,
    RT_MX_FN_ATTN16,
    RT_MX_FN_ATTN8,
    RT_MX_FN_GATHER,
    RT_MX_FN_PF_ATTN,
    RT_MX_FN_MOE_GU,
    RT_MX_FN_MOE_DN,
    RT_MX_FN_MOE_GROUP,
    RT_MX_FN_MOE_REDUCE,
    RT_MX_FN_TC_ATTN,
    RT_MX_FN_COUNT
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_MX_FN_COUNT];
    uint64_t n_tiled_ar;
    bool tc_ok;
} RtMlaState;

#define RT_MLA_ERR(code, ...)                                                                                          \
    do {                                                                                                               \
        strcpy(errcode, code);                                                                                         \
        snprintf(errbuf, errsz, __VA_ARGS__);                                                                          \
    } while (0)
#define RT_MX_TC_SMEM 102848u

/* TC_SMEM of mla_tc_attn */
static RtMlaState *rt_mx_state(RtState *st, bool create) {
    RtMlaState *mx = st ? (RtMlaState *)st->mx_state : NULL;
    if (mx || !create || !st)
        return mx;
    mx = (RtMlaState *)calloc(1, sizeof(*mx));
    if (mx)
        st->mx_state = mx;
    return mx;
}

/* Loads this module (and the DeepSeek module whose split combine MLA_FP8_ATTN_DECODE reuses); never during capture. */
static bool rt_mx_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtMlaState *mx = rt_mx_state(st, false);
    if (mx && mx->mod)
        return true;
    if (st->cu.is_capturing) {
        RT_MLA_ERR("ERR_CAPTURE", "run MLA_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_MLA_ERR("ERR_NO_CUDA", "mla_fp8 built without generated PTX overlay");
    return false;
#else
    if (!rt_ds_ensure_module(st, errcode, errbuf, errsz))
        return false;
    mx = rt_mx_state(st, true);
    if (!mx) {
        RT_MLA_ERR("ERR_OOM", "MLA state allocation failed");
        return false;
    }
    static const char *const names[RT_MX_FN_COUNT] = {
        "mla8_prep",      "mla8_attn16",    "mla8_attn8",    "mla_kv_gather",  "mla_pf_attn",
        "mla_moe_gu_mma", "mla_moe_dn_mma", "mla_moe_group", "mla_moe_reduce", "mla_tc_attn"};
    CUmodule mod = NULL;
    bool ok = st->cu.cuModuleLoadDataEx(&mod, RT_MLA_PTX, 0, NULL, NULL) == CUDA_SUCCESS && mod;
    for (int i = 0; ok && i < RT_MX_FN_COUNT; ++i)
        ok = st->cu.cuModuleGetFunction(&mx->fn[i], mod, names[i]) == CUDA_SUCCESS;
    if (!ok) {
        if (mod && st->cu.cuModuleUnload)
            (void)st->cu.cuModuleUnload(mod);
        memset(mx, 0, sizeof(*mx));
        RT_MLA_ERR("ERR_CUDA", "MLA FP8 / prefill module load failed");
        return false;
    }
    typedef CUresult (*RtMxSetAttrFn)(CUfunction, int, int);
    RtMxSetAttrFn set_attr = NULL;
    if (st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    mx->tc_ok = set_attr && set_attr(mx->fn[RT_MX_FN_TC_ATTN], 8, (int)RT_MX_TC_SMEM) == CUDA_SUCCESS;
    mx->mod = mod;
    return true;
#endif
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    uint64_t nbytes, alloc_bytes;
    uint32_t dtype, flags;
} RtMxW4eSlot;
typedef struct {
    int64_t op, flags, d[10];
} RtMxW4eReq;
typedef struct {
    uint32_t op, expected_nargs, nslots, nints, opt_mask, f64_kind, f64_arg, arg_layout;
    uint8_t slot_pos[11], int_pos[7], pad[6];
} RtMxW4eVerbMeta;
typedef struct {
    uint32_t is_ds, fn, gx, gy, gz, bx, smem, nargs;
    uint64_t args[19];
} RtMxW4eStep;
typedef struct {
    uint64_t v[8];
    uint32_t nsteps, needs_tc;
    RtMxW4eStep step[2];
} RtMxW4eSched;

_Static_assert(sizeof(RtMxW4eSlot) == 40u && offsetof(RtMxW4eSlot, dtype) == 32u && offsetof(RtMxW4eSlot, flags) == 36u,
               "MLA W4eCSlot ABI pin");
_Static_assert(sizeof(RtMxW4eReq) == 96u && offsetof(RtMxW4eReq, d) == 16u, "MLA CudaOpReq ABI pin");
_Static_assert(sizeof(RtMxW4eVerbMeta) == 56u && offsetof(RtMxW4eVerbMeta, slot_pos) == 32u &&
                   offsetof(RtMxW4eVerbMeta, int_pos) == 43u && sizeof(RtMxW4eStep) == 184u &&
                   offsetof(RtMxW4eStep, args) == 32u && sizeof(RtMxW4eSched) == 440u &&
                   offsetof(RtMxW4eSched, nsteps) == 64u && offsetof(RtMxW4eSched, step) == 72u,
               "MLA W4eMlaVerbMeta/Step/Sched ABI pin");
_Static_assert(RT_MX_FN_PREP8 == 0 && RT_MX_FN_ATTN16 == 1 && RT_MX_FN_ATTN8 == 2 && RT_MX_FN_GATHER == 3 &&
                   RT_MX_FN_PF_ATTN == 4 && RT_MX_FN_MOE_GU == 5 && RT_MX_FN_MOE_DN == 6 && RT_MX_FN_MOE_GROUP == 7 &&
                   RT_MX_FN_MOE_REDUCE == 8 && RT_MX_FN_TC_ATTN == 9 && RT_DS_FN_COMBINE == 2,
               "MLA kernel enum ABI pin");

extern int64_t w4e_as_mla_classify_verb(const uint8_t *verb, int64_t vlen, int64_t nargs, uint8_t *out, int64_t olen);
extern int64_t w4e_as_mla_schedule(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *out,
                                   int64_t olen);
extern int64_t w4e_as_mla_ar_tile(int64_t idx, int64_t seq, int64_t numel, int64_t tile, int64_t esz, int64_t src_ptr,
                                  int64_t dst_ptr, uint8_t *out, int64_t olen);

static int rt_mla_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, unsigned smem,
                         void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gx > 0x7FFFFFFFu || gy == 0u || gy > 65535u || gz == 0u || gz > 65535u) {
        RT_MLA_ERR("ERR_INVALID_ARG", "MLA kernel %d grid overflow (%u,%u,%u)", fn, gx, gy, gz);
        return -1;
    }
    RtMlaState *mx = rt_mx_state(st, false);
    CUresult r = st->cu.cuLaunchKernel(mx->fn[fn], gx, gy, gz, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_MLA_ERR("ERR_CUDA", "MLA kernel %d launch failed: %d", fn, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Executes MLA ops 0..9 via unified Typed Alien-S scheduling (w4e_as_mla_schedule / w4e_as_mla_ar_tile). */
static int rt_mx_exec_op(RtState *st, const char *verb, const RtMxW4eVerbMeta *vm, char **a, char *errcode,
                         char *errbuf, size_t errsz) {
    const char *what = (vm->op >= 1u && vm->op <= 3u) ? "MLA decode attention" : verb;
    RtSlot *sl[11] = {NULL};
    char *slot_toks[11] = {NULL};
    RtMxW4eReq req;
    memset(&req, 0, sizeof(req));
    req.op = (int64_t)vm->op;
    int pg = 0;
    bool ok = true;

    for (uint32_t i = 0; ok && i < vm->nslots; ++i) {
        slot_toks[i] = a[vm->slot_pos[i]];
        ok = rt_l3_slot(st, slot_toks[i], (vm->opt_mask & (1u << i)) != 0u, &sl[i]);
    }
    for (uint32_t i = 0; ok && i < vm->nints; ++i)
        ok = rt_parse_i64(a[vm->int_pos[i]], &req.d[i]);
    if (ok && vm->op == 8u) {
        ok = rt_parse_int(a[0], &pg);
        req.flags = st->cu.is_capturing ? 1 : 0;
    }
    if (ok && vm->f64_kind != 0u) {
        double fv = 0.0;
        ok = rt_ds_parse_f64(a[vm->f64_arg], &fv);
        if (ok) {
            memcpy(&req.d[8], &fv, sizeof(fv));
            float f32 = (vm->f64_kind == 2u) ? (float)(fv * 1.4426950408889634) : (float)fv;
            uint32_t fb = 0;
            memcpy(&fb, &f32, sizeof(fb));
            req.flags = (int64_t)fb;
        }
    }
    if (!ok) {
        if (vm->op == 8u)
            RT_MLA_ERR("ERR_INVALID_ARG", "MLA_AR_TILED expects pg seq(0..2^40) src dst numel tile");
        else
            RT_MLA_ERR("ERR_INVALID_ARG", "%s bad args", what);
        return -1;
    }

    RtMxW4eSlot ds[11];
    memset(ds, 0, sizeof(ds));
    for (uint32_t i = 0; i < vm->nslots; ++i)
        if (sl[i]) {
            ds[i] = (RtMxW4eSlot){(uint64_t)sl[i]->dev_ptr, sl[i]->numel, (uint64_t)sl[i]->nbytes,
                                  (uint64_t)sl[i]->alloc_bytes, (uint32_t)sl[i]->dtype,
                                  1u | (sl[i]->is_cuda ? 2u : 0u)};
        }
    RtMxW4eSched sched;
    memset(&sched, 0, sizeof(sched));
    int64_t src = w4e_as_mla_schedule((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)ds,
                                      (int64_t)sizeof(ds), (uint8_t *)&sched, (int64_t)sizeof(sched));
    if (src != 0) {
        if (src == -10) {
            if (vm->op == 8u)
                RT_MLA_ERR("ERR_INVALID_ARG", "MLA_AR_TILED expects pg seq(0..2^40) src dst numel tile");
            else
                RT_MLA_ERR("ERR_INVALID_ARG", "%s bad args", what);
        } else if (src == -11) {
            RT_MLA_ERR("ERR_CAPTURE", "MLA_AR_TILED is only valid inside CUDA Graph capture");
        } else {
            RT_MLA_ERR("ERR_INVALID_ARG", "%s: invalid dims, slot dtype/size/alignment, or output aliasing", what);
        }
        return -1;
    }
    if (vm->op <= 7u && !rt_mx_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    if (!rt_ds_capture(st, slot_toks, (int)vm->nslots, errcode, errbuf, errsz))
        return -1;

    /* MLA_AR_TILED pg seq src dst numel tile: inside CUDA Graph capture only, sums bf16/f32 src [numel] over group pg
     * into dst as ceil(numel / tile) captured all-reduces of at most `tile` elements (one-shot/two-shot transport when
     * below threshold, else NCCL). Tile i is recorded with seq * 4096 + i, so every rank must capture the same tiling;
     * tile * elem_size must be a multiple of 16 bytes and <= 1 MiB, with distinct non-overlapping same-dtype slots. */
    if (vm->op == 8u) {
        for (uint64_t i = 0; i < sched.v[0]; ++i) {
            uint64_t t[4] = {0};
            if (w4e_as_mla_ar_tile((int64_t)i, req.d[2], req.d[0], req.d[1], (int64_t)sched.v[1],
                                   (int64_t)sl[0]->dev_ptr, (int64_t)sl[1]->dev_ptr, (uint8_t *)t,
                                   (int64_t)sizeof(t)) != 0) {
                RT_MLA_ERR("ERR_INVALID_ARG", "MLA_AR_TILED: tile bounds overflow");
                return -1;
            }
            if (!rt_dist_graph_capture_allreduce_ptr(st, pg, (int64_t)t[0], 0, (CUdeviceptr)t[1], (CUdeviceptr)t[2],
                                                     (int64_t)t[3], sl[0]->dtype, errcode, errbuf, errsz))
                return -1;
            RtMlaState *mx = rt_mx_state(st, true);
            if (mx)
                mx->n_tiled_ar++;
        }
        return 1;
    }
    if (vm->op == 9u) {
        if (req.d[2] == 0)
            return 1;
        if (!st->cu.cuMemcpyDtoDAsync_v2) {
            RT_MLA_ERR("ERR_UNSUPPORTED", "MLA_COPY_I32: cuMemcpyDtoDAsync_v2 unavailable");
            return -1;
        }
        if (st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)sched.v[1], (CUdeviceptr)sched.v[0], (size_t)sched.v[2],
                                        st->cu.stream) != CUDA_SUCCESS) {
            RT_MLA_ERR("ERR_CUDA", "MLA_COPY_I32: device copy failed");
            return -1;
        }
        return 1;
    }

    RtMlaState *mx = rt_mx_state(st, false);
    if (sched.needs_tc != 0u && (!mx || !mx->tc_ok)) {
        RT_MLA_ERR("ERR_UNSUPPORTED", "MLA tensor-core decode attention needs %u B dynamic smem", RT_MX_TC_SMEM);
        return -1;
    }
    for (uint32_t si = 0; si < sched.nsteps; ++si) {
        RtMxW4eStep *stp = &sched.step[si];
        void *params[19];
        for (uint32_t k = 0; k < stp->nargs; ++k)
            params[k] = &stp->args[k];
        int lrc = stp->is_ds ? rt_ds_launch(st, (int)stp->fn, stp->gx, stp->gy, stp->gz, stp->bx, params, errcode,
                                            errbuf, errsz)
                             : rt_mla_launch(st, (int)stp->fn, stp->gx, stp->gy, stp->gz, stp->bx, stp->smem, params,
                                             errcode, errbuf, errsz);
        if (lrc < 0)
            return -1;
    }
    return 1;
}
#endif

/* Returns 1 handled OK, -1 handled error, 0 not an MLA_ verb. */
static int rt_cuda_mla_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                    size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int nargs = ntoks - 3;
    char **a = toks + 3;
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    if (strncmp(verb, "MLA_", 4) != 0)
        return 0;
    payload[0] = '\0';
    if (!rt_st_cuda_ok(st)) {
        RT_MLA_ERR("ERR_UNSUPPORTED", "%s requires a CUDA device", verb);
        return -1;
    }
    if (strcmp(verb, "MLA_PREPARE") == 0) {
        if (nargs != 0) {
            RT_MLA_ERR("ERR_PARSE", "MLA_PREPARE takes no arguments");
            return -1;
        }
        return rt_mx_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "MLA_TILED_COUNT") == 0) {
        RtMlaState *mx = rt_mx_state(st, false);
        snprintf(payload, payload_sz, "%llu", (unsigned long long)(mx ? mx->n_tiled_ar : 0ULL));
        return 1;
    }
    (void)a;
    RT_MLA_ERR("ERR_NO_CUDA", "%s requires generated PTX and ALIEN_ML_HAVE_W4E_LEAVES", verb);
    return -1;
#else
    RtMxW4eVerbMeta vm;
    memset(&vm, 0, sizeof(vm));
    int64_t cls = w4e_as_mla_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), (int64_t)nargs,
                                           (uint8_t *)&vm, (int64_t)sizeof(vm));
    if (cls == 0)
        return 0;
    payload[0] = '\0';
    if (!rt_st_cuda_ok(st)) {
        RT_MLA_ERR("ERR_UNSUPPORTED", "%s requires a CUDA device", verb);
        return -1;
    }
    if (cls == 1)
        return rt_mx_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (cls == 2) {
        RtMlaState *mx = rt_mx_state(st, false);
        snprintf(payload, payload_sz, "%llu", (unsigned long long)(mx ? mx->n_tiled_ar : 0ULL));
        return 1;
    }
    if (cls == -2) {
        if (vm.op == 10u)
            RT_MLA_ERR("ERR_PARSE", "MLA_PREPARE takes no arguments");
        else
            RT_MLA_ERR("ERR_PARSE", "%s expects %u args, got %d", verb, vm.expected_nargs, nargs);
        return -1;
    }
    if (cls < 10) {
        RT_MLA_ERR("ERR_PARSE", "unknown MLA_ verb %s", verb);
        return -1;
    }
    return rt_mx_exec_op(st, verb, &vm, a, errcode, errbuf, errsz);
#endif
}

static void rt_mx_cleanup(RtState *st) {
    RtMlaState *mx = st ? (RtMlaState *)st->mx_state : NULL;
    if (!mx)
        return;
    if (mx->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned && !st->cu.is_capturing &&
        !st->cu.capture_stuck)
        (void)st->cu.cuModuleUnload(mx->mod);
    else if (mx->mod && (st->cu.is_capturing || st->cu.capture_stuck))
        (void)rt_cublas_defer_stuck_handle((void *)mx->mod);
    free(mx);
    st->mx_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_MLA_FP8_H */
