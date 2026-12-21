#ifndef ALIEN_ML_RT_CUDA_QWEN3_MOE_H
#define ALIEN_ML_RT_CUDA_QWEN3_MOE_H

/* -------------------------------------------------------------------------
 * Qwen3 Dense & Qwen3-MoE serving kernels (Wave 5):
 *   - Fused per-head QK-Norm + RoPE + Paged KV-Write (decode) and in-place QK-Norm (prefill)
 *   - Exact FP32 softmax + top-K routing with optional top-K renormalization (E <= 256, K <= 16)
 *   - W4A16 Active-Expert MoE: fused gate+up+SiLU and down+weighted-sum (direct fast path for
 *     T <= 2 with zero workspace/atomics, and GPU-grouped Tensor-Core mma.sync.m16n8k16 + fast
 *     warp-GEMV dynamic-dispatch path for T > 2)
 *   - Bulk safetensors MoE layer W4 loader (streams & quantizes all E experts of a layer in 1 RPC)
 *
 * RPC verbs (rt_cuda_qwen3_try_dispatch):
 *   Q3_PREPARE
 *   Q3_QKNORM_ROPE_KV_WRITE_BF16 qkv qnw knw cos sin slots q_out kc vc B Hq Hkv D bs eps
 *   Q3_QKNORM_QKV_BF16 qkv qnw knw T Hq Hkv D eps
 *   Q3_MOE_ROUTE_TOPK logits topk_ids topk_weights T E K_top norm_topk
 *   Q3_MOE_GROUP topk_ids exp_offsets sorted_pairs T E K_top
 *   Q3_MOE_W4_GATE_UP_SILU x packed_gu scales_gu topk_ids exp_offsets sorted_pairs inter T I D E K_top
 *   Q3_MOE_W4_DOWN_ACC inter packed_dn scales_dn topk_ids topk_weights exp_offsets sorted_pairs down_tmp out T D I E K_top
 *   Q3_MOE_WIDE off|on|auto   route grouped T > 32 through the bit-identical chunk-scheduled kernels never / always /
 *     when T * K_top >= 32 * E (default auto)
 *   Q3_LOAD_MOE_LAYER_W4 fid layer_idx E I D gu_packed gu_scales dn_packed dn_scales [e0 [i0 I_full]]
 *     (Wave 6 expert / tensor parallelism: e0 loads checkpoint experts e0 .. e0 + E - 1 into local slots 0 .. E - 1;
 *     i0 I_full keeps only intermediate rows [i0, i0 + I) of gate / up and the same columns of down, from experts whose
 *     intermediate size is I_full, so each rank holds a 1 / (I_full / I) slice of every local expert)
 *
 * All launch verbs are stream-ordered and CUDA-Graph capturable once Q3_PREPARE has run.
 *
 * Pure-Alien PTX overlay (rt_cuda_qwen3_moe_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_qwen3_moe*.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_qwen3_moe_ptx.h"
#endif

#define RT_Q3_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_Q3_FN_QKNORM_ROPE_KV = 0,
    RT_Q3_FN_QKNORM_QKV = 1,
    RT_Q3_FN_ROUTE_F32 = 2,
    RT_Q3_FN_ROUTE_BF16 = 3,
    RT_Q3_FN_GROUP_TOKENS = 4,
    RT_Q3_FN_GU_DIRECT = 5,
    RT_Q3_FN_DN_DIRECT = 6,
    RT_Q3_FN_GU_GROUPED = 7,
    RT_Q3_FN_DN_GROUPED = 8,
    RT_Q3_FN_REDUCE_TOPK = 9,
    RT_Q3_FN_ROUTER_GEMV = 10,
    RT_Q3_FN_GU_TC16 = 11,
    RT_Q3_FN_DN_TC16 = 12,
    RT_Q3_FN_GU_TC32 = 13,
    RT_Q3_FN_DN_TC32 = 14,
    RT_Q3_FN_GU_WIDE = 15,
    RT_Q3_FN_DN_WIDE = 16,
    RT_Q3_FN_REDUCE_IDS = 17,
    RT_Q3_FN_COUNT = 18
};

/* Dynamic shared memory of the chunk-scheduled kernels: 3 stages x 64 rows x 136 bf16 (Q3_MOE_ST x Q3_MOE_STAGE_ELEMS). */
#define RT_Q3_WIDE_SMEM (3u * 64u * 136u * 2u)
/* st->cu.q3_wide_ok is set once this session's module accepted RT_Q3_WIDE_SMEM for both chunk kernels (per
 * session, so one context's module load or Q3_MOE_WIDE choice never steers another in-process context). */

static bool rt_q3_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.q3_mod) return true;
    if (!rt_l3_supported(st)) {
        RT_Q3_ERR("ERR_UNSUPPORTED", "Q3 kernels require an sm_80+ NVIDIA CUDA device");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_PREPARE must be called before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_Q3_ERR("ERR_NO_CUDA", "Q3 kernels built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_Q3_FN_COUNT] = {
        "q3_qknorm_rope_kv_write_bf16",
        "q3_qknorm_qkv_bf16",
        "q3_moe_route_topk_f32",
        "q3_moe_route_topk_bf16",
        "q3_moe_group_tokens",
        "q3_moe_w4_gate_up_silu_direct",
        "q3_moe_w4_down_acc_direct",
        "q3_moe_w4_gate_up_silu_tc",
        "q3_moe_w4_down_tc",
        "q3_moe_reduce_topk_bf16",
        "q3_moe_router_gemv_bf16",
        "q3_moe_w4_gate_up_silu_tc16",
        "q3_moe_w4_down_tc16",
        "q3_moe_w4_gate_up_silu_tc32",
        "q3_moe_w4_down_tc32",
        "q3_moe_w4_gate_up_silu_tcw",
        "q3_moe_w4_down_tcw",
        "q3_moe_reduce_topk_ids_bf16"
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_Q3_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_Q3_ERR("ERR_CUDA", "loading Q3 PTX module failed: %d", r);
        return false;
    }
    CUfunction fn[RT_Q3_FN_COUNT];
    for (int i = 0; i < RT_Q3_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_Q3_ERR("ERR_CUDA", "missing Q3 kernel %s: %d", names[i], r);
            return false;
        }
    }
    memcpy(st->cu.q3_fn, fn, sizeof(fn));
    st->cu.q3_mod = mod;
    if (st->cu.dl_handle) {
        typedef CUresult (*Q3SetAttrFn)(CUfunction, int, int);
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        if (sym) {
            Q3SetAttrFn set_attr = NULL;
            memcpy(&set_attr, &sym, sizeof(set_attr));
            (void)set_attr(fn[RT_Q3_FN_GU_GROUPED], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
            (void)set_attr(fn[RT_Q3_FN_DN_GROUPED], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
            (void)set_attr(fn[RT_Q3_FN_GU_TC16], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
            (void)set_attr(fn[RT_Q3_FN_DN_TC16], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
            (void)set_attr(fn[RT_Q3_FN_GU_TC32], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
            (void)set_attr(fn[RT_Q3_FN_DN_TC32], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
            (void)set_attr(fn[RT_Q3_FN_GU_WIDE], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
            (void)set_attr(fn[RT_Q3_FN_DN_WIDE], 9 /* PREFERRED_SHARED_MEMORY_CARVEOUT */, 100);
            /* The chunk kernels' 3-stage activation ring lives in dynamic shared memory above the 48 KB default. */
            st->cu.q3_wide_ok = set_attr(fn[RT_Q3_FN_GU_WIDE], 8 /* MAX_DYNAMIC_SHARED_SIZE_BYTES */, (int)RT_Q3_WIDE_SMEM) == CUDA_SUCCESS &&
                              set_attr(fn[RT_Q3_FN_DN_WIDE], 8 /* MAX_DYNAMIC_SHARED_SIZE_BYTES */, (int)RT_Q3_WIDE_SMEM) == CUDA_SUCCESS;
        }
    }
    return true;
#endif
}

/* Chunk-scheduled grouped MoE kernels (q3_moe_w4_*_tcw, Wave 7, kernel 11 above): bit-identical to the 64-row grouped
 * kernels, one CTA per 64-token chunk (skewed routing no longer serializes a heavy expert) with a 3-stage activation
 * ring. Used when T * K_top >= RT_Q3_WIDE_MIN_PAIRS_PER_EXPERT * E (prefill-sized batches); decode batches keep the
 * expert-column kernels. Q3_MOE_WIDE off|on|auto (default auto) switches the routing per daemon: off keeps the 64-row
 * kernels, on uses the chunk kernels for every grouped T > 32 (A/B benchmarking and bit-identity checks). */
#define RT_Q3_WIDE_MIN_PAIRS_PER_EXPERT 32u
static bool rt_q3_use_wide(const RtState *st, uint32_t T, uint32_t K_top, uint32_t E) {
    if (T <= 32u || st->cu.q3_wide_mode == 2 || !st->cu.q3_wide_ok) return false;
    if (st->cu.q3_wide_mode == 1) return true;
    return (uint64_t)T * (uint64_t)K_top >= (uint64_t)RT_Q3_WIDE_MIN_PAIRS_PER_EXPERT * (uint64_t)E;
}

static int rt_q3_launch_smem(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem, void **params,
                             char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.q3_fn[fn], gx, gy, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_Q3_ERR("ERR_CUDA", "Q3 kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_q3_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    return rt_q3_launch_smem(st, fn, gx, gy, bx, 0u, params, errcode, errbuf, errsz);
}

/* Q3_QKNORM_ROPE_KV_WRITE_BF16 qkv qnw knw cos sin slots q_out kc vc B Hq Hkv D bs eps */
static int rt_q3_qknorm_rope_kv_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *qnw, *knw, *cr, *sr, *slots, *qo, *kc, *vc;
    int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    char *end = NULL;
    double eps = strtod(a[14], &end);
    if (!rt_parse_int(a[9], &B) || !rt_parse_int(a[10], &Hq) || !rt_parse_int(a[11], &Hkv) ||
        !rt_parse_int(a[12], &D) || !rt_parse_int(a[13], &bs) ||
        B < 1 || Hq < 1 || Hkv < 1 || D < 2 || (D & 1) || bs < 1 ||
        B > (1 << 20) || Hq > 1024 || Hkv > 1024 || D > 4096 || bs > 1024 ||
        !end || *end || !isfinite(eps) || eps < 0.0 ||
        !rt_l3_slot(st, a[0], false, &qkv) || !rt_l3_slot(st, a[1], true, &qnw) ||
        !rt_l3_slot(st, a[2], true, &knw) || !rt_l3_slot(st, a[3], false, &cr) ||
        !rt_l3_slot(st, a[4], false, &sr) || !rt_l3_slot(st, a[5], false, &slots) ||
        !rt_l3_slot(st, a[6], false, &qo) || !rt_l3_slot(st, a[7], false, &kc) ||
        !rt_l3_slot(st, a[8], false, &vc)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_QKNORM_ROPE_KV_WRITE_BF16 expects qkv qnw|0 knw|0 cos sin slots q_out kc vc B Hq Hkv D bs eps");
        return -1;
    }
    uint64_t nheads = (uint64_t)(uint32_t)Hq + 2u * (uint64_t)(uint32_t)Hkv;
    uint64_t blk_elems = (uint64_t)(uint32_t)Hkv * (uint64_t)(uint32_t)bs * (uint64_t)(uint32_t)D;
    if (!rt_l3_fits(qkv, DT_BF16, (uint64_t)(uint32_t)B * nheads * (uint64_t)(uint32_t)D) ||
        (qnw && !rt_l3_fits(qnw, DT_BF16, (uint64_t)(uint32_t)D)) ||
        (knw && !rt_l3_fits(knw, DT_BF16, (uint64_t)(uint32_t)D)) ||
        !rt_l3_fits(cr, DT_F32, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)(D / 2)) ||
        !rt_l3_fits(sr, DT_F32, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)(D / 2)) ||
        !rt_l3_fits(slots, DT_I32, (uint64_t)(uint32_t)B) ||
        !rt_l3_fits(qo, DT_BF16, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)Hq * (uint64_t)(uint32_t)D) ||
        kc->dtype != DT_BF16 || vc->dtype != DT_BF16 || kc->numel != vc->numel ||
        kc->numel == 0 || ((uint64_t)kc->numel % blk_elems) != 0) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_QKNORM_ROPE_KV_WRITE_BF16: dtype or shape mismatch");
        return -1;
    }
    uint64_t nblocks = (uint64_t)kc->numel / blk_elems;
    uint64_t nslots64 = nblocks * (uint64_t)(uint32_t)bs;
    if (nslots64 > 0x7fffffffULL) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_QKNORM_ROPE_KV_WRITE_BF16: cache slot count overflow");
        return -1;
    }
    const RtSlot *outs[] = {qo, kc, vc};
    const RtSlot *ins[] = {qkv, qnw, knw, cr, sr, slots};
    for (size_t i = 0; i < 3; ++i) {
        for (size_t j = i + 1; j < 3; ++j) {
            if (rt_l3_overlap(outs[i], outs[j])) {
                RT_Q3_ERR("ERR_INVALID_ARG", "Q3_QKNORM_ROPE_KV_WRITE_BF16: outputs must be distinct");
                return -1;
            }
        }
        for (size_t j = 0; j < 6; ++j) {
            if (rt_l3_overlap(outs[i], ins[j])) {
                RT_Q3_ERR("ERR_INVALID_ARG", "Q3_QKNORM_ROPE_KV_WRITE_BF16: outputs must not overlap inputs");
                return -1;
            }
        }
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pqnw = qnw ? qnw->dev_ptr : 0, pknw = knw ? knw->dev_ptr : 0;
    CUdeviceptr pcr = cr->dev_ptr, psr = sr->dev_ptr, psl = slots->dev_ptr;
    CUdeviceptr pqo = qo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t ub = (uint32_t)B, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv, ud = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, unslots = (uint32_t)nslots64;
    float feps = (float)eps;
    uint64_t warps = (uint64_t)ub * nheads;
    unsigned gx = (unsigned)((warps + 3u) / 4u);
    void *params[] = {&pqkv, &pqnw, &pknw, &pcr, &psr, &psl, &pqo, &pkc, &pvc,
                      &ub, &uhq, &uhkv, &ud, &ubs, &unslots, &feps};
    return rt_q3_launch(st, RT_Q3_FN_QKNORM_ROPE_KV, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* Q3_QKNORM_QKV_BF16 qkv qnw knw T Hq Hkv D eps */
static int rt_q3_qknorm_qkv_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *qnw, *knw;
    int T = 0, Hq = 0, Hkv = 0, D = 0;
    char *end = NULL;
    double eps = strtod(a[7], &end);
    if (!rt_parse_int(a[3], &T) || !rt_parse_int(a[4], &Hq) || !rt_parse_int(a[5], &Hkv) || !rt_parse_int(a[6], &D) ||
        T < 1 || Hq < 1 || Hkv < 1 || D < 2 || (D & 1) || T > (1 << 20) || Hq > 1024 || Hkv > 1024 || D > 4096 ||
        !end || *end || !isfinite(eps) || eps < 0.0 ||
        !rt_l3_slot(st, a[0], false, &qkv) || !rt_l3_slot(st, a[1], true, &qnw) || !rt_l3_slot(st, a[2], true, &knw)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_QKNORM_QKV_BF16 expects qkv qnw|0 knw|0 T Hq Hkv D eps");
        return -1;
    }
    uint64_t nheads = (uint64_t)(uint32_t)Hq + 2u * (uint64_t)(uint32_t)Hkv;
    if (!rt_l3_fits(qkv, DT_BF16, (uint64_t)(uint32_t)T * nheads * (uint64_t)(uint32_t)D) ||
        (qnw && !rt_l3_fits(qnw, DT_BF16, (uint64_t)(uint32_t)D)) ||
        (knw && !rt_l3_fits(knw, DT_BF16, (uint64_t)(uint32_t)D)) ||
        rt_l3_overlap(qkv, qnw) || rt_l3_overlap(qkv, knw)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_QKNORM_QKV_BF16: shape/aliasing error");
        return -1;
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pqnw = qnw ? qnw->dev_ptr : 0, pknw = knw ? knw->dev_ptr : 0;
    uint32_t ut = (uint32_t)T, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv, ud = (uint32_t)D;
    float feps = (float)eps;
    uint64_t warps = (uint64_t)ut * ((uint64_t)uhq + (uint64_t)uhkv);
    unsigned gx = (unsigned)((warps + 3u) / 4u);
    void *params[] = {&pqkv, &pqnw, &pknw, &ut, &uhq, &uhkv, &ud, &feps};
    return rt_q3_launch(st, RT_Q3_FN_QKNORM_QKV, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* Q3_MOE_ROUTE_TOPK logits topk_ids topk_weights T E K_top norm_topk */
static int rt_q3_moe_route_topk(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *logits, *ids, *wts;
    int T = 0, E = 0, K_top = 0, norm = 0;
    if (!rt_parse_int(a[3], &T) || !rt_parse_int(a[4], &E) || !rt_parse_int(a[5], &K_top) || !rt_parse_int(a[6], &norm) ||
        T < 1 || T > (1 << 20) || E < 1 || E > 256 || K_top < 1 || K_top > 16 || K_top > E || (norm != 0 && norm != 1) ||
        !rt_l3_slot(st, a[0], false, &logits) || !rt_l3_slot(st, a[1], false, &ids) || !rt_l3_slot(st, a[2], false, &wts)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_ROUTE_TOPK expects logits topk_ids topk_weights T E(<=256) K_top(<=16) norm(0|1)");
        return -1;
    }
    bool is_bf16 = (logits->dtype == DT_BF16);
    if ((!is_bf16 && logits->dtype != DT_F32) || (uint64_t)logits->numel < (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)E ||
        !rt_l3_fits(ids, DT_I32, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K_top) ||
        !rt_l3_fits(wts, DT_F32, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K_top) ||
        rt_l3_overlap(ids, wts) || rt_l3_overlap(ids, logits) || rt_l3_overlap(wts, logits)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_ROUTE_TOPK: dtype/shape/aliasing error");
        return -1;
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pl = logits->dev_ptr, pi = ids->dev_ptr, pw = wts->dev_ptr;
    uint32_t ut = (uint32_t)T, ue = (uint32_t)E, uk = (uint32_t)K_top, un = (uint32_t)norm;
    unsigned gx = (unsigned)(((uint64_t)ut + 3u) / 4u);
    void *params[] = {&pl, &pi, &pw, &ut, &ue, &uk, &un};
    return rt_q3_launch(st, is_bf16 ? RT_Q3_FN_ROUTE_BF16 : RT_Q3_FN_ROUTE_F32, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* Q3_MOE_GROUP topk_ids exp_offsets sorted_pairs T E K_top */
static int rt_q3_moe_group(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ids, *offs, *pairs;
    int T = 0, E = 0, K_top = 0;
    if (!rt_parse_int(a[3], &T) || !rt_parse_int(a[4], &E) || !rt_parse_int(a[5], &K_top) ||
        T < 1 || T > (1 << 18) || E < 1 || E > 256 || K_top < 1 || K_top > 16 ||
        !rt_l3_slot(st, a[0], false, &ids) || !rt_l3_slot(st, a[1], false, &offs) || !rt_l3_slot(st, a[2], false, &pairs)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_GROUP expects topk_ids exp_offsets sorted_pairs T E K_top");
        return -1;
    }
    uint64_t total = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K_top;
    if (!rt_l3_fits(ids, DT_I32, total) ||
        (offs->dtype != DT_U32 && offs->dtype != DT_I32) || (uint64_t)offs->numel < (uint64_t)(uint32_t)E + 1u ||
        (pairs->dtype != DT_U32 && pairs->dtype != DT_I32) || (uint64_t)pairs->numel < total ||
        rt_l3_overlap(offs, pairs) || rt_l3_overlap(offs, ids) || rt_l3_overlap(pairs, ids)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_GROUP: dtype/shape/aliasing error");
        return -1;
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pi = ids->dev_ptr, po = offs->dev_ptr, pp = pairs->dev_ptr;
    uint32_t ut = (uint32_t)T, ue = (uint32_t)E, uk = (uint32_t)K_top;
    void *params[] = {&pi, &po, &pp, &ut, &ue, &uk};
    return rt_q3_launch(st, RT_Q3_FN_GROUP_TOKENS, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

/* Q3_MOE_W4_GATE_UP_SILU x packed_gu scales_gu topk_ids exp_offsets sorted_pairs inter T I D E K_top */
static int rt_q3_moe_w4_gate_up_silu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *pgu, *sgu, *ids, *offs, *pairs, *inter;
    int T = 0, I = 0, D = 0, E = 0, K_top = 0;
    if (!rt_parse_int(a[7], &T) || !rt_parse_int(a[8], &I) || !rt_parse_int(a[9], &D) ||
        !rt_parse_int(a[10], &E) || !rt_parse_int(a[11], &K_top) ||
        T < 1 || T > (1 << 16) || I < 8 || (I & 7) || I > 65536 || D < 128 || (D & 127) || D > 65536 ||
        E < 1 || E > 256 || K_top < 1 || K_top > 16 || K_top > E ||
        !rt_l3_slot(st, a[0], false, &x) || !rt_l3_slot(st, a[1], false, &pgu) || !rt_l3_slot(st, a[2], false, &sgu) ||
        !rt_l3_slot(st, a[3], false, &ids) || !rt_l3_slot(st, a[4], true, &offs) ||
        !rt_l3_slot(st, a[5], true, &pairs) || !rt_l3_slot(st, a[6], false, &inter)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_W4_GATE_UP_SILU expects x packed_gu scales_gu topk_ids offs|0 pairs|0 inter T I(%%8) D(%%128) E K_top");
        return -1;
    }
    uint64_t total = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K_top;
    uint32_t u2I = 2u * (uint32_t)I;
    uint64_t p_words = (uint64_t)(uint32_t)E * rt_w4t_packed_words(u2I, (uint32_t)D);
    uint64_t s_elems = (uint64_t)(uint32_t)E * (uint64_t)u2I * (uint64_t)((uint32_t)D / 128u);
    if (!rt_l3_fits(x, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(pgu, DT_U32, p_words) || !rt_l3_fits(sgu, DT_F32, s_elems) ||
        !rt_l3_fits(ids, DT_I32, total) ||
        !rt_l3_fits(inter, DT_BF16, total * (uint64_t)(uint32_t)I) ||
        rt_l3_overlap(inter, x) || rt_l3_overlap(inter, pgu) || rt_l3_overlap(inter, sgu) || rt_l3_overlap(inter, ids)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_W4_GATE_UP_SILU: dtype/shape/aliasing mismatch");
        return -1;
    }
    bool grouped = (T > 2 && offs != NULL && pairs != NULL);
    if (grouped) {
        if ((offs->dtype != DT_U32 && offs->dtype != DT_I32) || (uint64_t)offs->numel < (uint64_t)(uint32_t)E + 1u ||
            (pairs->dtype != DT_U32 && pairs->dtype != DT_I32) || (uint64_t)pairs->numel < total ||
            rt_l3_overlap(offs, pairs) || rt_l3_overlap(offs, inter) || rt_l3_overlap(pairs, inter) ||
            rt_l3_overlap(offs, x) || rt_l3_overlap(offs, pgu) || rt_l3_overlap(offs, sgu) || rt_l3_overlap(offs, ids) ||
            rt_l3_overlap(pairs, x) || rt_l3_overlap(pairs, pgu) || rt_l3_overlap(pairs, sgu) || rt_l3_overlap(pairs, ids)) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_W4_GATE_UP_SILU: invalid group buffers");
            return -1;
        }
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pp = pgu->dev_ptr, ps = sgu->dev_ptr, pi = ids->dev_ptr, pout = inter->dev_ptr;
    uint32_t ut = (uint32_t)T, ui = (uint32_t)I, ud = (uint32_t)D, ue = (uint32_t)E, uk = (uint32_t)K_top;
    unsigned gx = (unsigned)(((ui >> 3) + 3u) / 4u);
    if (!grouped) {
        if (total > 65535u) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_W4_GATE_UP_SILU: direct path requires T*K_top <= 65535 (pass group buffers)");
            return -1;
        }
        unsigned dgx = (unsigned)(ui >> 3);
        void *params[] = {&px, &pp, &ps, &pi, &pout, &ut, &ui, &ud, &ue, &uk};
        return rt_q3_launch(st, RT_Q3_FN_GU_DIRECT, dgx, (unsigned)total, 128u, params, errcode, errbuf, errsz);
    }
    CUdeviceptr po = offs->dev_ptr, psrt = pairs->dev_ptr;
    void *gparams[] = {&pi, &po, &psrt, &ut, &ue, &uk};
    if (rt_q3_launch(st, RT_Q3_FN_GROUP_TOKENS, 1u, 1u, 1024u, gparams, errcode, errbuf, errsz) < 0) return -1;
    void *params[] = {&px, &pp, &ps, &po, &psrt, &pout, &ut, &ui, &ud, &ue, &uk};
    if (rt_q3_use_wide(st, ut, uk, ue)) {
        unsigned wgx = (unsigned)(((ui >> 3) + 5u) / 6u);
        unsigned wgy = (unsigned)((total + 63u) / 64u + (uint64_t)ue);
        return rt_q3_launch_smem(st, RT_Q3_FN_GU_WIDE, wgx, wgy, 192u, RT_Q3_WIDE_SMEM, params, errcode, errbuf, errsz);
    }
    int fn_gu = (T <= 16) ? RT_Q3_FN_GU_TC16 : ((T <= 32) ? RT_Q3_FN_GU_TC32 : RT_Q3_FN_GU_GROUPED);
    return rt_q3_launch(st, fn_gu, gx, (unsigned)ue, 128u, params, errcode, errbuf, errsz);
}

/* Q3_MOE_W4_DOWN_ACC inter packed_dn scales_dn topk_ids topk_weights offs|0 pairs|0 down_tmp|0 out T D I E K_top */
static int rt_q3_moe_w4_down_acc(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *inter, *pdn, *sdn, *ids, *wts, *offs, *pairs, *dtmp, *out;
    int T = 0, D = 0, I = 0, E = 0, K_top = 0;
    if (!rt_parse_int(a[9], &T) || !rt_parse_int(a[10], &D) || !rt_parse_int(a[11], &I) ||
        !rt_parse_int(a[12], &E) || !rt_parse_int(a[13], &K_top) ||
        T < 1 || T > (1 << 16) || D < 16 || (D & 15) || D > 65536 || I < 128 || (I & 127) || I > 65536 ||
        E < 1 || E > 256 || K_top < 1 || K_top > 16 || K_top > E ||
        !rt_l3_slot(st, a[0], false, &inter) || !rt_l3_slot(st, a[1], false, &pdn) || !rt_l3_slot(st, a[2], false, &sdn) ||
        !rt_l3_slot(st, a[3], false, &ids) || !rt_l3_slot(st, a[4], false, &wts) ||
        !rt_l3_slot(st, a[5], true, &offs) || !rt_l3_slot(st, a[6], true, &pairs) ||
        !rt_l3_slot(st, a[7], true, &dtmp) || !rt_l3_slot(st, a[8], false, &out)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_W4_DOWN_ACC expects inter packed_dn scales_dn ids wts offs|0 pairs|0 down_tmp|0 out T D(%%16) I(%%128) E K_top");
        return -1;
    }
    uint64_t total = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K_top;
    uint64_t p_words = (uint64_t)(uint32_t)E * rt_w4t_packed_words((uint32_t)D, (uint32_t)I);
    uint64_t s_elems = (uint64_t)(uint32_t)E * (uint64_t)(uint32_t)D * (uint64_t)(uint32_t)(I / 128);
    if (!rt_l3_fits(inter, DT_BF16, total * (uint64_t)(uint32_t)I) ||
        !rt_l3_fits(pdn, DT_U32, p_words) || !rt_l3_fits(sdn, DT_F32, s_elems) ||
        !rt_l3_fits(ids, DT_I32, total) || !rt_l3_fits(wts, DT_F32, total) ||
        !rt_l3_fits(out, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        rt_l3_overlap(out, inter) || rt_l3_overlap(out, pdn) || rt_l3_overlap(out, sdn) ||
        rt_l3_overlap(out, ids) || rt_l3_overlap(out, wts)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_W4_DOWN_ACC: dtype/shape/aliasing mismatch");
        return -1;
    }
    bool grouped = (T > 2 && offs != NULL && pairs != NULL && dtmp != NULL);
    if (grouped) {
        if ((offs->dtype != DT_U32 && offs->dtype != DT_I32) || (uint64_t)offs->numel < (uint64_t)(uint32_t)E + 1u ||
            (pairs->dtype != DT_U32 && pairs->dtype != DT_I32) || (uint64_t)pairs->numel < total ||
            !rt_l3_fits(dtmp, DT_F32, total * (uint64_t)(uint32_t)D) ||
            rt_l3_overlap(offs, pairs) || rt_l3_overlap(offs, ids) || rt_l3_overlap(pairs, ids) ||
            rt_l3_overlap(offs, inter) || rt_l3_overlap(pairs, inter) ||
            rt_l3_overlap(offs, pdn) || rt_l3_overlap(pairs, pdn) ||
            rt_l3_overlap(offs, sdn) || rt_l3_overlap(pairs, sdn) ||
            rt_l3_overlap(offs, wts) || rt_l3_overlap(pairs, wts) ||
            rt_l3_overlap(offs, out) || rt_l3_overlap(pairs, out) || rt_l3_overlap(offs, dtmp) || rt_l3_overlap(pairs, dtmp) ||
            rt_l3_overlap(dtmp, out) || rt_l3_overlap(dtmp, inter) || rt_l3_overlap(dtmp, pdn) ||
            rt_l3_overlap(dtmp, sdn) || rt_l3_overlap(dtmp, ids) || rt_l3_overlap(dtmp, wts)) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_W4_DOWN_ACC: invalid grouped workspace");
            return -1;
        }
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pin = inter->dev_ptr, pp = pdn->dev_ptr, ps = sdn->dev_ptr;
    CUdeviceptr pi = ids->dev_ptr, pw = wts->dev_ptr, pout = out->dev_ptr;
    uint32_t ut = (uint32_t)T, ud = (uint32_t)D, ui = (uint32_t)I, ue = (uint32_t)E, uk = (uint32_t)K_top;
    if (!grouped) {
        if (ut > 65535u) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_W4_DOWN_ACC: direct path requires T <= 65535");
            return -1;
        }
        void *params[] = {&pin, &pp, &ps, &pi, &pw, &pout, &ut, &ud, &ui, &ue, &uk};
        return rt_q3_launch(st, RT_Q3_FN_DN_DIRECT, (unsigned)(ud >> 3), (unsigned)ut, 128u, params, errcode, errbuf, errsz);
    }
    if (ut > 65535u) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_W4_DOWN_ACC: grouped reduce requires T <= 65535");
        return -1;
    }
    CUdeviceptr po = offs->dev_ptr, psrt = pairs->dev_ptr, pdt = dtmp->dev_ptr;
    /* Recompute group offsets/pairs from topk_ids so untrusted offs/pairs cannot OOB. The grouped kernels write every
     * row of every valid pair, and the reduction adds exact zeros for out-of-range expert ids instead of reading their
     * rows, so down_tmp needs no zeroing (D % 4 == 0 for the 4-column reduction; otherwise the zeroed workspace and the
     * scalar reduction stay). */
    void *gparams[] = {&pi, &po, &psrt, &ut, &ue, &uk};
    if (rt_q3_launch(st, RT_Q3_FN_GROUP_TOKENS, 1u, 1u, 1024u, gparams, errcode, errbuf, errsz) < 0) return -1;
    const bool ids_reduce = (ud & 3u) == 0u;
    if (!ids_reduce && st->cu.cuMemsetD32Async(pdt, 0u, (size_t)(total * (uint64_t)ud), st->cu.stream) != CUDA_SUCCESS) {
        RT_Q3_ERR("ERR_CUDA", "Q3_MOE_W4_DOWN_ACC: cuMemsetD32Async(down_tmp) failed");
        return -1;
    }
    unsigned gx = (unsigned)(((ud >> 3) + 7u) / 8u);
    void *params[] = {&pin, &pp, &ps, &pw, &po, &psrt, &pdt, &ut, &ud, &ui, &ue, &uk};
    int fn_dn = (T <= 16) ? RT_Q3_FN_DN_TC16 : ((T <= 32) ? RT_Q3_FN_DN_TC32 : RT_Q3_FN_DN_GROUPED);
    unsigned gy = (unsigned)ue;
    if (rt_q3_use_wide(st, ut, uk, ue)) {
        fn_dn = RT_Q3_FN_DN_WIDE;
        gx = (unsigned)(((ud >> 3) + 7u) / 8u);
        gy = (unsigned)((total + 63u) / 64u + (uint64_t)ue);
    }
    bool wide_dn = (fn_dn == RT_Q3_FN_DN_WIDE);
    if (rt_q3_launch_smem(st, fn_dn, gx, gy, 128u, wide_dn ? RT_Q3_WIDE_SMEM : 0u, params, errcode, errbuf, errsz) < 0)
        return -1;
    if (ids_reduce) {
        void *iparams[] = {&pdt, &pi, &pout, &ut, &ud, &uk, &ue};
        return rt_q3_launch(st, RT_Q3_FN_REDUCE_IDS, (unsigned)((ud / 4u + 255u) / 256u), (unsigned)ut, 256u, iparams, errcode,
                            errbuf, errsz);
    }
    unsigned rx = (unsigned)((ud + 255u) / 256u);
    void *rparams[] = {&pdt, &pout, &ut, &ud, &uk};
    return rt_q3_launch(st, RT_Q3_FN_REDUCE_TOPK, rx, (unsigned)ut, 256u, rparams, errcode, errbuf, errsz);
}

/* Q3_LOAD_MOE_LAYER_W4 fid layer_idx E I D gu_packed gu_scales dn_packed dn_scales [e0]
 * Bulk streams & W4T-quantizes E experts of one Qwen3-MoE layer from an open safetensors fid in 1 RPC: all of them, or
 * (Wave 6 EP, e0 given) the checkpoint's experts e0 .. e0 + E - 1 into local slots 0 .. E - 1. */
static int rt_q3_load_moe_layer_w4(RtState *st, char **a, int nargs, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4 is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_Q3_ERR("ERR_UNSUPPORTED", "Q3_LOAD_MOE_LAYER_W4 requires an sm_80+ CUDA device");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    int layer_idx = 0, E = 0, I = 0, D = 0, e0 = 0, i0 = 0, I_full = 0;
    if (nargs >= 10 && (!rt_parse_int(a[9], &e0) || e0 < 0 || e0 > 4096)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: e0 must be 0..4096");
        return -1;
    }
    if (nargs == 12 && (!rt_parse_int(a[10], &i0) || !rt_parse_int(a[11], &I_full) || i0 < 0 || I_full < 1)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: i0 / I_full must be nonnegative / positive");
        return -1;
    }
    RtSlot *pgu, *sgu, *pdn, *sdn;
    if (!f || !rt_parse_int(a[1], &layer_idx) || !rt_parse_int(a[2], &E) ||
        !rt_parse_int(a[3], &I) || !rt_parse_int(a[4], &D) ||
        layer_idx < 0 || E < 1 || E > 256 || I < 128 || I > (1 << 20) || (I & 127) ||
        D < 128 || D > (1 << 20) || (D & 127) ||
        !rt_l3_slot(st, a[5], false, &pgu) || !rt_l3_slot(st, a[6], false, &sgu) ||
        !rt_l3_slot(st, a[7], false, &pdn) || !rt_l3_slot(st, a[8], false, &sdn)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4 expects fid layer E I(%%128) D(%%128) pgu sgu pdn sdn");
        return -1;
    }
    if (nargs != 12) I_full = I;
    if ((int64_t)i0 + (int64_t)I > (int64_t)I_full) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: slice [i0, i0 + I) outside I_full");
        return -1;
    }
    uint32_t uI = (uint32_t)I, uD = (uint32_t)D, u2I = 2u * uI, g32 = 128u;
    uint64_t gu_words_e = rt_w4t_packed_words(u2I, uD);
    uint64_t dn_words_e = rt_w4t_packed_words(uD, uI);
    uint64_t gu_sc_e = (uint64_t)u2I * (uint64_t)(uD / 128u);
    uint64_t dn_sc_e = (uint64_t)uD * (uint64_t)(uI / 128u);
    if (!rt_l3_fits(pgu, DT_U32, (uint64_t)(uint32_t)E * gu_words_e) ||
        !rt_l3_fits(sgu, DT_F32, (uint64_t)(uint32_t)E * gu_sc_e) ||
        !rt_l3_fits(pdn, DT_U32, (uint64_t)(uint32_t)E * dn_words_e) ||
        !rt_l3_fits(sdn, DT_F32, (uint64_t)(uint32_t)E * dn_sc_e) ||
        rt_l3_overlap(pgu, sgu) || rt_l3_overlap(pgu, pdn) || rt_l3_overlap(pgu, sdn) ||
        rt_l3_overlap(sgu, pdn) || rt_l3_overlap(sgu, sdn) || rt_l3_overlap(pdn, sdn)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: destination buffer shape or aliasing mismatch");
        return -1;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz))
        return -1;

    uint64_t max_raw_bytes = (uint64_t)uI * (uint64_t)uD * 4u; /* up to f32 [I,D] or [D,I] (the local slice) */
    uint32_t uIf = (uint32_t)I_full, ui0 = (uint32_t)i0;
    uint64_t max_code_words = (uint64_t)u2I * (uint64_t)(uD / 8u);
    uint64_t dn_code_words = (uint64_t)uD * (uint64_t)(uI / 8u);
    if (dn_code_words > max_code_words) max_code_words = dn_code_words;

    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)max_raw_bytes, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, (size_t)(max_code_words * 4u), &cbuf, &cbuf_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) {
        RT_Q3_ERR("ERR_OOM", "Q3_LOAD_MOE_LAYER_W4: temporary device buffer allocation failed");
    }
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_Q3_ERR("ERR_CUDA", "Q3_LOAD_MOE_LAYER_W4: cuMemsetD32Async failed");
        ok = false;
    }

    char name_g[160], name_u[160], name_d[160];
    for (int e = 0; ok && e < E; ++e) {
        snprintf(name_g, sizeof(name_g), "model.layers.%d.mlp.experts.%d.gate_proj.weight", layer_idx, e0 + e);
        snprintf(name_u, sizeof(name_u), "model.layers.%d.mlp.experts.%d.up_proj.weight", layer_idx, e0 + e);
        snprintf(name_d, sizeof(name_d), "model.layers.%d.mlp.experts.%d.down_proj.weight", layer_idx, e0 + e);
        int ig = rt_st_lookup(f, name_g), iu = rt_st_lookup(f, name_u), id = rt_st_lookup(f, name_d);
        if (ig < 0 || iu < 0 || id < 0) {
            RT_Q3_ERR("ERR_NOT_FOUND", "Q3_LOAD_MOE_LAYER_W4: missing expert %d weight in layer %d", e0 + e, layer_idx);
            ok = false;
            break;
        }
        const RtStTensor *tg = &f->tensors[ig], *tu = &f->tensors[iu], *td = &f->tensors[id];
        int rtg = rt_st_dtypes[tg->dtype].rt, rtu = rt_st_dtypes[tu->dtype].rt, rtd = rt_st_dtypes[td->dtype].rt;
        int sg_dt = rtg >= 0 ? rt_st_float_code((RtDtype)rtg) : -1;
        int su_dt = rtu >= 0 ? rt_st_float_code((RtDtype)rtu) : -1;
        int sd_dt = rtd >= 0 ? rt_st_float_code((RtDtype)rtd) : -1;
        if (tg->rank != 2 || tu->rank != 2 || td->rank != 2 || sg_dt < 0 || su_dt < 0 || sd_dt < 0 ||
            tg->shape[0] != uIf || tg->shape[1] != uD || tu->shape[0] != uIf || tu->shape[1] != uD ||
            td->shape[0] != uD || td->shape[1] != uIf) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d layer %d", e, layer_idx);
            ok = false;
            break;
        }
        CUdeviceptr dst_pgu = pgu->dev_ptr + (uint64_t)(uint32_t)e * gu_words_e * 4u;
        CUdeviceptr dst_sgu = sgu->dev_ptr + (uint64_t)(uint32_t)e * gu_sc_e * 4u;
        CUdeviceptr dst_pdn = pdn->dev_ptr + (uint64_t)(uint32_t)e * dn_words_e * 4u;
        CUdeviceptr dst_sdn = sdn->dev_ptr + (uint64_t)(uint32_t)e * dn_sc_e * 4u;

        /* Gate + Up -> cbuf -> w4t_pack into dst_pgu */
        /* Gate / up: rows [i0, i0 + I) are contiguous; down: columns [i0, i0 + I) of every row (strided copy). */
        const RtStShard *shg = &f->shards[tg->shard];
        uint64_t esg = (uint64_t)rt_st_dtypes[tg->dtype].size, esu = (uint64_t)rt_st_dtypes[tu->dtype].size;
        uint64_t esd = (uint64_t)rt_st_dtypes[td->dtype].size;
        ok = rt_st_upload(st, s, shg, shg->data_off + tg->begin + (uint64_t)ui0 * uD * esg, (uint64_t)uI * uD * esg, raw,
                          NULL, errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = 0u;
            void *qp[] = {&raw, &sg_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roff, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        const RtStShard *shu = &f->shards[tu->shard];
        if (ok) ok = rt_st_upload(st, s, shu, shu->data_off + tu->begin + (uint64_t)ui0 * uD * esu, (uint64_t)uI * uD * esu,
                                  raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = uI;
            void *qp[] = {&raw, &su_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roff, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pgu, &u2I, &uD, &uD};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, gu_words_e, pp, errcode, errbuf, errsz) > 0;
        }

        /* Down -> cbuf -> w4t_pack into dst_pdn */
        const RtStShard *shd = &f->shards[td->shard];
        if (ok && uI == uIf)
            ok = rt_st_upload(st, s, shd, shd->data_off + td->begin, td->end - td->begin, raw, NULL, errcode, errbuf, errsz);
        else if (ok)
            ok = rt_st_upload_strided_rows(st, s, shd, shd->data_off + td->begin, uD, (uint64_t)uIf * esd,
                                           (uint64_t)ui0 * esd, (uint64_t)uI * esd, (uint64_t)uI * esd, raw,
                                           errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = 0u;
            void *qp[] = {&raw, &sd_dt, &cbuf, &dst_sdn, &uD, &uI, &g32, &roff, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uD * (uI / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pdn, &uD, &uI, &uI};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, dn_words_e, pp, errcode, errbuf, errsz) > 0;
        }
    }

    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_Q3_ERR("ERR_SESSION_POISONED", "Q3_LOAD_MOE_LAYER_W4: error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_LOAD_MOE_LAYER_W4: non-finite expert weights in layer %d", layer_idx);
            ok = false;
        }
    } else if (!st->poisoned && (raw || cbuf || err)) {
        /* Drain any in-flight quant/pack kernels from earlier experts before freeing scratch buffers. */
        (void)rt_cuda_sync(st);
    }
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)E * 3u;
    return ok ? 1 : -1;
}

/* Q3_MOE_ROUTER_GEMV_BF16 x gate_w logits T E D */
static int rt_q3_moe_router_gemv_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *w, *lg;
    int T = 0, E = 0, D = 0;
    if (!rt_parse_int(a[3], &T) || !rt_parse_int(a[4], &E) || !rt_parse_int(a[5], &D) ||
        T < 1 || T > 65535 || E < 1 || E > 256 || D < 8 || (D & 7) ||
        !rt_l3_slot(st, a[0], false, &x) || !rt_l3_slot(st, a[1], false, &w) || !rt_l3_slot(st, a[2], false, &lg)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_ROUTER_GEMV_BF16 expects x gate_w logits T E D(%%8)");
        return -1;
    }
    if (!rt_l3_fits(x, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(w, DT_BF16, (uint64_t)(uint32_t)E * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(lg, DT_F32, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)E) ||
        rt_l3_overlap(lg, x) || rt_l3_overlap(lg, w)) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_ROUTER_GEMV_BF16: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_q3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, pl = lg->dev_ptr;
    uint32_t ut = (uint32_t)T, ue = (uint32_t)E, ud = (uint32_t)D;
    void *params[] = {&px, &pw, &pl, &ut, &ue, &ud};
    return rt_q3_launch(st, RT_Q3_FN_ROUTER_GEMV, (unsigned)ue, (unsigned)ut, 64u, params, errcode, errbuf, errsz);
}

#include "q3_bf16_dispatch.h"

/* Returns 1 handled OK, -1 handled error, 0 not a Q3_ verb. */
static int rt_cuda_qwen3_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "Q3_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"Q3_PREPARE", 0},
        {"Q3_QKNORM_ROPE_KV_WRITE_BF16", 15},
        {"Q3_QKNORM_QKV_BF16", 8},
        {"Q3_MOE_ROUTE_TOPK", 7},
        {"Q3_MOE_GROUP", 6},
        {"Q3_MOE_W4_GATE_UP_SILU", 12},
        {"Q3_MOE_W4_DOWN_ACC", 14},
        {"Q3_LOAD_MOE_LAYER_W4", 9},
        {"Q3_MOE_ROUTER_GEMV_BF16", 6},
        {"Q3_MOE_WIDE", 1},
        {"Q3_MOE_BF16_GATE_UP_SILU", 9},
        {"Q3_MOE_BF16_DOWN_ACC", 10},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_Q3_ERR("ERR_PARSE", "unknown Q3 verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs && !(vi == 7 && (ntoks == 3 + 10 || ntoks == 3 + 12))) {
        RT_Q3_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_Q3_ERR("ERR_UNSUPPORTED", "Q3 kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0:
            return rt_q3_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_w4t_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_q3_bf16_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_q3_qknorm_rope_kv_bf16(st, a, errcode, errbuf, errsz);
        case 2: return rt_q3_qknorm_qkv_bf16(st, a, errcode, errbuf, errsz);
        case 3: return rt_q3_moe_route_topk(st, a, errcode, errbuf, errsz);
        case 4: return rt_q3_moe_group(st, a, errcode, errbuf, errsz);
        case 5: return rt_q3_moe_w4_gate_up_silu(st, a, errcode, errbuf, errsz);
        case 6: return rt_q3_moe_w4_down_acc(st, a, errcode, errbuf, errsz);
        case 7: return rt_q3_load_moe_layer_w4(st, a, ntoks - 3, errcode, errbuf, errsz);
        case 8: return rt_q3_moe_router_gemv_bf16(st, a, errcode, errbuf, errsz);
        case 10: return rt_q3_moe_bf16_gate_up_silu(st, a, errcode, errbuf, errsz);
        case 11: return rt_q3_moe_bf16_down_acc(st, a, errcode, errbuf, errsz);
        default:
            if (strcmp(a[0], "off") == 0) {
                st->cu.q3_wide_mode = 2;
            } else if (strcmp(a[0], "on") == 0) {
                st->cu.q3_wide_mode = 1;
            } else if (strcmp(a[0], "auto") == 0) {
                st->cu.q3_wide_mode = 0;
            } else {
                RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_WIDE expects off|on|auto");
                return -1;
            }
            return 1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_QWEN3_MOE_H */
